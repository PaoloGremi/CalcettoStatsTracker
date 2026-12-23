import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/services/match_checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

MatchModel _match({
  String id = 'm',
  DateTime? date,
  List<String> a = const ['a1', 'a2'],
  List<String> b = const ['b1', 'b2'],
  int scoreA = 3,
  int scoreB = 2,
  Map<String, int> goals = const {'a1': 3, 'b1': 2},
  String best = '',
}) =>
    MatchModel(
      id: id,
      date: date ?? DateTime(2026, 10, 20, 21, 30),
      teamA: a,
      teamB: b,
      scoreA: scoreA,
      scoreB: scoreB,
      goals: goals,
      fieldLocation: '',
      mvp: '',
      hustlePlayer: '',
      bestGoalPlayer: best,
    );

void main() {
  setUpAll(() => initializeDateFormatting('it_IT', null));

  List<String> doubts(MatchModel m,
          {MatchModel? old, List<MatchModel> all = const []}) =>
      MatchChecks.doubts(m, old: old, all: all);
  List<String> goalDoubts(MatchModel m, {MatchModel? old}) =>
      MatchChecks.goalDoubts(m, old: old, nameOf: (id) => 'nome-$id');

  test('the date is required and not in the future', () {
    final now = DateTime(2026, 10, 20, 22);
    expect(MatchChecks.dateError(null, now), isNotNull);
    expect(
        MatchChecks.dateError(DateTime(2026, 10, 20, 22, 1), now), isNotNull);
    expect(MatchChecks.dateError(now, now), isNull);
  });

  test('an empty score is not zero', () {
    expect(MatchChecks.scoreError(''), isNotNull);
    expect(MatchChecks.scoreError('-3'), isNotNull);
    expect(MatchChecks.scoreError('0'), isNull);
    expect(MatchChecks.scoreError('14'), isNull);
  });

  test('goals over the result are counted for players on the pitch only', () {
    expect(MatchChecks.excessGoals(_match()), 0);
    expect(MatchChecks.excessGoals(_match(scoreA: 1)), 2);
    expect(
        MatchChecks.excessGoals(
            _match(goals: {'a1': 3, 'b1': 2, 'andato via': 1})),
        0);
  });

  test('a normal match raises no doubt', () {
    final m = _match(best: 'a1');
    expect(doubts(m, all: [m]), isEmpty);
    expect(goalDoubts(m), isEmpty);
  });

  test('uneven teams, unless the teams did not change', () {
    final odd = _match(a: ['a1', 'a2', 'a3']);
    expect(doubts(odd).single, contains('3 contro 2'));
    expect(doubts(odd, old: _match(a: ['a3', 'a1', 'a2'])), isEmpty);
    expect(doubts(odd, old: _match()), hasLength(1));
  });

  test('more than 30 goals for one team, unless already saved so', () {
    expect(doubts(_match(scoreA: 30)), isEmpty);
    expect(doubts(_match(scoreB: 31)).single, contains('Colorati'));
    expect(doubts(_match(scoreB: 31), old: _match(scoreB: 31)), isEmpty);
  });

  test('another match less than two hours away', () {
    final day = DateTime(2026, 10, 20, 21, 30);
    MatchModel at(Duration d) => _match(id: 'x', date: day.add(d));
    expect(doubts(_match(), all: [at(const Duration(minutes: 119))]),
        hasLength(1));
    expect(doubts(_match(), all: [at(const Duration(minutes: -119))]),
        hasLength(1));
    expect(doubts(_match(), all: [at(const Duration(hours: 2))]), isEmpty);
    // Cambiando altro, la data già confermata non si richiede.
    expect(doubts(_match(scoreA: 4), old: _match(), all: [at(Duration.zero)]),
        isEmpty);
  });

  test('goals nobody scored', () {
    expect(goalDoubts(_match(goals: {'a1': 3, 'b1': 1})).single,
        startsWith('Un gol su 5'));
    expect(goalDoubts(_match(goals: {})).single, startsWith('5 gol su 5'));
    expect(goalDoubts(_match(scoreA: 0, scoreB: 0, goals: {})), isEmpty);
  });

  test('unassigned goals are asked again only if score or goals change', () {
    final old = _match(goals: {'a1': 3, 'b2': 0});
    expect(goalDoubts(_match(goals: {'a1': 3}), old: old), isEmpty);
    expect(goalDoubts(_match(goals: {'a1': 2}), old: old), hasLength(1));
    expect(goalDoubts(_match(goals: {'a1': 3}, scoreA: 4), old: old),
        hasLength(1));
  });

  test('best goal to someone who did not score', () {
    expect(goalDoubts(_match(best: 'a2')).single, contains('nome-a2'));
    expect(goalDoubts(_match(best: 'a2'), old: _match(best: 'a2')), isEmpty);
    // Senza marcatori non si sa: basta il dubbio sui gol non assegnati.
    expect(goalDoubts(_match(best: 'a2', goals: {})), hasLength(1));
  });

  test('values of players no longer on the pitch are dropped', () {
    expect(MatchChecks.onlyRoster({'a': 1, 'b': 0, 'c': 3}, ['a', 'b', 'z']),
        {'a': 1, 'b': 0});
  });
}
