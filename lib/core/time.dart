import 'package:intl/intl.dart';

/// Toshkent vaqti (UTC+5, yozgi vaqt yo'q). Telefonning vaqt zonasi va soatiga bog'liq emas.
const Duration tashkentOffset = Duration(hours: 5);

DateTime toTashkent(DateTime moment) => moment.toUtc().add(tashkentOffset);

String formatTime(DateTime? moment) => moment == null ? '—' : DateFormat('HH:mm').format(toTashkent(moment));

String formatDate(DateTime day) => DateFormat('d-MMMM, EEEE', 'uz').format(day);

DateTime? parseDateTime(Object? value) => value is String ? DateTime.parse(value) : null;

/// 70 → "1 soat 10 daqiqa", 45 → "45 daqiqa", 120 → "2 soat".
String formatDuration(int minutes) {
  if (minutes < 60) return '$minutes daqiqa';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours soat' : '$hours soat $rest daqiqa';
}

/// Kartochkalar uchun qisqa: 557 → "9s 17d", 45 → "45d".
String formatDurationShort(int minutes) {
  if (minutes < 60) return '${minutes}d';
  return '${minutes ~/ 60}s ${minutes % 60}d';
}

String formatTimeSeconds(DateTime moment) => DateFormat('HH:mm:ss').format(toTashkent(moment));

String _capitalize(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// 2026-10-14 → "14-Oktabr".
String formatDayMonth(DateTime day) {
  final parts = DateFormat('d-MMMM', 'uz').format(day).split('-');
  return '${parts.first}-${_capitalize(parts.sublist(1).join('-'))}';
}

/// 2026-10-14 → "Chorshanba".
String formatWeekday(DateTime day) => _capitalize(DateFormat('EEEE', 'uz').format(day));

/// Toshkent sanasi (server vaqtidan): "14-Oktabr, 2026 • Chorshanba".
String formatServerDate(DateTime serverNow) {
  final local = toTashkent(serverNow);
  final day = DateTime(local.year, local.month, local.day);
  return '${formatDayMonth(day)}, ${day.year} • ${formatWeekday(day)}';
}

/// Smena davomiyligi soatda (9:00–18:00 → 9).
String shiftHours(DateTime? start, DateTime? end) {
  if (start == null || end == null) return '—';
  final minutes = end.difference(start).inMinutes;
  return minutes % 60 == 0 ? '${minutes ~/ 60} soat' : formatDuration(minutes);
}
