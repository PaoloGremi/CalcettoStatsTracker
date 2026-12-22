import 'package:calcetto_tracker/core/util/seasonal_theme.dart';
import 'package:calcetto_tracker/widgets/seasonal_overlay.dart';
import 'package:calcetto_tracker/widgets/seasonal_painters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, SeasonalTheme theme,
          {bool compact = false, bool reduceMotion = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reduceMotion),
              child: Scaffold(
                body: SeasonalOverlay(theme: theme, compact: compact),
              ),
            ),
          ),
        ),
      );

  double seconds(WidgetTester tester) {
    final paint = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
        .firstWhere((p) => p.painter is SeasonalScenePainter);
    return (paint.painter! as SeasonalScenePainter).time.value;
  }

  for (final theme in SeasonalTheme.values) {
    for (final compact in [false, true]) {
      testWidgets('paints $theme (compact: $compact) without errors',
          (tester) async {
        await pump(tester, theme, compact: compact);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(minutes: 5));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('draws nothing and stays idle out of season', (tester) async {
    await pump(tester, SeasonalTheme.none);
    // Non finirebbe mai con un'animazione in corso.
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('stays still with reduced motion', (tester) async {
    await pump(tester, SeasonalTheme.christmas, reduceMotion: true);
    await tester.pump(const Duration(seconds: 2));
    expect(seconds(tester), 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('stops while another screen covers it, then restarts',
      (tester) async {
    await pump(tester, SeasonalTheme.christmas);
    await tester.pump(const Duration(seconds: 1));
    expect(seconds(tester), greaterThan(0));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    final covered = seconds(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(seconds(tester), covered);

    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(seconds(tester), greaterThan(covered));
  });
}
