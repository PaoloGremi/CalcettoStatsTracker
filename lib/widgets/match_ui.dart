import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/match_model.dart';
import '../screens/edit_match_screen.dart';
import '../services/data_service.dart';
import '../services/player_stats_summary.dart' show MatchOutcome;
import '../theme/app_theme.dart';

/// Pezzi condivisi tra la card e la riga compatta di una partita.

/// Nome del campo: `match.fieldLocation` è l'id di un `FieldModel`, oppure
/// un'etichetta libera nei dati più vecchi.
String matchLocationLabel(BuildContext context, MatchModel match) =>
    matchLocationLabelOf(
        Provider.of<DataService>(context, listen: false), match);

/// Come [matchLocationLabel], per chi non ha un `BuildContext` a portata.
String matchLocationLabelOf(DataService data, MatchModel match) {
  final field = data.getFieldById(match.fieldLocation);
  if (field != null) return field.name;
  return match.fieldLocation == 'Other'
      ? 'Campo Sportivo'
      : match.fieldLocation;
}

/// Colore della partita. Con [mine] (esito del giocatore principale) è
/// verde/oro/rosso per vittoria/pareggio/sconfitta; senza, segue la squadra
/// vincente come prima (verde Bianchi, rosso Colorati).
Color matchAccent(MatchModel match, MatchOutcome? mine) {
  if (mine != null) {
    return switch (mine) {
      MatchOutcome.win => AppTheme.accentGreen,
      MatchOutcome.draw => AppTheme.accentGold,
      MatchOutcome.loss => AppTheme.accentRed,
    };
  }
  if (match.scoreA > match.scoreB) return AppTheme.accentGreen;
  if (match.scoreB > match.scoreA) return AppTheme.accentRed;
  return AppTheme.accentGold;
}

String matchResultLabel(MatchModel match, MatchOutcome? mine) {
  if (mine != null) {
    return switch (mine) {
      MatchOutcome.win => 'VITTORIA',
      MatchOutcome.draw => 'PAREGGIO',
      MatchOutcome.loss => 'SCONFITTA',
    };
  }
  if (match.scoreA > match.scoreB) return 'VITTORIA BIANCHI';
  if (match.scoreB > match.scoreA) return 'VITTORIA COLORATI';
  return 'PAREGGIO';
}

void openEditMatch(BuildContext context, MatchModel match) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditMatchScreen(match: match)),
    );

/// Chiede conferma e, se confermato, elimina la partita. Ritorna `true` se
/// la partita è stata eliminata.
Future<bool> confirmDeleteMatch(BuildContext context, MatchModel match) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: AppTheme.accentRed.withValues(alpha: 0.4))),
      title: FifaLabel('Elimina partita?',
          color: AppTheme.accentRed, fontSize: 11),
      content: Text('La partita verrà rimossa con voti, gol e premi assegnati.',
          style: TextStyle(color: AppTheme.textSecondary)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: FifaLabel('No', color: AppTheme.textSecondary)),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentRed,
              foregroundColor: Colors.white),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('ELIMINA'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  await Provider.of<DataService>(context, listen: false).deleteMatch(match.id);
  return true;
}

/// Pulsante quadrato per un'azione sulla partita (modifica, elimina), usato
/// nella card dello storico e nel dettaglio.
class MatchActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const MatchActionButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }
}
