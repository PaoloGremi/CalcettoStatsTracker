import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum _Action { edit, delete }

/// Menu ⋮ con Modifica ed Elimina, per le card di giocatori e campi.
class EditDeleteMenu extends StatelessWidget {
  const EditDeleteMenu({
    super.key,
    required this.onEdit,
    required this.onDelete,
    this.iconColor,
    this.iconSize = 18,
  });

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// Null → `AppTheme.textMuted`.
  final Color? iconColor;
  final double iconSize;

  @override
  Widget build(BuildContext context) => PopupMenuButton<_Action>(
        tooltip: 'Azioni',
        padding: EdgeInsets.zero,
        iconSize: iconSize,
        color: AppTheme.surfaceAlt,
        icon: Icon(Icons.more_vert_rounded,
            color: iconColor ?? AppTheme.textMuted),
        onSelected: (action) => switch (action) {
          _Action.edit => onEdit(),
          _Action.delete => onDelete(),
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: _Action.edit,
            child: Row(
              children: [
                Icon(Icons.edit_rounded,
                    color: AppTheme.textSecondary, size: 18),
                const SizedBox(width: 10),
                Text('Modifica', style: TextStyle(color: AppTheme.textPrimary)),
              ],
            ),
          ),
          PopupMenuItem(
            value: _Action.delete,
            child: Row(
              children: [
                Icon(Icons.delete_outline_rounded,
                    color: AppTheme.accentRed, size: 18),
                const SizedBox(width: 10),
                Text('Elimina', style: TextStyle(color: AppTheme.accentRed)),
              ],
            ),
          ),
        ],
      );
}
