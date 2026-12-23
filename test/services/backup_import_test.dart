import 'dart:convert';
import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/features/trainings/data/models/training_model.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/services/backup_csv.dart';
import 'package:calcetto_tracker/services/backup_import.dart';
import 'package:calcetto_tracker/services/csv_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Esporta con il servizio vero, poi rilegge con l'importatore vero.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  final service = CsvService();
  final photos = <String>{};
  final importer = BackupImporter(photoExists: photos.contains);

  Map<String, Object?> snapshot() => {
        for (final p in HiveBoxes.playersBox.values)
          'giocatore ${p.id}': [
            p.name, p.role, p.icon, p.imagePath, p.mvpCount, p.hustleCount,
            p.bestGoalCount, p.totalGoals, //
          ],
        for (final f in HiveBoxes.fieldsBox.values)
          'campo ${f.id}': [f.name, f.address, f.imagePath],
        for (final m in HiveBoxes.matchesBox.values)
          'partita ${m.id}': [
            m.date,
            m.teamA,
            m.teamB,
            m.scoreA,
            m.scoreB,
            m.votes,
            m.comments,
            m.fieldLocation,
            m.mvp,
            m.hustlePlayer,
            m.bestGoalPlayer,
            m.goals,
          ],
        for (final t in HiveBoxes.trainingsBox.values)
          'allenamento ${t.id}': [
            t.date, t.type, t.durationMinutes, t.distanceKm, t.runSeconds,
            t.categories, t.notes, t.kmPaces, t.effort, //
          ],
      };

  Future<void> clear() async {
    await HiveBoxes.playersBox.clear();
    await HiveBoxes.fieldsBox.clear();
    await HiveBoxes.matchesBox.clear();
    await HiveBoxes.trainingsBox.clear();
  }

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('backup_import_test_');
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
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(TrainingModelAdapter());
    }
    await HiveBoxes.init();
    SharedPreferences.setMockInitialValues({
      'main_player_id': 'p1',
      'info_birth_date': '10 Agosto 1991',
      'info_foot': 'Destro',
      'goal_wins': 30, // salvato prima che la chiave avesse l'anno
      'goal_2026_matches': 60,
      'goal_2027_goals': 50,
      'openai_api_key': 'segreta',
      'theme_light': true,
    });
    photos.clear();

    for (final p in [
      PlayerModel(
          id: 'p1',
          name: 'Nicolò "Il Muro", D\'Àmico',
          role: 'D',
          icon: 'shield',
          mvpCount: 1,
          totalGoals: 2),
      PlayerModel(
          id: 'p2',
          name: 'Élodie 😀',
          role: 'A',
          icon: 'star',
          hustleCount: 1,
          bestGoalCount: 1,
          totalGoals: 1),
      PlayerModel(id: 'p3', name: '007', role: 'P', icon: 'person'),
    ]) {
      await HiveBoxes.playersBox.put(p.id, p);
    }
    await HiveBoxes.fieldsBox.put(
        'f1',
        FieldModel(
            id: 'f1', name: 'Campo, "Nord"', address: 'Via Roma 1, Milano'));
    await HiveBoxes.matchesBox.put(
        'm1',
        MatchModel(
          id: 'm1',
          date: DateTime(2026, 3, 5, 21, 30),
          teamA: ['p1', 'p3'],
          teamB: ['p2'],
          scoreA: 2,
          scoreB: 1,
          votes: {'p1': 7.5, 'p2': 6.0},
          comments: {'p1': 'Grande,\n"muro"; ok\nriga 3'},
          fieldLocation: 'f1',
          mvp: 'p1',
          hustlePlayer: 'p2',
          bestGoalPlayer: 'p2',
          goals: {'p1': 2, 'p2': 1},
        ));
    await HiveBoxes.matchesBox.put(
        'm2',
        MatchModel(
          id: 'm2',
          date: DateTime(2026, 3, 12, 21),
          teamA: ['p1'],
          teamB: ['p2'],
          scoreA: 0,
          scoreB: 0,
          fieldLocation: '',
          mvp: '',
          hustlePlayer: '',
        ));
    await HiveBoxes.trainingsBox.put(
        't1',
        TrainingModel(
          id: 't1',
          date: DateTime(2026, 3, 6),
          type: 'running',
          distanceKm: 2.5,
          runSeconds: 760,
          categories: [],
          notes: 'fatica, "tanta"\nma ok',
          kmPaces: [300, 310, 150],
          effort: 7,
        ));
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<BackupSource> file(BackupKind kind, [String? name]) async => (
        name: name ?? kind.fileName,
        bytes: utf8.encode(await service.content(kind)),
      );
  BackupSource text(String content, [String name = 'x.csv']) =>
      (name: name, bytes: utf8.encode(content));

  test('un giro completo su un\'app vuota riporta tutto, in qualunque ordine',
      () async {
    final before = snapshot();
    final files = [
      for (final k in BackupKind.values.reversed) await file(k),
    ];
    await clear();
    SharedPreferences.setMockInitialValues({});

    final plan = importer.read(files);
    expect([for (final f in plan.files) ...f.problems], isEmpty);
    expect(plan.missingPlayers, 0);
    await importer.apply(plan);

    expect(snapshot(), before);
    final prefs = await SharedPreferences.getInstance();
    expect({
      for (final k in prefs.getKeys()) k: prefs.get(k)
    }, {
      'main_player_id': 'p1',
      'info_birth_date': '10 Agosto 1991',
      'info_foot': 'Destro',
      'goal_2026_wins': 30,
      'goal_2026_matches': 60,
      'goal_2027_goals': 50,
    });
  });

  test('nel profilo esportato non c\'è mai la chiave OpenAI', () async {
    final content = await service.content(BackupKind.settings);
    expect(content, isNot(contains('segreta')));
    expect(content, isNot(contains('openai')));
  });

  test('leggere i file non scrive nulla', () async {
    final files = [for (final k in BackupKind.values) await file(k)];
    await clear();
    importer.read(files);
    expect(snapshot(), isEmpty);
  });

  test('i premi si ricalcolano anche se i giocatori arrivano dopo le partite',
      () async {
    final before = snapshot();
    final matches = await file(BackupKind.matches);
    final votes = await file(BackupKind.votes);
    final players = await file(BackupKind.players);
    await HiveBoxes.playersBox.clear();
    await HiveBoxes.matchesBox.clear();

    final first = importer.read([matches, votes]);
    expect(first.missingPlayers, 3);
    await importer.apply(first);
    await importer.apply(importer.read([players]));
    expect(snapshot(), before);
  });

  test('conta un file per ciò che contiene, non per il nome', () async {
    // Il file dei voti chiamato come quello delle partite.
    final before = snapshot();
    final plan = importer.read([await file(BackupKind.votes, 'matches.csv')]);
    expect(plan.matches, isEmpty);
    expect(plan.files.single.kind, BackupKind.votes);
    expect(plan.files.single.count, 2);
    await importer.apply(plan);
    expect(snapshot(), before);
  });

  test('rifiuta file estranei, doppi e le statistiche', () async {
    final plan = importer.read([
      text('nome,cognome\nA,B\n', 'rubrica.csv'),
      text('', 'vuoto.csv'),
      await file(BackupKind.fields),
      await file(BackupKind.fields, 'fields (1).csv'),
      await file(BackupKind.stats),
    ]);
    expect([for (final f in plan.files) f.rejected != null],
        [true, true, false, true, true]);
    expect(plan.fields, hasLength(1));
  });

  test('salta e segnala le righe non valide, senza inventare dati', () {
    const header = 'id,date,fieldLocation,scoreA,scoreB,teamA,teamB\n';
    final plan = importer.read([
      text('${header}a,2026-03-05 21:30,,1,2,p1,p2\n'
          'b,05/03/26 21:30,,1,2,p1,p2\n'
          'c,05/03/2026 21:30,,x,2,p1,p2\n'
          'd,05/03/2026 21:30,,1\n'
          '\n'
          'e,05/03/2026 21:30,,1,2,p1,p2\n'),
      text('matchId,matchDate,playerId,playerName,vote,comment\n'
          'e,,p1,,07-mag,\n'
          'e,,p9,,7,\n'
          'boh,,p1,,7,\n'
          'e,,p2,,"7,5",\n'),
    ]);
    expect(plan.matches.keys, ['e']);
    expect(plan.files[0].problems, [
      'riga 2: data non valida "2026-03-05 21:30"',
      'riga 3: data non valida "05/03/26 21:30"',
      'riga 4: risultato non valido',
      'riga 5: dati mancanti',
    ]);
    expect(plan.votes.single.vote, 7.5);
    expect(plan.files[1].problems, hasLength(3));
  });

  test('i backup più vecchi non cancellano ciò che non contengono', () async {
    await importer.apply(importer.read([
      text('id,date,fieldLocation,scoreA,scoreB,teamA,teamB,mvp,hustlePlayer\n'
          'm1,05/03/2026 21:30,f1,3,1,p1|p3,p2,p1,p2\n'),
    ]));
    final m = HiveBoxes.matchesBox.get('m1')!;
    expect(m.scoreA, 3);
    expect(m.goals, {'p1': 2, 'p2': 1});
    expect(m.bestGoalPlayer, 'p2');
    expect(m.votes, {'p1': 7.5, 'p2': 6.0});
  });

  test('due giocatori senza id restano due', () async {
    final plan = importer
        .read([text('id,name,role,icon\n,Aldo,D,star\n,Bruno,A,star\n')]);
    expect(plan.players, hasLength(2));
  });

  test('la foto dell\'app resta se quella del backup non è sul dispositivo',
      () async {
    HiveBoxes.playersBox.get('p1')!.imagePath = '/qui.jpg';
    final file = text('id,name,role,icon,imagePath\n'
        'p1,Nico,D,star,/altrove.jpg\np2,Elo,A,star,/presente.jpg\n');
    photos.add('/presente.jpg');
    final plan = importer.read([file]);
    expect(plan.players['p1']!.imagePath, '/qui.jpg');
    expect(plan.players['p2']!.imagePath, '/presente.jpg');
  });

  test('gli allenamenti già presenti non cambiano', () async {
    final file0 = await file(BackupKind.trainings);
    HiveBoxes.trainingsBox.get('t1')!.effort = 3;
    final plan = importer.read([file0]);
    expect((plan.files.single.count, plan.files.single.existing), (1, 1));
    expect(plan.isEmpty, isTrue);
    await importer.apply(plan);
    expect(HiveBoxes.trainingsBox.get('t1')!.effort, 3);
  });

  test('il profilo scarta chiavi e valori che non riconosce', () {
    final plan = importer.read([
      text('key,value\nopenai_api_key,x\ngoal_2026_boh,3\ngoal_2026_wins,tre\n'
          'info_birth_date,10-ago-91\nmain_player_id,p9\ninfo_foot,Sinistro\n'),
    ]);
    expect(plan.settings, {'info_foot': 'Sinistro'});
    expect(plan.files.single.problems, hasLength(5));
  });

  test('sul telefono condivide i file, indicando da dove (per iPad)', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    MethodCall? call;
    var answer = 'com.app.mail';
    messenger
      ..setMockMethodCallHandler(paths, (_) async => tempDir.path)
      ..setMockMethodCallHandler(share, (c) async {
        call = c;
        return answer;
      });
    addTearDown(() => messenger
      ..setMockMethodCallHandler(paths, null)
      ..setMockMethodCallHandler(share, null));

    const origin = Rect.fromLTWH(10, 20, 300, 60);
    expect(await service.export(BackupKind.values, origin: origin), isTrue);
    final args = call!.arguments as Map;
    final shared = (args['paths'] as List).cast<String>();
    expect(shared.map((p) => p.split('/').last),
        BackupKind.values.map((k) => k.fileName));
    expect(shared.every((p) => File(p).lengthSync() > 0), isTrue);
    expect((args['originX'], args['originWidth']), (10, 300));

    answer = ''; // riquadro chiuso senza scegliere
    expect(await service.export([BackupKind.players]), isFalse);
  });
}
