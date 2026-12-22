import 'package:flutter/material.dart';

import '../../../../theme/app_theme.dart';

/// Chip di scelta del modulo allenamenti. Il testo ha un colore esplicito:
/// quello predefinito della chip selezionata è nero anche nel tema scuro.
class TrainingChoiceChip extends StatelessWidget {
  const TrainingChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.color,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final Color color;
  final ValueChanged<bool> onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        avatar: icon == null ? null : Icon(icon, size: 18, color: color),
        label: Text(label),
        labelStyle: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500),
        selected: selected,
        showCheckmark: false,
        backgroundColor: AppTheme.surface,
        selectedColor: color.withValues(alpha: 0.25),
        side: BorderSide(color: selected ? color : AppTheme.border),
        onSelected: onSelected,
      );
}
