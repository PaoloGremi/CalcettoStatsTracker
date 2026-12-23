import 'package:intl/intl.dart';

import '../domain/entities/training.dart';
import 'models/training_model.dart';

/// Colonne di `trainings.csv`. Le prime [_requiredColumns] ci sono sempre; le
/// altre sono state aggiunte dopo e mancano nei file più vecchi.
const trainingCsvHeader = [
  'id',
  'date',
  'type',
  'duration_min',
  'distance_km',
  'run_seconds',
  'categories',
  'notes',
  'km_paces',
  'effort',
  'surface',
  'run_kind',
  'hr_avg',
  'hr_max',
  'elevation_m',
  'calories',
  'cadence',
  'steps',
];

const _requiredColumns = 8;

final _date = DateFormat('dd/MM/yyyy');

/// Header + una riga per allenamento. Km con punto decimale, categorie e passi
/// per chilometro separati da `|`, valori assenti come stringa vuota.
List<List<String>> trainingsToCsvRows(List<TrainingModel> items) => [
      trainingCsvHeader,
      for (final t in items)
        [
          t.id,
          _date.format(t.date),
          t.type,
          t.durationMinutes?.toString() ?? '',
          t.distanceKm?.toString() ?? '',
          t.runSeconds?.toString() ?? '',
          t.categories.join('|'),
          t.notes ?? '',
          (t.kmPaces ?? const []).join('|'),
          t.effort?.toString() ?? '',
          t.surface ?? '',
          t.runKind ?? '',
          t.avgHeartRate?.toString() ?? '',
          t.maxHeartRate?.toString() ?? '',
          t.elevationMeters?.toString() ?? '',
          t.calories?.toString() ?? '',
          t.cadence?.toString() ?? '',
          t.steps?.toString() ?? '',
        ],
    ];

/// Riga CSV → modello, o null se la riga non è valida (colonne mancanti,
/// id vuoto, data o tipo non riconosciuti). Un dato facoltativo non valido
/// viene ignorato, senza scartare l'allenamento.
TrainingModel? trainingFromCsvRow(List<dynamic> row) {
  if (row.length < _requiredColumns) return null;
  final cells = [for (final c in row) c.toString().trim()];
  final id = cells[0];
  if (id.isEmpty) return null;

  final DateTime date;
  try {
    date = _date.parseStrict(cells[1]);
    if (date.year < 1900) return null; // anno a due cifre
  } on FormatException {
    return null;
  }

  final type = cells[2];
  if (!TrainingType.values.any((t) => t.name == type)) return null;

  // Excel in italiano scrive "5,25". Una distanza illeggibile scarta la riga:
  // perderla in silenzio cambierebbe i totali.
  final km = double.tryParse(cells[4].replaceAll(',', '.'));
  if (cells[4].isNotEmpty && (km == null || !km.isFinite)) return null;

  String cell(int i) => i < cells.length ? cells[i] : '';
  int? number(int i, ({int min, int max}) range) {
    final n = int.tryParse(cell(i));
    return n == null || n < range.min || n > range.max ? null : n;
  }

  // Tutti i passi o nessuno: uno mancante sposterebbe gli altri.
  final paces = [for (final p in cell(8).split('|')) int.tryParse(p.trim())];
  final pacesOk = paces.every((p) => p != null && p > 0) &&
      paces.length == stretchLengths(km ?? 0).length;

  final notes = row[7].toString();
  return TrainingModel(
    id: id,
    date: date,
    type: type,
    durationMinutes: int.tryParse(cells[3]),
    distanceKm: km,
    runSeconds: int.tryParse(cells[5]),
    categories: [
      for (final c in cells[6].split('|'))
        if (c.trim().isNotEmpty) c.trim(),
    ],
    notes: notes.trim().isEmpty ? null : notes,
    kmPaces: pacesOk ? paces.cast<int>() : null,
    effort: number(9, RunLimits.effort),
    surface: RunSurface.values.any((s) => s.name == cell(10)) ? cell(10) : null,
    runKind: RunKind.values.any((k) => k.name == cell(11)) ? cell(11) : null,
    avgHeartRate: number(12, RunLimits.heartRate),
    maxHeartRate: number(13, RunLimits.heartRate),
    elevationMeters: number(14, RunLimits.elevation),
    calories: number(15, RunLimits.calories),
    cadence: number(16, RunLimits.cadence),
    steps: number(17, RunLimits.steps),
  );
}
