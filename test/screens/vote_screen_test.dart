import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/new_match_screen.dart';
import 'package:calcetto_tracker/screens/vote_screen.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/widgets/match_form_fields.dart';
import 'package:calcetto_tracker/widgets/team_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tempDir;
  late DataService dataService;

  setUpAll(() => initializeDateFormatting('it_IT', null));

  // Hive fa I/O reale: va eseguito fuori dalla fake-async zone dei widget test.
  Future<void> setUpHive(WidgetTester tester) => tester.runAsync(() async {
        tempDir = Directory.systemTemp.createTempSync('vote_screen_test_');
        Hive.init(tempDir.path);
        if (!Hive.isAdapterRegistered(0)) {
          Hive.registerAdapter(PlayerModelAdapter());
        }
        if (!Hive.isAdapterRegistered(1)) {
          Hive.registerAdapter(MatchModelAdapter());
        }
        if (!Hive.isAdapterRegistered(2)) {
          Hive.registerAdapter(FieldModelAdapter());
        }
        HiveBoxes.playersBox = await Hive.openBox<PlayerModel>('playersBox');
        HiveBoxes.matchesBox = await Hive.openBox<MatchModel>('matchesBox');
        HiveBoxes.fieldsBox = await Hive.openBox<FieldModel>('fieldsBox');
        dataService = DataService();
        await HiveBoxes.playersBox.put('p1',
            PlayerModel(id: 'p1', name: 'Mario', role: 'A', icon: 'person'));
      });

  Future<void> tearDownHive(WidgetTester tester) => tester.runAsync(() async {
        await Hive.deleteFromDisk();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

  Future<MatchModel> addMatch(WidgetTester tester, String id, int score) async {
    final match = MatchModel(
      id: id,
      date: DateTime(2026, 1, 1),
      teamA: ['p1'],
      teamB: [],
      scoreA: score,
      fieldLocation: '',
      mvp: '',
      hustlePlayer: '',
    );
    await tester.runAsync(() => dataService.addMatch(match));
    return match;
  }

  Future<void> pumpVoteScreen(WidgetTester tester, MatchModel match) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: dataService,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => VoteScreen(match: match)),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  // Il salvataggio scrive su Hive (I/O reale) e poi chiude la schermata:
  // il tocco parte fuori dalla zona simulata e si attende la chiusura
  // effettiva invece di un tempo fisso.
  Future<void> save(WidgetTester tester) async {
    final button = find.text('SALVA VOTI, GOL E COMMENTI');
    await tester.runAsync(() => tester.tap(button));
    await tester.pumpAndSettle();
    final confirm = find.text('Salva comunque'); // gol non tutti assegnati
    if (confirm.evaluate().isNotEmpty) {
      await tester.runAsync(() => tester.tap(confirm));
    }
    for (var i = 0; i < 200 && button.evaluate().isNotEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      // Con una durata, o l'animazione di chiusura non finirebbe mai.
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(button, findsNothing, reason: 'la schermata voti non si è chiusa');
  }

  testWidgets('leaving without saving does not touch the stored match',
      (tester) async {
    await setUpHive(tester);
    final match = await addMatch(tester, 'm1', 3);

    await pumpVoteScreen(tester, match);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();

    final stored = HiveBoxes.matchesBox.get('m1')!;
    expect(stored.votes, isEmpty);
    expect(stored.goals, isEmpty);
    expect(stored.comments, isEmpty);

    await tearDownHive(tester);
  });

  testWidgets('saving stores votes and goals and sums career goals',
      (tester) async {
    await setUpHive(tester);

    // Prima partita: 3 gol
    final first = await addMatch(tester, 'm1', 3);
    await pumpVoteScreen(tester, first);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
    }
    await save(tester);

    // Seconda partita: 2 gol
    final second = await addMatch(tester, 'm2', 2);
    await pumpVoteScreen(tester, second);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
    }
    await save(tester);

    expect(HiveBoxes.matchesBox.get('m1')!.goals['p1'], 3);
    expect(HiveBoxes.matchesBox.get('m1')!.votes, isEmpty);
    expect(HiveBoxes.matchesBox.get('m2')!.goals['p1'], 2);
    expect(HiveBoxes.playersBox.get('p1')!.totalGoals, 5);

    await tearDownHive(tester);
  });

  testWidgets('re-saving a match with fewer goals lowers career goals',
      (tester) async {
    await setUpHive(tester);
    final match = await addMatch(tester, 'm1', 3);

    await pumpVoteScreen(tester, match);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
    }
    await save(tester);
    expect(HiveBoxes.playersBox.get('p1')!.totalGoals, 3);

    await pumpVoteScreen(tester, HiveBoxes.matchesBox.get('m1')!);
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pump();
    await save(tester);

    expect(HiveBoxes.matchesBox.get('m1')!.goals['p1'], 2);
    expect(HiveBoxes.playersBox.get('p1')!.totalGoals, 2);

    await tearDownHive(tester);
  });

  group('annual goals', () {
    Future<void> voteThreeGoals(WidgetTester tester) async {
      final year = DateTime.now().year;
      SharedPreferences.setMockInitialValues({
        'main_player_id': 'p1',
        'goal_${year}_matches': 40,
        'goal_${year}_goals': 50,
      });
      final match = MatchModel(
        id: 'm1',
        date: DateTime(year, 1, 1),
        teamA: ['p1'],
        teamB: [],
        scoreA: 3,
        fieldLocation: '',
        mvp: '',
        hustlePlayer: '',
      );
      await tester.runAsync(() => dataService.addMatch(match));
      await pumpVoteScreen(tester, match);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pump();
      }
      await save(tester);
    }

    testWidgets('saving votes says which goals moved', (tester) async {
      await setUpHive(tester);
      await voteThreeGoals(tester);

      // La partita contava già prima dei voti: avanzano solo i gol.
      expect(find.text('Gol: 3 di 50'), findsOneWidget);
      expect(find.text('open'), findsOneWidget);

      await tearDownHive(tester);
    });

    testWidgets('saving the same votes again says nothing', (tester) async {
      await setUpHive(tester);
      await voteThreeGoals(tester);
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(find.byType(SnackBar), findsNothing);

      await pumpVoteScreen(tester, HiveBoxes.matchesBox.get('m1')!);
      await save(tester);
      expect(find.byType(SnackBar), findsNothing);

      await tearDownHive(tester);
    });

    for (final vote in [true, false]) {
      testWidgets(
          'a new match gives one message, back home '
          '(${vote ? 'voting' : 'skipping votes'})', (tester) async {
        await setUpHive(tester);
        await tester.runAsync(() => HiveBoxes.playersBox.put('p2',
            PlayerModel(id: 'p2', name: 'Luca', role: 'D', icon: 'person')));
        SharedPreferences.setMockInitialValues({
          'main_player_id': 'p1',
          'goal_${DateTime.now().year}_matches': 40,
        });
        await tester.pumpWidget(ChangeNotifierProvider<DataService>.value(
          value: dataService,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const NewMatchScreen())),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        final teams = tester
            .widgetList<TeamSelector>(
                find.byType(TeamSelector, skipOffstage: false))
            .toList();
        teams[0].onToggle('p1', true);
        teams[1].onToggle('p2', true);
        final now = DateTime.now();
        tester
            .widget<MatchDateField>(find.byType(MatchDateField))
            .onChanged(DateTime(now.year));
        await tester.enterText(find.byKey(const Key('score_a_field')), '0');
        await tester.enterText(find.byKey(const Key('score_b_field')), '0');
        await tester.pump();
        await tester
            .runAsync(() => tester.tap(find.text('SALVA E VOTA GIOCATORI')));
        for (var i = 0;
            i < 100 && find.byType(VoteScreen).evaluate().isEmpty;
            i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pumpAndSettle();
        expect(find.byType(VoteScreen), findsOneWidget);

        if (vote) {
          await save(tester);
        } else {
          await tester.pageBack();
          await tester.pumpAndSettle();
          // Il salvataggio è partito in runAsync: riprende solo lì.
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pumpAndSettle();
        }

        expect(find.text('open'), findsOneWidget);
        expect(find.byType(NewMatchScreen), findsNothing);
        expect(find.text('Partite: 1 di 40'), findsOneWidget);

        await tearDownHive(tester);
      });
    }
  });
}
