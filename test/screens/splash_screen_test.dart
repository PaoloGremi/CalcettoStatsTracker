import 'dart:io';

import 'package:calcetto_tracker/core/util/seasonal_theme.dart';
import 'package:calcetto_tracker/data/hive_boxes.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/screens/settings_screen.dart';
import 'package:calcetto_tracker/screens/splash_screen.dart';
import 'package:calcetto_tracker/services/data_service.dart';
import 'package:calcetto_tracker/theme/theme_controller.dart';
import 'package:calcetto_tracker/widgets/seasonal_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('splash_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(PlayerModelAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(MatchModelAdapter());
    }
    HiveBoxes.playersBox = await Hive.openBox<PlayerModel>('playersBox');
    HiveBoxes.matchesBox = await Hive.openBox<MatchModel>('matchesBox');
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

  Future<SeasonalTheme> pump(WidgetTester tester,
      {SeasonalTheme? force, DateTime? today, bool decorations = true}) async {
    SharedPreferences.setMockInitialValues({
      ThemeController.decorationsKey: decorations,
      SettingsKeys.birthDate: '10 Dicembre 1991',
      'main_player_id': 'me',
    });
    final controller = ThemeController();
    await controller.load();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: controller),
        ChangeNotifierProvider<DataService>(create: (_) => DataService()),
      ],
      child: MaterialApp(
          home: SplashScreen(debugForceTheme: force, debugToday: today)),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    return tester.widget<SeasonalOverlay>(find.byType(SeasonalOverlay)).theme;
  }

  // Chiude la splash prima che apra la home e lascia scadere le attese.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  }

  for (final (theme, tagline) in const [
    (SeasonalTheme.christmas, '⚽ BUONE FESTE'),
    (SeasonalTheme.easter, '⚽ BUONA PASQUA'),
    (SeasonalTheme.halloween, '⚽ EMOZIONI DA SEGNARE'),
    (SeasonalTheme.newYear, '⚽ BUON ANNO'),
    (SeasonalTheme.carnival, '⚽ BUON CARNEVALE'),
    (SeasonalTheme.birthday, '⚽ BUON COMPLEANNO'),
    (SeasonalTheme.anniversary, '⚽ BUON ANNIVERSARIO'),
    (SeasonalTheme.none, '⚽ EMOZIONI DA SEGNARE'),
  ]) {
    testWidgets('$theme shows "$tagline"', (tester) async {
      expect(await pump(tester, force: theme), theme);
      expect(find.text(tagline), findsOneWidget);
      await close(tester);
    });
  }

  for (final (day, theme) in [
    (DateTime(2026, 12, 9), SeasonalTheme.christmas),
    (DateTime(2026, 12, 10), SeasonalTheme.birthday),
    (DateTime(2026, 5, 15), SeasonalTheme.anniversary),
    (DateTime(2026, 5, 16), SeasonalTheme.none),
  ]) {
    testWidgets('$day is $theme, but only while decorations are on',
        (tester) async {
      expect(await pump(tester, today: day), theme);
      await close(tester);
      expect(await pump(tester, today: day, decorations: false),
          SeasonalTheme.none);
      await close(tester);
    });
  }
}
