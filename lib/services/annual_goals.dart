import 'package:shared_preferences/shared_preferences.dart';

import '../models/match_model.dart';
import 'match_history.dart';
import 'player_stats_summary.dart' show MatchOutcome;

/// Cosa si può porre come obiettivo dell'anno.
enum AnnualGoalKind {
  matches('Partite'),
  wins('Vittorie'),
  goals('Gol'),
  mvp('MVP'),
  trainings('Allenamenti');

  const AnnualGoalKind(this.label);

  final String label;
}

/// Traguardi impostati dall'utente, uno per tipo e per anno (0 = nessuno).
class AnnualGoalTargets {
  /// Anno a cui appartengono gli obiettivi salvati quando la chiave non
  /// conteneva ancora l'anno (`goal_matches`, `goal_wins`, ...).
  static const legacyYear = 2026;

  static String _key(int year, AnnualGoalKind kind) =>
      'goal_${year}_${kind.name}';

  static Future<Map<AnnualGoalKind, int>> load(int year) async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final k in AnnualGoalKind.values)
        k: prefs.getInt(_key(year, k)) ??
            (year == legacyYear ? prefs.getInt('goal_${k.name}') : null) ??
            0,
    };
  }

  static Future<void> save(int year, Map<AnnualGoalKind, int> targets) async {
    final prefs = await SharedPreferences.getInstance();
    for (final e in targets.entries) {
      await prefs.setInt(_key(year, e.key), e.value);
    }
  }
}

/// Avanzamento di un obiettivo.
class AnnualGoal {
  const AnnualGoal({
    required this.kind,
    required this.target,
    required this.current,
    required this.lastYear,
    required this.today,
    this.reachedOn,
  });

  final AnnualGoalKind kind;
  final int target, current;

  /// Totale dell'anno precedente.
  final int lastYear;
  final DateTime today;

  /// Giorno in cui il traguardo è stato raggiunto.
  final DateTime? reachedOn;

  bool get isReached => current >= target;
  int get remaining => isReached ? 0 : target - current;
  double get fraction => (current / target).clamp(0.0, 1.0);

  /// Quota dell'anno già trascorsa, oggi compreso: dove dovrebbe essere la
  /// barra per arrivare in fondo a ritmo costante.
  double get paceFraction => _dayOfYear / _daysInYear;

  int get _dayOfYear =>
      DateTime.utc(today.year, today.month, today.day)
          .difference(DateTime.utc(today.year))
          .inDays +
      1;

  int get _daysInYear =>
      DateTime.utc(today.year + 1).difference(DateTime.utc(today.year)).inDays;

  int get _daysLeft => _daysInYear - _dayOfYear;

  /// Frase sotto la barra. Dice dove si è rispetto al ritmo e il prossimo
  /// passo; chi è indietro legge quanto manca, mai un rimprovero.
  String get status {
    if (isReached) {
      final on = reachedOn;
      final when = on == null ? '' : ' il ${on.day} ${_months[on.month - 1]}';
      final extra = current - target;
      return 'Raggiunto$when${extra > 0 ? ' · +$extra' : ''}';
    }
    final delta = current - target * paceFraction;
    if (delta >= 1) return 'Avanti di ${delta.floor()} sul ritmo';

    final missing = remaining == 1 ? 'e manca 1' : 'e mancano $remaining';
    final monthsLeft = _daysLeft / 30.4;
    final perMonth = monthsLeft >= 1
        ? 'circa ${(remaining / monthsLeft).ceil()} al mese'
        : null;
    if (delta > -1) return 'In linea · ${perMonth ?? 'n$missing'}';

    final String next;
    if (lastYear > 0 && current > lastYear) {
      next = 'già +${current - lastYear} sul ${today.year - 1}';
    } else if (perMonth != null) {
      next = perMonth;
    } else {
      next = switch (_daysLeft) {
        0 => 'ultimo giorno',
        // oggi si può ancora giocare: conta anche lui
        _ => '${_daysLeft + 1} giorni a fine anno',
      };
    }
    return 'N$missing · $next';
  }
}

/// Un passo avanti fatto con una partita o un allenamento.
class GoalStep {
  const GoalStep({
    required this.kind,
    required this.current,
    required this.target,
    this.milestone,
  });

  final AnnualGoalKind kind;
  final int current, target;

  /// Tappa appena superata: 25, 50, 75 o 100 (%), altrimenti null.
  final int? milestone;

  String get text => current > target
      ? '${kind.label}: $current, obiettivo superato'
      : '${kind.label}: $current di $target';
}

/// Obiettivi dell'anno in corso del giocatore principale. Calcolo puro: home,
/// Impostazioni e messaggio dopo la partita leggono tutti da qui, così i
/// numeri coincidono sempre.
class AnnualGoals {
  const AnnualGoals._(this.year, this.goals);

  final int year;

  /// Solo quelli con un traguardo, nell'ordine di [AnnualGoalKind].
  final List<AnnualGoal> goals;

  bool get allReached => goals.isNotEmpty && goals.every((g) => g.isReached);
  int get reachedCount => goals.where((g) => g.isReached).length;

  /// L'obiettivo non raggiunto più vicino alla fine; null se non si è ancora
  /// partiti o se sono tutti raggiunti.
  AnnualGoal? get nearest {
    AnnualGoal? best;
    for (final g in goals) {
      if (g.isReached || g.current == 0) continue;
      if (best == null || g.fraction > best.fraction) best = g;
    }
    return best;
  }

  static AnnualGoals compute({
    required String playerId,
    required List<MatchModel> matches,
    required List<DateTime> trainingDates,
    required Map<AnnualGoalKind, int> targets,
    required DateTime today,
  }) {
    final year = today.year;
    final events = _events(playerId, matches, trainingDates);
    final now = _sum(events, year);
    final before = _sum(events, year - 1);
    return AnnualGoals._(year, [
      for (final k in AnnualGoalKind.values)
        if ((targets[k] ?? 0) > 0)
          AnnualGoal(
            kind: k,
            target: targets[k]!,
            current: now[k]!,
            lastYear: before[k]!,
            today: today,
            reachedOn: _reachedOn(events, year, k, targets[k]!),
          ),
    ]);
  }

  static Map<AnnualGoalKind, int> totals({
    required String playerId,
    required List<MatchModel> matches,
    required List<DateTime> trainingDates,
    required int year,
  }) =>
      _sum(_events(playerId, matches, trainingDates), year);

  /// Obiettivi cresciuti tra due totali, con l'eventuale tappa superata.
  static List<GoalStep> steps({
    required Map<AnnualGoalKind, int> before,
    required Map<AnnualGoalKind, int> after,
    required Map<AnnualGoalKind, int> targets,
  }) {
    final steps = <GoalStep>[];
    for (final k in AnnualGoalKind.values) {
      final target = targets[k] ?? 0;
      final from = before[k] ?? 0, to = after[k] ?? 0;
      if (target <= 0 || to <= from) continue;
      int? milestone;
      for (final m in const [25, 50, 75, 100]) {
        if (from * 100 < target * m && to * 100 >= target * m) milestone = m;
      }
      steps.add(
          GoalStep(kind: k, current: to, target: target, milestone: milestone));
    }
    return steps;
  }

  /// Avviso se [kind] chiede più partite di quelle in obiettivo: vittorie e
  /// MVP sono al massimo uno a partita. [played] sono le partite già giocate,
  /// che possono aver superato l'obiettivo.
  static String? outOfReach(AnnualGoalKind kind,
      {required int target, required int matches, required int played}) {
    if (kind != AnnualGoalKind.wins && kind != AnnualGoalKind.mvp) return null;
    if (matches <= 0 || target <= matches || target <= played) return null;
    return 'Servono almeno $target partite, ma ne hai in obiettivo $matches.';
  }

  /// Circa il 10% in più dell'anno scorso, a multipli di 5 dai 20 in su.
  static int? suggestionFor(int lastYear) {
    if (lastYear <= 0) return null;
    final raw = lastYear * 1.1;
    if (raw < 20) return raw.ceil();
    final rounded = (raw / 5).round() * 5;
    return rounded > lastYear ? rounded : rounded + 5;
  }

  /// Ogni partita o allenamento con quanto aggiunge a ciascun obiettivo.
  static List<({DateTime date, Map<AnnualGoalKind, int> gains})> _events(
          String playerId,
          List<MatchModel> matches,
          List<DateTime> trainingDates) =>
      [
        for (final m in matches)
          if (m.teamA.contains(playerId) || m.teamB.contains(playerId))
            (
              date: m.date,
              gains: {
                AnnualGoalKind.matches: 1,
                AnnualGoalKind.wins:
                    outcomeFor(m, playerId) == MatchOutcome.win ? 1 : 0,
                AnnualGoalKind.goals: m.goals[playerId] ?? 0,
                AnnualGoalKind.mvp: m.mvp == playerId ? 1 : 0,
              },
            ),
        for (final d in trainingDates)
          (date: d, gains: {AnnualGoalKind.trainings: 1}),
      ];

  static Map<AnnualGoalKind, int> _sum(
      List<({DateTime date, Map<AnnualGoalKind, int> gains})> events,
      int year) {
    final sum = {for (final k in AnnualGoalKind.values) k: 0};
    for (final e in events) {
      if (e.date.year != year) continue;
      e.gains.forEach((k, n) => sum[k] = sum[k]! + n);
    }
    return sum;
  }

  static DateTime? _reachedOn(
      List<({DateTime date, Map<AnnualGoalKind, int> gains})> events,
      int year,
      AnnualGoalKind kind,
      int target) {
    final sorted = events.where((e) => e.date.year == year).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    var total = 0;
    for (final e in sorted) {
      total += e.gains[kind] ?? 0;
      if (total >= target) return e.date;
    }
    return null;
  }
}

// A mano e non con DateFormat: il calcolo resta puro, senza bisogno di
// inizializzare i dati di lingua.
const _months = [
  'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio',
  'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre', //
];
