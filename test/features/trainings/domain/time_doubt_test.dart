import 'package:calcetto_tracker/features/trainings/domain/entities/training.dart';
import 'package:calcetto_tracker/features/trainings/domain/training_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TimeDoubt? outing(TrainingType type, double km, int seconds) =>
      timeDoubtOf(Training(
        id: 'x',
        date: DateTime(2026, 10, 1),
        type: type,
        distanceKm: km,
        runSeconds: seconds,
        durationMinutes: type.hasDuration ? 30 : null,
      ));

  TimeDoubt? session(TrainingType type, int minutes) => timeDoubtOf(Training(
      id: 'x',
      date: DateTime(2026, 10, 1),
      type: type,
      durationMinutes: minutes));

  test('seconds written instead of minutes are too fast', () {
    expect(outing(TrainingType.walking, 1.29, 25), TimeDoubt.tooFast);
    expect(outing(TrainingType.walking, 1.29, 25 * 60), isNull);
    expect(outing(TrainingType.running, 5, 25), TimeDoubt.tooFast);
    expect(outing(TrainingType.mixed, 5, 25), TimeDoubt.tooFast);
  });

  test('hours written instead of minutes are too slow', () {
    expect(outing(TrainingType.running, 5, 25 * 3600), TimeDoubt.tooSlow);
    expect(outing(TrainingType.walking, 5, 50 * 3600), TimeDoubt.tooSlow);
  });

  test('the limits themselves are fine', () {
    expect(outing(TrainingType.running, 1, 150), isNull);
    expect(outing(TrainingType.running, 1, 149), TimeDoubt.tooFast);
    expect(outing(TrainingType.running, 1, 1200), isNull);
    expect(outing(TrainingType.running, 1, 1201), TimeDoubt.tooSlow);
    expect(outing(TrainingType.walking, 1, 300), isNull);
    expect(outing(TrainingType.walking, 1, 299), TimeDoubt.tooFast);
    expect(outing(TrainingType.walking, 1, 3600), isNull);
    expect(outing(TrainingType.walking, 1, 3601), TimeDoubt.tooSlow);
  });

  test('a sprint may be faster than a whole kilometre', () {
    expect(outing(TrainingType.running, 0.1, 13), isNull);
    expect(outing(TrainingType.running, 0.1, 5), TimeDoubt.tooFast);
  });

  test('sessions over eight hours are too long', () {
    expect(session(TrainingType.technical, 480), isNull);
    expect(session(TrainingType.technical, 481), TimeDoubt.tooLong);
    expect(session(TrainingType.swimming, 900), TimeDoubt.tooLong);
  });

  test('missing values raise no doubt', () {
    expect(
        timeDoubtOf(Training(
            id: 'x', date: DateTime(2026, 10, 1), type: TrainingType.running)),
        isNull);
  });
}
