import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/history_match.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/widgets/match_card.dart';
import 'package:calcetto_tracker/widgets/match_compact_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tempDir;
  late DataService dataService;

  setUpAll(() => initializeDateFormatting('it_IT'));

  MatchModel match(
    String id,
    DateTime date, {
    int scoreA = 0,
    int scoreB = 0,
    String field = 'f1',
    List<String> teamA = const ['me'],
    Map<String, double>? votes,
    Map<String, int>? goals,
  }) =>
      MatchModel(
        id: id,
        date: date,
        teamA: teamA,
        teamB: const ['rivale'],
        scoreA: scoreA,
        scoreB: scoreB,
        votes: votes,
        goals: goals,
        fieldLocation: field,
        mvp: '',
        hustlePlayer: '',
      );

  // Vinta e persa a marzo 2026 (con il giocatore principale), una del 2025
  // senza di lui su un altro campo.
  List<MatchModel> sample() => [
        match('won', DateTime(2026, 3, 20, 21),
            scoreA: 3,
            scoreB: 1,
            votes: {'me': 7.0, 'rivale': 6.0},
            goals: {'me': 2, 'rivale': 1}),
        match('lost', DateTime(2026, 3, 5, 21), scoreA: 1, scoreB: 4),
        match('absent', DateTime(2025, 11, 2, 20),
            scoreA: 2, scoreB: 2, field: 'f2', teamA: const ['altro']),
      ];

  // Hive fa I/O reale: va eseguito fuori dalla fake-async zone dei widget test.
  Future<void> setUpData(WidgetTester tester, List<MatchModel> matches,
          {String? mainPlayer = 'me', bool compact = false}) =>
      tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({
          if (mainPlayer != null) 'main_player_id': mainPlayer,
          if (compact) HistoryMatch.compactViewKey: true,
        });
        tempDir = Directory.systemTemp.createTempSync('history_match_test_');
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
        for (final (id, name) in [
          ('me', 'Paolo'),
          ('rivale', 'Rino'),
          ('altro', 'Aldo')
        ]) {
          await HiveBoxes.playersBox.put(
              id, PlayerModel(id: id, name: name, role: 'A', icon: 'person'));
        }
        await HiveBoxes.fieldsBox
            .put('f1', FieldModel(id: 'f1', name: 'Campo Uno', address: ''));
        await HiveBoxes.fieldsBox
            .put('f2', FieldModel(id: 'f2', name: 'Campo Due', address: ''));
        for (final m in matches) {
          await HiveBoxes.matchesBox.put(m.id, m);
        }
      });

  Future<void> tearDownData(WidgetTester tester) => tester.runAsync(() async {
        await Hive.deleteFromDisk();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 3000),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: dataService,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const HistoryMatch(),
        ),
      ),
    );
    // carica le preferenze (giocatore principale, vista)
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the styled empty state without matches', (tester) async {
    await setUpData(tester, []);
    await pump(tester);

    expect(find.text('STORICO PARTITE'), findsOneWidget);
    expect(find.text('NESSUNA PARTITA REGISTRATA'), findsOneWidget);

    await tearDownData(tester);
  });

  testWidgets('groups the matches by month with their count', (tester) async {
    await setUpData(tester, sample());
    await pump(tester);

    expect(find.text('MARZO 2026'), findsOneWidget);
    expect(find.text('2 partite'), findsOneWidget);
    expect(find.text('NOVEMBRE 2025'), findsOneWidget);
    expect(find.text('1 partita'), findsOneWidget);
    expect(find.text('3 partite'), findsOneWidget); // totale nei filtri
    expect(find.byType(MatchCard), findsNWidgets(3));
    final march = tester.getCenter(find.text('MARZO 2026')).dy;
    final november = tester.getCenter(find.text('NOVEMBRE 2025')).dy;
    expect(march < november, isTrue);

    await tearDownData(tester);
  });

  testWidgets('shows the result from the main player point of view',
      (tester) async {
    await setUpData(tester, sample());
    await pump(tester);

    expect(find.text('VITTORIA'), findsOneWidget);
    expect(find.text('SCONFITTA'), findsOneWidget);
    // partita senza il giocatore principale: resta l'esito per squadra
    expect(find.text('PAREGGIO'), findsOneWidget);
    expect(find.text('VITTORIA COLORATI'), findsNothing);

    await tearDownData(tester);
  });

  testWidgets('falls back to the team result without a main player',
      (tester) async {
    await setUpData(tester, sample(), mainPlayer: null);
    await pump(tester);

    expect(find.text('VITTORIA BIANCHI'), findsOneWidget);
    expect(find.text('VITTORIA COLORATI'), findsOneWidget);
    expect(find.text('SOLO LE MIE'), findsNothing);
    expect(find.text('VINTE'), findsNothing);

    await tearDownData(tester);
  });

  testWidgets('flags the matches without votes, with no scorers row',
      (tester) async {
    await setUpData(tester, sample());
    await pump(tester);

    expect(find.textContaining('⚽'), findsNothing);
    // "won" ha tutti i voti, le altre due no
    expect(find.text('VOTI MANCANTI'), findsNWidgets(2));

    await tearDownData(tester);
  });

  testWidgets('the outcome and "only mine" chips filter the list',
      (tester) async {
    await setUpData(tester, sample());
    await pump(tester);

    // la fila dei filtri scorre in orizzontale
    await tester.ensureVisible(find.text('PERSE'));
    await tester.tap(find.text('PERSE'));
    await tester.pumpAndSettle();
    expect(find.byType(MatchCard), findsOneWidget);
    expect(find.text('SCONFITTA'), findsOneWidget);
    expect(find.text('1 di 3 partite'), findsOneWidget);

    await tester.tap(find.text('PERSE'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('SOLO LE MIE'));
    await tester.tap(find.text('SOLO LE MIE'));
    await tester.pumpAndSettle();
    expect(find.byType(MatchCard), findsNWidgets(2));
    expect(find.text('NOVEMBRE 2025'), findsNothing);

    await tearDownData(tester);
  });

  testWidgets('the year and field menus filter the list', (tester) async {
    await setUpData(tester, sample());
    await pump(tester);

    await tester.tap(find.text('ANNO'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025').last);
    await tester.pumpAndSettle();
    expect(find.byType(MatchCard), findsOneWidget);
    expect(find.text('MARZO 2026'), findsNothing);

    // un filtro senza risultati propone di azzerare
    await tester.tap(find.text('CAMPO'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Campo Uno').last);
    await tester.pumpAndSettle();
    expect(find.text('NESSUN RISULTATO'), findsOneWidget);

    await tester.tap(find.text('AZZERA FILTRI'));
    await tester.pumpAndSettle();
    expect(find.byType(MatchCard), findsNWidgets(3));

    await tearDownData(tester);
  });

  testWidgets('the view toggle switches to compact rows and remembers it',
      (tester) async {
    await setUpData(tester, sample());
    await pump(tester);

    await tester.tap(find.byTooltip('Vista compatta'));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.byType(MatchCompactRow), findsNWidgets(3));
    expect(find.byType(MatchCard), findsNothing);
    expect(find.text('3 : 1'), findsOneWidget);
    expect(find.text('V'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
    expect(find.text('MARZO 2026'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(HistoryMatch.compactViewKey), isTrue);

    await tearDownData(tester);
  });

  testWidgets('opens in compact view when it was the last one used',
      (tester) async {
    await setUpData(tester, sample(), compact: true);
    await pump(tester);

    expect(find.byType(MatchCompactRow), findsNWidgets(3));
    expect(find.byTooltip('Vista estesa'), findsOneWidget);

    await tearDownData(tester);
  });

  testWidgets('deleting asks for confirmation in the app style',
      (tester) async {
    await setUpData(tester, sample());
    await pump(tester);

    await tester.tap(find.byTooltip('Elimina').first);
    await tester.pumpAndSettle();
    expect(find.text('ELIMINA PARTITA?'), findsOneWidget);

    await tester.tap(find.text('NO'));
    await tester.pumpAndSettle();
    expect(find.byType(MatchCard), findsNWidgets(3));

    await tearDownData(tester);
  });

  for (final compact in [false, true]) {
    testWidgets(
        'does not overflow on a narrow, scaled screen '
        '(${compact ? 'compact' : 'cards'})', (tester) async {
      await setUpData(tester, sample(), compact: compact);
      await pump(tester, size: const Size(320, 1600), textScale: 1.3);

      expect(tester.takeException(), isNull);
      expect(find.text('MARZO 2026'), findsOneWidget);

      await tearDownData(tester);
    });
  }
}
