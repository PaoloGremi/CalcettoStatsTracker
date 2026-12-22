import 'package:intl/intl.dart';

import '../../../core/util/date_formatters.dart';

/// `5,2`, `10`. Con [decimals] a 3 non perde i metri.
String formatKm(double km, {int decimals = 2}) =>
    NumberFormat('#0.${'#' * decimals}', 'it_IT').format(km);

String _two(int n) => n.toString().padLeft(2, '0');

/// `25:30` o `1:02:05`.
String formatRunTime(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  return h > 0 ? '$h:${_two(m)}:${_two(s)}' : '$m:${_two(s)}';
}

/// `25 min 30 s`, `1 h 30 min`: a parole, per confermare quanto scritto.
String formatDurationWords(int seconds) {
  final h = seconds ~/ 3600, m = seconds % 3600 ~/ 60, s = seconds % 60;
  return [
    if (h > 0) '$h h',
    if (m > 0) '$m min',
    if (s > 0) '$s s',
  ].join(' ');
}

/// Passo `m:ss` (senza `/km`), arrotondato al secondo.
String formatPace(double secondsPerKm) {
  final total = secondsPerKm.round();
  return '${total ~/ 60}:${_two(total % 60)}';
}

/// `Oggi`, `Ieri` o `5 ott 2026`.
String formatTrainingDay(DateTime date, DateTime today) {
  final d = DateTime.utc(date.year, date.month, date.day);
  final t = DateTime.utc(today.year, today.month, today.day);
  final diff = t.difference(d).inDays;
  if (diff == 0) return 'Oggi';
  if (diff == 1) return 'Ieri';
  return formatDayMonthYear(date);
}
