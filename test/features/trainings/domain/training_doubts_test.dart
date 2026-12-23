import 'package:calcetto_tracker/features/trainings/domain/entities/training.dart';
import 'package:calcetto_tracker/features/trainings/domain/training_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<TrainingDoubt> outing(TrainingType type, double km, int seconds) =>
      trainingDoubtsOf(Training(
        id: 'x',
        date: DateTime(2026, 10, 1),
        type: type,
        distanceKm: km,
        runSeconds: seconds,
        durationMinutes: type.hasDuration ? 30 : null,
      ));

  List<TrainingDoubt> session(TrainingType type, int minutes) =>
      trainingDoubtsOf(Training(
          id: 'x',
          date: DateTime(2026, 10, 1),
          type: type,
          durationMinutes: minutes));

  test('seconds written instead of minutes are too fast', () {
    expect(outing(TrainingType.walking, 1.29, 25), [TrainingDoubt.tooFast]);
    expect(outing(TrainingType.walking, 1.29, 25 * 60), isEmpty);
    expect(outing(TrainingType.running, 5, 25), [TrainingDoubt.tooFast]);
    expect(outing(TrainingType.mixed, 5, 25), [TrainingDoubt.tooFast]);
  });

  test('hours written instead of minutes are too slow', () {
    expect(outing(TrainingType.running, 5, 25 * 3600), [TrainingDoubt.tooSlow]);
    expect(outing(TrainingType.walking, 5, 50 * 3600), [TrainingDoubt.tooSlow]);
  });

  test('the limits themselves are fine', () {
    expect(outing(TrainingType.running, 1, 150), isEmpty);
    expect(outing(TrainingType.running, 1, 149), [TrainingDoubt.tooFast]);
    expect(outing(TrainingType.running, 1, 1200), isEmpty);
    expect(outing(TrainingType.running, 1, 1201), [TrainingDoubt.tooSlow]);
    expect(outing(TrainingType.walking, 1, 300), isEmpty);
    expect(outing(TrainingType.walking, 1, 299), [TrainingDoubt.tooFast]);
    expect(outing(TrainingType.walking, 1, 3600), isEmpty);
    expect(outing(TrainingType.walking, 1, 3601), [TrainingDoubt.tooSlow]);
  });

  test('a sprint may be faster than a whole kilometre', () {
    expect(outing(TrainingType.running, 0.1, 13), isEmpty);
    expect(outing(TrainingType.running, 0.1, 5), [TrainingDoubt.tooFast]);
  });

  test('sessions over eight hours are too long', () {
    expect(session(TrainingType.technical, 480), isEmpty);
    expect(session(TrainingType.technical, 481), [TrainingDoubt.tooLong]);
    expect(session(TrainingType.swimming, 900), [TrainingDoubt.tooLong]);
  });

  test('missing values raise no doubt', () {
    expect(
        trainingDoubtsOf(Training(
            id: 'x', date: DateTime(2026, 10, 1), type: TrainingType.running)),
        isEmpty);
  });

  group('distance, steps and duplicates', () {
    Training walk({
      String id = 'x',
      DateTime? date,
      double km = 4,
      int seconds = 2760,
      int? steps,
      String? notes,
    }) =>
        Training(
          id: id,
          date: date ?? DateTime(2026, 10, 1),
          type: TrainingType.walking,
          distanceKm: km,
          runSeconds: seconds,
          notes: notes,
          details: RunDetails(steps: steps),
        );

    test('over 50 km', () {
      expect(trainingDoubtsOf(walk(km: 50, seconds: 36000)), isEmpty);
      expect(trainingDoubtsOf(walk(km: 50.1, seconds: 36000)),
          [TrainingDoubt.tooFar]);
    });

    test('steps that do not match the distance', () {
      expect(trainingDoubtsOf(walk(steps: 5200)), isEmpty);
      expect(
          trainingDoubtsOf(walk(steps: 200000)), [TrainingDoubt.stepsMismatch]);
      expect(trainingDoubtsOf(walk(steps: 520)), [TrainingDoubt.stepsMismatch]);
    });

    test('same day, type and distance', () {
      final saved = walk(id: 'a');
      expect(trainingDoubtsOf(walk(seconds: 3000), others: [saved]),
          [TrainingDoubt.duplicate]);
      expect(trainingDoubtsOf(walk(km: 4.5), others: [saved]), isEmpty);
      expect(
          trainingDoubtsOf(walk(date: DateTime(2026, 10, 2)), others: [saved]),
          isEmpty);
      expect(trainingDoubtsOf(saved, others: [saved]), isEmpty);
    });

    test('swims are compared by duration', () {
      Training swim(String id, int minutes) => Training(
          id: id,
          date: DateTime(2026, 10, 1),
          type: TrainingType.swimming,
          durationMinutes: minutes);
      expect(trainingDoubtsOf(swim('b', 40), others: [swim('a', 40)]),
          [TrainingDoubt.duplicate]);
      expect(trainingDoubtsOf(swim('b', 45), others: [swim('a', 40)]), isEmpty);
    });

    test('only what changed is questioned', () {
      final odd = walk(km: 60, seconds: 60, steps: 10);
      final others = [walk(id: 'a', km: 60)];
      expect(trainingDoubtsOf(odd, others: others), [
        TrainingDoubt.tooFast,
        TrainingDoubt.tooFar,
        TrainingDoubt.stepsMismatch,
        TrainingDoubt.duplicate,
      ]);
      expect(
          trainingDoubtsOf(walk(km: 60, seconds: 60, steps: 10, notes: 'ok'),
              old: odd, others: others),
          isEmpty);
      expect(
          trainingDoubtsOf(walk(km: 60, seconds: 60, steps: 20),
              old: odd, others: others),
          [TrainingDoubt.stepsMismatch]);
    });
  });
}
