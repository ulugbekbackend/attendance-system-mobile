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
