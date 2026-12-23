import 'package:calcetto_tracker/core/error/result.dart';
import 'package:calcetto_tracker/features/players/domain/entities/player.dart';
import 'package:calcetto_tracker/features/players/domain/usecases/add_player.dart';
import 'package:calcetto_tracker/features/players/domain/usecases/delete_player.dart';
import 'package:calcetto_tracker/features/players/domain/usecases/get_all_players.dart';
import 'package:calcetto_tracker/features/players/domain/usecases/update_player.dart';
import 'package:calcetto_tracker/features/players/presentation/controllers/players_controller.dart';
import 'package:calcetto_tracker/features/players/presentation/pages/players_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class MockGetAllPlayers extends Mock implements GetAllPlayers {}

class MockAddPlayer extends Mock implements AddPlayer {}

class MockUpdatePlayer extends Mock implements UpdatePlayer {}

class MockDeletePlayer extends Mock implements DeletePlayer {}

const _mario = Player(id: 'p1', name: 'Mario', role: 'A', icon: 'star');
const _luigi = Player(id: 'p2', name: 'Luigi', role: 'D', icon: 'person');

void main() {
  late MockGetAllPlayers getAllPlayers;
  late MockAddPlayer addPlayer;
  late MockUpdatePlayer updatePlayer;
  late MockDeletePlayer deletePlayer;
  late PlayersController controller;

  setUpAll(() {
    registerFallbackValue(_mario);
  });

  setUp(() {
    getAllPlayers = MockGetAllPlayers();
    addPlayer = MockAddPlayer();
    updatePlayer = MockUpdatePlayer();
    deletePlayer = MockDeletePlayer();
    controller = PlayersController(
      getAllPlayers: getAllPlayers,
      addPlayer: addPlayer,
      updatePlayer: updatePlayer,
      deletePlayer: deletePlayer,
    );
  });

  Widget wrap(Widget child) => MaterialApp(
        home: ChangeNotifierProvider<PlayersController>.value(
          value: controller,
          child: child,
        ),
      );

  testWidgets('shows the empty state when there are no players',
      (tester) async {
    when(() => getAllPlayers())
        .thenAnswer((_) async => Result.success(const []));
    await controller.load();

    await tester.pumpWidget(wrap(const PlayersView()));

    expect(find.text('NESSUN GIOCATORE'), findsOneWidget);
  });

  testWidgets('renders one row per player, sorted by name, with role badges',
      (tester) async {
    when(() => getAllPlayers())
        .thenAnswer((_) async => Result.success(const [_mario, _luigi]));
    await controller.load();

    await tester.pumpWidget(wrap(const PlayersView()));

    expect(find.text('MARIO'), findsOneWidget);
    expect(find.text('LUIGI'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsNWidgets(2));
  });

  testWidgets('typing in the search bar filters the roster', (tester) async {
    when(() => getAllPlayers())
        .thenAnswer((_) async => Result.success(const [_mario, _luigi]));
    await controller.load();

    await tester.pumpWidget(wrap(const PlayersView()));
    await tester.enterText(find.byKey(const Key('player_search_field')), 'lui');
    await tester.pump();

    expect(find.text('LUIGI'), findsOneWidget);
    expect(find.text('MARIO'), findsNothing);

    await tester.enterText(find.byKey(const Key('player_search_field')), 'zzz');
    await tester.pump();
    expect(find.text('NESSUN RISULTATO'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(find.text('MARIO'), findsOneWidget);
    expect(find.text('LUIGI'), findsOneWidget);
  });

  testWidgets('tapping the FAB opens the "new player" form', (tester) async {
    when(() => getAllPlayers())
        .thenAnswer((_) async => Result.success(const []));
    await controller.load();

    await tester.pumpWidget(wrap(const PlayersView()));
    await tester.tap(find.byIcon(Icons.person_add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('NUOVO GIOCATORE'), findsOneWidget);
    expect(find.text('AGGIUNGI'), findsOneWidget);
  });

  testWidgets(
      'filling the "new player" form and confirming calls controller.add with the expected values',
      (tester) async {
    when(() => getAllPlayers())
        .thenAnswer((_) async => Result.success(const []));
    when(() => addPlayer(
          name: any(named: 'name'),
          icon: any(named: 'icon'),
          role: any(named: 'role'),
          imagePath: any(named: 'imagePath'),
        )).thenAnswer((_) async => Result.success(_mario));
    await controller.load();

    await tester.pumpWidget(wrap(const PlayersView()));
    await tester.tap(find.byIcon(Icons.person_add_rounded));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Nuovo Giocatore Test');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A — Attaccante').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('AGGIUNGI'));
    await tester.pumpAndSettle();

    final captured = verify(() => addPlayer(
          name: captureAny(named: 'name'),
          icon: captureAny(named: 'icon'),
          role: captureAny(named: 'role'),
          imagePath: captureAny(named: 'imagePath'),
        )).captured;
    expect(captured[0], 'Nuovo Giocatore Test');
    expect(captured[2], 'A');
  });

  testWidgets('a name already taken asks for confirmation', (tester) async {
    when(() => getAllPlayers())
        .thenAnswer((_) async => Result.success(const [_mario, _luigi]));
    when(() => addPlayer(
          name: any(named: 'name'),
          icon: any(named: 'icon'),
          role: any(named: 'role'),
          imagePath: any(named: 'imagePath'),
        )).thenAnswer((_) async => Result.success(_mario));
    await controller.load();
    await tester.pumpWidget(wrap(const PlayersView()));
    await tester.tap(find.byIcon(Icons.person_add_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        ' mario ');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A — Attaccante').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('AGGIUNGI'));
    await tester.pumpAndSettle();
    expect(find.textContaining('C\'è già un giocatore'), findsOneWidget);

    await tester.tap(find.text('Correggi'));
    await tester.pumpAndSettle();
    expect(find.text('NUOVO GIOCATORE'), findsOneWidget);
    await tester.tap(find.text('AGGIUNGI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva comunque'));
    await tester.pumpAndSettle();
    verify(() => addPlayer(
        name: 'mario',
        icon: any(named: 'icon'),
        role: 'A',
        imagePath: any(named: 'imagePath'))).called(1);
  });

  group('roster layout', () {
    const roster = [
      Player(id: 'p1', name: 'Mario', role: 'A', icon: 'star', mvpCount: 3),
      Player(id: 'p2', name: 'Luigi', role: 'D', icon: 'person'),
      Player(id: 'p3', name: 'Carlo', role: 'D', icon: 'person'),
      Player(id: 'p4', name: 'Gigi', role: 'P', icon: 'person'),
    ];

    setUp(() async {
      when(() => getAllPlayers())
          .thenAnswer((_) async => Result.success(roster));
      await controller.load();
    });

    // Schermo da telefono: tre figurine per riga e tutti i reparti visibili.
    Future<void> pumpRoster(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrap(const PlayersView()));
    }

    testWidgets('groups players by role, goalkeepers first', (tester) async {
      await pumpRoster(tester);

      expect(find.text('PORTIERI'), findsOneWidget);
      expect(find.text('DIFENSORI'), findsOneWidget);
      expect(find.text('ATTACCANTI'), findsOneWidget);
      expect(find.text('CENTROCAMPISTI'), findsNothing);
      double y(String text) => tester.getCenter(find.text(text)).dy;
      expect(y('PORTIERI') < y('GIGI'), isTrue);
      expect(y('GIGI') < y('DIFENSORI'), isTrue);
      expect(y('DIFENSORI') < y('CARLO'), isTrue);
      expect(y('LUIGI') < y('ATTACCANTI'), isTrue);
      expect(y('ATTACCANTI') < y('MARIO'), isTrue);
    });

    testWidgets('shows no statistics on the cards', (tester) async {
      await pumpRoster(tester);

      expect(find.textContaining('×'), findsNothing);
      expect(find.text('👑'), findsNothing);
    });

    testWidgets('lays the players of a role side by side', (tester) async {
      await pumpRoster(tester);

      final carlo = tester.getCenter(find.text('CARLO'));
      final luigi = tester.getCenter(find.text('LUIGI'));
      expect(carlo.dy, luigi.dy);
      expect(carlo.dx < luigi.dx, isTrue);
    });

    testWidgets('the card menu opens the edit form', (tester) async {
      await pumpRoster(tester);

      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Modifica'), findsOneWidget);
      expect(find.text('Elimina'), findsOneWidget);

      await tester.tap(find.text('Modifica'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Gigi'), findsOneWidget);
    });

    testWidgets('the card menu asks before deleting', (tester) async {
      await pumpRoster(tester);

      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elimina'));
      await tester.pumpAndSettle();

      expect(find.text('ELIMINA GIOCATORE?'), findsOneWidget);
      verifyNever(() => deletePlayer(any()));
    });

    testWidgets('tapping a role chip filters, tapping it again clears',
        (tester) async {
      await pumpRoster(tester);

      await tester.tap(find.text('DIF'));
      await tester.pumpAndSettle();
      expect(find.text('LUIGI'), findsOneWidget);
      expect(find.text('CARLO'), findsOneWidget);
      expect(find.text('MARIO'), findsNothing);
      expect(find.text('GIGI'), findsNothing);

      await tester.tap(find.text('DIF'));
      await tester.pumpAndSettle();
      expect(find.text('MARIO'), findsOneWidget);
      expect(find.text('GIGI'), findsOneWidget);
    });

    testWidgets('a role with no players shows the empty result',
        (tester) async {
      await pumpRoster(tester);

      await tester.tap(find.text('CEN'));
      await tester.pumpAndSettle();

      expect(find.text('NESSUN RISULTATO'), findsOneWidget);
    });

    testWidgets('does not overflow on a narrow, scaled screen', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: ChangeNotifierProvider<PlayersController>.value(
          value: controller,
          child: const PlayersView(),
        ),
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('GIGI'), findsOneWidget);
    });
  });
}
