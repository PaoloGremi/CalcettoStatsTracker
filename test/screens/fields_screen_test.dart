import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/edit_match_screen.dart';
import 'package:calcetto_tracker/screens/fields_screen.dart';
import 'package:calcetto_tracker/screens/history_match.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/widgets/field_form_dialog.dart';
import 'package:calcetto_tracker/widgets/match_card.dart';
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

  MatchModel match(String id, DateTime date, int a, int b, String field) =>
      MatchModel(
        id: id,
        date: date,
        teamA: const ['me'],
        teamB: const ['rivale'],
        scoreA: a,
        scoreB: b,
        fieldLocation: field,
        mvp: '',
        hustlePlayer: '',
      );

  // f2 usato due volte, f1 una, f3 mai.
  Future<void> setUpData(WidgetTester tester,
          {int extraFields = 0, String? imagePath}) =>
      tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({'main_player_id': 'me'});
        tempDir = Directory.systemTemp.createTempSync('fields_screen_test_');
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
        for (final (id, name) in [('me', 'Paolo'), ('rivale', 'Rino')]) {
          await HiveBoxes.playersBox.put(
              id, PlayerModel(id: id, name: name, role: 'A', icon: 'person'));
        }
        for (final f in [
          FieldModel(id: 'f1', name: 'Alfa', address: 'Via Roma 1'),
          FieldModel(id: 'f2', name: 'Beta', address: ''),
          FieldModel(id: 'f3', name: 'Gamma', address: ''),
          for (var i = 0; i < extraFields; i++)
            FieldModel(id: 'x$i', name: 'Extra $i', address: ''),
        ]) {
          await HiveBoxes.fieldsBox.put(f.id, f);
        }
        for (final m in [
          match('m1', DateTime(2026, 3, 20, 21), 3, 1, 'f2'),
          match('m2', DateTime(2026, 3, 5, 21), 1, 4, 'f2'),
          match('m3', DateTime(2026, 2, 1, 21), 2, 2, 'f1'),
        ]) {
          await HiveBoxes.matchesBox.put(m.id, m);
        }
      });

  Future<void> tearDownData(WidgetTester tester) => tester.runAsync(() async {
        await Hive.deleteFromDisk();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

  Future<void> pump(WidgetTester tester,
      {Widget page = const FieldsScreen(),
      Size size = const Size(400, 2000),
      double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<DataService>.value(
      value: dataService,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: page,
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// Tocca e lascia passare tempo reale: ciò che il tocco avvia può scrivere
  /// su Hive, che nella fake-async zone non finirebbe mai.
  Future<void> tapReal(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, int card, String action) async {
    await tapReal(tester, find.byTooltip('Azioni').at(card));
    await tapReal(tester, find.text(action));
  }

  testWidgets('mostra totali, uso e bilancio, dal campo più usato',
      (tester) async {
    await setUpData(tester);
    await pump(tester);

    expect(find.text('3 campi · 3 partite'), findsOneWidget);
    expect(find.textContaining('2 partite · ultima'), findsOneWidget);
    expect(find.textContaining('1 partita · ultima'), findsOneWidget);
    expect(find.text('Ancora nessuna partita'), findsOneWidget);
    expect(find.text('1 VINTA'), findsOneWidget);
    expect(find.text('1 PERSA'), findsOneWidget);
    expect(find.text('Via Roma 1'), findsOneWidget);
    final y = [
      for (final n in ['BETA', 'ALFA', 'GAMMA'])
        tester.getTopLeft(find.text(n)).dy
    ];
    expect(y[0] < y[1] && y[1] < y[2], isTrue);
    expect(find.text('Cerca campo...'), findsNothing);
    await tearDownData(tester);
  });

  testWidgets('la ricerca compare con più di 5 campi', (tester) async {
    await setUpData(tester, extraFields: 3);
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'roma');
    await tester.pumpAndSettle();
    expect(find.text('ALFA'), findsOneWidget);
    expect(find.text('BETA'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('NESSUN RISULTATO'), findsOneWidget);
    await tearDownData(tester);
  });

  testWidgets('il tocco apre lo Storico filtrato su quel campo',
      (tester) async {
    await setUpData(tester);
    await pump(tester);

    await tester.tap(find.text('GAMMA'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryMatch), findsNothing);

    await tester.tap(find.text('BETA'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryMatch), findsOneWidget);
    expect(find.byType(MatchCard), findsNWidgets(2));
    await tearDownData(tester);
  });

  testWidgets('senza nome il dialog lo chiede, poi aggiunge il campo',
      (tester) async {
    await setUpData(tester);
    await pump(tester);

    await tapReal(tester, find.byTooltip('Nuovo campo'));
    await tester.tap(find.text('AGGIUNGI'));
    await tester.pumpAndSettle();
    expect(find.text('Scrivi il nome del campo'), findsOneWidget);
    expect(HiveBoxes.fieldsBox.length, 3);

    await tester.enterText(find.byKey(const Key('field_name')), ' Delta ');
    await tester.pumpAndSettle();
    expect(find.text('Scrivi il nome del campo'), findsNothing);
    await tapReal(tester, find.text('AGGIUNGI'));
    expect(find.byType(FieldFormDialog), findsNothing);
    expect(HiveBoxes.fieldsBox.values.map((f) => f.name), contains('Delta'));
    expect(find.text('DELTA'), findsOneWidget);
    await tearDownData(tester);
  });

  testWidgets('modifica parte dai dati del campo', (tester) async {
    await setUpData(tester);
    await pump(tester);

    await openMenu(tester, 1, 'Modifica');
    expect(find.widgetWithText(TextFormField, 'Alfa'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('field_name')), 'Alfa Nuovo');
    await tapReal(tester, find.text('SALVA'));

    final f = HiveBoxes.fieldsBox.get('f1')!;
    expect((f.name, f.address), ('Alfa Nuovo', 'Via Roma 1'));
    expect(find.text('ALFA NUOVO'), findsOneWidget);
    await tearDownData(tester);
  });

  testWidgets('eliminando avvisa e le partite conservano il nome',
      (tester) async {
    await setUpData(tester);
    final photo = File('${tempDir.path}/beta.png');
    await tester.runAsync(() async {
      HiveBoxes.fieldsBox.get('f2')!.imagePath = photo.path;
    });
    await pump(tester);
    photo.writeAsBytesSync([0]);

    await openMenu(tester, 0, 'Elimina');
    expect(find.textContaining('è usato in 2 partite'), findsOneWidget);
    await tester.tap(find.text('NO'));
    await tester.pumpAndSettle();
    expect(HiveBoxes.fieldsBox.containsKey('f2'), isTrue);

    await openMenu(tester, 0, 'Elimina');
    await tapReal(tester, find.text('ELIMINA'));
    expect(HiveBoxes.fieldsBox.containsKey('f2'), isFalse);
    expect(HiveBoxes.matchesBox.get('m1')!.fieldLocation, 'Beta');
    expect(HiveBoxes.matchesBox.get('m2')!.fieldLocation, 'Beta');
    expect(HiveBoxes.matchesBox.get('m3')!.fieldLocation, 'f1');
    expect(photo.existsSync(), isFalse);
    expect(find.text('2 campi · 1 partita'), findsOneWidget);
    await tearDownData(tester);
  });

  testWidgets('modificando la partita il nome del campo eliminato resta',
      (tester) async {
    await setUpData(tester);
    await tester.runAsync(() => dataService.deleteField('f2'));
    final before = HiveBoxes.matchesBox.get('m1')!;
    await pump(tester,
        page: EditMatchScreen(match: before), size: const Size(500, 4000));
    expect(find.text('Beta'), findsOneWidget);

    await tapReal(tester, find.textContaining('SALVA').last);
    final saved = HiveBoxes.matchesBox.get('m1')!;
    expect(saved, isNot(same(before)));
    expect(saved.fieldLocation, 'Beta');
    await tearDownData(tester);
  });

  testWidgets('regge schermo stretto e testo grande', (tester) async {
    await setUpData(tester, extraFields: 3);
    await pump(tester, size: const Size(320, 640), textScale: 1.6);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Nuovo campo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tearDownData(tester);
  });
}
