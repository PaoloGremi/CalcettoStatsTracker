import 'run_details.dart';

export 'run_details.dart';

/// Tipo di allenamento individuale.
enum TrainingType {
  running('Corsa'),
  walking('Camminata'),
  technical('Tecnico'),
  mixed('Misto'),
  swimming('Nuoto');

  const TrainingType(this.label);

  final String label;

  /// Ha distanza e tempo (corsa, camminata, misto).
  bool get hasDistance =>
      this == TrainingType.running ||
      this == TrainingType.walking ||
      this == TrainingType.mixed;

  /// Conta per i record e il grafico della corsa (non la camminata).
  bool get countsAsRun =>
      this == TrainingType.running || this == TrainingType.mixed;

  /// L'allenamento comprende una parte tecnica (durata + categorie).
  bool get hasTechnical =>
      this == TrainingType.technical || this == TrainingType.mixed;

  /// Si registra una durata in minuti (parte tecnica o nuoto).
  bool get hasDuration => hasTechnical || this == TrainingType.swimming;
}

/// Macro categorie della parte tecnica.
enum TechnicalCategory {
  shots('Tiri'),
  sprint('Sprint'),
  endurance('Resistenza'),
  ballSkills('Tecnica palla'),
  strength('Forza');

  const TechnicalCategory(this.label);

  final String label;
}

/// Un allenamento fatto da soli. Nessuna dipendenza da Hive.
class Training {
  final String id;
  final DateTime date;
  final TrainingType type;

  /// Durata della sessione tecnica/mista o della nuotata, in minuti.
  final int? durationMinutes;
  final double? distanceKm;

  /// Tempo di corsa o di camminata, in secondi. Il nome resta `runSeconds`
  /// per non cambiare il formato salvato (Hive e CSV).
  final int? runSeconds;
  final Set<TechnicalCategory> categories;
  final String? notes;

  /// Dati facoltativi della parte di corsa o camminata.
  final RunDetails details;

  const Training({
    required this.id,
    required this.date,
    required this.type,
    this.durationMinutes,
    this.distanceKm,
    this.runSeconds,
    this.categories = const {},
    this.notes,
    this.details = const RunDetails(),
  });

  /// Passo medio in secondi al km, null se manca la parte di corsa.
  double? get paceSecondsPerKm {
    final km = distanceKm, secs = runSeconds;
    if (km == null || secs == null || km <= 0 || secs <= 0) return null;
    return secs / km;
  }

  /// Passo del chilometro più veloce. Conta solo i chilometri interi; null se
  /// l'uscita non è stata registrata chilometro per chilometro.
  int? get fastestKmSeconds {
    final lengths = stretchLengths(distanceKm ?? 0);
    if (details.kmPaces.length != lengths.length) return null;
    int? best;
    for (var i = 0; i < lengths.length; i++) {
      final pace = details.kmPaces[i];
      if (lengths[i] == 1 && (best == null || pace < best)) best = pace;
    }
    return best;
  }

  /// Durata complessiva: nella sola corsa coincide col tempo di corsa.
  int get totalMinutes => type.hasDuration
      ? durationMinutes ?? 0
      : ((runSeconds ?? 0) / 60).round();

  /// Copia pronta da salvare: data senza orario, campi non pertinenti al
  /// tipo azzerati (es. un misto diventato corsa perde le categorie), note
  /// vuote → null. Con i passi per chilometro il tempo è la loro somma.
  Training normalized() {
    final trimmed = notes?.trim();
    return Training(
      id: id,
      date: DateTime(date.year, date.month, date.day),
      type: type,
      durationMinutes: type.hasDuration ? durationMinutes : null,
      distanceKm: type.hasDistance ? distanceKm : null,
      runSeconds: !type.hasDistance
          ? null
          : details.kmPaces.isEmpty
              ? runSeconds
              : totalSecondsOf(details.kmPaces, distanceKm ?? 0),
      categories: type.hasTechnical ? categories : const {},
      notes: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      details: type.hasDistance ? _relevantDetails() : const RunDetails(),
    );
  }

  RunDetails _relevantDetails() => RunDetails(
        kmPaces: details.kmPaces,
        effort: details.effort,
        surface: details.surface,
        kind: type.countsAsRun ? details.kind : null,
        avgHeartRate: details.avgHeartRate,
        maxHeartRate: details.maxHeartRate,
        elevationMeters: details.elevationMeters,
        calories: details.calories,
        cadence: type.countsAsRun ? details.cadence : null,
        steps: type == TrainingType.walking ? details.steps : null,
      );

  Training copyWith({
    DateTime? date,
    TrainingType? type,
    int? durationMinutes,
    double? distanceKm,
    int? runSeconds,
    Set<TechnicalCategory>? categories,
    String? notes,
    RunDetails? details,
  }) {
    return Training(
      id: id,
      date: date ?? this.date,
      type: type ?? this.type,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      distanceKm: distanceKm ?? this.distanceKm,
      runSeconds: runSeconds ?? this.runSeconds,
      categories: categories ?? this.categories,
      notes: notes ?? this.notes,
      details: details ?? this.details,
    );
  }
}
