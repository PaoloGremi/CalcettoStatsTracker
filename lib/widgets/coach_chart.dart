import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../services/coach_chat.dart';

/// Grafico dentro un messaggio del Coach AI. La bolla è stretta: le barre
/// sono verticali quando le etichette ci stanno, altrimenti una riga per voce.
class CoachChartView extends StatelessWidget {
  const CoachChartView({super.key, required this.chart});

  final CoachChart chart;

  static const _color = Colors.greenAccent;
  static const _grid = Color(0xFF1E2D45);
  static const _label = TextStyle(color: Color(0xFF8A95B0), fontSize: 11);
  static const _value = TextStyle(
      color: Color(0xFFF0F4FF), fontSize: 11, fontWeight: FontWeight.w700);
  static const _maxVerticalBars = 7;

  List<CoachChartPoint> get _points => chart.points;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: chart.describe(),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (chart.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(chart.title,
                  style: const TextStyle(
                      color: Color(0xFFF0F4FF),
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
            ),
          LayoutBuilder(builder: (context, constraints) {
            final width = constraints.maxWidth;
            if (chart.kind == CoachChartKind.line) {
              return SizedBox(height: 200, child: _line(context, width));
            }
            final slot = width / _points.length - 4;
            final fits = _points.length <= _maxVerticalBars &&
                max(_widestLabel(context), _widestValue(context)) <= slot;
            return fits
                ? SizedBox(height: 200, child: _verticalBars(context, width))
                : _rows(context, width);
          }),
        ],
      ),
    );
  }

  double _widest(
      BuildContext context, Iterable<String> texts, TextStyle style) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var widest = 0.0;
    for (final text in texts) {
      painter
        ..text = TextSpan(
            text: text, style: DefaultTextStyle.of(context).style.merge(style))
        ..layout();
      widest = max(widest, painter.width);
    }
    painter.dispose();
    return widest;
  }

  double _widestLabel(BuildContext context) =>
      _widest(context, _points.map((p) => p.label), _label);

  double _widestValue(BuildContext context) =>
      _widest(context, _points.map((p) => formatChartValue(p.value)), _value);

  /// Altezza della riga di etichette sotto il grafico.
  double _bottomSize(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(18) + 8;

  Widget _bottomTitle(double x, TitleMeta meta) {
    final i = x.round();
    if (x != i || i < 0 || i >= _points.length) return const SizedBox();
    return SideTitleWidget(
      axisSide: meta.axisSide,
      fitInside:
          SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
      child: Text(_points[i].label, style: _label, maxLines: 1),
    );
  }

  Widget _line(BuildContext context, double width) {
    final values = _points.map((p) => p.value);
    final axis = _Axis.around(values.reduce(min), values.reduce(max));
    final left = MediaQuery.textScalerOf(context).scale(30) + 8;
    final perLabel = _widestLabel(context) + 10;
    final visible = max(2, (width - left) ~/ perLabel);
    final every = max(1, ((_points.length - 1) / (visible - 1)).ceil());

    return LineChart(LineChartData(
      minY: axis.min,
      maxY: axis.max,
      borderData: FlBorderData(show: false),
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: axis.step,
        getDrawingHorizontalLine: (_) =>
            const FlLine(color: _grid, strokeWidth: 1),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: left,
            interval: axis.step,
            getTitlesWidget: (y, meta) => SideTitleWidget(
              axisSide: meta.axisSide,
              child: Text(formatChartValue(y), style: _label, maxLines: 1),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: _bottomSize(context),
            interval: 1,
            getTitlesWidget: (x, meta) => x.round() % every == 0
                ? _bottomTitle(x, meta)
                : const SizedBox(),
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipColor: (_) => const Color(0xFF0A0E1A),
          getTooltipItems: (spots) => [
            for (final s in spots)
              LineTooltipItem(
                  '${_points[s.x.round()].label}: ${formatChartValue(s.y)}',
                  _value),
          ],
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          isCurved: true,
          preventCurveOverShooting: true,
          barWidth: 3,
          color: _color,
          dotData: FlDotData(show: _points.length <= 12),
          spots: [
            for (final (i, p) in _points.indexed) FlSpot(i.toDouble(), p.value),
          ],
        ),
      ],
    ));
  }

  Widget _verticalBars(BuildContext context, double width) {
    final values = _points.map((p) => p.value);
    final top = max(0.0, values.reduce(max));
    final bottom = min(0.0, values.reduce(min));
    final span = top == bottom ? 1.0 : top - bottom;

    return BarChart(BarChartData(
      alignment: BarChartAlignment.spaceAround,
      // Spazio per i valori scritti sopra (o sotto, se negativi) alle barre.
      maxY: top + span * 0.15,
      minY: bottom == 0 ? 0 : bottom - span * 0.15,
      borderData: FlBorderData(show: false),
      gridData: const FlGridData(show: false),
      extraLinesData: ExtraLinesData(horizontalLines: [
        HorizontalLine(y: 0, color: _grid, strokeWidth: 1)
      ]),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: const AxisTitles(),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _bottomSize(context),
              getTitlesWidget: _bottomTitle),
        ),
      ),
      barTouchData: BarTouchData(
        enabled: false,
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => Colors.transparent,
          tooltipPadding: EdgeInsets.zero,
          tooltipMargin: 4,
          getTooltipItem: (group, _, rod, __) =>
              BarTooltipItem(formatChartValue(rod.toY), _value),
        ),
      ),
      barGroups: [
        for (final (i, p) in _points.indexed)
          BarChartGroupData(
            x: i,
            showingTooltipIndicators: const [0],
            barRods: [
              BarChartRodData(
                toY: p.value,
                color: _color,
                width: min(22, width / _points.length * 0.5),
                borderRadius: p.value < 0
                    ? const BorderRadius.vertical(bottom: Radius.circular(4))
                    : const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ],
          ),
      ],
    ));
  }

  Widget _rows(BuildContext context, double width) {
    // Colonna uguale per tutte le righe, altrimenti le barre non sarebbero
    // confrontabili tra loro.
    final valueWidth = min(width * 0.4, _widestValue(context).ceilToDouble());
    final largest =
        _points.map((p) => p.value.abs()).reduce(max).clamp(1e-9, 1e300);
    return Column(
      children: [
        for (final p in _points)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: width * 0.36,
                  child: Text(p.label,
                      style: _label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: p.value.abs() / largest,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          // Sotto zero la barra è spenta: il segno è nel valore.
                          color: p.value < 0
                              ? _color.withValues(alpha: 0.35)
                              : _color,
                          borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(4)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: valueWidth,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(formatChartValue(p.value), style: _value),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Asse verticale con pochi valori tondi che contengono tutti i punti.
class _Axis {
  const _Axis(this.min, this.max, this.step);

  factory _Axis.around(double low, double high) {
    // Parte da zero quando i valori non ne sono lontani, così le differenze
    // non sembrano più grandi di quello che sono.
    var from = low >= 0 && low < high * 0.5 ? 0.0 : low;
    var to = high;
    if (from == to) {
      from -= 1;
      to += 1;
    }
    final rough = (to - from) / 3;
    final power = pow(10, (log(rough) / ln10).floor()).toDouble();
    final step =
        [1, 2, 5, 10].map((m) => m * power).firstWhere((s) => s >= rough);
    return _Axis((from / step).floor() * step, (to / step).ceil() * step, step);
  }

  final double min;
  final double max;
  final double step;
}
