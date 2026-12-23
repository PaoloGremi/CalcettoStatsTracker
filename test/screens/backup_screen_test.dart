import 'dart:convert';
import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/backup_screen.dart';
import 'package:calcetto_tracker/services/backup_csv.dart';
import 'package:calcetto_tracker/services/backup_import.dart';
import 'package:calcetto_tracker/services/csv_service.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

class FakeCsvService implements CsvService {
  FakeCsvService(this.files);

  /// Contenuto dei file "scelti"; null = selezione annullata.
  final Map<String, String>? files;
  bool failing = false;
  bool? exportResult = true;
  List<BackupKind>? exported;
  Rect? origin;
  BackupPlan? restored;

  @override
  Future<BackupPlan?> pickBackup() async {
    if (failing) throw const FileSystemException('illeggibile');
    final files = this.files;
    if (files == null) return null;
    return BackupImporter(photoExists: (_) => false).read([
      for (final e in files.entries) (name: e.key, bytes: utf8.encode(e.value)),
    ]);
  }

  @override
  Future<bool> export(List<BackupKind> kinds, {Rect? origin}) async {
    if (failing) throw Exception('MissingPluginException');
    exported = kinds;
    this.origin = origin;
    return exportResult!;
  }

  @override
  Future<void> restore(BackupPlan plan) async => restored = plan;

  @override
  Future<String> content(BackupKind kind) => throw UnimplementedError();
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('backup_screen_test_');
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
    await HiveBoxes.playersBox.put(
        'p1', PlayerModel(id: 'p1', name: 'Paolo', role: 'A', icon: 'star'));
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  var notified = 0;

  Future<void> pump(WidgetTester tester, FakeCsvService service,
      {Size size = const Size(400, 1600), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    notified = 0;
    final data = DataService()..addListener(() => notified++);
    await tester.pumpWidget(ChangeNotifierProvider<DataService>.value(
      value: data,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: BackupScreen(service: service),
      ),
    ));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  const players = 'id,name,role,icon\np1,Paolo,A,star\np2,Rino,D,star\n';

  testWidgets('mostra il riepilogo e importa solo dopo la conferma',
      (tester) async {
    final service = FakeCsvService({
      'players.csv': players,
      'matches.csv': 'id,date,fieldLocation,scoreA,scoreB,teamA,teamB\n'
          'm1,05/03/2026 21:30,,1,2,p1,p9\nm2,ieri,,1,2,p1,p2\n',
      'rubrica.csv': 'nome,telefono\nA,1\n',
    });
    await pump(tester, service);

    await tap(tester, 'Importa backup');
    expect(find.text('2 giocatori'), findsOneWidget);
    expect(find.text('1 da aggiungere, 1 da sovrascrivere'), findsOneWidget);
    expect(find.text('1 partita'), findsOneWidget);
    expect(find.text('· riga 3: data non valida "ieri"'), findsOneWidget);
    expect(find.text('Non è un file di backup di questa app'), findsOneWidget);
    expect(find.text('Un giocatore delle partite non c\'è'), findsOneWidget);

    await tap(tester, 'ANNULLA');
    expect(service.restored, isNull);
    expect(notified, 0);

    await tap(tester, 'Importa backup');
    await tap(tester, 'IMPORTA');
    expect(service.restored!.players, hasLength(2));
    expect(notified, 1);
    expect(find.text('Ripristino completato'), findsOneWidget);
  });

  testWidgets('senza nulla di valido si può solo chiudere', (tester) async {
    await pump(tester, FakeCsvService({'rubrica.csv': 'nome\nA\n'}));
    await tap(tester, 'Importa backup');
    expect(find.text('NIENTE DA IMPORTARE'), findsOneWidget);
    expect(find.text('IMPORTA'), findsNothing);
    await tap(tester, 'CHIUDI');
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('selezione annullata: non succede nulla', (tester) async {
    await pump(tester, FakeCsvService(null));
    await tap(tester, 'Importa backup');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('esporta tutto o un file, dalla card toccata', (tester) async {
    final service = FakeCsvService(null);
    await pump(tester, service);
    await tap(tester, 'Esporta tutto');
    expect(service.exported, BackupKind.values);
    expect(service.origin!.size.width, greaterThan(100));
    expect(find.text('7 file esportati'), findsOneWidget);

    await tap(tester, 'Esporta Campi');
    expect(service.exported, [BackupKind.fields]);
    expect(find.text('fields.csv esportato'), findsOneWidget);
  });

  testWidgets('condivisione annullata: nessun messaggio di riuscita',
      (tester) async {
    await pump(tester, FakeCsvService(null)..exportResult = false);
    await tap(tester, 'Esporta tutto');
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('gli errori sono in italiano e senza dettagli tecnici',
      (tester) async {
    await pump(tester, FakeCsvService(null)..failing = true);
    await tap(tester, 'Esporta tutto');
    expect(find.textContaining('Esportazione non riuscita'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    await tap(tester, 'Importa backup');
    expect(find.text('Non riesco a leggere i file scelti.'), findsOneWidget);
  });

  testWidgets('regge schermo stretto e testo grande', (tester) async {
    await pump(
        tester,
        FakeCsvService({
          'players.csv': players,
          'un-nome-di-file-davvero-molto-lungo-e-senza-spazi.csv': 'x\n',
        }),
        size: const Size(320, 600),
        textScale: 1.6);
    await tester.scrollUntilVisible(find.text('Importa backup'), 100);
    await tester.pumpAndSettle();
    await tap(tester, 'Importa backup');
    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
