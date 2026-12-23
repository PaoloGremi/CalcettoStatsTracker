import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Elenca ciò che sembra strano e chiede se salvare lo stesso. True se non
/// c'è nessun dubbio o se si conferma, false se si vuole correggere.
Future<bool> confirmDoubts(BuildContext context, List<String> doubts) async {
  if (doubts.isEmpty) return true;
  final save = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: const Text('È tutto giusto?'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, doubt) in doubts.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: Text(doubts.length == 1 ? doubt : '• $doubt'),
            ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Salva comunque',
                style: TextStyle(color: AppTheme.textSecondary))),
        TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Correggi')),
      ],
    ),
  );
  return save ?? false;
}
