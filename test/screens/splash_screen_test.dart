import 'package:calcetto_tracker/core/util/seasonal_theme.dart';
import 'package:calcetto_tracker/screens/splash_screen.dart';
import 'package:calcetto_tracker/theme/theme_controller.dart';
import 'package:calcetto_tracker/widgets/seasonal_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SeasonalTheme> pump(WidgetTester tester,
      {SeasonalTheme? force, bool decorations = true}) async {
    SharedPreferences.setMockInitialValues(
        {ThemeController.decorationsKey: decorations});
    final controller = ThemeController();
    await controller.load();
    await tester.pumpWidget(ChangeNotifierProvider<ThemeController>.value(
      value: controller,
      child: MaterialApp(home: SplashScreen(debugForceTheme: force)),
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
    (SeasonalTheme.none, '⚽ EMOZIONI DA SEGNARE'),
  ]) {
    testWidgets('$theme shows "$tagline"', (tester) async {
      expect(await pump(tester, force: theme), theme);
      expect(find.text(tagline), findsOneWidget);
      await close(tester);
    });
  }

  testWidgets('follows the date only while decorations are on', (tester) async {
    expect(await pump(tester), resolveSeasonalTheme());
    await close(tester);
    expect(await pump(tester, decorations: false), SeasonalTheme.none);
    await close(tester);
  });
}
