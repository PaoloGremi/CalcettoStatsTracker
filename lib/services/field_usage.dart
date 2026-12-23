import '../models/field_model.dart';
import '../models/match_model.dart';
import 'match_history.dart';
import 'player_stats_summary.dart' show MatchOutcome;

/// Quanto è stato usato un campo, e com'è andata lì al giocatore principale.
class FieldUsage {
  const FieldUsage({
    this.matches = 0,
    this.lastDate,
    this.wins = 0,
    this.draws = 0,
    this.losses = 0,
  });

  final int matches;
  final DateTime? lastDate;
  final int wins, draws, losses;

  /// Il giocatore principale ha giocato almeno una volta su questo campo.
  bool get hasRecord => wins + draws + losses > 0;

  /// Uso per id del campo; i campi senza partite non compaiono.
  static Map<String, FieldUsage> byField(List<MatchModel> matches,
      {String? mainPlayerId}) {
    final result = <String, FieldUsage>{};
    for (final m in matches) {
      final u = result[m.fieldLocation] ?? const FieldUsage();
      final mine = outcomeFor(m, mainPlayerId);
      final last = u.lastDate;
      result[m.fieldLocation] = FieldUsage(
        matches: u.matches + 1,
        lastDate: last == null || m.date.isAfter(last) ? m.date : last,
        wins: u.wins + (mine == MatchOutcome.win ? 1 : 0),
        draws: u.draws + (mine == MatchOutcome.draw ? 1 : 0),
        losses: u.losses + (mine == MatchOutcome.loss ? 1 : 0),
      );
    }
    return result;
  }

  /// Dal più usato; a parità in ordine alfabetico.
  static List<FieldModel> sortByUse(
      List<FieldModel> fields, Map<String, FieldUsage> usage) {
    int count(FieldModel f) => usage[f.id]?.matches ?? 0;
    return [...fields]..sort((a, b) {
        final byUse = count(b).compareTo(count(a));
        return byUse != 0
            ? byUse
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  /// Campi il cui nome o indirizzo contiene [query].
  static List<FieldModel> search(List<FieldModel> fields, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return fields;
    return [
      for (final f in fields)
        if (f.name.toLowerCase().contains(q) ||
            f.address.toLowerCase().contains(q))
          f,
    ];
  }
}
