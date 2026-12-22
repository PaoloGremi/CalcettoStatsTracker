import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/services/annual_goals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Partita di "me" (Bianchi) con il punteggio indicato.
MatchModel _match(DateTime date,
        {int a = 1,
        int b = 0,
        int goals = 0,
        String mvp = '',
        bool me = true}) =>
    MatchModel(
      id: '${date.toIso8601String()}-$a-$b-$goals-$mvp-$me',
      date: date,
      teamA: [me ? 'me' : 'x'],
      teamB: ['y'],
      scoreA: a,
      scoreB: b,
      goals: {if (me) 'me': goals, if (!me) 'x': goals},
      fieldLocation: '',
      mvp: mvp,
      hustlePlayer: '',
    );

AnnualGoals _compute({
  List<MatchModel> matches = const [],
  List<DateTime> trainings = const [],
  Map<AnnualGoalKind, int> targets = const {},
  DateTime? today,
}) =>
    AnnualGoals.compute(
      playerId: 'me',
      matches: matches,
      trainingDates: trainings,
      targets: targets,
      today: today ?? DateTime(2026, 7, 2),
    );

/// [n] vittorie nel 2026, una al giorno dal 1° gennaio.
List<MatchModel> _wins(int n) =>
    [for (var i = 0; i < n; i++) _match(DateTime(2026, 1, 1 + i))];

void main() {
  group('totals', () {
    test('count only the matches of the year played by the player', () {
      final t = AnnualGoals.totals(
        playerId: 'me',
        year: 2026,
        matches: [
          _match(DateTime(2025, 12, 31, 23), goals: 5, mvp: 'me'),
          _match(DateTime(2026, 1, 1), goals: 2, mvp: 'me'),
          _match(DateTime(2026, 3, 1), a: 0, b: 2, goals: 1, mvp: 'y'),
          _match(DateTime(2026, 4, 1), a: 2, b: 2),
          _match(DateTime(2026, 5, 1), me: false, goals: 4),
        ],
        trainingDates: [DateTime(2025, 6, 1), DateTime(2026, 6, 1)],
      );
      expect(t, {
        AnnualGoalKind.matches: 3,
        AnnualGoalKind.wins: 1,
        AnnualGoalKind.goals: 3,
        AnnualGoalKind.mvp: 1,
        AnnualGoalKind.trainings: 1,
      });
    });
  });

  group('compute', () {
    test('keeps only the goals that have a target', () {
      final g = _compute(targets: {
        AnnualGoalKind.wins: 10,
        AnnualGoalKind.goals: 0,
      });
      expect(g.goals.map((x) => x.kind), [AnnualGoalKind.wins]);
      expect(_compute().goals, isEmpty);
    });

    test('reports last year next to the current one', () {
      final g = _compute(
        matches: [_match(DateTime(2025, 5, 1)), ..._wins(3)],
        targets: {AnnualGoalKind.wins: 10},
      ).goals.single;
      expect(g.current, 3);
      expect(g.lastYear, 1);
      expect(g.remaining, 7);
    });

    test('knows when the target was reached and what came after', () {
      final g = _compute(
        matches: _wins(5).reversed.toList(),
        targets: {AnnualGoalKind.wins: 3},
      ).goals.single;
      expect(g.isReached, isTrue);
      expect(g.reachedOn, DateTime(2026, 1, 3));
      expect(g.remaining, 0);
      expect(g.fraction, 1.0);
      expect(g.status, 'Raggiunto il 3 gennaio · +2');
    });
  });

  group('status', () {
    // 2 luglio 2026: 183° giorno su 365, metà anno.
    String statusOf(int current, int target, {DateTime? today}) => _compute(
          matches: _wins(current),
          targets: {AnnualGoalKind.wins: target},
          today: today,
        ).goals.single.status;

    test('on pace, ahead and behind', () {
      expect(statusOf(10, 20), 'In linea · circa 2 al mese');
      expect(statusOf(13, 20), 'Avanti di 2 sul ritmo');
      expect(statusOf(4, 20), 'Ne mancano 16 · circa 3 al mese');
      expect(statusOf(19, 20), 'Avanti di 8 sul ritmo');
    });

    test('behind but better than last year says so', () {
      final g = _compute(
        matches: [_match(DateTime(2025, 5, 1)), ..._wins(4)],
        targets: {AnnualGoalKind.wins: 20},
      ).goals.single;
      expect(g.status, 'Ne mancano 16 · già +3 sul 2025');
    });

    test('in the last month counts the days left', () {
      expect(statusOf(19, 20, today: DateTime(2026, 12, 22)),
          'In linea · ne manca 1');
      expect(statusOf(10, 20, today: DateTime(2026, 12, 22)),
          'Ne mancano 10 · 10 giorni a fine anno');
      expect(statusOf(10, 20, today: DateTime(2026, 12, 30)),
          'Ne mancano 10 · 2 giorni a fine anno');
      expect(statusOf(10, 20, today: DateTime(2026, 12, 31)),
          'Ne mancano 10 · ultimo giorno');
    });
  });

  group('nearest', () {
    test('is the unreached goal closest to the end', () {
      final g = _compute(
        matches: _wins(8),
        targets: {
          AnnualGoalKind.matches: 40,
          AnnualGoalKind.wins: 10,
          AnnualGoalKind.goals: 5,
        },
      );
      expect(g.nearest!.kind, AnnualGoalKind.wins);
    });

    test('is null with nothing started or everything reached', () {
      expect(_compute(targets: {AnnualGoalKind.wins: 10}).nearest, isNull);
      final done =
          _compute(matches: _wins(2), targets: {AnnualGoalKind.wins: 2});
      expect(done.nearest, isNull);
      expect(done.allReached, isTrue);
    });
  });

  group('steps', () {
    List<GoalStep> steps(int before, int after, int target) =>
        AnnualGoals.steps(
          before: {AnnualGoalKind.wins: before},
          after: {AnnualGoalKind.wins: after},
          targets: {AnnualGoalKind.wins: target},
        );

    test('only what grew and has a target', () {
      expect(steps(3, 3, 10), isEmpty);
      expect(steps(3, 2, 10), isEmpty);
      expect(steps(3, 4, 0), isEmpty);
      final s = steps(3, 4, 10).single;
      expect(s.milestone, isNull);
      expect(s.text, 'Vittorie: 4 di 10');
    });

    test('crossing a quarter is a milestone, the highest one wins', () {
      expect(steps(4, 5, 10).single.milestone, 50);
      expect(steps(5, 6, 10).single.milestone, isNull);
      expect(steps(2, 3, 10).single.milestone, 25); // 2,5 superato
      expect(steps(1, 8, 10).single.milestone, 75);
      expect(steps(9, 10, 10).single.milestone, 100);
      expect(steps(10, 11, 10).single.milestone, isNull);
      expect(steps(10, 11, 10).single.text, 'Vittorie: 11, obiettivo superato');
    });
  });

  test('suggests a bit more than last year', () {
    expect(AnnualGoals.suggestionFor(0), isNull);
    expect(AnnualGoals.suggestionFor(1), 2);
    expect(AnnualGoals.suggestionFor(9), 10);
    expect(AnnualGoals.suggestionFor(41), 45);
    expect(AnnualGoals.suggestionFor(20), 25); // mai uguale all'anno prima
    expect(AnnualGoals.suggestionFor(100), 110);
  });

  group('AnnualGoalTargets', () {
    test('are stored per year', () async {
      SharedPreferences.setMockInitialValues({});
      await AnnualGoalTargets.save(2027, {AnnualGoalKind.wins: 30});
      expect((await AnnualGoalTargets.load(2027))[AnnualGoalKind.wins], 30);
      expect((await AnnualGoalTargets.load(2028))[AnnualGoalKind.wins], 0);
    });

    test('goals saved before the years existed belong to 2026', () async {
      SharedPreferences.setMockInitialValues({'goal_matches': 60});
      expect((await AnnualGoalTargets.load(2026))[AnnualGoalKind.matches], 60);
      expect((await AnnualGoalTargets.load(2027))[AnnualGoalKind.matches], 0);

      // Azzerato apposta: il vecchio valore non deve ricomparire.
      await AnnualGoalTargets.save(2026, {AnnualGoalKind.matches: 0});
      expect((await AnnualGoalTargets.load(2026))[AnnualGoalKind.matches], 0);
    });
  });
}
