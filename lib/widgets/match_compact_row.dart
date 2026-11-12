import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/match_model.dart';
import '../screens/match_detail_screen.dart';
import '../services/match_history.dart';
import '../theme/app_theme.dart';
import 'match_ui.dart';

enum _RowAction { edit, delete }

/// Partita su una riga sola (data, campo, risultato): la vista compatta
/// dello storico. Stessi colori e stesso esito di `MatchCard`.
class MatchCompactRow extends StatelessWidget {
  final MatchModel match;
  final String? mainPlayerId;

  const MatchCompactRow({required this.match, this.mainPlayerId, super.key});

  @override
  Widget build(BuildContext context) {
    final mine = outcomeFor(match, mainPlayerId);
    final accent = matchAccent(match, mine);
    final votesMissing = MatchHistory.votesMissing(match);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Material(
        color: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MatchDetailScreen(match: match)),
          ),
          child: Stack(
            children: [
              // Banda del colore dell'esito
              Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 4,
                  child: ColoredBox(color: accent)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 0, 10),
                child: Row(
                  children: [
                    // Giorno + mese
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 34),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            DateFormat('dd').format(match.date),
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              height: 1,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            DateFormat('MMM', 'it_IT')
                                .format(match.date)
                                .toUpperCase(),
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Campo + giorno della settimana e ora
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            matchLocationLabel(context, match).toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text.rich(
                            TextSpan(
                              text: DateFormat('EEE · HH:mm', 'it_IT')
                                  .format(match.date),
                              children: [
                                if (votesMissing)
                                  TextSpan(
                                    text: ' · voti mancanti',
                                    style: TextStyle(
                                        color: AppTheme.accentOrange,
                                        fontWeight: FontWeight.w800),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: AppTheme.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Risultato (Bianchi : Colorati)
                    Text(
                      '${match.scoreA} : ${match.scoreB}',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    // Esito del giocatore principale
                    if (mine != null) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.12),
                          border:
                              Border.all(color: accent.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          mine.label,
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                      ),
                    ],
                    SizedBox(
                      width: 36,
                      child: PopupMenuButton<_RowAction>(
                        tooltip: 'Azioni',
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                        color: AppTheme.surfaceAlt,
                        icon: Icon(Icons.more_vert_rounded,
                            color: AppTheme.textMuted),
                        onSelected: (action) => switch (action) {
                          _RowAction.edit => openEditMatch(context, match),
                          _RowAction.delete =>
                            confirmDeleteMatch(context, match),
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: _RowAction.edit,
                            child: Row(
                              children: [
                                Icon(Icons.edit_rounded,
                                    color: AppTheme.textSecondary, size: 18),
                                const SizedBox(width: 10),
                                Text('Modifica',
                                    style:
                                        TextStyle(color: AppTheme.textPrimary)),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: _RowAction.delete,
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline_rounded,
                                    color: AppTheme.accentRed, size: 18),
                                const SizedBox(width: 10),
                                Text('Elimina',
                                    style:
                                        TextStyle(color: AppTheme.accentRed)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
