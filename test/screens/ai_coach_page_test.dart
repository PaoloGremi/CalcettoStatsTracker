import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:calcetto_tracker/core/di/service_locator.dart';
import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/features/trainings/data/models/training_model.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/ai_coach_page.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/widgets/coach_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _chart = '{"type":"chart","chartType":"bar",'
    '"data":[{"x":"Gen","y":12},{"x":"Feb","y":20}]}';

void main() {
  late Directory tempDir;
  late List<Map<String, dynamic>> requests;
  late List<StreamController<List<int>>> replies;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'main_player_id': 'a',
      'goal_${DateTime.now().year}_matches': 25,
      'info_birth_date': '1 Gennaio 1990',
    });
    tempDir = Directory.systemTemp.createTempSync('coach_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(PlayerModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(MatchModelAdapter());
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(FieldModelAdapter());
    HiveBoxes.playersBox = await Hive.openBox('players');
    HiveBoxes.matchesBox = await Hive.openBox('matches');
    HiveBoxes.fieldsBox = await Hive.openBox('fields');
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(TrainingModelAdapter());
    }
    HiveBoxes.trainingsBox = await Hive.openBox('trainings');
    setupServiceLocator();
    await HiveBoxes.playersBox
        .put('a', PlayerModel(id: 'a', name: 'Ada', role: 'C', icon: 'person'));
    requests = [];
    replies = [];
  });

  tearDown(() async {
    await getIt.reset();
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  /// Lascia avanzare rete simulata e interfaccia. Niente pumpAndSettle:
  /// l'indicatore di attesa si anima di continuo.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openChat(WidgetTester tester, Future<void> Function() body,
      {int status = 200}) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (call) async => call.method == 'read' ? 'sk-fake' : null);

    final client = MockClient.streaming((request, bodyStream) async {
      requests.add(jsonDecode(await utf8.decodeStream(bodyStream)));
      final reply = StreamController<List<int>>();
      replies.add(reply);
      return http.StreamedResponse(reply.stream, status);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(ChangeNotifierProvider<DataService>.value(
        value: DataService(),
        child: const MaterialApp(home: AiCoachPage()),
      ));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('CHIEDI AL COACH'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await body();
    }, () => client);
  }

  Future<void> ask(WidgetTester tester, String question) async {
    await tester.enterText(find.byType(TextField), question);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await settle(tester);
  }

  Future<void> receive(WidgetTester tester, String text,
      {bool last = true}) async {
    replies.last.add(utf8.encode('data: ${jsonEncode({
          'choices': [
            {
              'delta': {'content': text}
            }
          ]
        })}\n\n'));
    if (last) {
      replies.last.add(utf8.encode('data: [DONE]\n\n'));
    }
    await settle(tester);
  }

  void expectNoCode() {
    expect(find.textContaining(RegExp(r'[{}`]|"chart|\*\*')), findsNothing);
  }

  testWidgets('una risposta chiusa in un JSON si legge come testo',
      (tester) async {
    await openChat(tester, () async {
      await ask(tester, 'Come sta Ada?');
      await receive(tester, '{"type":"text","content":"**Ada** è in forma"}');
      expect(find.text('Ada è in forma', findRichText: true), findsOneWidget);
      expectNoCode();
    });
  });

  testWidgets('il grafico in arrivo mostra l\'attesa, mai il codice',
      (tester) async {
    await openChat(tester, () async {
      await ask(tester, 'Fammi un grafico');
      expect(find.text('ANALISI IN CORSO'), findsOneWidget);

      await receive(tester, '```json\n${_chart.substring(0, 40)}', last: false);
      expect(find.text('PREPARO IL GRAFICO'), findsOneWidget);
      expectNoCode();

      await receive(tester, '${_chart.substring(40)}\n```\nFebbraio meglio.');
      expect(find.byType(CoachChartView), findsOneWidget);
      expect(find.text('Febbraio meglio.', findRichText: true), findsOneWidget);
      expect(find.text('PREPARO IL GRAFICO'), findsNothing);
      expectNoCode();
    });
  });

  testWidgets('il coach si ricorda del grafico, senza rivedere il JSON',
      (tester) async {
    await openChat(tester, () async {
      await ask(tester, 'Fammi un grafico');
      await receive(tester, _chart);
      await ask(tester, 'E a febbraio?');

      final messages = (requests.last['messages'] as List).skip(2).toList();
      expect(messages.map((m) => m['role']), ['user', 'system', 'user']);
      expect(messages[1]['content'], contains('Gen 12, Feb 20'));
      expect(messages[1]['content'], isNot(contains('{')));
      expect(messages.map((m) => m['content']), everyElement(isNotEmpty));
      await receive(tester, 'Venti gol.');
    });
  });

  testWidgets('le istruzioni dicono chi è l\'utente', (tester) async {
    await openChat(tester, () async {
      await ask(tester, 'Come sto andando?');
      expect((requests.single['messages'] as List).first['content'],
          contains('L\'utente è il giocatore "Ada"'));
      await receive(tester, 'Bene.');
    });
  });

  testWidgets('partono allenamenti, obiettivi e commenti, non i dati privati',
      (tester) async {
    await tester.runAsync(() async {
      final now = DateTime.now();
      await HiveBoxes.trainingsBox.put(
          't',
          TrainingModel(
              id: 't',
              date: now,
              type: 'running',
              distanceKm: 5,
              runSeconds: 1500,
              categories: []));
      await HiveBoxes.matchesBox.put(
          'm',
          MatchModel(
              id: 'm',
              date: now,
              teamA: ['a'],
              teamB: [],
              scoreA: 1,
              comments: {'a': 'Corre tanto'},
              fieldLocation: 'Other',
              mvp: '',
              hustlePlayer: ''));
    });
    await openChat(tester, () async {
      await ask(tester, 'Come sto andando?');
      final prompt =
          (requests.single['messages'] as List).first['content'] as String;
      for (final text in [
        '"passo":"5:00"',
        '"traguardo":25',
        'Corre tanto',
        '"campo":"Campo Sportivo"',
      ]) {
        expect(prompt, contains(text));
      }
      expect(prompt, isNot(contains('1990')));
      await receive(tester, 'Bene.');
    });
  });

  testWidgets('se la connessione cade a metà grafico resta solo l\'errore',
      (tester) async {
    await openChat(tester, () async {
      await ask(tester, 'Fammi un grafico');
      await receive(tester, _chart.substring(0, 40), last: false);
      replies.last.addError(const SocketException('giù'));
      await settle(tester);
      expect(find.textContaining('Errore di connessione'), findsOneWidget);
      expect(find.text('PREPARO IL GRAFICO'), findsNothing);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);
      expectNoCode();
    });
  });

  testWidgets('uscire mentre risponde non dà errori', (tester) async {
    await openChat(tester, () async {
      await ask(tester, 'Come sta Ada?');
      await tester.pumpWidget(const SizedBox());
      await receive(tester, 'Bene.');
      expect(tester.takeException(), isNull);
    });
  });
}
