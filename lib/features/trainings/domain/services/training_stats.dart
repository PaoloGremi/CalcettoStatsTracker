import '../entities/training.dart';

/// Un punto del grafico del passo.
class PacePoint {
  const PacePoint(this.date, this.secondsPerKm);

  final DateTime date;
  final double secondsPerKm;
}

/// Un punto del grafico del battito.
class HeartRatePoint {
  const HeartRatePoint(this.date, this.bpm);

  final DateTime date;
  final int bpm;
}

/// Statistiche degli allenamenti, calcolate in Dart puro (niente Hive, niente
/// UI). Liste vuote producono null / zero, mai eccezioni.
///
/// I giorni sono confrontati come `DateTime.utc(y, m, d)`: così l'aritmetica
/// sui giorni non risente del cambio d'ora legale e le chiavi coincidono con
/// quelle di `heatmapDays()`.
class TrainingStats {
  TrainingStats(List<Training> trainings, {required DateTime today})
      : _trainings = List.unmodifiable(trainings),
        _today = _utcDay(today);

  static const minKmForBestPace = 1.0;

  final List<Training> _trainings;
  final DateTime _today;

  static DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  static DateTime _monday(DateTime utcDay) => DateTime.utc(
      utcDay.year, utcDay.month, utcDay.day - (utcDay.weekday - 1));

  static DateTime _minusWeek(DateTime monday) =>
      DateTime.utc(monday.year, monday.month, monday.day - 7);

  /// Corse e misti con passo valido: solo questi entrano nei record corsa.
  Iterable<Training> get _runs =>
      _trainings.where((t) => t.type.countsAsRun && t.paceSecondsPerKm != null);

  Iterable<Training> get _walks => _trainings.where(
      (t) => t.type == TrainingType.walking && t.paceSecondsPerKm != null);

  static List<PacePoint> _pointsOf(Iterable<Training> items) => [
        for (final t in items)
          PacePoint(DateTime(t.date.year, t.date.month, t.date.day),
              t.paceSecondsPerKm!),
      ]..sort((a, b) => a.date.compareTo(b.date));

  double? get bestPaceSecondsPerKm {
    double? best;
    for (final t in _runs) {
      if (t.distanceKm! < minKmForBestPace) continue;
      final pace = t.paceSecondsPerKm!;
      if (best == null || pace < best) best = pace;
    }
    return best;
  }

  double? get longestRunKm {
    double? longest;
    for (final t in _runs) {
      if (longest == null || t.distanceKm! > longest) longest = t.distanceKm;
    }
    return longest;
  }

  static int? _fastestKm(Iterable<Training> items) => items
      .map((t) => t.fastestKmSeconds)
      .nonNulls
      .fold(null, (best, s) => best == null || s < best ? s : best);

  static int? _highestClimb(Iterable<Training> items) => items
      .map((t) => t.details.elevationMeters)
      .nonNulls
      .where((m) => m > 0)
      .fold(null, (best, m) => best == null || m > best ? m : best);

  static List<HeartRatePoint> _heartRatesOf(Iterable<Training> items) => [
        for (final t in items)
          if (t.details.avgHeartRate != null)
            HeartRatePoint(DateTime(t.date.year, t.date.month, t.date.day),
                t.details.avgHeartRate!),
      ]..sort((a, b) => a.date.compareTo(b.date));

  /// Chilometro più veloce, tra le uscite registrate km per km.
  int? get fastestRunKmSeconds => _fastestKm(_runs);
  int? get fastestWalkKmSeconds => _fastestKm(_walks);

  /// Dislivello maggiore in metri.
  int? get highestRunClimb => _highestClimb(_runs);
  int? get highestWalkClimb => _highestClimb(_walks);

  List<HeartRatePoint> get runHeartRates => _heartRatesOf(_runs);
  List<HeartRatePoint> get walkHeartRates => _heartRatesOf(_walks);

  late final Set<DateTime> _activeMondays =
      _trainings.map((t) => _monday(_utcDay(t.date))).toSet();

  late final int bestWeekStreak = () {
    final mondays = _activeMondays.toList()..sort();
    var best = 0, run = 0;
    DateTime? previous;
    for (final m in mondays) {
      run = (previous != null && _minusWeek(m) == previous) ? run + 1 : 1;
      if (run > best) best = run;
      previous = m;
    }
    return best;
  }();

  /// Serie in corso: la settimana attuale ancora vuota non la interrompe,
  /// purché la precedente abbia almeno un allenamento.
  late final int currentWeekStreak = () {
    var cursor = _monday(_today);
    if (!_activeMondays.contains(cursor)) cursor = _minusWeek(cursor);
    var count = 0;
    while (_activeMondays.contains(cursor)) {
      count++;
      cursor = _minusWeek(cursor);
    }
    return count;
  }();

  /// Punti del grafico corsa (corse e misti).
  List<PacePoint> get pacePoints => _pointsOf(_runs);

  double? get longestWalkKm {
    double? longest;
    for (final t in _walks) {
      if (longest == null || t.distanceKm! > longest) longest = t.distanceKm;
    }
    return longest;
  }

  /// Punti del grafico camminata.
  List<PacePoint> get walkPacePoints => _pointsOf(_walks);

  /// Tipo per giorno; tipi diversi nello stesso giorno → misto.
  Map<DateTime, TrainingType> get dayTypes {
    final map = <DateTime, TrainingType>{};
    for (final t in _trainings) {
      final day = _utcDay(t.date);
      final existing = map[day];
      map[day] = (existing == null || existing == t.type)
          ? t.type
          : TrainingType.mixed;
    }
    return map;
  }

  List<int> get activeYears =>
      (_trainings.map((t) => t.date.year).toSet().toList()..sort());

  int get thisWeekCount {
    final monday = _monday(_today);
    final nextMonday = DateTime.utc(monday.year, monday.month, monday.day + 7);
    return _trainings.where((t) {
      final d = _utcDay(t.date);
      return !d.isBefore(monday) && d.isBefore(nextMonday);
    }).length;
  }

  Training? get latest {
    Training? latest;
    for (final t in _trainings) {
      if (latest == null || t.date.isAfter(latest.date)) latest = t;
    }
    return latest;
  }
}
