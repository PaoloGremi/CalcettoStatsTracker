import 'entities/training.dart';

/// Ritorna il primo errore di validazione di [t], o null se è valido.
String? validateTraining(Training t, {required DateTime today}) {
  final day = DateTime(t.date.year, t.date.month, t.date.day);
  final todayDay = DateTime(today.year, today.month, today.day);
  if (day.isAfter(todayDay)) return 'La data non può essere nel futuro';

  if (t.type.hasDistance) {
    final km = t.distanceKm ?? 0;
    if (!km.isFinite || km <= 0) {
      return 'Inserisci una distanza maggiore di zero';
    }
    if ((t.runSeconds ?? 0) <= 0) {
      return t.type == TrainingType.walking
          ? 'Inserisci un tempo maggiore di zero'
          : 'Inserisci un tempo di corsa maggiore di zero';
    }
    final error = _validateDetails(t.details, km);
    if (error != null) return error;
  }
  if (t.type.hasDuration && (t.durationMinutes ?? 0) <= 0) {
    return 'Inserisci una durata maggiore di zero';
  }
  if (t.type.hasTechnical && t.categories.isEmpty) {
    return 'Scegli almeno una categoria tecnica';
  }
  return null;
}

String? _validateDetails(RunDetails d, double km) {
  if (d.kmPaces.isNotEmpty &&
      (d.kmPaces.length != stretchLengths(km).length ||
          d.kmPaces.any((p) => p <= 0))) {
    return 'I passi per chilometro non corrispondono alla distanza';
  }
  bool out(int? value, ({int min, int max}) range) =>
      value != null && (value < range.min || value > range.max);

  if (out(d.effort, RunLimits.effort)) return 'Fatica non valida';
  if (out(d.avgHeartRate, RunLimits.heartRate) ||
      out(d.maxHeartRate, RunLimits.heartRate)) {
    return 'Battito non valido';
  }
  if (d.avgHeartRate != null &&
      d.maxHeartRate != null &&
      d.maxHeartRate! < d.avgHeartRate!) {
    return 'Il battito massimo è più basso del medio';
  }
  if (out(d.elevationMeters, RunLimits.elevation)) {
    return 'Dislivello non valido';
  }
  if (out(d.calories, RunLimits.calories)) return 'Calorie non valide';
  if (out(d.cadence, RunLimits.cadence)) return 'Cadenza non valida';
  if (out(d.steps, RunLimits.steps)) return 'Numero di passi non valido';
  return null;
}

/// Perché un allenamento è poco credibile.
enum TrainingDoubt {
  tooFast,
  tooSlow,
  tooLong,
  tooFar,
  stepsMismatch,
  duplicate,
}

/// Ciò che in [t] sembra un errore di battitura, per esempio secondi al posto
/// dei minuti. Non sono errori di validazione: chi compila può confermare. I
/// limiti sono larghi, non giudicano la prestazione. Con [old], l'allenamento
/// prima della modifica, si guarda soltanto ciò che è cambiato.
List<TrainingDoubt> trainingDoubtsOf(
  Training t, {
  Training? old,
  Iterable<Training> others = const [],
}) {
  bool changed(Object? Function(Training t) value) =>
      old == null || value(old) != value(t);

  final timeDoubt = _timeDoubtOf(t);
  final km = t.type.hasDistance ? t.distanceKm : null;
  final steps = t.type == TrainingType.walking ? t.details.steps : null;
  return [
    if (timeDoubt != null &&
        changed((t) => (t.type, t.distanceKm, t.runSeconds, t.durationMinutes)))
      timeDoubt,
    if (km != null && km > 50 && changed((t) => (t.type, t.distanceKm)))
      TrainingDoubt.tooFar,
    // Tra 30 cm e 1,5 m a passo.
    if (km != null &&
        steps != null &&
        (km * 1000 / steps < 0.3 || km * 1000 / steps > 1.5) &&
        changed((t) => (t.type, t.distanceKm, t.details.steps)))
      TrainingDoubt.stepsMismatch,
    if (changed((t) => (t.type, t.date, t.distanceKm, t.durationMinutes)) &&
        others.any((o) => o.id != t.id && _sameTraining(o, t)))
      TrainingDoubt.duplicate,
  ];
}

TrainingDoubt? _timeDoubtOf(Training t) {
  final pace = t.type.hasDistance ? t.paceSecondsPerKm : null;
  if (pace != null) {
    final walk = t.type == TrainingType.walking;
    final fastest = walk
        ? 5 * 60
        : t.distanceKm! < 1
            ? 90 // uno scatto è più veloce di un chilometro intero
            : 2 * 60 + 30;
    if (pace < fastest) return TrainingDoubt.tooFast;
    if (pace > (walk ? 60 * 60 : 20 * 60)) return TrainingDoubt.tooSlow;
  }
  if (t.type.hasDuration && (t.durationMinutes ?? 0) > 8 * 60) {
    return TrainingDoubt.tooLong;
  }
  return null;
}

bool _sameTraining(Training a, Training b) =>
    a.type == b.type &&
    a.date.year == b.date.year &&
    a.date.month == b.date.month &&
    a.date.day == b.date.day &&
    (a.type.hasDistance
        ? ((a.distanceKm ?? 0) - (b.distanceKm ?? 0)).abs() < 0.01
        : a.durationMinutes == b.durationMinutes);
