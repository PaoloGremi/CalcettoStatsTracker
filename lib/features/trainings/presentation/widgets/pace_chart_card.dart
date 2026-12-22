import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/util/date_formatters.dart';
import '../../../../theme/app_theme.dart';
import '../../domain/services/training_stats.dart';
import '../training_format.dart';
import 'training_choice_chip.dart';

/// Andamento del passo, un punto per corsa. Il passo è disegnato col segno
/// meno così un passo più veloce (meno secondi) sta più in alto. Se ci sono
/// battiti registrati si può passare al loro grafico.
class PaceChartCard extends StatefulWidget {
  const PaceChartCard({
    super.key,
    required this.points,
    this.heartRates = const [],
    this.title = 'Passo medio (min/km)',
    this.emptyMessage = 'Servono almeno 2 corse per vedere l\'andamento',
    this.color,
  });

  final List<PacePoint> points;
  final List<HeartRatePoint> heartRates;
  final String title;
  final String emptyMessage;

  /// Colore della linea; null → `AppTheme.accentBlue`.
  final Color? color;

  @override
  State<PaceChartCard> createState() => _PaceChartCardState();
}

/// Punto da disegnare: più in alto è [y], meglio o di più.
typedef _ChartPoint = ({DateTime date, double y});

class _PaceChartCardState extends State<PaceChartCard> {
  bool _heart = false;

  @override
  Widget build(BuildContext context) {
    final canSwitch = widget.heartRates.isNotEmpty;
    final heart = _heart && canSwitch;
    final List<_ChartPoint> points = heart
        ? [
            for (final p in widget.heartRates)
              (date: p.date, y: p.bpm.toDouble())
          ]
        : [for (final p in widget.points) (date: p.date, y: -p.secondsPerKm)];
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 14, 16, 10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 12),
            child: Text(heart ? 'Battito medio (bpm)' : widget.title,
                style: TextStyle(
                    color: AppTheme.textPrimary, fontWeight: FontWeight.w700)),
          ),
          if (canSwitch)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 12),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final (label, value) in const [
                    ('Passo', false),
                    ('Battito', true),
                  ])
                    TrainingChoiceChip(
                      label: label,
                      selected: heart == value,
                      color: _color(value),
                      onSelected: (_) => setState(() => _heart = value),
                    ),
                ],
              ),
            ),
          if (points.length < 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
              child: Text(
                  heart
                      ? 'Servono almeno 2 uscite con il battito per vedere '
                          'l\'andamento'
                      : widget.emptyMessage,
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
            )
          else ...[
            SizedBox(height: 180, child: _chart(points, heart)),
            Padding(
              padding: const EdgeInsets.only(left: 48, top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatShortDate(points.first.date),
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 10)),
                  Text(formatShortDate(points.last.date),
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 10)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _color(bool heart) =>
      heart ? AppTheme.accentRed : widget.color ?? AppTheme.accentBlue;

  Widget _chart(List<_ChartPoint> points, bool heart) {
    String label(double y) => heart ? '${y.round()}' : formatPace(-y);
    final ys = points.map((p) => p.y);
    final minY = ys.reduce((a, b) => a < b ? a : b) - 10;
    final maxY = ys.reduce((a, b) => a > b ? a : b) + 10;
    final color = _color(heart);
    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: AppTheme.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                if (value == meta.min || value == meta.max) {
                  return const SizedBox.shrink();
                }
                return Text(label(value),
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 10));
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${formatShortDate(points[s.x.toInt()].date)}\n'
                  '${label(s.y)}${heart ? ' bpm' : '/km'}',
                  const TextStyle(color: Colors.white, fontSize: 11),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < points.length; i++)
                FlSpot(i.toDouble(), points[i].y),
            ],
            isCurved: true,
            preventCurveOverShooting: true,
            color: color,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData:
                BarAreaData(show: true, color: color.withValues(alpha: 0.12)),
          ),
        ],
      ),
    );
  }
}
