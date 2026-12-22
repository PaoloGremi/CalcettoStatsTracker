import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/widgets/goal_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDataService extends DataService {
  _FakeDataService(this.matches);
  final List<MatchModel> matches;

  @override
  List<MatchModel> getAllMatches() => matches;
}

MatchModel _match(String id,
        {int year = 2026, int goals = 0, int a = 0, int b = 1}) =>
    MatchModel(
      id: id,
      date: DateTime(year, 3, 1),
      teamA: ['me'],
      teamB: ['y'],
      scoreA: a,
      scoreB: b,
      goals: {'me': goals},
      fieldLocation: '',
      mvp: '',
      hustlePlayer: '',
    );

void main() {
  final today = DateTime(2026, 7, 2);
  final navigatorKey = GlobalKey<NavigatorState>();

  Future<void> announce(
    WidgetTester tester, {
    required Map<String, Object> prefs,
    required List<MatchModel> matches,
    String matchId = 'new',
    MatchModel? previous,
    bool reduceMotion = false,
    double textScale = 1,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion,
            textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const Scaffold(body: Text('home')),
    ));
    await announceMatchGoals(
        navigatorKey.currentState!, _FakeDataService(matches),
        matchId: matchId, previous: previous, today: today);
    await tester.pumpAndSettle();
  }

  const player = {'main_player_id': 'me'};

  testWidgets('a normal step is a short message', (tester) async {
    await announce(
      tester,
      prefs: {...player, 'goal_2026_matches': 40, 'goal_2026_goals': 50},
      matches: [_match('1', goals: 2), _match('new', goals: 3)],
    );
    expect(find.text('Partite: 2 di 40\nGol: 5 di 50'), findsOneWidget);
    expect(find.byType(GoalCelebration), findsNothing);
  });

  testWidgets('a milestone is celebrated and can be closed', (tester) async {
    await announce(
      tester,
      prefs: {...player, 'goal_2026_matches': 4, 'goal_2026_goals': 50},
      matches: [_match('1'), _match('new', goals: 1)],
    );
    expect(find.text('Metà strada!'), findsOneWidget);
    expect(find.text('Partite: 2 di 4'), findsOneWidget);
    expect(find.text('Gol: 1 di 50'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('AVANTI COSÌ'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(GoalCelebration), findsNothing);
  });

  testWidgets('voting later counts only what changed', (tester) async {
    await announce(
      tester,
      prefs: {...player, 'goal_2026_matches': 40, 'goal_2026_goals': 50},
      matches: [_match('new', goals: 3)],
      previous: _match('new', goals: 1),
    );
    expect(find.text('Gol: 3 di 50'), findsOneWidget);
  });

  testWidgets('says nothing without progress, goals, player or this year',
      (tester) async {
    Future<void> silent(Map<String, Object> prefs, List<MatchModel> matches,
        {MatchModel? previous}) async {
      await announce(tester,
          prefs: prefs, matches: matches, previous: previous);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(GoalCelebration), findsNothing);
    }

    final goals = {...player, 'goal_2026_matches': 40};
    await silent(goals, [_match('new')], previous: _match('new'));
    await silent(player, [_match('new')]);
    await silent({'goal_2026_matches': 40}, [_match('new')]);
    await silent(goals, [_match('new', year: 2025)]);
  });

  testWidgets('fits with large text and without motion', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await announce(
      tester,
      prefs: {...player, 'goal_2026_matches': 1, 'goal_2026_goals': 3},
      matches: [_match('new', goals: 3)],
      reduceMotion: true,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Obiettivo raggiunto!'), findsOneWidget);
  });
}
