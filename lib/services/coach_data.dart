import '../features/trainings/domain/entities/training.dart';
import '../features/trainings/domain/services/training_stats.dart';
import '../features/trainings/presentation/training_format.dart';
import '../models/match_model.dart';
import '../models/player_model.dart';
import 'annual_goals.dart';
import 'player_stats_summary.dart';

/// Quante partite commentate, dalla più recente, portano al coach i commenti
/// di tutti. In quelle più vecchie restano solo i commenti sull'utente.
const coachCommentedMatches = 20;

const _latestMatches = 10;
const _latestTrainings = 15;
const _latestMonths = 12;

const _roles = {
  'P': 'Portiere',
  'D': 'Difensore',
  'C': 'Centrocampista',
  'A': 'Attaccante',
};

/// Tutto quello che il Coach AI sa, pronto per `buildCoachPrompt`. I conti
/// sono già fatti con le stesse classi usate dalle altre schermate: il modello
/// a contare sbaglia, e i numeri devono coincidere con quelli dell'app.
///
/// Un dato che manca non viene scritto (mai uno zero al suo posto).
/// [matches] va dalla più recente; [trainings] è `null` se non è stato
/// possibile leggerli. Foto e data di nascita non partono mai.
Map<String, Object?> buildCoachData({
  required List<PlayerModel> players,
  required List<MatchModel> matches,
  required List<Training>? trainings,
  required Map<AnnualGoalKind, int> goalTargets,
  required DateTime today,
  required PlayerModel? mainPlayer,
  required String Function(String id) nameOf,
  required String Function(MatchModel match) fieldNameOf,
}) {
  final stats = {
    for (final p in players)
      p: PlayerStatsSummary.compute(playerId: p.id, allMatches: matches),
  };

  return {
    'riepilogo': {
      'giocatori_registrati': players.length,
      'partite': matches.length,
      'gol_totali': matches.fold<int>(0, (s, m) => s + m.scoreA + m.scoreB),
      'gol_con_autore': matches.fold<int>(0, (s, m) => s + _creditedGoals(m)),
    },
    if (mainPlayer != null)
      'utente': _user(mainPlayer, matches, trainings, goalTargets, today),
    'allenamenti': _trainings(trainings, today),
    'giocatori': [
      for (final MapEntry(key: p, value: s) in stats.entries)
        if (s.totalGames > 0)
          {
            'nome': p.name,
            'ruolo': _roles[p.role] ?? p.role,
            ..._totals(s),
            'premi_mvp': p.mvpCount,
            'premi_combattivo': p.hustleCount,
            'premi_gol_piu_bello': p.bestGoalCount,
          },
    ],
    'mai_in_campo': [
      for (final e in stats.entries)
        if (e.value.totalGames == 0) e.key.name,
    ],
    'partite': _matches(matches, mainPlayer?.id, nameOf, fieldNameOf),
  };
}

String _day(DateTime d) => d.toIso8601String().substring(0, 10);

double _round(double value) => double.parse(value.toStringAsFixed(2));

int _creditedGoals(MatchModel m) => m.goals.values.fold(0, (a, b) => a + b);

Map<String, Object?> _totals(PlayerStatsSummary s) => {
      'partite': s.totalGames,
      'vittorie': s.wins,
      'pareggi': s.draws,
      'sconfitte': s.losses,
      'vittorie_pct': (s.wins / s.totalGames * 100).round(),
      if (s.votedGames > 0) 'voto_medio': _round(s.avgVote),
      'gol': s.totalGoals,
    };

// ─── Utente ───────────────────────────────────────────────────────────────────

Map<String, Object?> _user(
  PlayerModel player,
  List<MatchModel> matches,
  List<Training>? trainings,
  Map<AnnualGoalKind, int> goalTargets,
  DateTime today,
) {
  final id = player.id;
  final year = PlayerStatsSummary.compute(
    playerId: id,
    allMatches: [
      for (final m in matches)
        if (m.date.year == today.year) m,
    ],
  );
  final career = PlayerStatsSummary.compute(playerId: id, allMatches: matches);
  final goals = AnnualGoals.compute(
    playerId: id,
    matches: matches,
    trainingDates: [for (final t in trainings ?? const <Training>[]) t.date],
    targets: goalTargets,
    today: today,
  ).goals;
  final months = career.matchesByMonth.keys.toList()..sort();

  return {
    'nome': player.name,
    'ruolo': _roles[player.role] ?? player.role,
    'anno_in_corso': {
      'anno': today.year,
      if (year.totalGames == 0)
        'partite': 0
      else ...{
        ..._totals(year),
        'presenze_pct': year.participationPct,
        if (year.votedGames > 0) ...{
          'voto_migliore': year.bestVote,
          'voto_peggiore': year.worstVote,
        },
        if (year.relativeVotes.isNotEmpty)
          'differenza_dal_voto_medio_degli_altri': _round(year.avgRelativeVote),
        'premi_mvp': year.matches.where((m) => m.mvp == id).length,
        'premi_combattivo':
            year.matches.where((m) => m.hustlePlayer == id).length,
        'premi_gol_piu_bello':
            year.matches.where((m) => m.bestGoalPlayer == id).length,
        'serie_vittorie_piu_lunga': year.longestWinStreak?.length ?? 0,
      },
    },
    if (career.yearStats.any((y) => y.year != today.year))
      'anni_precedenti': [
        for (final y in career.yearStats)
          if (y.year != today.year)
            {
              'anno': y.year,
              'partite': y.games,
              'vittorie_pct': y.winPct,
              if (y.avgVote != null) 'voto_medio': _round(y.avgVote!),
              'gol': y.goals,
              'premi_mvp': y.mvps,
            },
      ],
    'per_mese': {
      for (final month in months.reversed.take(_latestMonths))
        month: {
          'partite': career.matchesByMonth[month],
          'vittorie': career.matches
              .where((m) =>
                  _day(m.date).startsWith(month) &&
                  career.outcomeOf(m) == MatchOutcome.win)
              .length,
          'gol': career.goalsByMonth[month],
          if (career.avgVoteByMonth[month] case final vote?)
            'voto_medio': _round(vote),
        },
    },
    'ultime_partite': [
      for (final m in career.matches.reversed.take(_latestMatches))
        {
          'data': _day(m.date),
          'esito': _outcomeWord(career.outcomeOf(m), 1),
          if (m.votes[id] case final vote?) 'voto': vote,
          'gol': m.goals[id] ?? 0,
        },
    ],
    if (career.matches.isNotEmpty) 'serie_in_corso': _currentStreak(career),
    'obiettivi_${today.year}': goals.isEmpty
        ? 'nessuno impostato'
        : [
            for (final g in goals)
              // Senza la lista degli allenamenti il conto sarebbe zero.
              if (trainings != null || g.kind != AnnualGoalKind.trainings)
                {
                  'obiettivo': g.kind.label,
                  'fatto': g.current,
                  'traguardo': g.target,
                  'stato': g.status,
                  if (g.lastYear > 0) 'anno_scorso': g.lastYear,
                },
          ],
  };
}

String _outcomeWord(MatchOutcome outcome, int count) => switch (outcome) {
      MatchOutcome.win => count == 1 ? 'vittoria' : 'vittorie',
      MatchOutcome.draw => count == 1 ? 'pareggio' : 'pareggi',
      MatchOutcome.loss => count == 1 ? 'sconfitta' : 'sconfitte',
    };

String _currentStreak(PlayerStatsSummary s) {
  final last = s.outcomeOf(s.matches.last);
  final count =
      s.matches.reversed.takeWhile((m) => s.outcomeOf(m) == last).length;
  return '$count ${_outcomeWord(last, count)}${count == 1 ? '' : ' di fila'}';
}

// ─── Partite ──────────────────────────────────────────────────────────────────

List<Map<String, Object?>> _matches(
  List<MatchModel> matches,
  String? mainPlayerId,
  String Function(String id) nameOf,
  String Function(MatchModel match) fieldNameOf,
) {
  var commented = 0;

  Map<String, Object?> matchOf(MatchModel m) {
    final written = {
      for (final e in m.comments.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    };
    final everyone = written.isNotEmpty && commented++ < coachCommentedMatches;
    final comments = {
      for (final e in written.entries)
        if (everyone || e.key == mainPlayerId) nameOf(e.key): e.value,
    };
    final unknownGoals = m.scoreA + m.scoreB - _creditedGoals(m);

    return {
      'data': _day(m.date),
      'campo': fieldNameOf(m),
      'bianchi': [for (final id in m.teamA) nameOf(id)],
      'colorati': [for (final id in m.teamB) nameOf(id)],
      'risultato': 'Bianchi ${m.scoreA} - Colorati ${m.scoreB}',
      'voti': {for (final e in m.votes.entries) nameOf(e.key): e.value},
      'gol': {
        for (final e in m.goals.entries)
          if (e.value > 0) nameOf(e.key): e.value,
      },
      if (unknownGoals > 0) 'gol_senza_autore': unknownGoals,
      if (m.mvp.isNotEmpty) 'mvp': nameOf(m.mvp),
      if (m.hustlePlayer.isNotEmpty) 'combattivo': nameOf(m.hustlePlayer),
      if (m.bestGoalPlayer.isNotEmpty)
        'gol_piu_bello': nameOf(m.bestGoalPlayer),
      if (comments.isNotEmpty) 'commenti': comments,
    };
  }

  return [for (final m in matches) matchOf(m)];
}

// ─── Allenamenti ──────────────────────────────────────────────────────────────

Object _trainings(List<Training>? trainings, DateTime today) {
  if (trainings == null) return 'dati non disponibili';
  if (trainings.isEmpty) return 'nessuno registrato';

  final stats = TrainingStats(trainings, today: today);
  final thisYear = trainings.where((t) => t.date.year == today.year);
  double kmOf(Iterable<Training> items) =>
      _round(items.fold(0, (sum, t) => sum + (t.distanceKm ?? 0)));
  final latest = [...trainings]..sort((a, b) => b.date.compareTo(a.date));

  return {
    'totale': trainings.length,
    'quest_anno': thisYear.length,
    'questa_settimana': stats.thisWeekCount,
    'settimane_di_fila': stats.currentWeekStreak,
    'km_corsi_quest_anno': kmOf(thisYear.where((t) => t.type.countsAsRun)),
    'km_camminati_quest_anno':
        kmOf(thisYear.where((t) => t.type == TrainingType.walking)),
    if (stats.bestPaceSecondsPerKm case final pace?)
      'miglior_passo': formatPace(pace),
    if (stats.longestRunKm case final km?) 'corsa_piu_lunga_km': km,
    if (stats.longestWalkKm case final km?) 'camminata_piu_lunga_km': km,
    'ultimi': [for (final t in latest.take(_latestTrainings)) _training(t)],
  };
}

Map<String, Object?> _training(Training t) {
  final d = t.details;
  return {
    'data': _day(t.date),
    'tipo': t.type.label,
    if (t.durationMinutes case final minutes?) 'durata_minuti': minutes,
    if (t.distanceKm case final km?) 'distanza_km': km,
    if (t.runSeconds case final seconds?) 'tempo': formatRunTime(seconds),
    if (t.paceSecondsPerKm case final pace?) 'passo': formatPace(pace),
    if (d.kmPaces.isNotEmpty)
      'passo_per_km': [for (final p in d.kmPaces) formatPace(p.toDouble())],
    if (d.effort case final effort?) 'fatica_su_10': effort,
    if (d.surface case final surface?) 'percorso': surface.label,
    if (d.kind case final kind?) 'tipo_di_corsa': kind.label,
    if (d.avgHeartRate case final bpm?) 'battito_medio': bpm,
    if (d.maxHeartRate case final bpm?) 'battito_massimo': bpm,
    if (d.elevationMeters case final meters?) 'dislivello_m': meters,
    if (d.calories case final kcal?) 'calorie': kcal,
    if (d.cadence case final cadence?) 'cadenza': cadence,
    if (d.steps case final steps?) 'passi': steps,
    if (t.categories.isNotEmpty)
      'categorie': [for (final c in t.categories) c.label],
    if (t.notes case final notes?) 'note': notes,
  };
}
