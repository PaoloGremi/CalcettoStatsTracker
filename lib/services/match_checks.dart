import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;

import '../core/util/date_formatters.dart';
import '../models/match_model.dart';

/// Controlli su ciò che si scrive di una partita. Gli errori impediscono di
/// salvare; i dubbi chiedono solo conferma, perché strano non vuol dire
/// sbagliato. Con `old` si guarda soltanto ciò che è cambiato.
abstract final class MatchChecks {
  /// Oltre questi gol per squadra si chiede conferma.
  static const maxTeamGoals = 30;

  /// Due partite più vicine di così sono probabilmente la stessa.
  static const _sameMatch = Duration(hours: 2);

  // ── Errori ────────────────────────────────────────────────────

  static String? dateError(DateTime? date, DateTime now) {
    if (date == null) return 'Scegli data e ora della partita';
    if (date.isAfter(now)) return 'La partita non può essere nel futuro';
    return null;
  }

  static String? scoreError(String text) =>
      (int.tryParse(text.trim()) ?? -1) < 0 ? 'Scrivi i gol' : null;

  /// Gol assegnati ai giocatori in campo oltre quelli del risultato.
  static int excessGoals(MatchModel m) =>
      math.max(0, _assigned(m) - m.scoreA - m.scoreB);

  // ── Dubbi ─────────────────────────────────────────────────────

  static List<String> doubts(
    MatchModel m, {
    MatchModel? old,
    required List<MatchModel> all,
  }) {
    final sameTeams = old != null &&
        setEquals(old.teamA.toSet(), m.teamA.toSet()) &&
        setEquals(old.teamB.toSet(), m.teamB.toSet());
    final a = m.teamA.length, b = m.teamB.length;
    return [
      if (!sameTeams && a != b)
        'Le squadre hanno numeri diversi: $a contro $b.',
      if (m.scoreA > maxTeamGoals && m.scoreA != old?.scoreA)
        'I Bianchi hanno segnato ${m.scoreA} gol.',
      if (m.scoreB > maxTeamGoals && m.scoreB != old?.scoreB)
        'I Colorati hanno segnato ${m.scoreB} gol.',
      if (m.date != old?.date)
        for (final other in all)
          if (other.id != m.id &&
              other.date.difference(m.date).abs() < _sameMatch)
            'C\'è già una partita vicina: ${formatFullDateTime(other.date)}.',
    ];
  }

  /// Dubbi sui marcatori. Non confronta i gol squadra per squadra: autogol e
  /// giocatori che cambiano maglia sono normali.
  static List<String> goalDoubts(
    MatchModel m, {
    MatchModel? old,
    required String Function(String id) nameOf,
  }) {
    final goals = _scorers(m);
    final sameGoals = old != null && mapEquals(_scorers(old), goals);
    final sameScore = old != null &&
        listEquals([old.scoreA, old.scoreB], [m.scoreA, m.scoreB]);
    final total = m.scoreA + m.scoreB, missing = total - _assigned(m);
    final best = m.bestGoalPlayer;
    return [
      if (!(sameGoals && sameScore) && missing > 0)
        '${missing == 1 ? 'Un gol' : '$missing gol'} su $total non '
            '${missing == 1 ? 'è assegnato' : 'sono assegnati'}. '
            'È normale se c\'è stato un autogol.',
      if (!(sameGoals && old.bestGoalPlayer == best) &&
          best.isNotEmpty &&
          goals.isNotEmpty &&
          !goals.containsKey(best))
        'Il best goal è di ${nameOf(best)}, che non è tra i marcatori.',
    ];
  }

  // ── Utilità ───────────────────────────────────────────────────

  /// Le voci dei soli giocatori in campo: chi viene tolto dalla partita non
  /// deve lasciarci voti, commenti e gol che non si vedono più.
  static Map<String, T> onlyRoster<T>(
          Map<String, T> values, Iterable<String> roster) =>
      {
        for (final id in roster)
          if (values[id] case final T value) id: value,
      };

  static Map<String, int> _scorers(MatchModel m) =>
      onlyRoster(m.goals, [...m.teamA, ...m.teamB])
        ..removeWhere((_, n) => n <= 0);

  static int _assigned(MatchModel m) =>
      _scorers(m).values.fold(0, (sum, n) => sum + n);
}
