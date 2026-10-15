import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:attendance/core/api/api_error.dart';
import 'package:attendance/core/router/router.dart';
import 'package:attendance/core/time.dart';
import 'package:attendance/features/attendance/attendance.dart';
import 'package:attendance/features/attendance/home_screen.dart' show formatDistance, reviewBadge;
import 'package:attendance/features/auth/session.dart';
import 'package:attendance/features/profile/me.dart';
import 'package:attendance/features/profile/me_provider.dart';

Me makeMe({bool consent = true, bool enrolled = true}) => Me.fromJson({
      'server_time': '2026-10-12T08:30:00+05:00',
      'first_name': 'Ali',
      'last_name': 'Valiyev',
      'position': '',
      'branch': {'name': 'Bosh ofis', 'lat': 41.3, 'lng': 69.2, 'radius_m': 100},
      'shift': {'name': '9:00-18:00'},
      'today_shift': {'start': '2026-10-12T09:00:00+05:00', 'end': '2026-10-12T18:00:00+05:00'},
      'is_enrolled': enrolled,
      'can_enroll': !enrolled,
      'has_consent': consent,
    });

void main() {
  group('ApiError', () {
    test('backend xato formatini o\'qiydi', () {
      final request = RequestOptions(path: '/attendance/check-in/');
      final error = DioException(
        requestOptions: request,
        response: Response(
          requestOptions: request,
          statusCode: 422,
          data: {
            'code': 'out_of_range',
            'message': 'Ofisdan 213 m uzoqdasiz (ruxsat etilgan: 100 m).',
            'details': {'distance_m': 213},
          },
        ),
      );

      final apiError = ApiError.from(error);

      expect(apiError.code, 'out_of_range');
      expect(apiError.message, contains('213 m'));
      expect(apiError.details['distance_m'], 213);
      expect(apiError.statusCode, 422);
    });

    test('tarmoq xatosi', () {
      final error = DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError);

      expect(ApiError.from(error).code, 'network');
    });
  });

  group('vaqt', () {
    test('server vaqti Toshkent bo\'yicha ko\'rsatiladi (telefon vaqt zonasiga bog\'liq emas)', () {
      expect(formatTime(DateTime.parse('2026-10-12T04:25:00Z')), '09:25');
      expect(formatTime(DateTime.parse('2026-10-12T09:25:00+05:00')), '09:25');
      expect(formatTime(null), '—');
    });

    test("davomiylik: 60 daqiqadan oshsa soat ham qo'shiladi", () {
      expect(formatDuration(0), '0 daqiqa');
      expect(formatDuration(45), '45 daqiqa');
      expect(formatDuration(60), '1 soat');
      expect(formatDuration(70), '1 soat 10 daqiqa');
      expect(formatDuration(125), '2 soat 5 daqiqa');
    });

    test('qisqa davomiylik, sana va smena soati', () async {
      await initializeDateFormatting('uz');
      expect(formatDurationShort(557), '9s 17d');
      expect(formatDurationShort(45), '45d');
      expect(formatDayMonth(DateTime(2026, 10, 14)), startsWith('14-'));
      expect(formatDayMonth(DateTime(2026, 10, 14))[3], isNot(formatDayMonth(DateTime(2026, 10, 14))[3].toLowerCase()));
      expect(shiftHours(DateTime.parse('2026-10-14T09:00:00+05:00'), DateTime.parse('2026-10-14T18:00:00+05:00')), '9 soat');
      expect(shiftHours(null, null), '—');
      expect(formatTimeSeconds(DateTime.parse('2026-10-14T03:53:19Z')), '08:53:19');
    });
  });

  group('CheckResult', () {
    test('qayta urinish faqat tuzatsa bo\'ladigan holatlarda', () {
      CheckResult result(String code) => CheckResult(success: false, code: code, message: '', kind: CheckKind.checkIn);

      expect(result('face_mismatch').canRetry, isTrue);
      expect(result('network').canRetry, isTrue);
      expect(result('already_done').canRetry, isFalse);
      expect(result('not_work_day').canRetry, isFalse);
      expect(CheckResult(success: true, code: 'ok', message: '', kind: CheckKind.checkIn).canRetry, isFalse);
    });
  });

  group('router', () {
    String? redirect(SessionStatus session, AsyncValue<Me> me, String location) =>
        resolveRedirect(session: session, me: me, location: location);

    test('kirmagan foydalanuvchi — login', () {
      expect(redirect(SessionStatus.loggedOut, const AsyncLoading(), '/home'), '/login');
      expect(redirect(SessionStatus.loggedOut, const AsyncLoading(), '/login'), isNull);
    });

    test('profil yuklanayotganda — splash', () {
      expect(redirect(SessionStatus.loggedIn, const AsyncLoading(), '/home'), '/splash');
      expect(redirect(SessionStatus.unknown, const AsyncLoading(), '/home'), '/splash');
    });

    test('rozilik, keyin enroll, keyin bosh sahifa', () {
      expect(redirect(SessionStatus.loggedIn, AsyncData(makeMe(consent: false, enrolled: false)), '/home'), '/consent');
      expect(redirect(SessionStatus.loggedIn, AsyncData(makeMe(enrolled: false)), '/consent'), '/enroll');
      expect(redirect(SessionStatus.loggedIn, AsyncData(makeMe()), '/enroll'), '/home');
      expect(redirect(SessionStatus.loggedIn, AsyncData(makeMe()), '/history'), isNull);
    });

    test("profil yangilanayotganda (oldingi qiymat bor) splash'ga o'tmaydi", () async {
      final container = ProviderContainer(overrides: [meProvider.overrideWith((ref) async => makeMe())]);
      addTearDown(container.dispose);
      await container.read(meProvider.future);

      container.invalidate(meProvider);
      final refreshing = container.read(meProvider);

      expect(refreshing.isLoading, isTrue);
      expect(refreshing.value, isNotNull);
      expect(redirect(SessionStatus.loggedIn, refreshing, '/home'), isNull);
    });
  });

  group('Today', () {
    test('tugmalar holati', () {
      Today today(Map<String, dynamic>? attendance, {bool workDay = true}) => Today.fromJson({
            'server_time': '2026-10-12T09:00:00+05:00',
            'shift_start': workDay ? '2026-10-12T09:00:00+05:00' : null,
            'shift_end': workDay ? '2026-10-12T18:00:00+05:00' : null,
            'attendance': attendance,
          });
      final checkedIn = {
        'id': 1,
        'date': '2026-10-12',
        'status': 'present',
        'check_in_at': '2026-10-12T09:25:00+05:00',
        'check_in_status': 'late',
        'late_minutes': 25,
        'check_out_at': null,
        'check_out_status': '',
        'early_leave_minutes': 0,
        'overtime_minutes': 0,
      };

      expect((today(null).canCheckIn, today(null).canCheckOut), (true, false));
      expect((today(checkedIn).canCheckIn, today(checkedIn).canCheckOut), (false, true));
      expect(today(null, workDay: false).canCheckIn, isFalse);
      expect(today(checkedIn).attendance!.isLate, isTrue);
    });
  });

  group('Undiruvchi', () {
    test('xodim turi va ofisdan tashqari qayd holati', () {
      final json = {
        'server_time': '2026-10-12T08:30:00+05:00',
        'first_name': 'Ali',
        'last_name': 'Valiyev',
        'position': '',
        'branch': {'name': 'Bosh ofis', 'lat': 41.3, 'lng': 69.2, 'radius_m': 100},
        'shift': {'name': '9:00-18:00'},
        'today_shift': null,
        'is_enrolled': true,
        'can_enroll': false,
        'has_consent': true,
      };
      expect(Me.fromJson(json).isCollector, isFalse); // eski server: maydon yo'q
      expect(Me.fromJson({...json, 'employee_type': 'collector'}).isCollector, isTrue);

      final record = Attendance.fromJson({
        'id': 1,
        'date': '2026-10-12',
        'status': 'present',
        'check_in_at': '2026-10-12T09:00:00+05:00',
        'check_in_status': 'on_time',
        'late_minutes': 0,
        'check_out_at': null,
        'check_out_status': '',
        'early_leave_minutes': 0,
        'overtime_minutes': 0,
        'check_in_review': 'pending',
        'check_out_review': '',
      });
      expect((record.checkInReview, record.checkOutReview), ('pending', ''));
      expect(reviewBadge(record.checkInReview)?.text, 'Tasdiq kutilmoqda');
      expect(reviewBadge(record.checkOutReview), isNull);

      final result = CheckResult(success: true, code: 'pending_review', message: '', kind: CheckKind.checkIn);
      expect(result.pendingReview, isTrue);
      expect(
        CheckResult(success: false, code: 'contract_number_required', message: '', kind: CheckKind.checkIn).canRetry,
        isTrue,
      );
      expect((formatDistance(850), formatDistance(2040)), ('850 m', '2.0 km'));
    });
  });
}
