import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/edit_match_screen.dart';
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

/// Ciò che le schermate di una partita lasciano o non lasciano salvare.
void main() {
  late Directory tempDir;
  late DataService data;

  setUpAll(() => initializeDateFormatting('it_IT', null));

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('match_form_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(PlayerModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(MatchModelAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(FieldModelAdapter());
    HiveBoxes.playersBox = await Hive.openBox<PlayerModel>('playersBox');
    HiveBoxes.matchesBox = await Hive.openBox<MatchModel>('matchesBox');
    HiveBoxes.fieldsBox = await Hive.openBox<FieldModel>('fieldsBox');
    for (final id in ['ada', 'bea', 'ciro', 'dino']) {
      await HiveBoxes.playersBox.put(
          id,
          PlayerModel(
              id: id, name: id.toUpperCase(), role: 'C', icon: 'person'));
    }
    data = DataService();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  /// Ada e Ciro contro Bea e Dino, 3-1, tutti i gol assegnati.
  Future<MatchModel> stored(
    WidgetTester tester, {
    String mvp = '',
    int scoreA = 3,
    int scoreB = 1,
    DateTime? date,
  }) async {
    final match = MatchModel(
      id: 'm',
      date: date ?? DateTime(2026, 4, 2, 20, 30),
      teamA: ['ada', 'ciro'],
      teamB: ['bea', 'dino'],
      scoreA: scoreA,
      scoreB: scoreB,
      votes: {'ada': 7, 'ciro': 9},
      comments: {'ciro': 'bravo'},
      goals: {'ada': 1, 'ciro': 2, 'bea': 1},
      fieldLocation: '',
      mvp: mvp,
      hustlePlayer: '',
    );
    await tester.runAsync(() => data.addMatch(match));
    return match;
  }

  Future<void> open(WidgetTester tester, Widget page,
      {Size size = const Size(600, 3000), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<DataService>.value(
      value: data,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => page)),
            child: const Text('apri'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
  }

  // Ciò che il tocco avvia può scrivere su Hive: serve tempo reale.
  Future<void> tapReal(WidgetTester tester, String text) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(text));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pumpAndSettle();
  }

  void toggle(WidgetTester tester, int team, String id, bool on) => tester
      .widgetList<TeamSelector>(find.byType(TeamSelector))
      .elementAt(team)
      .onToggle(id, on);

  void setDate(WidgetTester tester, DateTime date) => tester
      .widget<MatchDateField>(find.byType(MatchDateField))
      .onChanged(date);

  Future<void> score(WidgetTester tester, String a, String b) async {
    await tester.enterText(find.byKey(const Key('score_a_field')), a);
    await tester.enterText(find.byKey(const Key('score_b_field')), b);
    await tester.pump();
  }

  MatchModel saved([String id = 'm']) => HiveBoxes.matchesBox.get(id)!;

  const question = 'È tutto giusto?';
  const saveNew = 'SALVA E VOTA GIOCATORI';
  const saveOnly = 'SALVA SENZA REVOTARE';
  const saveAndVote = 'SALVA E RIVOTA GIOCATORI';
  const saveVotes = 'SALVA VOTI, GOL E COMMENTI';

  group('new match', () {
    Future<void> openWithTeams(WidgetTester tester) async {
      await open(tester, const NewMatchScreen());
      toggle(tester, 0, 'ada', true);
      toggle(tester, 1, 'bea', true);
      await tester.pump();
    }

    testWidgets('date and score are required', (tester) async {
      await openWithTeams(tester);
      expect(find.text('Scrivi i gol'), findsNothing);

      await tapReal(tester, saveNew);
      expect(HiveBoxes.matchesBox.isEmpty, isTrue);
      expect(find.text('Scegli data e ora della partita'), findsOneWidget);
      expect(find.text('Scrivi i gol'), findsNWidgets(2));

      setDate(tester, DateTime(2026, 4, 2, 20, 30));
      await score(tester, '2', '0');
      expect(find.text('Scegli data e ora della partita'), findsNothing);
      expect(find.text('Scrivi i gol'), findsNothing);

      await tapReal(tester, saveNew);
      final m = HiveBoxes.matchesBox.values.single;
      expect(
          (m.scoreA, m.scoreB, m.date), (2, 0, DateTime(2026, 4, 2, 20, 30)));
      expect(find.byType(VoteScreen), findsOneWidget);
    });

    testWidgets('a future date is refused at once', (tester) async {
      await openWithTeams(tester);
      setDate(tester, DateTime.now().add(const Duration(days: 1)));
      await score(tester, '2', '0');
      expect(find.text('La partita non può essere nel futuro'), findsOneWidget);
      await tapReal(tester, saveNew);
      expect(HiveBoxes.matchesBox.isEmpty, isTrue);
    });

    testWidgets('the score takes digits only', (tester) async {
      await openWithTeams(tester);
      await score(tester, '-3', '12a');
      String text(String key) =>
          tester.widget<TextField>(find.byKey(Key(key))).controller!.text;
      expect((text('score_a_field'), text('score_b_field')), ('3', '12'));
    });

    testWidgets('all the doubts are in one question', (tester) async {
      await stored(tester);
      await openWithTeams(tester);
      toggle(tester, 0, 'ciro', true);
      setDate(tester, DateTime(2026, 4, 2, 21, 30));
      await score(tester, '40', '1');

      await tapReal(tester, saveNew);
      expect(find.text(question), findsOneWidget);
      expect(find.textContaining('2 contro 1'), findsOneWidget);
      expect(find.textContaining('40 gol'), findsOneWidget);
      expect(find.textContaining('già una partita vicina'), findsOneWidget);

      await tapReal(tester, 'Correggi');
      expect(HiveBoxes.matchesBox.length, 1);
      expect(find.byType(NewMatchScreen), findsOneWidget);

      await tapReal(tester, saveNew);
      await tapReal(tester, 'Salva comunque');
      expect(HiveBoxes.matchesBox.length, 2);
      expect(find.byType(VoteScreen), findsOneWidget);
    });
  });

  group('editing', () {
    testWidgets('a player taken out leaves no goals, vote or comment',
        (tester) async {
      final match = await stored(tester);
      expect(HiveBoxes.playersBox.get('ciro')!.totalGoals, 2);
      await open(tester, EditMatchScreen(match: match));
      toggle(tester, 0, 'ciro', false);
      await tester.pump();
      await tapReal(tester, saveOnly);
      expect(
          find.textContaining('2 gol su 4 non sono assegnati'), findsOneWidget);
      await tapReal(tester, 'Salva comunque');

      expect(saved().goals, {'ada': 1, 'bea': 1});
      expect(saved().votes, {'ada': 7.0});
      expect(saved().comments, isEmpty);
      expect(HiveBoxes.playersBox.get('ciro')!.totalGoals, 0);
    });

    testWidgets('an award written as text survives, and can be changed',
        (tester) async {
      final match = await stored(tester, mvp: 'Alessandro');
      await open(tester, EditMatchScreen(match: match));
      expect(find.text('Alessandro (non in rosa)'), findsOneWidget);
      await tapReal(tester, saveOnly);
      expect(find.text(question), findsNothing);
      expect(saved().mvp, 'Alessandro');

      await open(tester, EditMatchScreen(match: saved()));
      tester
          .widgetList<AwardDropdown>(find.byType(AwardDropdown))
          .first
          .onChanged('ada');
      await tester.pump();
      await tapReal(tester, saveOnly);
      expect(saved().mvp, 'ada');
    });

    testWidgets('an old odd match is saved without questions if untouched',
        (tester) async {
      final match = await stored(tester,
          scoreA: 45, date: DateTime.now().add(const Duration(days: 3)));
      await open(tester, EditMatchScreen(match: match));
      await tapReal(tester, saveOnly);
      expect(find.byType(EditMatchScreen), findsNothing);
      expect(find.text(question), findsNothing);
    });

    testWidgets('the calendar opens also for an old future date, up to today',
        (tester) async {
      final match = await stored(tester,
          date: DateTime.now().add(const Duration(days: 400)));
      await open(tester, EditMatchScreen(match: match));
      await tester.tap(find.byType(MatchDateField));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final picker =
          tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
      expect(picker.lastDate, DateUtils.dateOnly(DateTime.now()));
    });

    testWidgets('an empty score is refused', (tester) async {
      final match = await stored(tester);
      await open(tester, EditMatchScreen(match: match));
      await score(tester, '', '1');
      await tapReal(tester, saveOnly);
      expect(find.text('Scrivi i gol'), findsOneWidget);
      expect(saved().scoreA, 3);
    });

    testWidgets('a result below the goals must be fixed, here or voting',
        (tester) async {
      final match = await stored(tester);
      await open(tester, EditMatchScreen(match: match));
      await score(tester, '1', '1');
      await tapReal(tester, saveOnly);
      expect(find.textContaining('2 gol in più'), findsOneWidget);
      expect(saved().scoreA, 3);

      await tapReal(tester, saveAndVote);
      expect(find.byType(VoteScreen), findsOneWidget);
      expect(saved().scoreA, 3, reason: 'si salva solo a gol sistemati');
      expect(find.text('2 di troppo'), findsOneWidget);
      expect(find.text('TOGLI 2 GOL: IL RISULTATO NE HA 2'), findsOneWidget);

      // Uscendo dai voti si torna alla modifica, con ciò che si era scritto.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(EditMatchScreen), findsOneWidget);
      expect(saved().scoreA, 3);

      await tapReal(tester, saveAndVote);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byIcon(Icons.remove_rounded).at(1)); // Ciro
        await tester.pump();
      }
      await tapReal(tester, saveVotes);
      expect(find.byType(EditMatchScreen), findsNothing);
      expect((saved().scoreA, saved().scoreB), (1, 1));
      expect(saved().goals['ciro'], 0);
      expect(HiveBoxes.playersBox.get('ciro')!.totalGoals, 0);
    });
  });

  group('votes', () {
    testWidgets('typing goals over the result only lets them go down',
        (tester) async {
      final match = await stored(tester, scoreA: 1);
      await open(tester, VoteScreen(match: match));
      final ciro = find.byWidgetPredicate(
          (w) => w is TextField && w.controller?.text == '2');
      await tester.enterText(ciro, '9');
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('2 di troppo'), findsOneWidget);
    });

    testWidgets('who is not voted stays without a vote', (tester) async {
      final match = await stored(tester);
      await open(tester, VoteScreen(match: match));
      expect(find.text('—'), findsNWidgets(2)); // Bea e Dino

      // Un tocco esatto sul 5, dove il cursore è già.
      await tester.tap(find.byType(Slider).at(2));
      await tester.pumpAndSettle();
      expect(find.text('—'), findsOneWidget);

      await tester.tap(find.text('7.0'));
      await tester.pumpAndSettle();
      expect(find.text('—'), findsNWidgets(2));

      await tapReal(tester, saveVotes);
      expect(find.text(question), findsNothing);
      expect(saved().votes.keys, unorderedEquals(['ciro', 'bea']));
    });

    testWidgets('a match voted for the first time asks about missing goals',
        (tester) async {
      final match = MatchModel(
          id: 'm',
          date: DateTime(2026, 4, 2),
          teamA: ['ada'],
          teamB: ['bea'],
          scoreA: 2,
          fieldLocation: '',
          mvp: '',
          hustlePlayer: '');
      await tester.runAsync(() => data.addMatch(match));
      await open(tester, VoteScreen(match: match));
      await tapReal(tester, saveVotes);
      expect(
          find.textContaining('2 gol su 2 non sono assegnati'), findsOneWidget);
      await tapReal(tester, 'Correggi');
      expect(find.byType(VoteScreen), findsOneWidget);
    });
  });

  for (final page in ['nuova', 'modifica', 'voti']) {
    testWidgets('$page: errors fit at 320 px with text scale 1.3',
        (tester) async {
      final match = await stored(tester, mvp: 'Roberto e Alessandro');
      final over = MatchModel(
          id: 'm',
          date: match.date,
          teamA: match.teamA,
          teamB: match.teamB,
          goals: match.goals,
          fieldLocation: '',
          mvp: '',
          hustlePlayer: '');
      await open(
          tester,
          switch (page) {
            'nuova' => const NewMatchScreen(),
            'modifica' => EditMatchScreen(match: match),
            _ => VoteScreen(match: over),
          },
          size: const Size(320, 2600),
          textScale: 1.3);
      if (page == 'nuova') {
        toggle(tester, 0, 'ada', true);
        toggle(tester, 1, 'bea', true);
        await tester.pump();
        await tapReal(tester, saveNew);
      } else if (page == 'modifica') {
        await score(tester, '1', '1');
        await tapReal(tester, saveOnly);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
