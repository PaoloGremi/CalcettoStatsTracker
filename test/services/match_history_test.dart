import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/services/match_history.dart';
import 'package:calcetto_tracker/services/player_stats_summary.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match(
  String id, {
  required DateTime date,
  List<String> teamA = const ['me'],
  List<String> teamB = const ['x'],
  int scoreA = 0,
  int scoreB = 0,
  String field = 'f1',
  Map<String, double>? votes,
  Map<String, int>? goals,
}) =>
    MatchModel(
      id: id,
      date: date,
      teamA: teamA,
      teamB: teamB,
      scoreA: scoreA,
      scoreB: scoreB,
      votes: votes,
      goals: goals,
      fieldLocation: field,
      mvp: '',
      hustlePlayer: '',
    );

void main() {
  group('outcomeFor', () {
    final m = _match('m', date: DateTime(2026), scoreA: 3, scoreB: 1);

    test('is seen from the side the player was on', () {
      expect(outcomeFor(m, 'me'), MatchOutcome.win);
      expect(outcomeFor(m, 'x'), MatchOutcome.loss);
    });

    test('is a draw on equal scores', () {
      final draw = _match('d', date: DateTime(2026), scoreA: 2, scoreB: 2);
      expect(outcomeFor(draw, 'me'), MatchOutcome.draw);
    });

    test('is null when the player did not play or is not set', () {
      expect(outcomeFor(m, 'other'), isNull);
      expect(outcomeFor(m, null), isNull);
      expect(outcomeFor(m, ''), isNull);
    });
  });

  group('apply', () {
    final won = _match('won', date: DateTime(2026, 3, 1), scoreA: 2);
    final lost =
        _match('lost', date: DateTime(2026, 2, 1), scoreB: 2, field: 'f2');
    final absent = _match('absent',
        date: DateTime(2025, 5, 1), teamA: const ['y'], scoreA: 1);
    final all = [won, lost, absent];

    List<String> ids(MatchHistoryFilter f, {String? main = 'me'}) =>
        MatchHistory.apply(all, f, mainPlayerId: main)
            .map((m) => m.id)
            .toList();

    test('no filter keeps everything in order', () {
      expect(ids(const MatchHistoryFilter()), ['won', 'lost', 'absent']);
      expect(const MatchHistoryFilter().isActive, isFalse);
    });

    test('filters by year and by field', () {
      expect(ids(const MatchHistoryFilter(year: 2026)), ['won', 'lost']);
      expect(ids(const MatchHistoryFilter(fieldId: 'f2')), ['lost']);
      expect(ids(const MatchHistoryFilter(year: 2025, fieldId: 'f2')), isEmpty);
    });

    test('only mine keeps the matches the main player was in', () {
      expect(ids(const MatchHistoryFilter(onlyMine: true)), ['won', 'lost']);
    });

    test('outcome is the main player outcome and implies they played', () {
      expect(ids(const MatchHistoryFilter(outcome: MatchOutcome.win)), ['won']);
      expect(
          ids(const MatchHistoryFilter(outcome: MatchOutcome.loss)), ['lost']);
    });

    test('player filters are ignored without a main player', () {
      const f = MatchHistoryFilter(onlyMine: true, outcome: MatchOutcome.win);
      expect(ids(f, main: null), ['won', 'lost', 'absent']);
      expect(ids(f, main: ''), ['won', 'lost', 'absent']);
    });

    test('the with* helpers change one field and can clear it', () {
      const f = MatchHistoryFilter(year: 2026, fieldId: 'f1');
      final g = f.withYear(null).withOnlyMine(true);
      expect((g.year, g.fieldId, g.onlyMine), (null, 'f1', true));
      expect(g.isActive, isTrue);
      expect(g.withField(null).withOnlyMine(false).isActive, isFalse);
    });
  });

  test('groupByMonth keeps the order and splits on month change', () {
    final groups = MatchHistory.groupByMonth([
      _match('a', date: DateTime(2026, 3, 20)),
      _match('b', date: DateTime(2026, 3, 2)),
      _match('c', date: DateTime(2026, 1, 9)),
      _match('d', date: DateTime(2025, 3, 9)),
    ]);

    expect(groups.map((g) => g.month),
        [DateTime(2026, 3), DateTime(2026, 1), DateTime(2025, 3)]);
    expect(groups.map((g) => g.matches.map((m) => m.id).toList()), [
      ['a', 'b'],
      ['c'],
      ['d'],
    ]);
  });

  test('years are distinct, most recent first', () {
    expect(
      MatchHistory.years([
        _match('a', date: DateTime(2025, 3)),
        _match('b', date: DateTime(2026, 3)),
        _match('c', date: DateTime(2025, 9)),
      ]),
      [2026, 2025],
    );
  });

  test('fieldIds are distinct, most used first', () {
    expect(
      MatchHistory.fieldIds([
        _match('a', date: DateTime(2026), field: 'f1'),
        _match('b', date: DateTime(2026), field: 'f2'),
        _match('c', date: DateTime(2026), field: 'f2'),
      ]),
      ['f2', 'f1'],
    );
  });

  test('votes are missing until every player on the pitch has one', () {
    final date = DateTime(2026);
    expect(MatchHistory.votesMissing(_match('m', date: date)), isTrue);
    expect(
        MatchHistory.votesMissing(_match('m', date: date, votes: {'me': 6.0})),
        isTrue);
    expect(
        MatchHistory.votesMissing(
            _match('m', date: date, votes: {'me': 6.0, 'x': 7.0})),
        isFalse);
    expect(
        MatchHistory.votesMissing(
            _match('m', date: date, teamA: const [], teamB: const [])),
        isFalse);
  });
}
