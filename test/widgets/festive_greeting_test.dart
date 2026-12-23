import 'package:calcetto_tracker/core/util/seasonal_theme.dart';
import 'package:calcetto_tracker/services/festive_event.dart';
import 'package:calcetto_tracker/widgets/festive_greeting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, FestiveEvent event) =>
      tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: Center(
            child: SizedBox(width: 320, child: FestiveGreeting(event: event)),
          ),
        ),
      ));

  testWidgets('mostra l\'augurio, anche lungo e con testo grande',
      (tester) async {
    await pump(
        tester,
        const FestiveEvent(SeasonalTheme.birthday,
            title: 'Buon compleanno, Massimiliano Bartolomeo!',
            subtitle: 'Oggi sono 35'));
    expect(tester.takeException(), isNull);
    expect(find.text('Oggi sono 35'), findsOneWidget);
    expect(tester.getSize(find.byType(FestiveGreeting)).width,
        lessThanOrEqualTo(320));
  });

  testWidgets('senza testo non occupa spazio', (tester) async {
    await pump(tester, const FestiveEvent(SeasonalTheme.christmas));
    expect(tester.getSize(find.byType(FestiveGreeting)).height, 0);
  });
}
