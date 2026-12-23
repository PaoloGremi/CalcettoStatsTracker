import 'package:calcetto_tracker/features/trainings/data/models/training_model.dart';
import 'package:calcetto_tracker/features/trainings/data/training_csv.dart';
import 'package:csv/csv.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stessi parametri di `encodeCsv` / `decodeCsv`.
List<List<dynamic>> _throughCsv(List<List<String>> rows) {
  final text = const ListToCsvConverter(
    fieldDelimiter: ',',
    textDelimiter: '"',
    textEndDelimiter: '"',
    eol: '\n',
  ).convert(rows);
  return const CsvToListConverter(
    fieldDelimiter: ',',
    textDelimiter: '"',
    textEndDelimiter: '"',
    eol: '\n',
    shouldParseNumbers: false,
  ).convert(text);
}

void main() {
  test('round trip keeps every field', () {
    final original = TrainingModel(
      id: 'abc',
      date: DateTime(2026, 10, 20),
      type: 'mixed',
      durationMinutes: 60,
      distanceKm: 5.25,
      runSeconds: 1530,
      categories: ['shots', 'sprint'],
      notes: 'Ripetute, "lente"\nseconda riga',
      kmPaces: [300, 290, 295, 300, 280, 310],
      effort: 7,
      surface: 'trail',
      runKind: 'intervals',
      avgHeartRate: 148,
      maxHeartRate: 175,
      elevationMeters: 85,
      calories: 420,
      cadence: 168,
      steps: 6000,
    );

    final rows = _throughCsv(trainingsToCsvRows([original]));
    expect(rows.first, trainingCsvHeader);

    final back = trainingFromCsvRow(rows[1])!;
    expect(back.id, 'abc');
    expect(back.date, DateTime(2026, 10, 20));
    expect(back.type, 'mixed');
    expect(back.durationMinutes, 60);
    expect(back.distanceKm, 5.25);
    expect(back.runSeconds, 1530);
    expect(back.categories, ['shots', 'sprint']);
    expect(back.notes, 'Ripetute, "lente"\nseconda riga');
    expect(back.kmPaces, [300, 290, 295, 300, 280, 310]);
    expect(back.effort, 7);
    expect(back.surface, 'trail');
    expect(back.runKind, 'intervals');
    expect(back.avgHeartRate, 148);
    expect(back.maxHeartRate, 175);
    expect(back.elevationMeters, 85);
    expect(back.calories, 420);
    expect(back.cadence, 168);
    expect(back.steps, 6000);
  });

  test('a file exported before the optional data still imports', () {
    final back = trainingFromCsvRow(
        ['r', '20/10/2026', 'running', '', '5.0', '1500', '', 'nota'])!;
    expect(back.runSeconds, 1500);
    expect(back.notes, 'nota');
    expect(back.kmPaces, isNull);
    expect(back.avgHeartRate, isNull);
  });

  test('invalid optional data is ignored, the training is kept', () {
    final back = trainingFromCsvRow([
      'r', '20/10/2026', 'running', '', '2.0', '600', '', '', //
      '300|x', '11', 'luna', 'boh', '999', '', '-5', '0', 'abc', '',
    ])!;
    expect(back.distanceKm, 2);
    expect(back.kmPaces, isNull);
    expect(back.effort, isNull);
    expect(back.surface, isNull);
    expect(back.runKind, isNull);
    expect(back.avgHeartRate, isNull);
    expect(back.elevationMeters, isNull);
    expect(back.calories, isNull);
    expect(back.cadence, isNull);
  });

  test('technical row has empty run columns', () {
    final model = TrainingModel(
      id: 't',
      date: DateTime(2026, 10, 20),
      type: 'technical',
      durationMinutes: 45,
      categories: ['strength'],
    );

    final row = trainingsToCsvRows([model])[1];
    expect(row, [
      't', '20/10/2026', 'technical', '45', '', '', 'strength', '', //
      for (var i = 0; i < 10; i++) '',
    ]);

    final back = trainingFromCsvRow(row)!;
    expect(back.distanceKm, isNull);
    expect(back.runSeconds, isNull);
    expect(back.notes, isNull);
  });

  test('invalid date returns null', () {
    expect(
        trainingFromCsvRow(
            ['a', '31/02/2026', 'running', '', '5', '1500', '', '']),
        isNull);
  });

  test('walking row is accepted', () {
    final back = trainingFromCsvRow(
        ['w', '20/10/2026', 'walking', '', '4.0', '2760', '', ''])!;
    expect(back.type, 'walking');
    expect(back.distanceKm, 4.0);
  });

  test('swimming row is accepted', () {
    final back = trainingFromCsvRow(
        ['s', '20/10/2026', 'swimming', '45', '', '', '', ''])!;
    expect(back.type, 'swimming');
    expect(back.durationMinutes, 45);
  });

  test('unknown type returns null', () {
    expect(
        trainingFromCsvRow(['a', '20/10/2026', 'yoga', '30', '', '', '', '']),
        isNull);
  });

  test('non-finite distance returns null', () {
    expect(
        trainingFromCsvRow(
            ['a', '20/10/2026', 'running', '', 'NaN', '1500', '', '']),
        isNull);
  });

  test('distance accepts a decimal comma, unreadable ones drop the row', () {
    TrainingModel? row(String km) => trainingFromCsvRow(
        ['a', '20/10/2026', 'running', '', km, '1500', '', '']);
    expect(row('5,25')!.distanceKm, 5.25);
    expect(row('05-mag'), isNull);
  });

  test('short row returns null', () {
    expect(trainingFromCsvRow(['a', '20/10/2026']), isNull);
  });

  test('empty id returns null', () {
    expect(
        trainingFromCsvRow(
            ['', '20/10/2026', 'running', '', '5', '1500', '', '']),
        isNull);
  });
}
