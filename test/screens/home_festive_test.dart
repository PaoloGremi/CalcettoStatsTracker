import 'dart:io';

import 'package:calcetto_tracker/core/di/service_locator.dart';
import 'package:calcetto_tracker/core/util/seasonal_theme.dart';
import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/features/trainings/data/models/training_model.dart';
import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/home_screen.dart';
import 'package:calcetto_tracker/screens/settings_screen.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/theme/theme_controller.dart';
import 'package:calcetto_tracker/widgets/seasonal_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Decorazioni e auguri nella home vera, con la data scelta dal test.
void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('it_IT');
    // Con il font dei test (lettere quadrate) la home non ci starebbe mai:
    // per controllare gli spazi serve quello vero.
    final fonts = '${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
      roboto.addFont(File('$fonts/Roboto-$w.ttf')
          .readAsBytes()
          .then(ByteData.sublistView));
    }
    await roboto.load();
    tempDir = Directory.systemTemp.createTempSync('home_festive_test_');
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
    await HiveBoxes.playersBox.put(
        'me', PlayerModel(id: 'me', name: 'Paolo', role: 'A', icon: 'star'));
    await HiveBoxes.matchesBox.put(
        'm1',
        MatchModel(
          id: 'm1',
          date: DateTime(2023, 5, 15, 21),
          teamA: const ['me'],
          teamB: const ['x'],
          scoreA: 1,
          scoreB: 0,
          fieldLocation: '',
          mvp: '',
          hustlePlayer: '',
        ));
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  tearDown(() async => getIt.reset());

  Future<SeasonalTheme> pump(
    WidgetTester tester,
    DateTime today, {
    bool decorations = true,
    Size size = const Size(393, 852),
    double textScale = 1,
  }) async {
    // Nessuna chiave OpenAI salvata.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (call) async => call.method == 'readAll' ? <String, String>{} : null);
    SharedPreferences.setMockInitialValues({
      ThemeController.decorationsKey: decorations,
      SettingsKeys.birthDate: '10 Dicembre 1991',
      'main_player_id': 'me',
      'info_jersey_number': '10',
    });
    setupServiceLocator();
    final controller = getIt<ThemeController>();
    await controller.load();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: controller),
        ChangeNotifierProvider<DataService>.value(value: getIt<DataService>()),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: HomeScreen(debugToday: today),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return tester.widget<SeasonalOverlay>(find.byType(SeasonalOverlay)).theme;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets('compleanno: augurio e decorazione, spenti con l\'interruttore',
      (tester) async {
    expect(await pump(tester, DateTime(2026, 12, 10)), SeasonalTheme.birthday);
    expect(find.text('Buon compleanno, Paolo!'), findsOneWidget);
    expect(find.text('Oggi sono 35'), findsOneWidget);
    await close(tester);

    await getIt.reset();
    expect(await pump(tester, DateTime(2026, 12, 10), decorations: false),
        SeasonalTheme.none);
    expect(find.textContaining('Buon compleanno'), findsNothing);
    await close(tester);
  });

  testWidgets('anniversario della prima partita', (tester) async {
    expect(
        await pump(tester, DateTime(2026, 5, 15)), SeasonalTheme.anniversary);
    expect(find.text('3 anni dalla tua prima partita'), findsOneWidget);
    await close(tester);
  });

  for (final (size, scale) in const [
    (Size(360, 640), 1.0),
    (Size(393, 852), 1.5),
  ]) {
    testWidgets('l\'augurio ci sta a $size, testo x$scale', (tester) async {
      await pump(tester, DateTime(2026, 12, 10), size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }
}
