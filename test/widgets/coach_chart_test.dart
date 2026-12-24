import 'package:calcetto_tracker/services/coach_chat.dart';
import 'package:calcetto_tracker/widgets/coach_chart.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(
      WidgetTester tester, CoachChartKind kind, Map<String, double> points,
      {double scale = 1}) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 230,
              child: CoachChartView(
                chart: CoachChart(kind: kind, title: 'Titolo', points: [
                  for (final e in points.entries)
                    CoachChartPoint(e.key, e.value),
                ]),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('poche etichette brevi: barre verticali con i nomi sotto',
      (tester) async {
    await show(tester, CoachChartKind.bar, {'Gen': 12, 'Feb': 20});
    expect(find.byType(BarChart), findsOneWidget);
    for (final text in ['Titolo', 'Gen', 'Feb']) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('nomi lunghi o tante voci: una riga per voce, con il valore',
      (tester) async {
    await show(tester, CoachChartKind.bar, {
      'Alessandro Bianchi': 7.5,
      'Massimiliano De Santis': 6.25,
      'Ada': -1,
    });
    expect(find.byType(BarChart), findsNothing);
    for (final text in ['Alessandro Bianchi', '7,5', '6,25', '-1']) {
      expect(find.text(text), findsOneWidget);
    }

    await show(tester, CoachChartKind.bar,
        {for (var i = 1; i <= 15; i++) 'G$i': i.toDouble()});
    expect(find.text('G15'), findsOneWidget);
  });

  testWidgets('le barre sono proporzionali anche se i numeri sono più larghi',
      (tester) async {
    await show(tester, CoachChartKind.bar,
        {'Marco Rossi Bianchi': 7.42, 'Alessandro Verdi': 7});
    final bars = [
      for (final e in find.byType(FractionallySizedBox).evaluate())
        tester
            .getSize(find.descendant(
                of: find.byWidget(e.widget), matching: find.byType(Container)))
            .width
    ];
    expect(bars, hasLength(2));
    expect(bars[1] / bars[0], closeTo(7 / 7.42, 0.001));
  });

  testWidgets('linea lunga: dirada le etichette ma tiene la prima',
      (tester) async {
    await show(tester, CoachChartKind.line,
        {for (var i = 1; i <= 40; i++) '$i/10': i.toDouble()});
    expect(find.text('1/10'), findsOneWidget);
    expect(find.text('2/10'), findsNothing);
  });

  testWidgets('valori tutti uguali, a zero, negativi e testo grande',
      (tester) async {
    for (final kind in CoachChartKind.values) {
      for (final points in [
        {'Gen': 0.0, 'Feb': 0.0},
        {'Gen': 5.0, 'Feb': 5.0},
        {'Gen': -3.0, 'Feb': 4.0},
        {'Gen': 0.001, 'Feb': 1234567.0},
      ]) {
        await show(tester, kind, points);
        await show(tester, kind, points, scale: 2);
      }
    }
  });
}
