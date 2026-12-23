import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/settings_screen.dart';
import 'package:calcetto_tracker/services/annual_goals.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('birth date', () {
    test('is formatted like the old free-text hint', () {
      expect(formatBirthDate(DateTime(1991, 8, 10)), '10 Agosto 1991');
    });

    test('is parsed from the saved text, in words or digits', () {
      expect(parseBirthDate('10 Agosto 1991'), DateTime(1991, 8, 10));
      expect(parseBirthDate(' 3 marzo 2000 '), DateTime(2000, 3, 3));
      expect(parseBirthDate('10/08/1991'), DateTime(1991, 8, 10));
    });

    test('is null when the text is not a date', () {
      expect(parseBirthDate(''), isNull);
      expect(parseBirthDate('agosto'), isNull);
      expect(parseBirthDate('10 Brumaio 1991'), isNull);
    });
  });

  group('screen', () {
    late Directory tempDir;
    late DataService dataService;

    // Hive fa I/O reale: va eseguito fuori dalla fake-async zone.
    Future<void> setUpData(WidgetTester tester,
            {Map<String, Object> prefs = const {'main_player_id': 'me'}}) =>
        tester.runAsync(() async {
          SharedPreferences.setMockInitialValues(prefs);
          tempDir = Directory.systemTemp.createTempSync('settings_test_');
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
          await HiveBoxes.playersBox.put(
              'me',
              PlayerModel(
                  id: 'me',
                  name: 'Paolo',
                  role: 'A',
                  icon: 'person',
                  mvpCount: 4));
          await HiveBoxes.playersBox.put('x',
              PlayerModel(id: 'x', name: 'Rino', role: 'D', icon: 'person'));
          // due partite di Paolo: una vinta (2 gol) e una persa (1 gol)
          await HiveBoxes.matchesBox.put(
              'm1',
              MatchModel(
                  id: 'm1',
                  date: DateTime(2026, 3, 1),
                  teamA: ['me'],
                  teamB: ['x'],
                  scoreA: 3,
                  scoreB: 1,
                  goals: {'me': 2},
                  fieldLocation: '',
                  mvp: '',
                  hustlePlayer: ''));
          await HiveBoxes.matchesBox.put(
              'm2',
              MatchModel(
                  id: 'm2',
                  date: DateTime(2026, 3, 8),
                  teamA: ['x'],
                  teamB: ['me'],
                  scoreA: 2,
                  scoreB: 1,
                  goals: {'me': 1},
                  fieldLocation: '',
                  mvp: '',
                  hustlePlayer: ''));
        });

    Future<void> tearDownData(WidgetTester tester) => tester.runAsync(() async {
          await Hive.deleteFromDisk();
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

    Future<void> settle(WidgetTester tester) async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }

    Future<void> pump(
      WidgetTester tester, {
      Size size = const Size(400, 2600),
      double textScale = 1.0,
      List<DateTime> trainingDates = const [],
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<DataService>.value(value: dataService),
            ChangeNotifierProvider<ThemeController>(
                create: (_) => ThemeController()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => SettingsScreen(
                                today: DateTime(2026, 7, 2),
                                trainingDates: trainingDates,
                              ))),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await settle(tester); // carica le impostazioni
    }

    testWidgets('opens with the profile of the main player', (tester) async {
      await setUpData(tester,
          prefs: {'main_player_id': 'me', 'info_jersey_number': '10'});
      await pump(tester);

      expect(find.text('PAOLO'), findsOneWidget);
      expect(find.text('#10'), findsOneWidget);
      expect(find.text('AGGIUNGI FOTO'), findsOneWidget);
      expect(find.text('RIMUOVI FOTO'), findsNothing); // non ha una foto
      // il profilo sta sopra la scelta del tema
      expect(
          tester.getCenter(find.text('PAOLO')).dy <
              tester.getCenter(find.text('SCURO')).dy,
          isTrue);

      await tearDownData(tester);
    });

    testWidgets('the jersey badge follows the field while typing',
        (tester) async {
      await setUpData(tester);
      await pump(tester);

      await tester.enterText(
          find.widgetWithText(TextField, 'NUMERO DI MAGLIA'), '7x89');
      await tester.pump();

      // solo cifre, al massimo due
      expect(find.text('#78'), findsOneWidget);

      await tearDownData(tester);
    });

    testWidgets('handles a missing or deleted main player', (tester) async {
      await setUpData(tester, prefs: {'main_player_id': 'non-esiste'});
      await pump(tester);

      expect(tester.takeException(), isNull);
      expect(
          find.textContaining('Nessun giocatore principale'), findsOneWidget);
      expect(find.text('Nessuno'), findsOneWidget);
      expect(find.text('FINORA'), findsNothing);

      await tearDownData(tester);
    });

    testWidgets('the main player can be cleared and saved as none',
        (tester) async {
      await setUpData(tester);
      await pump(tester);

      await tester.tap(find.text('Paolo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nessuno').last);
      await tester.pumpAndSettle();
      expect(
          find.textContaining('Nessun giocatore principale'), findsOneWidget);

      await tester.tap(find.text('SALVA IMPOSTAZIONI'));
      await settle(tester);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('main_player_id'), '');

      await tearDownData(tester);
    });

    testWidgets('goals accept digits only and show the progress so far',
        (tester) async {
      await setUpData(tester);
      // Una partita del 2025 non conta per il 2026.
      await tester.runAsync(() => HiveBoxes.matchesBox.put(
          'old',
          MatchModel(
              id: 'old',
              date: DateTime(2025, 12, 31),
              teamA: ['me'],
              teamB: ['x'],
              scoreA: 1,
              goals: {'me': 1},
              fieldLocation: '',
              mvp: 'me',
              hustlePlayer: '')));
      await pump(tester, trainingDates: [
        for (var d = 1; d <= 5; d++) DateTime(2026, 6, d),
        DateTime(2025, 6, 1),
      ]);

      // 2026: partite 2, vittorie 1, gol 3, MVP 0 (4 in carriera), allenamenti 5
      expect(find.text('OBIETTIVI 2026'), findsOneWidget);
      expect(find.text('FINORA'), findsNWidgets(5));
      for (final value in ['2', '1', '3', '0', '5']) {
        expect(find.text(value), findsOneWidget);
      }

      await tester.enterText(
          find.widgetWithText(TextField, 'PARTITE GIOCATE'), 'ab5c0');
      await tester.tap(find.text('SALVA IMPOSTAZIONI'));
      await settle(tester);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('goal_2026_matches'), 50);
      expect((await AnnualGoalTargets.load(2026))[AnnualGoalKind.matches], 50);

      await tearDownData(tester);
    });

    testWidgets('suggests a goal from last year, applied with a tap',
        (tester) async {
      await setUpData(tester);
      await pump(tester, trainingDates: [
        for (var d = 0; d < 41; d++) DateTime(2025, 6, 1 + d),
      ]);

      // Solo gli allenamenti hanno un 2025 con cui confrontarsi.
      expect(find.textContaining('Nel 2025:'), findsOneWidget);
      expect(find.text('Nel 2025: 41'), findsOneWidget);
      await tester.tap(find.text('Prova 45'));
      await tester.pump();
      expect(
          tester
              .widget<TextField>(find.widgetWithText(TextField, 'ALLENAMENTI'))
              .controller!
              .text,
          '45');
      expect(find.text('Prova 45'), findsNothing);

      await tearDownData(tester);
    });

    testWidgets('warns when a goal needs more matches than planned',
        (tester) async {
      await setUpData(tester, prefs: {
        'main_player_id': 'me',
        'goal_${DateTime.now().year}_matches': 12,
        'goal_${DateTime.now().year}_wins': 25,
      });
      await pump(tester);
      final warning =
          find.text('Servono almeno 25 partite, ma ne hai in obiettivo 12.');
      expect(warning, findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, '12'), '30');
      await tester.pump();
      expect(warning, findsNothing);
      await tearDownData(tester);
    });

    testWidgets('festive decorations switch applies at once', (tester) async {
      await setUpData(tester);
      await pump(tester);
      final tile = find.widgetWithText(SwitchListTile, 'Decorazioni festive');
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(ThemeController.decorationsKey), isFalse);

      await tearDownData(tester);
    });

    testWidgets('keeps the goals saved before they had a year', (tester) async {
      await setUpData(tester, prefs: {'main_player_id': 'me', 'goal_wins': 33});
      await pump(tester);

      expect(find.widgetWithText(TextField, '33'), findsOneWidget);

      await tearDownData(tester);
    });

    testWidgets('the foot is chosen with three buttons', (tester) async {
      await setUpData(tester);
      await pump(tester);

      expect(find.text('DESTRO'), findsOneWidget);
      await tester.tap(find.text('SINISTRO'));
      await tester.pump();
      await tester.tap(find.text('SALVA IMPOSTAZIONI'));
      await settle(tester);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('info_foot'), 'Sinistro');

      await tearDownData(tester);
    });

    testWidgets('the birth date opens a picker and can be cleared',
        (tester) async {
      await setUpData(tester,
          prefs: {'main_player_id': 'me', 'info_birth_date': '10 Agosto 1991'});
      await pump(tester);

      expect(find.text('10 Agosto 1991'), findsOneWidget);
      await tester.tap(find.text('10 Agosto 1991'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Cancella data'));
      await tester.pump();
      expect(find.text('Scegli una data'), findsOneWidget);

      await tearDownData(tester);
    });

    testWidgets('going back without changes just leaves', (tester) async {
      await setUpData(tester);
      await pump(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('open'), findsOneWidget);
      expect(find.text('MODIFICHE NON SALVATE'), findsNothing);

      await tearDownData(tester);
    });

    testWidgets('going back with unsaved changes asks first', (tester) async {
      await setUpData(tester);
      await pump(tester);

      await tester.enterText(
          find.widgetWithText(TextField, 'SQUADRA DEL CUORE'), 'Toro');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('MODIFICHE NON SALVATE'), findsOneWidget);

      await tester.tap(find.text('RESTA'));
      await tester.pumpAndSettle();
      expect(find.text('IMPOSTAZIONI'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('ESCI'));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('info_favorite_team'), isNull);

      await tearDownData(tester);
    });

    testWidgets('links to fields, backup and the OpenAI key', (tester) async {
      await setUpData(tester);
      await pump(tester);

      expect(find.text('Campi'), findsOneWidget);
      expect(find.text('Backup e ripristino'), findsOneWidget);
      expect(find.text('Chiave OpenAI'), findsOneWidget);

      await tester.tap(find.text('Backup e ripristino'));
      await tester.pumpAndSettle();
      expect(find.text('Backup & Ripristino'), findsOneWidget);

      await tearDownData(tester);
    });

    testWidgets('after a restore shows the new profile, not the old one',
        (tester) async {
      await setUpData(tester, prefs: {'info_favorite_team': 'Toro'});
      await pump(tester);
      Finder team(String name) => find.widgetWithText(TextField, name);
      Future<void> restoreWhileInBackup(String name) async {
        await tester.tap(find.text('Backup e ripristino'));
        await tester.pumpAndSettle();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('info_favorite_team', name);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      await restoreWhileInBackup('Samp');
      expect(team('Samp'), findsOneWidget);

      // Le modifiche non ancora salvate restano.
      await tester.enterText(team('Samp'), 'Genoa');
      await restoreWhileInBackup('Lecce');
      expect(team('Genoa'), findsOneWidget);

      await tearDownData(tester);
    });

    testWidgets('does not overflow on a narrow, scaled screen', (tester) async {
      await setUpData(tester,
          prefs: {'main_player_id': 'me', 'info_jersey_number': '10'});
      await pump(tester, size: const Size(320, 3400), textScale: 1.3);

      expect(tester.takeException(), isNull);
      expect(find.text('PAOLO'), findsOneWidget);

      await tearDownData(tester);
    });
  });
}
