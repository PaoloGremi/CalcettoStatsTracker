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

/// Perché il tempo di un allenamento è poco credibile.
enum TimeDoubt { tooFast, tooSlow, tooLong }

/// Dice se il tempo di [t] sembra un errore di battitura, per esempio secondi
/// al posto dei minuti. Non è un errore di validazione: chi compila può
/// confermarlo. I limiti sono larghi, non giudicano la prestazione.
TimeDoubt? timeDoubtOf(Training t) {
  final pace = t.type.hasDistance ? t.paceSecondsPerKm : null;
  if (pace != null) {
    final walk = t.type == TrainingType.walking;
    final fastest = walk
        ? 5 * 60
        : t.distanceKm! < 1
            ? 90 // uno scatto è più veloce di un chilometro intero
            : 2 * 60 + 30;
    if (pace < fastest) return TimeDoubt.tooFast;
    if (pace > (walk ? 60 * 60 : 20 * 60)) return TimeDoubt.tooSlow;
  }
  if (t.type.hasDuration && (t.durationMinutes ?? 0) > 8 * 60) {
    return TimeDoubt.tooLong;
  }
  return null;
}
