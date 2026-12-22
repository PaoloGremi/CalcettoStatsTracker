import 'package:calcetto_tracker/features/trainings/domain/entities/training.dart';
import 'package:calcetto_tracker/features/trainings/domain/services/training_stats.dart';
import 'package:calcetto_tracker/features/trainings/domain/training_validation.dart';
import 'package:flutter_test/flutter_test.dart';

Training _training(
  RunDetails details, {
  TrainingType type = TrainingType.running,
  double km = 3,
  DateTime? date,
}) =>
    Training(
      id: 'x',
      date: date ?? DateTime(2026, 10, 1),
      type: type,
      distanceKm: km,
      runSeconds: 900,
      details: details,
    );

void main() {
  test('stretches are the whole km plus the rest', () {
    expect(stretchLengths(3), [1, 1, 1]);
    final withRest = stretchLengths(5.2);
    expect(withRest.length, 6);
    expect(withRest.last, closeTo(0.2, 1e-9));
    expect(stretchLengths(0.8), [0.8]);
    // 2,999999 e 3,004 sono 3 km scritti con un errore di arrotondamento.
    expect(stretchLengths(2.9999999).length, 3);
    expect(stretchLengths(3.004).length, 3);
    expect(stretchLengths(0), isEmpty);
    expect(stretchLengths(double.nan), isEmpty);
  });

  test('the total weighs the last stretch by its length', () {
    expect(totalSecondsOf([300, 310, 290], 3), 900);
    expect(totalSecondsOf([300, 300, 400], 2.5), 800);
  });

  test('with km paces the time is always their sum', () {
    final t =
        _training(const RunDetails(kmPaces: [300, 310, 320])).normalized();
    expect(t.runSeconds, 930);
    expect(t.paceSecondsPerKm, 310);
  });

  test('fastest km ignores the incomplete stretch', () {
    expect(
        _training(const RunDetails(kmPaces: [300, 290, 200]), km: 2.4)
            .fastestKmSeconds,
        290);
    expect(_training(const RunDetails()).fastestKmSeconds, isNull);
    expect(
        _training(const RunDetails(kmPaces: [300]), km: 0.5).fastestKmSeconds,
        isNull);
  });

  test('each type keeps only its own data', () {
    const all =
        RunDetails(effort: 5, kind: RunKind.race, cadence: 170, steps: 5000);
    final run = _training(all).normalized().details;
    expect((run.effort, run.kind, run.cadence, run.steps),
        (5, RunKind.race, 170, null));
    final walk =
        _training(all, type: TrainingType.walking).normalized().details;
    expect((walk.effort, walk.kind, walk.cadence, walk.steps),
        (5, null, null, 5000));
    final swim =
        _training(all, type: TrainingType.swimming).normalized().details;
    expect((swim.effort, swim.kind, swim.steps), (null, null, null));
  });

  test('validation stops typing mistakes', () {
    String? check(RunDetails d) =>
        validateTraining(_training(d), today: DateTime(2026, 10, 2));
    expect(check(const RunDetails()), isNull);
    expect(
        check(const RunDetails(
            effort: 10,
            avgHeartRate: 140,
            maxHeartRate: 140,
            elevationMeters: 0)),
        isNull);
    expect(check(const RunDetails(kmPaces: [300])),
        'I passi per chilometro non corrispondono alla distanza');
    expect(check(const RunDetails(avgHeartRate: 1480)), 'Battito non valido');
    expect(check(const RunDetails(avgHeartRate: 150, maxHeartRate: 140)),
        'Il battito massimo è più basso del medio');
    expect(check(const RunDetails(cadence: 5)), 'Cadenza non valida');
  });

  test('records and heart rates keep runs and walks apart', () {
    final stats = TrainingStats([
      _training(const RunDetails(kmPaces: [300, 280, 310], avgHeartRate: 150),
          date: DateTime(2026, 10, 5)),
      _training(const RunDetails(elevationMeters: 85, avgHeartRate: 145),
          date: DateTime(2026, 10, 1)),
      _training(
          const RunDetails(
              kmPaces: [700, 690, 710],
              elevationMeters: 300,
              avgHeartRate: 100),
          type: TrainingType.walking),
    ], today: DateTime(2026, 10, 6));
    expect(stats.fastestRunKmSeconds, 280);
    expect(stats.highestRunClimb, 85);
    expect([for (final p in stats.runHeartRates) p.bpm], [145, 150]);
    expect(stats.fastestWalkKmSeconds, 690);
    expect(stats.highestWalkClimb, 300);
    expect(stats.walkHeartRates.single.bpm, 100);

    final empty = TrainingStats(const [], today: DateTime(2026, 10, 6));
    expect(empty.fastestRunKmSeconds, isNull);
    expect(empty.highestRunClimb, isNull);
    expect(empty.runHeartRates, isEmpty);
  });
}
