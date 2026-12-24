import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/home_screen.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = Directory.systemTemp.createTempSync('home_news_');
    Hive.init(tempDir.path);
    Hive.registerAdapter(PlayerModelAdapter());
    Hive.registerAdapter(MatchModelAdapter());
    HiveBoxes.playersBox = await Hive.openBox('players');
    HiveBoxes.matchesBox = await Hive.openBox('matches');
    await HiveBoxes.playersBox
        .put('a', PlayerModel(id: 'a', name: 'Ada', role: 'C', icon: 'person'));
    await HiveBoxes.matchesBox.put(
        'm',
        MatchModel(
            id: 'm',
            date: DateTime(2026, 11, 3),
            teamA: ['a'],
            teamB: [],
            scoreA: 1,
            fieldLocation: '',
            mvp: '',
            hustlePlayer: ''));
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets('le notizie vere non aspettano quelle AI, che poi si aggiungono',
      (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (call) async => call.method == 'read' ? 'sk-fake' : null);
    final ai = Completer<http.Response>();
    late Map<String, dynamic> request;
    final client = MockClient((r) async {
      if (r.url.host == 'api.openai.com') {
        request = jsonDecode(r.body) as Map<String, dynamic>;
        return ai.future;
      }
      return http.Response(
          '<rss><channel><title>Feed</title><item>'
          '<title>Finale di campionato</title></item></channel></rss>',
          200,
          headers: {'content-type': 'application/xml; charset=utf-8'});
    });

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await http.runWithClient(() async {
      await tester.pumpWidget(ChangeNotifierProvider<DataService>.value(
        value: DataService(),
        child: const MaterialApp(home: Scaffold(body: SmartNewsTicker())),
      ));
      await settle();
      expect(find.textContaining('Finale di campionato'), findsOneWidget);
      expect(find.textContaining('Ada fa'), findsNothing);
      expect(request['max_completion_tokens'], greaterThanOrEqualTo(1000));

      ai.complete(http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'Ada fa sognare | Bianchi avanti'}
              }
            ]
          }),
          200));
      await settle();
      expect(find.textContaining('Ada fa sognare'), findsOneWidget);
      expect(find.textContaining('Finale di campionato'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
