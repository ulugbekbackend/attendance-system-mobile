import 'package:intl/intl.dart';

/// Toshkent vaqti (UTC+5, yozgi vaqt yo'q). Telefonning vaqt zonasi va soatiga bog'liq emas.
const Duration tashkentOffset = Duration(hours: 5);

DateTime toTashkent(DateTime moment) => moment.toUtc().add(tashkentOffset);

String formatTime(DateTime? moment) => moment == null ? '—' : DateFormat('HH:mm').format(toTashkent(moment));

String formatDate(DateTime day) => DateFormat('d-MMMM, EEEE', 'uz').format(day);

DateTime? parseDateTime(Object? value) => value is String ? DateTime.parse(value) : null;
