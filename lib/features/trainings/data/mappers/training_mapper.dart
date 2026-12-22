import '../../domain/entities/training.dart';
import '../models/training_model.dart';

/// Converte tra [TrainingModel] (Hive) e [Training] (dominio). Nomi
/// sconosciuti in lettura: categoria, percorso e tipo di corsa ignorati,
/// tipo trattato come misto.
class TrainingMapper {
  const TrainingMapper();

  Training toEntity(TrainingModel m) {
    final type =
        TrainingType.values.where((t) => t.name == m.type).firstOrNull ??
            TrainingType.mixed;
    final byName = {for (final c in TechnicalCategory.values) c.name: c};
    return Training(
      id: m.id,
      date: m.date,
      type: type,
      durationMinutes: m.durationMinutes,
      distanceKm: m.distanceKm,
      runSeconds: m.runSeconds,
      categories: {
        for (final name in m.categories)
          if (byName[name] != null) byName[name]!,
      },
      notes: m.notes,
      details: RunDetails(
        kmPaces: m.kmPaces ?? const [],
        effort: m.effort,
        surface:
            RunSurface.values.where((s) => s.name == m.surface).firstOrNull,
        kind: RunKind.values.where((k) => k.name == m.runKind).firstOrNull,
        avgHeartRate: m.avgHeartRate,
        maxHeartRate: m.maxHeartRate,
        elevationMeters: m.elevationMeters,
        calories: m.calories,
        cadence: m.cadence,
        steps: m.steps,
      ),
    );
  }

  TrainingModel toModel(Training t) => TrainingModel(
        id: t.id,
        date: t.date,
        type: t.type.name,
        durationMinutes: t.durationMinutes,
        distanceKm: t.distanceKm,
        runSeconds: t.runSeconds,
        categories: [for (final c in t.categories) c.name],
        notes: t.notes,
        kmPaces: t.details.kmPaces.isEmpty ? null : t.details.kmPaces,
        effort: t.details.effort,
        surface: t.details.surface?.name,
        runKind: t.details.kind?.name,
        avgHeartRate: t.details.avgHeartRate,
        maxHeartRate: t.details.maxHeartRate,
        elevationMeters: t.details.elevationMeters,
        calories: t.details.calories,
        cadence: t.details.cadence,
        steps: t.details.steps,
      );
}
