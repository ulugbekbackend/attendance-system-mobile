import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:attendance/features/attendance/server_clock.dart';
import 'package:intl/date_symbol_data_local.dart';

class FakeElapsed implements ElapsedTimer {
  Duration value = Duration.zero;
  int restarts = 0;

  @override
  Duration get elapsed => value;

  @override
  void restart() {
    restarts++;
    value = Duration.zero;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('uz'));

  testWidgets("yangi server vaqti kelganda soat oldinga sakramaydi", (tester) async {
    final fake = FakeElapsed();
    Widget clock(DateTime serverTime) =>
        MaterialApp(home: ServerClock(serverTime: serverTime, timerFactory: () => fake));

    await tester.pumpWidget(clock(DateTime.parse('2026-10-14T09:00:00+05:00')));
    fake.value = const Duration(minutes: 10);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('09:10'), findsOneWidget);

    // Yangilash: server endi 09:10 deydi — eski 10 daqiqa qo'shilmasligi kerak (avval 09:20 chiqardi).
    await tester.pumpWidget(clock(DateTime.parse('2026-10-14T09:10:00+05:00')));
    expect(fake.restarts, 1);
    expect(find.text('09:10'), findsOneWidget);

    fake.value = const Duration(minutes: 1);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('09:11'), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // davriy taymer to'xtasin
  });

  testWidgets("o'sha server vaqti bilan qayta chizilsa taymer nolga tushmaydi", (tester) async {
    final fake = FakeElapsed();
    final time = DateTime.parse('2026-10-14T09:00:00+05:00');
    Widget clock() => MaterialApp(home: ServerClock(serverTime: time, timerFactory: () => fake));

    await tester.pumpWidget(clock());
    await tester.pumpWidget(clock());

    expect(fake.restarts, 0);
    await tester.pumpWidget(const SizedBox());
  });
}
