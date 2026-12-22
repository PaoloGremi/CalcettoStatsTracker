import 'package:flutter/material.dart';

import '../../../../theme/app_theme.dart';
import '../../domain/entities/training.dart';
import '../training_format.dart';

/// Estremi dello slider del passo, in secondi al km.
({int min, int max}) paceRangeOf(TrainingType type) =>
    type == TrainingType.walking
        ? (min: 7 * 60, max: 20 * 60)
        : (min: 3 * 60, max: 10 * 60);

/// Passo di partenza quando non si sa ancora nulla.
int defaultPaceOf(TrainingType type) =>
    type == TrainingType.walking ? 12 * 60 : 6 * 60;

/// Nome a sinistra e valore a destra; con testo molto grande va a capo.
class SliderHeader extends StatelessWidget {
  const SliderHeader({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(label,
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 15, fontWeight: FontWeight.w900)),
          ],
        ),
      );
}

/// Passo al km scelto con uno slider a scatti di 5 secondi, più − e + per il
/// singolo secondo. [pace] può stare fuori da [range] (tempo scritto a mano):
/// il valore mostrato resta quello vero e il cursore si ferma al bordo.
class PaceSlider extends StatelessWidget {
  const PaceSlider({
    super.key,
    required this.label,
    required this.pace,
    required this.fallback,
    required this.range,
    required this.color,
    required this.onChanged,
  });

  static const _step = 5;

  final String label;

  /// Null se non ancora indicato: il cursore sta su [fallback].
  final int? pace;
  final int fallback;
  final ({int min, int max}) range;
  final Color color;
  final ValueChanged<int> onChanged;

  void _nudge(int by) => onChanged(((pace ?? fallback) + by).clamp(60, 3600));

  @override
  Widget build(BuildContext context) {
    final value = pace ?? fallback;
    final shown = pace == null ? '—' : '${formatPace(value.toDouble())}/km';
    return Column(
      children: [
        SliderHeader(
          label: label,
          value: shown,
          color: pace == null ? AppTheme.textMuted : color,
        ),
        Row(
          children: [
            _NudgeButton(
              icon: Icons.remove_rounded,
              tooltip: '$label: 1 secondo in meno',
              onPressed: () => _nudge(-1),
            ),
            Expanded(
              child: SliderTheme(
                // Una tacca ogni 5 secondi sarebbe una riga di puntini.
                data: SliderTheme.of(context)
                    .copyWith(tickMarkShape: SliderTickMarkShape.noTickMark),
                child: Slider(
                  min: range.min.toDouble(),
                  max: range.max.toDouble(),
                  divisions: (range.max - range.min) ~/ _step,
                  value: value.clamp(range.min, range.max).toDouble(),
                  activeColor: pace == null ? AppTheme.textMuted : color,
                  semanticFormatterCallback: (v) =>
                      '$label, ${formatPace(v)} al chilometro',
                  onChanged: (v) => onChanged(v.round()),
                  // Toccare il cursore dov'è già non chiama onChanged.
                  onChangeEnd: (v) {
                    if (pace == null) onChanged(v.round());
                  },
                ),
              ),
            ),
            _NudgeButton(
              icon: Icons.add_rounded,
              tooltip: '$label: 1 secondo in più',
              onPressed: () => _nudge(1),
            ),
          ],
        ),
      ],
    );
  }
}

class _NudgeButton extends StatelessWidget {
  const _NudgeButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon, size: 20, color: AppTheme.textSecondary),
        tooltip: tooltip,
        onPressed: onPressed,
      );
}

/// Fatica percepita: 0 sullo slider vuol dire "non indicata" (null).
class EffortSlider extends StatelessWidget {
  const EffortSlider({
    super.key,
    required this.effort,
    required this.color,
    required this.onChanged,
  });

  final int? effort;
  final Color color;
  final ValueChanged<int?> onChanged;

  static String _describe(int? effort) => switch (effort) {
        null => 'Non indicata',
        <= 2 => '$effort · Molto leggera',
        <= 4 => '$effort · Leggera',
        <= 6 => '$effort · Media',
        <= 8 => '$effort · Dura',
        _ => '$effort · Massima',
      };

  @override
  Widget build(BuildContext context) => Column(
        children: [
          SliderHeader(
            label: 'Fatica',
            value: _describe(effort),
            color: effort == null ? AppTheme.textMuted : color,
          ),
          Slider(
            key: const Key('effort_slider'),
            max: RunLimits.effort.max.toDouble(),
            divisions: RunLimits.effort.max,
            value: (effort ?? 0).toDouble(),
            activeColor: color,
            semanticFormatterCallback: (v) =>
                'Fatica: ${_describe(v == 0 ? null : v.round())}',
            onChanged: (v) => onChanged(v == 0 ? null : v.round()),
          ),
        ],
      );
}
