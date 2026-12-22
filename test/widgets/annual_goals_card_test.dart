import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/services/annual_goals.dart';
import 'package:calcetto_tracker/widgets/annual_goals_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _win(DateTime date) => MatchModel(
      id: '$date',
      date: date,
      teamA: ['me'],
      teamB: ['y'],
      scoreA: 1,
      fieldLocation: '',
      mvp: '',
      hustlePlayer: '',
    );

AnnualGoals _goals(DateTime today, Map<AnnualGoalKind, int> targets,
        {int wins = 0}) =>
    AnnualGoals.compute(
      playerId: 'me',
      matches: [
        for (var i = 0; i < wins; i++) _win(DateTime(today.year, 1, 1 + i))
      ],
      trainingDates: const [],
      targets: targets,
      today: today,
    );

void main() {
  final today = DateTime(2026, 7, 2);
  final lastDay = DateTime(2025, 12, 31);

  Future<int Function()> pump(
    WidgetTester tester, {
    required AnnualGoals current,
    AnnualGoals? previous,
    double textScale = 1,
    double width = 360,
  }) async {
    var taps = 0;
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: AnnualGoalsCard(
            current: current,
            previous: previous ?? _goals(lastDay, const {}),
            onSetGoals: () => taps++,
          ),
        ),
      ),
    ));
    return () => taps;
  }

  testWidgets('shows count, pace and the nearest goal', (tester) async {
    await pump(tester,
        current: _goals(
            today, {AnnualGoalKind.wins: 20, AnnualGoalKind.matches: 40},
            wins: 13));

    expect(find.text('OBIETTIVI 2026'), findsOneWidget);
    expect(find.text('Il più vicino: Vittorie, ne mancano 7'), findsOneWidget);
    expect(find.text('13/20'), findsOneWidget);
    expect(find.text('Avanti di 2 sul ritmo'), findsOneWidget);
    expect(find.byKey(const ValueKey('goal_pace_tick')), findsNWidgets(2));
  });

  testWidgets('a reached goal keeps counting and loses the pace tick',
      (tester) async {
    await pump(tester,
        current: _goals(today, {AnnualGoalKind.wins: 3}, wins: 5));

    expect(find.text('✓ 5/3'), findsOneWidget);
    expect(find.text('Raggiunto il 3 gennaio · +2'), findsOneWidget);
    expect(find.text('Tutti raggiunti. Che annata!'), findsOneWidget);
    expect(find.byKey(const ValueKey('goal_pace_tick')), findsNothing);
  });

  testWidgets('without goals invites to choose one', (tester) async {
    final taps = await pump(tester, current: _goals(today, const {}));

    await tester.tap(find.text('Datti un obiettivo per il 2026'));
    expect(taps(), 1);
  });

  testWidgets('a new year without goals sums up the old one', (tester) async {
    final taps = await pump(
      tester,
      current: _goals(today, const {}),
      previous: _goals(
          lastDay, {AnnualGoalKind.wins: 3, AnnualGoalKind.goals: 10},
          wins: 5),
    );

    expect(find.text('IL TUO 2025'), findsOneWidget);
    expect(find.text('1 obiettivi su 2 raggiunti'), findsNothing);
    expect(find.text('1 obiettivo su 2 raggiunto'), findsOneWidget);
    expect(find.text('✓ 5/3'), findsOneWidget);
    expect(find.text('0/10'), findsOneWidget);
    await tester.tap(find.text('SCEGLI GLI OBIETTIVI 2026'));
    expect(taps(), 1);
  });

  testWidgets('fits a narrow screen with large text', (tester) async {
    for (final current in [
      _goals(today, {for (final k in AnnualGoalKind.values) k: 200}, wins: 90),
      _goals(today, const {}),
    ]) {
      await pump(tester, current: current, width: 320, textScale: 2);
      expect(tester.takeException(), isNull);
    }
  });
}
