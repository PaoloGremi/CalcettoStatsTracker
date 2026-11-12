import '../models/match_model.dart';
import '../models/player_model.dart';

enum LeaderboardMetric { avgVote, mvp, hustle, bestGoal, goals, matches }

enum LeaderboardPeriod { allTime, thisYear, last10 }

/// Riga della classifica: i numeri di un giocatore nel periodo scelto.
class LeaderboardEntry {
  final PlayerModel player;
  final int games, votes, goals, mvp, hustle, bestGoal;
  final double avgVote;

  /// `false` se il giocatore non raggiunge la soglia minima della metrica.
  final bool qualified;

  /// Posizione in classifica (da 1); `null` per chi è fuori classifica.
  final int? rank;

  const LeaderboardEntry({
    required this.player,
    required this.games,
    required this.votes,
    required this.goals,
    required this.mvp,
    required this.hustle,
    required this.bestGoal,
    required this.avgVote,
    required this.qualified,
    required this.rank,
  });

  num valueFor(LeaderboardMetric metric) => switch (metric) {
        LeaderboardMetric.avgVote => avgVote,
        LeaderboardMetric.mvp => mvp,
        LeaderboardMetric.hustle => hustle,
        LeaderboardMetric.bestGoal => bestGoal,
        LeaderboardMetric.goals => goals,
        LeaderboardMetric.matches => games,
      };
}

/// Classifica dei giocatori per una metrica e un periodo.
///
/// Classe pura: tutti i numeri (premi compresi) sono ricavati dalle partite
/// del periodo, non dai contatori salvati su `PlayerModel`, che valgono solo
/// per lo storico completo.
class Leaderboard {
  /// Partite considerate da [LeaderboardPeriod.last10].
  static const lastMatchesWindow = 10;

  final LeaderboardMetric metric;

  /// Qualificati prima (valore decrescente, poi nome), poi i fuori classifica.
  final List<LeaderboardEntry> entries;

  /// Partite del periodo.
  final int matchCount;

  /// Voti minimi per entrare nella classifica del voto medio.
  final int minVotes;

  const Leaderboard._({
    required this.metric,
    required this.entries,
    required this.matchCount,
    required this.minVotes,
  });

  /// Valore del primo in classifica (0 se nessuno ha un valore).
  num get topValue {
    if (entries.isEmpty || !entries.first.qualified) return 0;
    return entries.first.valueFor(metric);
  }

  /// Soglia per il voto medio: il 20% delle partite del periodo, tra 1 e 5.
  /// Evita che un solo voto alto valga il primo posto.
  static int minVotesFor(int matchCount) =>
      (matchCount * 0.2).ceil().clamp(1, 5);

  static List<MatchModel> matchesIn(
    LeaderboardPeriod period,
    List<MatchModel> matches, {
    required DateTime today,
  }) {
    switch (period) {
      case LeaderboardPeriod.allTime:
        return matches;
      case LeaderboardPeriod.thisYear:
        return matches.where((m) => m.date.year == today.year).toList();
      case LeaderboardPeriod.last10:
        final sorted = [...matches]..sort((a, b) => b.date.compareTo(a.date));
        return sorted.take(lastMatchesWindow).toList();
    }
  }

  static Leaderboard compute({
    required List<PlayerModel> players,
    required List<MatchModel> matches,
    required LeaderboardMetric metric,
    LeaderboardPeriod period = LeaderboardPeriod.allTime,
    DateTime? today,
  }) {
    final inPeriod = matchesIn(period, matches, today: today ?? DateTime.now());
    final minVotes = minVotesFor(inPeriod.length);

    final rows = <LeaderboardEntry>[];
    for (final player in players) {
      final id = player.id;
      var games = 0, votes = 0, goals = 0, mvp = 0, hustle = 0, bestGoal = 0;
      var voteSum = 0.0;
      for (final m in inPeriod) {
        if (m.mvp == id) mvp++;
        if (m.hustlePlayer == id) hustle++;
        if (m.bestGoalPlayer == id) bestGoal++;
        goals += m.goals[id] ?? 0;
        if (!m.teamA.contains(id) && !m.teamB.contains(id)) continue;
        games++;
        final vote = m.votes[id];
        if (vote != null && vote > 0) {
          voteSum += vote;
          votes++;
        }
      }
      rows.add(LeaderboardEntry(
        player: player,
        games: games,
        votes: votes,
        goals: goals,
        mvp: mvp,
        hustle: hustle,
        bestGoal: bestGoal,
        avgVote: votes > 0 ? voteSum / votes : 0.0,
        qualified: metric != LeaderboardMetric.avgVote || votes >= minVotes,
        rank: null,
      ));
    }

    rows.sort((a, b) {
      if (a.qualified != b.qualified) return a.qualified ? -1 : 1;
      final diff = b.valueFor(metric).compareTo(a.valueFor(metric));
      if (diff != 0) return diff;
      return a.player.name.toLowerCase().compareTo(b.player.name.toLowerCase());
    });

    return Leaderboard._(
      metric: metric,
      matchCount: inPeriod.length,
      minVotes: minVotes,
      entries: [
        for (var i = 0; i < rows.length; i++)
          LeaderboardEntry(
            player: rows[i].player,
            games: rows[i].games,
            votes: rows[i].votes,
            goals: rows[i].goals,
            mvp: rows[i].mvp,
            hustle: rows[i].hustle,
            bestGoal: rows[i].bestGoal,
            avgVote: rows[i].avgVote,
            qualified: rows[i].qualified,
            rank: rows[i].qualified ? i + 1 : null,
          ),
      ],
    );
  }
}
