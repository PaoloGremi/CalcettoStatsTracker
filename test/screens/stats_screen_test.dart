import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/stats_screen.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// DataService che serve liste in memoria, senza toccare Hive.
class _FakeDataService extends DataService {
  _FakeDataService(this.players, this.matches);
  final List<PlayerModel> players;
  final List<MatchModel> matches;

  @override
  List<PlayerModel> getAllPlayers() => players;

  @override
  List<MatchModel> getAllMatches() => matches;
}

PlayerModel _player(String name) =>
    PlayerModel(id: name, name: name, role: 'A', icon: 'person');

void main() {
  final today = DateTime(2026, 6, 1);
  final players = [
    for (final n in ['Anna', 'Bruno', 'Carla', 'Dario']) _player(n)
  ];

  // Gol di sempre: Anna 9, Bruno 3, Carla 2, Dario 1.
  // Nel 2026 gioca e segna solo Dario.
  final matches = [
    MatchModel(
      id: 'old',
      date: DateTime(2025, 5, 1),
      teamA: ['Anna', 'Bruno'],
      teamB: ['Carla', 'Dario'],
      goals: {'Anna': 9, 'Bruno': 3, 'Carla': 2},
      votes: {'Anna': 7.0, 'Bruno': 6.0, 'Carla': 6.5, 'Dario': 5.0},
      fieldLocation: '',
      mvp: 'Anna',
      hustlePlayer: '',
    ),
    MatchModel(
      id: 'new',
      date: DateTime(2026, 2, 1),
      teamA: ['Dario'],
      teamB: [],
      goals: {'Dario': 1},
      fieldLocation: '',
      mvp: '',
      hustlePlayer: '',
    ),
  ];

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 900),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: _FakeDataService(players, matches),
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: StatsScreen(today: today),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> selectMode(WidgetTester tester, String label) async {
    // La schermata si apre su "Partite Giocate": un tap apre il menu.
    await tester.tap(find.text('PARTITE GIOCATE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the top three on a podium and the rest as rows',
      (tester) async {
    await pump(tester);
    await selectMode(tester, 'GOL SEGNATI');

    // Podio: medaglie e gradini numerati per i primi tre.
    expect(find.text('🥇'), findsOneWidget);
    expect(find.text('🥈'), findsOneWidget);
    expect(find.text('🥉'), findsOneWidget);
    expect(find.text('ANNA'), findsOneWidget);
    // Il quarto resta in lista con la sua posizione.
    expect(find.text('#4'), findsOneWidget);
    expect(find.text('DARIO'), findsOneWidget);
    // Primo al centro, più in alto del secondo e del terzo.
    final first = tester.getCenter(find.text('ANNA'));
    final second = tester.getCenter(find.text('BRUNO'));
    final third = tester.getCenter(find.text('CARLA'));
    expect(second.dx < first.dx && first.dx < third.dx, isTrue);
    expect(first.dy < second.dy && second.dy < third.dy, isTrue);
  });

  testWidgets('searching hides the podium and keeps the real position',
      (tester) async {
    await pump(tester);
    await selectMode(tester, 'GOL SEGNATI');

    await tester.enterText(find.byType(TextField), 'bru');
    await tester.pumpAndSettle();

    expect(find.text('BRUNO'), findsOneWidget);
    expect(find.text('ANNA'), findsNothing);
    expect(find.text('🥈'), findsOneWidget); // medaglia nella riga
    expect(find.text('2'), findsNothing); // nessun gradino
  });

  testWidgets('the period filter recomputes the ranking', (tester) async {
    await pump(tester);
    await selectMode(tester, 'GOL SEGNATI');

    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    // Nel 2026 ha segnato solo Dario: niente podio, lui primo.
    expect(find.text('🥇'), findsOneWidget);
    expect(find.text('🥈'), findsNothing);
    final dario = tester.getCenter(find.text('DARIO'));
    final anna = tester.getCenter(find.text('ANNA'));
    expect(dario.dy < anna.dy, isTrue);
  });

  testWidgets('an empty period says so', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: _FakeDataService(players, [matches.first]),
        child: MaterialApp(home: StatsScreen(today: today)),
      ),
    );
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();

    expect(find.text('Nessuna partita in questo periodo'), findsOneWidget);
  });

  testWidgets('average vote shows the minimum-votes hint', (tester) async {
    final many = [
      for (var i = 1; i <= 10; i++)
        MatchModel(
          id: 'm$i',
          date: DateTime(2026, 1, i),
          teamA: ['Anna', if (i == 1) 'Bruno'],
          teamB: [],
          votes: {'Anna': 6.0, if (i == 1) 'Bruno': 10.0},
          fieldLocation: '',
          mvp: '',
          hustlePlayer: '',
        ),
    ];
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: _FakeDataService(players, many),
        child: MaterialApp(home: StatsScreen(today: today)),
      ),
    );
    await selectMode(tester, 'VOTO MEDIO');

    expect(find.text('In classifica con almeno 2 voti'), findsOneWidget);
    // Bruno ha un solo 10: resta sotto Anna e senza posizione.
    final anna = tester.getCenter(find.text('ANNA'));
    final bruno = tester.getCenter(find.text('BRUNO'));
    expect(anna.dy < bruno.dy, isTrue);
    expect(find.text('🥇'), findsOneWidget);
    expect(find.text('🥈'), findsNothing);
  });

  testWidgets('does not overflow on a narrow, scaled screen', (tester) async {
    await pump(tester, size: const Size(320, 568), textScale: 1.3);
    await selectMode(tester, 'GOL SEGNATI');

    expect(tester.takeException(), isNull);
    expect(find.text('🥇'), findsOneWidget);
  });
}
