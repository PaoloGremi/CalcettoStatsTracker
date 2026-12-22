import 'package:calcetto_tracker/core/error/result.dart';
import 'package:calcetto_tracker/features/trainings/domain/entities/training.dart';
import 'package:calcetto_tracker/features/trainings/domain/usecases/delete_training.dart';
import 'package:calcetto_tracker/features/trainings/domain/usecases/get_all_trainings.dart';
import 'package:calcetto_tracker/features/trainings/domain/usecases/save_training.dart';
import 'package:calcetto_tracker/features/trainings/presentation/controllers/trainings_controller.dart';
import 'package:calcetto_tracker/features/trainings/presentation/pages/trainings_page.dart';
import 'package:calcetto_tracker/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';

class MockGetAllTrainings extends Mock implements GetAllTrainings {}

class MockSaveTraining extends Mock implements SaveTraining {}

class MockDeleteTraining extends Mock implements DeleteTraining {}

final _run = Training(
  id: 'r',
  date: DateTime(2026, 10, 23),
  type: TrainingType.running,
  distanceKm: 5,
  runSeconds: 1500,
);

final _mixed = Training(
  id: 'm',
  date: DateTime(2026, 10, 10),
  type: TrainingType.mixed,
  durationMinutes: 60,
  distanceKm: 5.2,
  runSeconds: 1530,
  categories: const {TechnicalCategory.shots},
);

final _listScrollable = find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

final _walk = Training(
  id: 'w',
  date: DateTime(2026, 10, 22),
  type: TrainingType.walking,
  distanceKm: 4,
  runSeconds: 2760,
);

void main() {
  late MockGetAllTrainings getAll;
  late TrainingsController controller;

  setUpAll(() => initializeDateFormatting('it_IT', null));

  setUp(() {
    getAll = MockGetAllTrainings();
    controller = TrainingsController(
      getAllTrainings: getAll,
      saveTraining: MockSaveTraining(),
      deleteTraining: MockDeleteTraining(),
      clock: () => DateTime(2026, 10, 24),
    );
  });

  tearDown(() => AppTheme.isLight = false);

  Future<void> pump(WidgetTester tester, List<Training> data) async {
    when(() => getAll()).thenAnswer((_) async => Result.success(data));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.theme,
      home: TrainingsPage(controller: controller),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('shows empty state', (tester) async {
    await pump(tester, const []);

    expect(find.text('Nessun allenamento registrato'), findsOneWidget);
    expect(find.text('Aggiungi allenamento'), findsOneWidget);
  });

  testWidgets('shows records, chart message with one run, and history',
      (tester) async {
    await pump(tester, [_run]);

    expect(find.text('5:00/km'), findsOneWidget);
    expect(find.text('5 km'), findsOneWidget);
    expect(find.text('Servono almeno 2 corse per vedere l\'andamento'),
        findsOneWidget);
    await tester.scrollUntilVisible(find.text('Ieri · Corsa'), 200,
        scrollable: _listScrollable);
    expect(find.text('5 km · 25:00 · 5:00/km'), findsOneWidget);
  });

  testWidgets('walking section is hidden without walks', (tester) async {
    await pump(tester, [_run]);

    expect(find.text('Camminata più lunga'), findsNothing);
  });

  testWidgets('walking section shows the longest walk and its own chart',
      (tester) async {
    await pump(tester, [_run, _walk]);

    await tester.scrollUntilVisible(find.text('Camminata più lunga'), 200,
        scrollable: _listScrollable);
    expect(find.text('4 km'), findsOneWidget);
    expect(find.text('Servono almeno 2 camminate per vedere l\'andamento'),
        findsOneWidget);
    // La camminata non entra nei record corsa.
    expect(find.text('5 km'), findsOneWidget);
  });

  testWidgets('history row for a walk', (tester) async {
    await pump(tester, [_walk]);

    await tester.scrollUntilVisible(find.text('4 km · 46:00 · 11:30/km'), 200,
        scrollable: _listScrollable);
    expect(find.text('Ieri · Camminata'), findsNothing); // 22 ott, non ieri
    expect(find.text('4 km · 46:00 · 11:30/km'), findsOneWidget);
  });

  testWidgets('history row subtitle for a mixed training', (tester) async {
    await pump(tester, [_run, _mixed]);

    await tester.scrollUntilVisible(
        find.text('5,2 km · 25:30 · 4:54/km · 60 min · Tiri'), 200,
        scrollable: _listScrollable);
    expect(
        find.text('5,2 km · 25:30 · 4:54/km · 60 min · Tiri'), findsOneWidget);
  });

  testWidgets('renders in light theme without exceptions', (tester) async {
    AppTheme.isLight = true;
    await pump(tester, [_run, _mixed]);

    expect(tester.takeException(), isNull);
    expect(find.text('Allenamenti'), findsOneWidget);
  });

  testWidgets('shows optional data in history, records and chart',
      (tester) async {
    Training run(String id, int day, RunDetails details) => Training(
        id: id,
        date: DateTime(2026, 10, day),
        type: TrainingType.running,
        distanceKm: 2,
        runSeconds: 600,
        details: details);
    when(() => getAll()).thenAnswer((_) async => Result.success([
          run(
              'a',
              20,
              const RunDetails(
                  kmPaces: [310, 290],
                  effort: 6,
                  surface: RunSurface.trail,
                  avgHeartRate: 148,
                  elevationMeters: 85)),
          run('b', 18, const RunDetails(avgHeartRate: 152)),
        ]));
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(MaterialApp(home: TrainingsPage(controller: controller)));
    await tester.pumpAndSettle();

    expect(
        find.text('fatica\u00A06 · Sterrato · km\u00A0migliore\u00A04:50 · '
            '148\u00A0bpm · +85\u00A0m'),
        findsOneWidget);
    expect(find.text('4:50/km'), findsOneWidget);
    expect(find.text('+85 m'), findsOneWidget);

    await tester.tap(find.text('Battito'));
    await tester.pumpAndSettle();
    expect(find.text('Battito medio (bpm)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
