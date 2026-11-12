import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/match_detail_screen.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// DataService che registra le eliminazioni senza scrivere su Hive: in un
/// widget test l'I/O reale non avanza dentro la zona simulata.
class _RecordingDataService extends DataService {
  final deleted = <String>[];

  @override
  Future<void> deleteMatch(String id) async {
    deleted.add(id);
    notifyListeners();
  }
}

void main() {
  late Directory tempDir;
  late _RecordingDataService dataService;

  setUpAll(() => initializeDateFormatting('it_IT'));

  // Bianchi (Paolo, Aldo) 3 - 1 Colorati (Rino, Bartolomeo). Aldo senza voto.
  MatchModel sample({Map<String, double>? votes}) => MatchModel(
        id: 'm1',
        date: DateTime(2026, 3, 20, 21),
        teamA: ['me', 'aldo'],
        teamB: ['rino', 'lungo'],
        scoreA: 3,
        scoreB: 1,
        votes: votes ?? {'me': 6.0, 'rino': 7.5, 'lungo': 5.0},
        comments: {'me': 'Solido'},
        goals: {'me': 1, 'aldo': 2, 'rino': 1},
        fieldLocation: 'f1',
        mvp: 'aldo',
        hustlePlayer: '',
      );

  // Hive fa I/O reale: va eseguito fuori dalla fake-async zone dei widget test.
  Future<void> setUpData(WidgetTester tester, MatchModel match,
          {String? mainPlayer = 'me'}) =>
      tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({
          if (mainPlayer != null) 'main_player_id': mainPlayer,
        });
        tempDir = Directory.systemTemp.createTempSync('match_detail_test_');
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
        dataService = _RecordingDataService();
        for (final (id, name, role) in [
          ('me', 'Paolo', 'A'),
          ('aldo', 'Aldo', 'D'),
          ('rino', 'Rino', 'P'),
          ('lungo', 'Bartolomeo Massimiliano Della Rovere', 'C'),
        ]) {
          await HiveBoxes.playersBox.put(
              id, PlayerModel(id: id, name: name, role: role, icon: 'person'));
        }
        await HiveBoxes.fieldsBox
            .put('f1', FieldModel(id: 'f1', name: 'Campo Uno', address: ''));
        await HiveBoxes.matchesBox.put(match.id, match);
      });

  Future<void> tearDownData(WidgetTester tester) => tester.runAsync(() async {
        await Hive.deleteFromDisk();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

  Future<void> settle(WidgetTester tester) async {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  Future<void> pump(
    WidgetTester tester,
    MatchModel match, {
    Size size = const Size(400, 1600),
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
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => MatchDetailScreen(match: match)),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester); // carica il giocatore principale
  }

  testWidgets('shows the field, the date and the team labels', (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    expect(find.text('CAMPO UNO'), findsOneWidget);
    expect(find.textContaining('20 MARZO 2026'), findsOneWidget);
    expect(find.text('BIANCHI'), findsOneWidget);
    expect(find.text('COLORATI'), findsOneWidget);
    final bianchi = tester.getCenter(find.text('BIANCHI')).dx;
    final colorati = tester.getCenter(find.text('COLORATI')).dx;
    expect(bianchi < colorati, isTrue);

    await tearDownData(tester);
  });

  testWidgets('shows the result from the main player point of view',
      (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    expect(find.text('VITTORIA'), findsOneWidget);
    expect(find.text('VITTORIA BIANCHI'), findsNothing);

    await tearDownData(tester);
  });

  testWidgets('falls back to the team result without a main player',
      (tester) async {
    final match = sample();
    await setUpData(tester, match, mainPlayer: null);
    await pump(tester, match);

    expect(find.text('VITTORIA BIANCHI'), findsOneWidget);

    await tearDownData(tester);
  });

  testWidgets('lists the scorers of each team on one line, on its own side',
      (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    // dal più prolifico, a sinistra del marcatore dei Colorati
    final bianchi = tester.getCenter(find.text('Aldo ×2 · Paolo'));
    final colorati = tester.getCenter(find.text('Rino'));
    expect(bianchi.dx < colorati.dx, isTrue);
    expect(bianchi.dy, colorati.dy);

    await tearDownData(tester);
  });

  testWidgets('orders each team by vote and shows the team average',
      (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    // Bianchi: Paolo (6.0) prima di Aldo (senza voto, trattino)
    expect(
        tester.getCenter(find.text('PAOLO')).dy <
            tester.getCenter(find.text('ALDO')).dy,
        isTrue);
    expect(find.text('—'), findsOneWidget);
    // Colorati: Rino (7.5) prima di Bartolomeo (5.0); media 6.25 → 6.3
    expect(
        tester.getCenter(find.text('RINO')).dy <
            tester.getCenter(find.textContaining('BARTOLOMEO')).dy,
        isTrue);
    expect(find.text('6.0'), findsNWidgets(2)); // voto di Paolo + media
    expect(find.text('6.3'), findsOneWidget);

    await tearDownData(tester);
  });

  testWidgets('shows a comment in its own block under the player',
      (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    final comment = find.text('Solido');
    expect(comment, findsOneWidget);
    expect(find.byIcon(Icons.format_quote_rounded), findsOneWidget);
    // sotto la riga del giocatore (nome e voto), non accanto al nome
    final name = tester.getRect(find.text('PAOLO'));
    expect(tester.getRect(comment).top > name.bottom, isTrue);
    expect(
        tester.getRect(comment).top >
            tester.getRect(find.text('6.0').first).bottom,
        isTrue);

    await tearDownData(tester);
  });

  testWidgets('flags missing votes and hides the banner once complete',
      (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    expect(find.text('Mancano dei voti per questa partita'), findsOneWidget);
    expect(find.text('VOTA'), findsOneWidget);

    // i voti salvano una nuova istanza: il dettaglio deve aggiornarsi
    await tester.runAsync(() => dataService.updateMatch(
        sample(votes: {'me': 6.0, 'aldo': 8.0, 'rino': 7.5, 'lungo': 5.0})));
    await tester.pumpAndSettle();

    expect(find.text('Mancano dei voti per questa partita'), findsNothing);
    expect(find.text('8.0'), findsOneWidget);
    expect(
        tester.getCenter(find.text('ALDO')).dy <
            tester.getCenter(find.text('PAOLO')).dy,
        isTrue);

    await tearDownData(tester);
  });

  testWidgets('shows the edit and delete buttons, with no overflow menu',
      (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    expect(find.byTooltip('Modifica'), findsOneWidget);
    expect(find.byTooltip('Elimina'), findsOneWidget);
    expect(find.byIcon(Icons.edit_rounded), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
    expect(find.text('VOTI E GOL'), findsNothing);
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);

    await tearDownData(tester);
  });

  testWidgets('the delete button deletes the match and goes back',
      (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match);

    await tester.tap(find.byTooltip('Elimina'));
    await tester.pumpAndSettle();
    expect(find.text('ELIMINA PARTITA?'), findsOneWidget);

    await tester.tap(find.text('ELIMINA'));
    await tester.pumpAndSettle();

    expect(dataService.deleted, ['m1']);
    expect(find.text('open'), findsOneWidget);
    expect(find.text('DETTAGLIO PARTITA'), findsNothing);

    await tearDownData(tester);
  });

  testWidgets('does not overflow on a narrow, scaled screen', (tester) async {
    final match = sample();
    await setUpData(tester, match);
    await pump(tester, match, size: const Size(320, 2400), textScale: 1.3);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('BARTOLOMEO'), findsOneWidget);

    await tearDownData(tester);
  });
}
