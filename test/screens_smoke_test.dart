// Ekranlar telefon o'lchamida (390x844) xatosiz chiziladi: overflow va layout xatolari testni yiqitadi.
// Ixtiyoriy: SHOTS_DIR berilsa (--dart-define=SHOTS_DIR=...), PNG rasm saqlanadi.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:attendance/core/theme.dart';
import 'package:attendance/features/attendance/attendance.dart';
import 'package:attendance/features/attendance/attendance_repository.dart';
import 'package:attendance/features/attendance/result_screen.dart';
import 'package:attendance/features/auth/login_screen.dart';
import 'package:attendance/features/main_shell.dart';
import 'package:attendance/features/profile/me.dart';
import 'package:attendance/features/profile/me_provider.dart';
import 'package:intl/date_symbol_data_local.dart';

const shotsDir = String.fromEnvironment('SHOTS_DIR');

Me me() => Me.fromJson({
      'server_time': '2026-10-14T08:53:19+05:00',
      'first_name': 'Nodir',
      'last_name': 'Karimov',
      'position': 'Mutaxassis',
      'branch': {'name': 'Test lizing', 'lat': 41.3, 'lng': 69.2, 'radius_m': 100},
      'shift': {'name': '9:00-18:00'},
      'today_shift': {'start': '2026-10-14T09:00:00+05:00', 'end': '2026-10-14T18:00:00+05:00'},
      'is_enrolled': true,
      'can_enroll': false,
      'has_consent': true,
    });

Map<String, dynamic> attendanceJson(int id, String date, {String inAt = '08:52', String? outAt, int late = 0}) => {
      'id': id,
      'date': date,
      'status': 'present',
      'check_in_at': '${date}T$inAt:00+05:00',
      'check_in_status': late > 0 ? 'late' : 'on_time',
      'late_minutes': late,
      'check_out_at': outAt == null ? null : '${date}T$outAt:00+05:00',
      'check_out_status': outAt == null ? '' : 'normal',
      'early_leave_minutes': 0,
      'overtime_minutes': 0,
      'check_in_distance_m': 15,
      'check_out_distance_m': null,
      'worked_minutes': outAt == null ? null : 557,
    };

class FakeRepository extends AttendanceRepository {
  FakeRepository(super.ref);

  @override
  Future<({List<Attendance> items, bool hasMore})> history({
    int page = 1,
    HistoryFilter filter = HistoryFilter.all,
    String? from,
    String? to,
  }) async =>
      (
        items: [
          Attendance.fromJson(attendanceJson(3, '2026-10-14')),
          Attendance.fromJson(attendanceJson(2, '2026-10-13', inAt: '09:18', outAt: '18:30', late: 18)),
          Attendance.fromJson(attendanceJson(1, '2026-10-12', inAt: '08:48', outAt: '18:05')),
        ],
        hasMore: false,
      );
}

final overrides = [
  meProvider.overrideWith((ref) async => me()),
  todayProvider.overrideWith(
    (ref) async => Today.fromJson({
      'server_time': '2026-10-14T08:58:19+05:00',
      'shift_start': '2026-10-14T09:00:00+05:00',
      'shift_end': '2026-10-14T18:00:00+05:00',
      'attendance': attendanceJson(3, '2026-10-14', inAt: '08:58'),
    }),
  ),
  statsProvider.overrideWith(
    (ref) async => MonthlyStats.fromJson({
      'date_from': '2026-10-01',
      'date_to': '2026-10-31',
      'days_present': 22,
      'on_time': 19,
      'late': 3,
      'worked_minutes': 11920,
      'discipline_percent': 86,
    }),
  ),
  attendanceRepositoryProvider.overrideWith(FakeRepository.new),
];

Future<void> loadFonts() async {
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final fonts = '$sdk/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final weight in ['regular', 'medium', 'bold', 'black']) {
    final file = File('$fonts/roboto-$weight.ttf');
    if (file.existsSync()) roboto.addFont(Future.value(file.readAsBytesSync().buffer.asByteData()));
  }
  await roboto.load();
  final icons = File('$fonts/materialicons-regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(icons.readAsBytesSync().buffer.asByteData()))).load();
  }
}

Future<void> pumpScreen(WidgetTester tester, Widget screen, String name) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: buildTheme(),
        home: RepaintBoundary(key: key, child: screen),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  if (shotsDir.isNotEmpty) {
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shotsDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('uz');
    // Haqiqiy shrift bo'lmasa test Ahem (har harf kvadrat) bilan chizadi — overflow noto'g'ri chiqadi.
    await loadFonts();
  });

  testWidgets('login', (tester) => pumpScreen(tester, const LoginScreen(), '1-login'));

  testWidgets('bosh sahifa', (tester) async {
    await pumpScreen(tester, const MainShell(), '2-home');
    expect(find.text('Assalomu alaykum, Nodir'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tarix', (tester) async {
    await pumpScreen(tester, const MainShell(initialTab: 1), '3-history');
    expect(find.text('22 ish kuni'), findsOneWidget);
    expect(find.text('9s 17d'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('natija: muvaffaqiyatli', (tester) async {
    final result = CheckResult(
      success: true,
      code: 'ok',
      message: 'Qayd etildi.',
      kind: CheckKind.checkIn,
      attendance: Attendance.fromJson(attendanceJson(94, '2026-10-14', inAt: '08:57')),
    );
    await pumpScreen(tester, ResultScreen(result: result), '4-success');
    expect(find.text('Muvaffaqiyatli!'), findsOneWidget);
    expect(find.text('#94'), findsOneWidget);
  });

  testWidgets('natija: hududdan tashqarida', (tester) async {
    final result = CheckResult(
      success: false,
      code: 'out_of_range',
      message: 'Ofisdan 320 m uzoqdasiz (ruxsat etilgan: 100 m).',
      kind: CheckKind.checkIn,
      details: const {'distance_m': 320, 'radius_m': 100},
      accuracyM: 5,
    );
    await pumpScreen(tester, ResultScreen(result: result), '5-failed');
    expect(find.text('320 metr'), findsOneWidget);
  });
}
