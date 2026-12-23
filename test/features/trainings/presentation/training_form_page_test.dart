import 'package:calcetto_tracker/core/error/failure.dart';
import 'package:calcetto_tracker/core/error/result.dart';
import 'package:calcetto_tracker/features/trainings/domain/entities/training.dart';
import 'package:calcetto_tracker/features/trainings/domain/usecases/delete_training.dart';
import 'package:calcetto_tracker/features/trainings/domain/usecases/get_all_trainings.dart';
import 'package:calcetto_tracker/features/trainings/domain/usecases/save_training.dart';
import 'package:calcetto_tracker/features/trainings/presentation/controllers/trainings_controller.dart';
import 'package:calcetto_tracker/features/trainings/presentation/pages/training_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockGetAllTrainings extends Mock implements GetAllTrainings {}

class MockSaveTraining extends Mock implements SaveTraining {}

class MockDeleteTraining extends Mock implements DeleteTraining {}

final _mixed = Training(
  id: 'm',
  date: DateTime(2026, 10, 20),
  type: TrainingType.mixed,
  durationMinutes: 60,
  distanceKm: 5.2,
  runSeconds: 1530,
  categories: const {TechnicalCategory.shots},
);

const _runTime = Key('run_time_field');
const _distance = Key('distance_field');
const _duration = Key('duration_field');
const _saveButton = Key('save_button');

/// Scrive nelle caselle km e m; [km] come `5` o `5,2`.
Future<void> _enterDistance(WidgetTester tester, String km) async {
  final parts = km.split(',');
  await tester.enterText(find.byKey(const Key('km_field')), parts[0]);
  await tester.enterText(find.byKey(const Key('m_field')),
      parts.length > 1 ? parts[1].padRight(3, '0') : '');
}

/// Scrive nelle caselle minuti e secondi.
Future<void> _enterTime(WidgetTester tester, String minutes,
    [String seconds = '']) async {
  await tester.enterText(find.byKey(const Key('min_field')), minutes);
  await tester.enterText(find.byKey(const Key('s_field')), seconds);
}

String _box(WidgetTester tester, String key) => tester
    .widget<TextField>(find.descendant(
        of: find.byKey(Key(key)), matching: find.byType(TextField)))
    .controller!
    .text;

/// Contenuto delle caselle del tempo, `h:min:s`.
String _time(WidgetTester tester) => [
      for (final k in ['h', 'min', 's']) _box(tester, '${k}_field')
    ].join(':');

void main() {
  late MockGetAllTrainings getAll;
  late MockSaveTraining save;
  late MockDeleteTraining delete;
  late TrainingsController controller;

  setUpAll(() async {
    registerFallbackValue(_mixed);
    await initializeDateFormatting('it_IT', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    getAll = MockGetAllTrainings();
    save = MockSaveTraining();
    delete = MockDeleteTraining();
    controller = TrainingsController(
        getAllTrainings: getAll, saveTraining: save, deleteTraining: delete);
    when(() => getAll()).thenAnswer((_) async => Result.success(const []));
  });

  Future<void> pump(WidgetTester tester, {Training? initial}) async {
    await tester.pumpWidget(MaterialApp(
      home: ChangeNotifierProvider<TrainingsController>.value(
        value: controller,
        child: TrainingFormPage(initial: initial),
      ),
    ));
  }

  testWidgets('running shows only run fields', (tester) async {
    await pump(tester);

    expect(find.byKey(_runTime), findsOneWidget);
    expect(find.byKey(_distance), findsOneWidget);
    expect(find.byKey(_duration), findsNothing);
    expect(find.text('Tiri'), findsNothing);
  });

  testWidgets('technical shows duration and categories only', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Tecnico'));
    await tester.pump();

    expect(find.byKey(_runTime), findsNothing);
    expect(find.byKey(_distance), findsNothing);
    expect(find.byKey(_duration), findsOneWidget);
    expect(find.text('Tiri'), findsOneWidget);
  });

  testWidgets('walking shows distance and time under a walking title',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Camminata'));
    await tester.pump();

    expect(find.byKey(_runTime), findsOneWidget);
    expect(find.byKey(_distance), findsOneWidget);
    expect(find.byKey(_duration), findsNothing);
    expect(find.text('CAMMINATA'), findsOneWidget);
    expect(find.text('Tempo'), findsOneWidget);
    expect(find.text('CORSA'), findsNothing);
  });

  testWidgets('saves a walking training', (tester) async {
    when(() => save(any())).thenAnswer((_) async => Result.success(_mixed));
    await pump(tester);
    await tester.tap(find.text('Camminata'));
    await tester.pump();
    await _enterTime(tester, '46');
    await _enterDistance(tester, '4');
    await tester.ensureVisible(find.byKey(_saveButton));
    await tester.tap(find.byKey(_saveButton));
    await tester.pump();

    final saved = verify(() => save(captureAny())).captured.single as Training;
    expect(saved.type, TrainingType.walking);
    expect(saved.runSeconds, 2760);
    expect(saved.distanceKm, 4);
  });

  testWidgets('type selector fits at 320 px with text scale 1.3',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pump(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('swimming shows only the duration', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Nuoto'));
    await tester.pump();

    expect(find.byKey(_runTime), findsNothing);
    expect(find.byKey(_distance), findsNothing);
    expect(find.byKey(_duration), findsOneWidget);
    expect(find.text('Tiri'), findsNothing);
    expect(find.text('NUOTO'), findsOneWidget);
  });

  testWidgets('saves a swimming training', (tester) async {
    when(() => save(any())).thenAnswer((_) async => Result.success(_mixed));
    await pump(tester);
    await tester.tap(find.text('Nuoto'));
    await tester.pump();
    await tester.enterText(find.byKey(_duration), '45');
    await tester.ensureVisible(find.byKey(_saveButton));
    await tester.tap(find.byKey(_saveButton));
    await tester.pump();

    final saved = verify(() => save(captureAny())).captured.single as Training;
    expect(saved.type, TrainingType.swimming);
    expect(saved.durationMinutes, 45);
  });

  testWidgets('mixed shows both', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Misto'));
    await tester.pump();

    expect(find.byKey(_runTime), findsOneWidget);
    expect(find.byKey(_duration), findsOneWidget);
    expect(find.text('Forza'), findsOneWidget);
  });

  testWidgets('missing distance and time say what to write', (tester) async {
    await pump(tester);
    await tester.ensureVisible(find.byKey(_saveButton));
    await tester.tap(find.byKey(_saveButton));
    await tester.pumpAndSettle();

    expect(find.text('Scrivi la distanza'), findsOneWidget);
    expect(find.text('Scrivi il tempo'), findsOneWidget);
    verifyNever(() => save(any()));

    // Il messaggio sparisce appena si corregge.
    await _enterDistance(tester, '5');
    await tester.pump();
    expect(find.text('Scrivi la distanza'), findsNothing);
  });

  testWidgets('saves the parsed values', (tester) async {
    when(() => save(any())).thenAnswer((_) async => Result.success(_mixed));
    await pump(tester);
    await _enterTime(tester, '25', '30');
    await _enterDistance(tester, '5,2');
    await tester.ensureVisible(find.byKey(_saveButton));
    await tester.tap(find.byKey(_saveButton));
    await tester.pump();

    final saved = verify(() => save(captureAny())).captured.single as Training;
    expect(saved.type, TrainingType.running);
    expect(saved.runSeconds, 1530);
    expect(saved.distanceKm, 5.2);
  });

  testWidgets('validation message from controller appears in a SnackBar',
      (tester) async {
    when(() => save(any())).thenAnswer((_) async => Result.failure(
        const ValidationFailure('Scegli almeno una categoria tecnica')));
    await pump(tester);
    await tester.tap(find.text('Tecnico'));
    await tester.pump();
    await tester.enterText(find.byKey(_duration), '60');
    await tester.ensureVisible(find.byKey(_saveButton));
    await tester.tap(find.byKey(_saveButton));
    await tester.pump();

    expect(
        find.descendant(
            of: find.byType(SnackBar),
            matching: find.text('Scegli almeno una categoria tecnica')),
        findsOneWidget);
  });

  testWidgets('editing prefills fields and delete asks for confirmation',
      (tester) async {
    when(() => delete(any())).thenAnswer((_) async => Result.success(null));
    await pump(tester, initial: _mixed);

    expect(_time(tester), ':25:30');
    expect((_box(tester, 'km_field'), _box(tester, 'm_field')), ('5', '200'));
    expect(find.text('60'), findsOneWidget);

    await tester.tap(find.byTooltip('Elimina'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminare questo allenamento?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Elimina'));
    await tester.pumpAndSettle();
    verify(() => delete('m')).called(1);
  });

  group('a time that is hard to believe', () {
    const question = 'È tutto giusto?';

    Future<void> tapSave(WidgetTester tester) async {
      await tester.pumpAndSettle(); // il campo attivo si riporta in vista
      await tester.ensureVisible(find.byKey(_saveButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_saveButton));
      await tester.pumpAndSettle();
    }

    setUp(() => when(() => save(any()))
        .thenAnswer((_) async => Result.success(_mixed)));

    Future<void> walkIn25Seconds(WidgetTester tester) async {
      await pump(tester);
      await tester.tap(find.text('Camminata'));
      await tester.pump();
      await _enterDistance(tester, '1,29');
      await _enterTime(tester, '', '25');
      await tapSave(tester);
    }

    testWidgets('asks first, and correcting saves nothing', (tester) async {
      await walkIn25Seconds(tester);

      expect(find.text(question), findsOneWidget);
      expect(find.textContaining('1,29 km in 25 s'), findsWidgets);
      expect(find.textContaining('0:19 al km'), findsOneWidget);
      verifyNever(() => save(any()));

      await tester.tap(find.text('Correggi'));
      await tester.pumpAndSettle();
      expect(find.text(question), findsNothing);
      verifyNever(() => save(any()));
      expect(_time(tester), '::25');
      expect(find.byKey(_runTime).hitTestable(), findsOneWidget);
    });

    testWidgets('can be saved anyway', (tester) async {
      await walkIn25Seconds(tester);
      await tester.tap(find.text('Salva comunque'));
      await tester.pumpAndSettle();

      final saved = verify(() => save(captureAny())).captured.single;
      expect((saved as Training).runSeconds, 25);
    });

    testWidgets('the same training again is questioned', (tester) async {
      when(() => getAll()).thenAnswer((_) async => Result.success([_mixed]));
      await controller.load();
      await pump(tester,
          initial: Training(
              id: 'n',
              date: _mixed.date,
              type: TrainingType.running,
              distanceKm: 5.2,
              runSeconds: 1600));
      await tester.tap(find.text('Misto'));
      await tester.pump();
      await tester.enterText(find.byKey(_duration), '60');
      await tapSave(tester);
      expect(find.textContaining('già un allenamento uguale'), findsOneWidget);
      verifyNever(() => save(any()));
    });

    testWidgets('steps that do not add up open the tracker section',
        (tester) async {
      await pump(tester,
          initial: Training(
              id: 'n',
              date: DateTime(2026, 10, 1),
              type: TrainingType.walking,
              distanceKm: 4,
              runSeconds: 2760,
              details: const RunDetails(steps: 5200)));
      await tester.enterText(find.byKey(const Key('steps_field')), '200000');
      await tester.tap(find.byKey(const Key('tracker_header')));
      await tapSave(tester);
      expect(find.textContaining('200000 passi in 4 km'), findsOneWidget);
      await tester.tap(find.text('Correggi'));
      await tester.pumpAndSettle();
      expect(
          find.byKey(const Key('steps_field')).hitTestable(), findsOneWidget);
    });

    testWidgets('a session of 15 hours is questioned too', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Nuoto'));
      await tester.pump();
      await tester.enterText(find.byKey(_duration), '900');
      await tapSave(tester);

      expect(find.textContaining('15 h'), findsOneWidget);
      verifyNever(() => save(any()));
    });

    testWidgets('editing only the notes does not ask again', (tester) async {
      final odd = Training(
        id: 'w',
        date: DateTime(2026, 10, 22),
        type: TrainingType.walking,
        distanceKm: 1.29,
        runSeconds: 25,
      );
      await pump(tester, initial: odd);
      await tapSave(tester);

      expect(find.text(question), findsNothing);
      verify(() => save(any())).called(1);
    });

    testWidgets('the question fits at 320 px with text scale 2',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await walkIn25Seconds(tester);

      expect(find.text(question), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('pace and optional data', () {
    Slider slider(WidgetTester tester, String key) => tester.widget<Slider>(find
        .descendant(of: find.byKey(Key(key)), matching: find.byType(Slider)));

    Future<void> move(WidgetTester tester, String key, int pace) async {
      slider(tester, key).onChanged!(pace.toDouble());
      await tester.pump();
    }

    Future<void> tapOn(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<Training> saveForm(WidgetTester tester) async {
      when(() => save(any())).thenAnswer((_) async => Result.success(_mixed));
      await tapOn(tester, find.byKey(_saveButton));
      return verify(() => save(captureAny())).captured.single as Training;
    }

    testWidgets('typing the time moves the pace', (tester) async {
      await pump(tester);
      expect(find.text('—'), findsOneWidget);
      await _enterDistance(tester, '5');
      await _enterTime(tester, '25', '30');
      await tester.pump();

      expect(find.text('5:06/km'), findsOneWidget);
      expect(slider(tester, 'average_pace').value, 306);
    });

    testWidgets('moving the pace fills the time and follows the distance',
        (tester) async {
      await pump(tester);
      // Il passo si può scegliere anche prima della distanza.
      await move(tester, 'average_pace', 300);
      expect(_time(tester), '::');
      await _enterDistance(tester, '5');
      await tester.pump();
      expect(_time(tester), ':25:');
      await _enterDistance(tester, '10');
      await tester.pump();
      expect(_time(tester), ':50:');

      await tapOn(tester, find.byTooltip('Passo medio: 1 secondo in più'));
      expect(_time(tester), ':50:10');

      // Un tempo scritto a mano torna a comandare.
      await _enterTime(tester, '45');
      await _enterDistance(tester, '9');
      await tester.pump();
      expect(_time(tester), ':45:');
      expect(find.text('5:00/km'), findsOneWidget);
    });

    testWidgets('a pace outside the slider is kept as typed', (tester) async {
      await pump(tester);
      await _enterDistance(tester, '1');
      await _enterTime(tester, '2', '30');
      await tester.pump();

      expect(find.text('2:30/km'), findsOneWidget);
      expect(slider(tester, 'average_pace').value, 180);
      expect((await saveForm(tester)).runSeconds, 150);
    });

    testWidgets('km by km: one slider per stretch, time is the sum',
        (tester) async {
      await pump(tester);
      expect(
          tester
              .widget<SwitchListTile>(find.byKey(const Key('by_km_switch')))
              .onChanged,
          isNull,
          reason: 'serve prima la distanza');
      await _enterDistance(tester, '2,5');
      await move(tester, 'average_pace', 300);
      await tapOn(tester, find.byKey(const Key('by_km_switch')));

      expect(find.text('Km 1'), findsOneWidget);
      expect(find.text('Km 2'), findsOneWidget);
      expect(find.text('Ultimi 500 m'), findsOneWidget);
      expect(_time(tester), ':12:30');

      await move(tester, 'km_pace_1', 280);
      expect(_time(tester), ':12:10');

      // Un km in più parte dalla media, quelli corretti restano.
      await _enterDistance(tester, '4');
      await tester.pump();
      expect(slider(tester, 'km_pace_1').value, 280);
      expect(slider(tester, 'km_pace_3').value, closeTo(293, 1));
      await _enterDistance(tester, '2');
      await tester.pump();
      expect(find.byKey(const Key('km_pace_2')), findsNothing);

      final saved = await saveForm(tester);
      expect(saved.details.kmPaces, [300, 280]);
      expect(saved.runSeconds, 580);
    });

    testWidgets('switching km by km off keeps the time', (tester) async {
      await pump(tester,
          initial: _mixed.copyWith(
              distanceKm: 2,
              runSeconds: 610,
              details: const RunDetails(kmPaces: [300, 310])));
      expect(find.byKey(const Key('km_pace_1')), findsOneWidget);
      await tapOn(tester, find.byKey(const Key('by_km_switch')));

      expect(find.byKey(const Key('km_pace_1')), findsNothing);
      final saved = await saveForm(tester);
      expect(saved.runSeconds, 610);
      expect(saved.details.kmPaces, isEmpty);
    });

    testWidgets('saves feelings and tracker data, then reopens the section',
        (tester) async {
      await pump(tester);
      expect(find.text('Battito medio'), findsNothing);
      await _enterDistance(tester, '5');
      await _enterTime(tester, '25');
      tester
          .widget<Slider>(find.byKey(const Key('effort_slider')))
          .onChanged!(7);
      await tester.pump();
      expect(find.text('7 · Dura'), findsOneWidget);
      await tapOn(tester, find.text('Pista'));
      await tapOn(tester, find.text('Gara'));
      await tapOn(tester, find.text('Gara')); // ci ripensa
      await tapOn(tester, find.byKey(const Key('tracker_header')));
      await tester.enterText(find.byKey(const Key('avg_hr_field')), '148');
      await tester.enterText(find.byKey(const Key('elevation_field')), '85');

      final d = (await saveForm(tester)).details;
      expect((d.effort, d.surface, d.kind), (7, RunSurface.track, null));
      expect((d.avgHeartRate, d.elevationMeters, d.calories), (148, 85, null));

      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      await tester.pumpAndSettle();
      expect(find.text('Battito medio'), findsOneWidget);
    });

    testWidgets('walking has steps instead of cadence and kind',
        (tester) async {
      await pump(tester);
      await tapOn(tester, find.text('Camminata'));
      await tapOn(tester, find.byKey(const Key('tracker_header')));

      expect(find.text('Passi totali'), findsOneWidget);
      expect(find.text('Cadenza'), findsNothing);
      expect(find.text('Tipo di corsa'), findsNothing);
      expect(slider(tester, 'average_pace').max, 1200);
    });

    testWidgets('an error in the closed section opens it', (tester) async {
      await pump(tester);
      await _enterDistance(tester, '5');
      await _enterTime(tester, '25');
      await tapOn(tester, find.byKey(const Key('tracker_header')));
      await tester.enterText(find.byKey(const Key('avg_hr_field')), '150');
      await tester.enterText(find.byKey(const Key('max_hr_field')), '120');
      await tapOn(tester, find.byKey(const Key('tracker_header')));
      await tapOn(tester, find.byKey(_saveButton));

      expect(find.text('Più basso del medio').hitTestable(), findsOneWidget);
      verifyNever(() => save(any()));
    });

    testWidgets('a missing distance is scrolled into view', (tester) async {
      tester.view.physicalSize = const Size(400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      await tapOn(tester, find.byKey(_saveButton));

      expect(find.text('Scrivi la distanza').hitTestable(), findsOneWidget);
    });

    testWidgets('everything open fits at 320 px with text scale 2',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester,
          initial: _mixed.copyWith(
              details: const RunDetails(
                  kmPaces: [300, 300, 300, 300, 300, 300],
                  effort: 2,
                  avgHeartRate: 150)));
      expect(find.text('Battito medio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('unit boxes', () {
    testWidgets('confirm in words what was written', (tester) async {
      await pump(tester);
      await _enterDistance(tester, '5,205');
      await _enterTime(tester, '25', '30');
      await tester.pump();
      expect(find.text('5,205 km in 25 min 30 s'), findsOneWidget);
    });

    testWidgets('accept only digits', (tester) async {
      await pump(tester);
      await tester.enterText(find.byKey(const Key('km_field')), '5,2');
      await tester.enterText(find.byKey(const Key('min_field')), '2:5');
      expect(_box(tester, 'km_field'), '52');
      expect(_box(tester, 'min_field'), '25');
    });

    testWidgets('two digits of minutes move on to the seconds', (tester) async {
      await pump(tester);
      bool focused(String key) => tester
          .widget<EditableText>(find.descendant(
              of: find.byKey(Key(key)), matching: find.byType(EditableText)))
          .focusNode
          .hasFocus;

      await tester.enterText(find.byKey(const Key('min_field')), '2');
      await tester.pump();
      expect(focused('min_field'), isTrue);
      await tester.enterText(find.byKey(const Key('min_field')), '25');
      await tester.pump();
      expect(focused('s_field'), isTrue);
    });

    testWidgets('90 minutes become 1 h 30 min on leaving the box',
        (tester) async {
      when(() => save(any())).thenAnswer((_) async => Result.success(_mixed));
      await pump(tester);
      await _enterDistance(tester, '15');
      await tester.enterText(find.byKey(const Key('min_field')), '90');
      await tester.pump();
      expect(_time(tester), '1:30:');
      expect(find.text('15 km in 1 h 30 min'), findsOneWidget);

      await tester.ensureVisible(find.byKey(_saveButton));
      await tester.tap(find.byKey(_saveButton));
      await tester.pump();
      final saved =
          verify(() => save(captureAny())).captured.single as Training;
      expect(saved.runSeconds, 5400);
    });

    testWidgets('seconds over 59 are flagged while typing', (tester) async {
      await pump(tester);
      await _enterDistance(tester, '5');
      await _enterTime(tester, '25', '75');
      await tester.pump();
      expect(find.text('I secondi vanno da 0 a 59'), findsOneWidget);
      expect(_time(tester), ':25:75', reason: 'le cifre non cambiano da sole');

      await tester.ensureVisible(find.byKey(_saveButton));
      await tester.tap(find.byKey(_saveButton));
      await tester.pumpAndSettle();
      verifyNever(() => save(any()));

      await tester.enterText(find.byKey(const Key('s_field')), '7');
      await tester.pump();
      expect(find.text('I secondi vanno da 0 a 59'), findsNothing);
    });

    testWidgets('only editing the notes keeps an exact old distance',
        (tester) async {
      when(() => save(any())).thenAnswer((_) async => Result.success(_mixed));
      await pump(tester, initial: _mixed.copyWith(distanceKm: 21.0975));
      expect(_box(tester, 'm_field'), '98');
      await tester.ensureVisible(find.byKey(_saveButton));
      await tester.tap(find.byKey(_saveButton));
      await tester.pump();
      final saved =
          verify(() => save(captureAny())).captured.single as Training;
      expect(saved.distanceKm, 21.0975);
    });

    testWidgets('each box is named for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      for (final label in [
        'Distanza, chilometri',
        'Distanza, metri',
        'Tempo di corsa, ore',
        'Tempo di corsa, minuti',
        'Tempo di corsa, secondi',
      ]) {
        final node = tester.getSemantics(find.bySemanticsLabel(RegExp(label)));
        expect(node.flagsCollection.isTextField, isTrue, reason: label);
      }
      handle.dispose();
    });
  });
}
