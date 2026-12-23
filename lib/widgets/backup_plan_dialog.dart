import 'package:flutter/material.dart';

import '../services/backup_csv.dart';
import '../services/backup_import.dart';
import '../theme/app_theme.dart';

/// Riepilogo di ciò che un ripristino scriverebbe, da confermare. Torna true
/// se l'utente conferma.
class BackupPlanDialog extends StatelessWidget {
  const BackupPlanDialog({super.key, required this.plan});

  final BackupPlan plan;

  @override
  Widget build(BuildContext context) {
    final missing = plan.missingPlayers;
    // Prima ciò che si importa, poi i file scartati.
    int rank(BackupFileReport f) =>
        (f.rejected == null ? 0 : 100) + (f.kind?.index ?? 50);
    final files = [...plan.files]..sort((a, b) => rank(a).compareTo(rank(b)));
    return AlertDialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppTheme.border),
      ),
      title: FifaLabel(
          plan.isEmpty ? 'Niente da importare' : 'Importare questi dati?',
          color: AppTheme.accentGold,
          fontSize: 11),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final file in files) _FileRow(file: file),
              if (missing > 0)
                _Line(
                  icon: Icons.warning_amber_rounded,
                  color: AppTheme.accentOrange,
                  title: missing == 1
                      ? 'Un giocatore delle partite non c\'è'
                      : '$missing giocatori delle partite non ci sono',
                  details: const ['Aggiungi anche players.csv'],
                ),
            ],
          ),
        ),
      ),
      actions: plan.isEmpty
          ? [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: FifaLabel('Chiudi', color: AppTheme.textSecondary),
              ),
            ]
          : [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: FifaLabel('Annulla', color: AppTheme.textSecondary),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('IMPORTA'),
              ),
            ],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.file});

  final BackupFileReport file;

  /// Righe saltate mostrate per esteso.
  static const _shownProblems = 3;

  @override
  Widget build(BuildContext context) {
    final rejected = file.rejected;
    if (rejected != null) {
      final harmless = file.kind == BackupKind.stats;
      return _Line(
        icon: harmless ? Icons.info_outline_rounded : Icons.block_rounded,
        color: harmless ? AppTheme.textSecondary : AppTheme.accentRed,
        title: file.fileName,
        details: [rejected],
      );
    }

    final kind = file.kind!;
    final fresh = file.count - file.existing;
    final problems = file.problems;
    final hidden = problems.length - _shownProblems;
    return _Line(
      icon: problems.isEmpty
          ? Icons.check_circle_rounded
          : Icons.warning_amber_rounded,
      color: problems.isEmpty ? AppTheme.accentGreen : AppTheme.accentOrange,
      title: kind.count(file.count),
      details: [
        if (file.existing > 0)
          switch (kind) {
            BackupKind.trainings =>
              '$fresh da aggiungere, ${file.existing} già presenti (non cambiano)',
            _ => '$fresh da aggiungere, ${file.existing} da sovrascrivere',
          },
        if (kind == BackupKind.settings && file.count > 0)
          'Sostituiscono quelli nell\'app',
        if (problems.isNotEmpty)
          problems.length == 1
              ? '1 riga saltata'
              : '${problems.length} righe saltate',
        for (final p in problems.take(_shownProblems)) '· $p',
        if (hidden > 0) '· e altre $hidden',
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.color,
    required this.title,
    required this.details,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<String> details;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                  for (final d in details)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(d,
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12)),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}
