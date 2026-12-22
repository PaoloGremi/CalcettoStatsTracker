import 'package:calcetto_tracker/features/trainings/presentation/training_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('it_IT', null));

  group('formatting', () {
    test('formatKm decimal', () => expect(formatKm(5.2), '5,2'));
    test('formatKm integer', () => expect(formatKm(10.0), '10'));
    test('formatKm keeps metres when asked',
        () => expect(formatKm(5.205, decimals: 3), '5,205'));
    test('formatDurationWords skips empty units', () {
      expect(formatDurationWords(1530), '25 min 30 s');
      expect(formatDurationWords(5400), '1 h 30 min');
      expect(formatDurationWords(3605), '1 h 5 s');
    });
    test('formatRunTime minutes', () => expect(formatRunTime(1530), '25:30'));
    test('formatRunTime hours', () => expect(formatRunTime(3725), '1:02:05'));
    test('formatPace rounds', () => expect(formatPace(312.4), '5:12'));
    test('formatPace carries seconds', () => expect(formatPace(299.6), '5:00'));
  });

  group('formatTrainingDay', () {
    final today = DateTime(2026, 10, 24, 18);
    test('today',
        () => expect(formatTrainingDay(DateTime(2026, 10, 24), today), 'Oggi'));
    test('yesterday',
        () => expect(formatTrainingDay(DateTime(2026, 10, 23), today), 'Ieri'));
    test(
        'older',
        () => expect(
            formatTrainingDay(DateTime(2026, 10, 5), today), '5 ott 2026'));
  });
}
