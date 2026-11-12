import '../models/match_model.dart';
import 'player_stats_summary.dart' show MatchOutcome;

/// Esito di [match] per [playerId]; `null` se il giocatore non c'era (o se
/// non è impostato alcun giocatore).
MatchOutcome? outcomeFor(MatchModel match, String? playerId) {
  if (playerId == null || playerId.isEmpty) return null;
  final inA = match.teamA.contains(playerId);
  if (!inA && !match.teamB.contains(playerId)) return null;
  final mine = inA ? match.scoreA : match.scoreB;
  final theirs = inA ? match.scoreB : match.scoreA;
  if (mine > theirs) return MatchOutcome.win;
  if (mine == theirs) return MatchOutcome.draw;
  return MatchOutcome.loss;
}

/// Filtri dello storico. [onlyMine] e [outcome] si riferiscono al giocatore
/// principale e vengono ignorati se non ce n'è uno.
class MatchHistoryFilter {
  final int? year;
  final String? fieldId;
  final MatchOutcome? outcome;
  final bool onlyMine;

  const MatchHistoryFilter({
    this.year,
    this.fieldId,
    this.outcome,
    this.onlyMine = false,
  });

  bool get isActive =>
      year != null || fieldId != null || outcome != null || onlyMine;

  MatchHistoryFilter withYear(int? year) => MatchHistoryFilter(
      year: year, fieldId: fieldId, outcome: outcome, onlyMine: onlyMine);

  MatchHistoryFilter withField(String? fieldId) => MatchHistoryFilter(
      year: year, fieldId: fieldId, outcome: outcome, onlyMine: onlyMine);

  MatchHistoryFilter withOutcome(MatchOutcome? outcome) => MatchHistoryFilter(
      year: year, fieldId: fieldId, outcome: outcome, onlyMine: onlyMine);

  MatchHistoryFilter withOnlyMine(bool onlyMine) => MatchHistoryFilter(
      year: year, fieldId: fieldId, outcome: outcome, onlyMine: onlyMine);
}

/// Funzioni pure per la schermata Storico.
class MatchHistory {
  const MatchHistory._();

  /// Partite che passano [filter], nello stesso ordine di [matches].
  static List<MatchModel> apply(
    List<MatchModel> matches,
    MatchHistoryFilter filter, {
    String? mainPlayerId,
  }) {
    final hasMain = mainPlayerId != null && mainPlayerId.isNotEmpty;
    return matches.where((m) {
      if (filter.year != null && m.date.year != filter.year) return false;
      if (filter.fieldId != null && m.fieldLocation != filter.fieldId) {
        return false;
      }
      if (hasMain) {
        final mine = outcomeFor(m, mainPlayerId);
        if (filter.onlyMine && mine == null) return false;
        if (filter.outcome != null && mine != filter.outcome) return false;
      }
      return true;
    }).toList();
  }

  /// Raggruppa per mese mantenendo l'ordine di [matches] (già ordinate).
  static List<({DateTime month, List<MatchModel> matches})> groupByMonth(
      List<MatchModel> matches) {
    final groups = <({DateTime month, List<MatchModel> matches})>[];
    for (final m in matches) {
      final month = DateTime(m.date.year, m.date.month);
      if (groups.isEmpty || groups.last.month != month) {
        groups.add((month: month, matches: [m]));
      } else {
        groups.last.matches.add(m);
      }
    }
    return groups;
  }

  /// Anni con almeno una partita, dal più recente.
  static List<int> years(List<MatchModel> matches) =>
      (matches.map((m) => m.date.year).toSet().toList()
        ..sort((a, b) => b.compareTo(a)));

  /// Campi usati, dal più frequente.
  static List<String> fieldIds(List<MatchModel> matches) {
    final counts = <String, int>{};
    for (final m in matches) {
      counts.update(m.fieldLocation, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  }

  /// `true` se almeno un giocatore in campo non ha ancora un voto.
  static bool votesMissing(MatchModel match) {
    final roster = [...match.teamA, ...match.teamB];
    return roster.any((id) => (match.votes[id] ?? 0) <= 0);
  }
}
