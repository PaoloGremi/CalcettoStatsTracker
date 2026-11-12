import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/services/leaderboard.dart';
import 'package:flutter_test/flutter_test.dart';

PlayerModel _player(String id) =>
    PlayerModel(id: id, name: id, role: 'A', icon: 'person');

MatchModel _match(
  int n, {
  DateTime? date,
  List<String> teamA = const ['a'],
  List<String> teamB = const ['b'],
  Map<String, double>? votes,
  Map<String, int>? goals,
  String mvp = '',
  String hustle = '',
  String bestGoal = '',
}) =>
    MatchModel(
      id: 'm$n',
      date: date ?? DateTime(2026, 1, n),
      teamA: teamA,
      teamB: teamB,
      votes: votes,
      goals: goals,
      fieldLocation: '',
      mvp: mvp,
      hustlePlayer: hustle,
      bestGoalPlayer: bestGoal,
    );

void main() {
  final today = DateTime(2026, 6, 1);
  final players = [_player('a'), _player('b')];

  Leaderboard compute(
    List<MatchModel> matches,
    LeaderboardMetric metric, {
    LeaderboardPeriod period = LeaderboardPeriod.allTime,
    List<PlayerModel>? of,
  }) =>
      Leaderboard.compute(
        players: of ?? players,
        matches: matches,
        metric: metric,
        period: period,
        today: today,
      );

  test('counts games, goals and awards from the matches', () {
    final board = compute([
      _match(1, goals: {'a': 2}, mvp: 'a', hustle: 'b', bestGoal: 'a'),
      _match(2, teamB: const [], goals: {'a': 1}, mvp: 'a'),
    ], LeaderboardMetric.goals);

    final a = board.entries.first;
    expect(a.player.id, 'a');
    expect((a.games, a.goals, a.mvp, a.bestGoal, a.hustle), (2, 3, 2, 1, 0));
    final b = board.entries.last;
    expect((b.games, b.goals, b.hustle), (1, 0, 1));
    expect(board.topValue, 3);
  });

  test('sorts by value descending, then by name, and assigns ranks', () {
    final board = compute(
      [
        _match(1, teamA: const ['a', 'c'], goals: {'b': 2, 'a': 1, 'c': 1}),
      ],
      LeaderboardMetric.goals,
      of: [_player('c'), _player('a'), _player('b')],
    );

    expect(board.entries.map((e) => e.player.id), ['b', 'a', 'c']);
    expect(board.entries.map((e) => e.rank), [1, 2, 3]);
  });

  test('minimum votes is 20% of the matches, between 1 and 5', () {
    expect(Leaderboard.minVotesFor(0), 1);
    expect(Leaderboard.minVotesFor(5), 1);
    expect(Leaderboard.minVotesFor(6), 2);
    expect(Leaderboard.minVotesFor(10), 2);
    expect(Leaderboard.minVotesFor(25), 5);
    expect(Leaderboard.minVotesFor(200), 5);
  });

  test('a single high vote does not top the average-vote ranking', () {
    // 10 partite → servono 2 voti. "b" ne ha uno solo, da 10.
    final board = compute([
      for (var i = 1; i <= 10; i++)
        _match(i,
            teamB: i == 1 ? const ['b'] : const [],
            votes: {'a': 6.0, if (i == 1) 'b': 10.0}),
    ], LeaderboardMetric.avgVote);

    expect(board.minVotes, 2);
    expect(board.entries.first.player.id, 'a');
    expect(board.entries.first.rank, 1);
    final b = board.entries.last;
    expect(b.qualified, isFalse);
    expect(b.rank, isNull);
    expect(b.avgVote, 10.0);
    expect(board.topValue, 6.0);
  });

  test('the threshold applies only to the average vote', () {
    final board = compute([
      for (var i = 1; i <= 10; i++) _match(i, goals: {if (i == 1) 'b': 1}),
    ], LeaderboardMetric.goals);

    expect(board.entries.every((e) => e.qualified), isTrue);
    expect(board.entries.first.player.id, 'b');
  });

  test('this year keeps only the matches of the current year', () {
    final board = compute([
      _match(1, date: DateTime(2025, 12, 31), goals: {'a': 5}),
      _match(2, date: DateTime(2026, 1, 1), goals: {'b': 1}),
    ], LeaderboardMetric.goals, period: LeaderboardPeriod.thisYear);

    expect(board.matchCount, 1);
    expect(board.entries.first.player.id, 'b');
    expect(board.entries.last.goals, 0);
  });

  test('last 10 keeps the ten most recent matches', () {
    final board = compute([
      _match(0, date: DateTime(2025, 1, 1), goals: {'a': 9}),
      for (var i = 1; i <= 10; i++) _match(i, goals: {'b': 1}),
    ], LeaderboardMetric.goals, period: LeaderboardPeriod.last10);

    expect(board.matchCount, 10);
    expect(board.entries.first.player.id, 'b');
    expect(board.entries.first.goals, 10);
    expect(board.entries.last.goals, 0);
  });

  test('top value is 0 when nobody qualifies', () {
    final board = compute([], LeaderboardMetric.avgVote);

    expect(board.entries.every((e) => !e.qualified), isTrue);
    expect(board.topValue, 0);
  });
}
