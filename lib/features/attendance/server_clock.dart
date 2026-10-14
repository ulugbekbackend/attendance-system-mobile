import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/time.dart';

/// Server vaqtidan beri o'tgan vaqtni o'lchaydi (monoton — telefon soati o'zgartirilsa ham ta'sir qilmaydi).
abstract class ElapsedTimer {
  Duration get elapsed;

  /// Nolga tushirib, qaytadan sanashni boshlaydi.
  void restart();
}

class StopwatchTimer implements ElapsedTimer {
  final _stopwatch = Stopwatch()..start();

  @override
  Duration get elapsed => _stopwatch.elapsed;

  @override
  void restart() => _stopwatch
    ..reset()
    ..start();
}

/// Ekrandagi soat: oxirgi kelgan `server_time` + shundan beri o'tgan vaqt.
///
/// Har yangi `server_time` kelganda (yangilash, check-in, ilova fondan qaytishi) taymer nolga tushiriladi —
/// aks holda eski o'tgan vaqt yangi server vaqtiga qo'shilib, soat oldinga sakraydi.
class ServerClock extends StatefulWidget {
  const ServerClock({
    super.key,
    required this.serverTime,
    this.timerFactory,
    this.showSeconds = false,
    this.showDate = true,
    this.style,
  });

  final DateTime serverTime;
  final bool showSeconds;
  final bool showDate;
  final TextStyle? style;
  final ElapsedTimer Function()? timerFactory;

  @override
  State<ServerClock> createState() => _ServerClockState();
}

class _ServerClockState extends State<ServerClock> {
  late final ElapsedTimer _elapsed = (widget.timerFactory ?? StopwatchTimer.new)();
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void didUpdateWidget(ServerClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.serverTime != oldWidget.serverTime) _elapsed.restart();
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.serverTime.add(_elapsed.elapsed);
    final local = toTashkent(now);
    return Column(
      children: [
        Text(
          widget.showSeconds ? formatTimeSeconds(now) : formatTime(now),
          style: widget.style ?? Theme.of(context).textTheme.displayMedium,
        ),
        if (widget.showDate)
          Text(formatDate(DateTime(local.year, local.month, local.day)), style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}
