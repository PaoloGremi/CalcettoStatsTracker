import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/network/openai_service.dart';
import '../core/util/date_formatters.dart';
import '../core/util/player_lookup.dart';
import '../models/match_model.dart';
import '../services/data_service.dart';
import '../services/match_chronicle.dart';
import '../services/match_history.dart';
import '../widgets/match_ui.dart';
import 'player_stats_screen.dart';
import 'settings_screen.dart';
import 'vote_screen.dart';
import '../widgets/player_avatar.dart';
import '../theme/app_theme.dart';
import 'package:gal/gal.dart';

class MatchDetailScreen extends StatefulWidget {
  final MatchModel match;
  const MatchDetailScreen({required this.match, super.key});

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen> {
  String? _mainPlayerId;

  @override
  void initState() {
    super.initState();
    AppSettings.load().then((s) {
      if (mounted) setState(() => _mainPlayerId = s.mainPlayerId);
    });
  }

  void _openVotes(MatchModel match) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VoteScreen(match: match)),
      );

  Future<void> _delete(MatchModel match) async {
    final deleted = await confirmDeleteMatch(context, match);
    if (deleted && mounted) Navigator.pop(context);
  }

  /// Giocatori ordinati per voto decrescente; chi non ha voto resta in
  /// fondo, a parità vale l'ordine di inserimento.
  List<String> _byVote(List<String> ids, MatchModel match) {
    final order = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    return [...ids]..sort((a, b) {
        final diff = (match.votes[b] ?? 0).compareTo(match.votes[a] ?? 0);
        return diff != 0 ? diff : order[a]!.compareTo(order[b]!);
      });
  }

  /// Media dei voti della squadra; `null` se nessuno è stato votato.
  double? _teamAverage(List<String> ids, MatchModel match) {
    final votes = [
      for (final id in ids)
        if ((match.votes[id] ?? 0) > 0) match.votes[id]!,
    ];
    if (votes.isEmpty) return null;
    return votes.reduce((a, b) => a + b) / votes.length;
  }

  /// Marcatori di una squadra ("Paolo ×2"), dal più prolifico.
  List<String> _scorers(List<String> ids, MatchModel match) {
    final scorers = [
      for (final id in ids)
        if ((match.goals[id] ?? 0) > 0) (id: id, goals: match.goals[id]!),
    ];
    final order = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    scorers.sort((a, b) {
      final diff = b.goals.compareTo(a.goals);
      return diff != 0 ? diff : order[a.id]!.compareTo(order[b.id]!);
    });
    return [
      for (final s in scorers)
        s.goals > 1
            ? '${resolvePlayerName(s.id)} ×${s.goals}'
            : resolvePlayerName(s.id),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final data = Provider.of<DataService>(context);
    // Modifiche e voti salvano una nuova istanza della partita: rileggo
    // quella corrente invece di mostrare quella ricevuta all'apertura.
    final match = data.getMatchById(widget.match.id) ?? widget.match;

    final mainId = _mainPlayerId;
    final mine = mainId != null && data.getPlayerById(mainId) != null
        ? outcomeFor(match, mainId)
        : null;
    final accent = matchAccent(match, mine);
    final mvpName = resolvePlayerName(match.mvp);
    final hustleName = resolvePlayerName(match.hustlePlayer);
    final bestGoalName = resolvePlayerName(match.bestGoalPlayer);
    final scorersA = _scorers(match.teamA, match);
    final scorersB = _scorers(match.teamB, match);
    final field = data.getFieldById(match.fieldLocation);
    final fieldImage = field?.imagePath;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Dettaglio Partita',
            color: AppTheme.textPrimary, fontSize: 13),
        actions: [
          IconButton(
            tooltip: 'Prima Pagina',
            icon: Icon(Icons.newspaper_rounded, color: AppTheme.accentGold),
            onPressed: () => _showGenerationMenu(context, match),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Scoreboard ────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(color: accent.withValues(alpha: 0.12), blurRadius: 20)
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: accent.withValues(alpha: 0.3)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ColoredBox(
                color: AppTheme.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FieldBanner(
                      imagePath:
                          fieldImage != null && File(fieldImage).existsSync()
                              ? fieldImage
                              : null,
                      fieldName: matchLocationLabel(context, match),
                      date: DateFormat('EEEE dd MMMM yyyy · HH:mm', 'it_IT')
                          .format(match.date),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _TeamScore('Bianchi', match.scoreA, accent,
                                  match.scoreA > match.scoreB),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 0, 14, 14),
                                child: Text(':',
                                    style: TextStyle(
                                        color: accent.withValues(alpha: 0.4),
                                        fontSize: 36,
                                        fontWeight: FontWeight.w200,
                                        height: 1)),
                              ),
                              _TeamScore('Colorati', match.scoreB, accent,
                                  match.scoreB > match.scoreA),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FifaBadge(matchResultLabel(match, mine),
                              color: accent),

                          // Marcatori: una riga per squadra, accostata al
                          // pallone centrale
                          if (scorersA.isNotEmpty || scorersB.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                    child: _ScorerLine(scorersA,
                                        align: TextAlign.end)),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child:
                                      Text('⚽', style: TextStyle(fontSize: 11)),
                                ),
                                Expanded(
                                    child: _ScorerLine(scorersB,
                                        align: TextAlign.start)),
                              ],
                            ),
                          ],

                          // Premi
                          if (mvpName.isNotEmpty ||
                              hustleName.isNotEmpty ||
                              bestGoalName.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Container(height: 1, color: AppTheme.border),
                            const SizedBox(height: 14),
                            Wrap(
                              alignment: WrapAlignment.spaceEvenly,
                              spacing: 16,
                              runSpacing: 10,
                              children: [
                                if (mvpName.isNotEmpty)
                                  _AwardChip('👑', 'MVP', mvpName,
                                      AppTheme.accentGold),
                                if (hustleName.isNotEmpty)
                                  _AwardChip('🔥', 'COMBATTIVO', hustleName,
                                      AppTheme.accentOrange),
                                if (bestGoalName.isNotEmpty)
                                  _AwardChip('⚽', 'BEST GOAL', bestGoalName,
                                      AppTheme.accentGreen),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Azioni, come nella card dello storico
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceAlt,
                        border: Border(
                          top: BorderSide(
                              color: accent.withValues(alpha: 0.18), width: 1),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          MatchActionButton(
                            icon: Icons.edit_rounded,
                            color: AppTheme.accentGold,
                            tooltip: 'Modifica',
                            onTap: () => openEditMatch(context, match),
                          ),
                          const SizedBox(width: 8),
                          MatchActionButton(
                            icon: Icons.delete_outline_rounded,
                            color: AppTheme.accentRed,
                            tooltip: 'Elimina',
                            onTap: () => _delete(match),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Avviso voti mancanti ──────────────────────────────
          if (MatchHistory.votesMissing(match)) ...[
            const SizedBox(height: 12),
            _MissingVotesBanner(onVote: () => _openVotes(match)),
          ],

          // ── Team A ────────────────────────────────────────────
          _TeamHeader('Squadra Bianca', AppTheme.accentBlue,
              _teamAverage(match.teamA, match)),
          ..._byVote(match.teamA, match)
              .map((id) => _PlayerDetailTile(playerId: id, match: match)),

          // ── Team B ────────────────────────────────────────────
          _TeamHeader('Squadra Colorata', AppTheme.accentOrange,
              _teamAverage(match.teamB, match)),
          ..._byVote(match.teamB, match)
              .map((id) => _PlayerDetailTile(playerId: id, match: match)),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _showGenerationMenu(BuildContext pageContext, MatchModel match) {
    showModalBottomSheet(
      context: pageContext,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: FifaLabel(
                    'Scegli il formato della Prima Pagina',
                    color: AppTheme.textPrimary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                ListTile(
                  leading: Icon(Icons.article_rounded,
                      color: AppTheme.accentGold, size: 28),
                  title: Text(
                    'Cronaca Testuale AI',
                    style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Genera il testo in stile Gazzetta dello Sport',
                    style:
                        TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                  trailing:
                      Icon(Icons.chevron_right, color: AppTheme.textMuted),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.of(pageContext).push(
                      MaterialPageRoute(
                        builder: (_) => MatchNewspaperScreen(match: match),
                      ),
                    );
                  },
                ),
                Divider(color: AppTheme.border, height: 20),
                ListTile(
                  leading: Icon(Icons.image_rounded,
                      color: AppTheme.accentGreen, size: 28),
                  title: Text(
                    'Copertina Illustrata AI',
                    style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Genera una vignetta/immagine epica della partita',
                    style:
                        TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                  trailing:
                      Icon(Icons.chevron_right, color: AppTheme.textMuted),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showDialog(
                      context: pageContext,
                      builder: (dialogContext) => AlertDialog(
                        backgroundColor: AppTheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                              color:
                                  AppTheme.accentGreen.withValues(alpha: 0.3)),
                        ),
                        title: Row(
                          children: [
                            Icon(Icons.image_rounded,
                                color: AppTheme.accentGreen, size: 20),
                            SizedBox(width: 8),
                            FifaLabel('GENERA COPERTINA AI',
                                color: AppTheme.textPrimary, fontSize: 13),
                          ],
                        ),
                        content: Text(
                          'Verrà generata un\'immagine con l\'AI di OpenAI (${OpenAiService.imageModel}).\n\n'
                          'Ogni generazione ha un costo non irrisorio sulla tua chiave API OpenAI. '
                          'Vuoi procedere?',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: Text(
                              'ANNULLA',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.pop(dialogContext);
                              Navigator.of(pageContext).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      MatchImageGenerationScreen(match: match),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentGreen,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'GENERA',
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Color _voteColor(double v) {
  if (v >= 8) return AppTheme.accentGreen;
  if (v >= 6.5) return AppTheme.accentGold;
  if (v >= 5) return AppTheme.accentOrange;
  return AppTheme.accentRed;
}

Color _roleColor(String role) => switch (role) {
      'P' => AppTheme.accentGold,
      'D' => AppTheme.accentBlue,
      'C' => AppTheme.accentGreen,
      'A' => AppTheme.accentRed,
      _ => AppTheme.textMuted,
    };

/// Foto del campo con nome e data in sovrimpressione.
class _FieldBanner extends StatelessWidget {
  final String? imagePath;
  final String fieldName;
  final String date;
  const _FieldBanner(
      {required this.imagePath, required this.fieldName, required this.date});

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: imagePath != null
                ? Image.file(File(imagePath!), fit: BoxFit.cover)
                : Image.asset('assets/images/sfondoPalloneGenerico.png',
                    fit: BoxFit.cover),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.3),
                    Colors.black.withValues(alpha: 0.82),
                  ],
                ),
              ),
            ),
          ),
          // Il testo dà l'altezza al banner, così segue il testo ingrandito.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 36, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.sports_soccer,
                        color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        fieldName.toUpperCase(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  date.toUpperCase(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

/// Nome della squadra sopra il suo punteggio.
class _TeamScore extends StatelessWidget {
  final String team;
  final int score;
  final Color accent;
  final bool isWinner;
  const _TeamScore(this.team, this.score, this.accent, this.isWinner);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 78,
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: FifaLabel(team,
                  color: isWinner ? accent : AppTheme.textSecondary,
                  fontSize: 9),
            ),
            const SizedBox(height: 6),
            Container(
              width: 70,
              height: 70,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isWinner
                    ? accent.withValues(alpha: 0.12)
                    : AppTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isWinner
                      ? accent.withValues(alpha: 0.55)
                      : AppTheme.border,
                  width: isWinner ? 2 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$score',
                  style: TextStyle(
                    color: isWinner ? accent : AppTheme.textMuted,
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Marcatori di una squadra su una riga sola ("Aldo ×2 · Paolo"); va a
/// capo al massimo una volta, poi si tronca.
class _ScorerLine extends StatelessWidget {
  final List<String> scorers;
  final TextAlign align;
  const _ScorerLine(this.scorers, {required this.align});

  @override
  Widget build(BuildContext context) => Text(
        scorers.join(' · '),
        textAlign: align,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      );
}

class _AwardChip extends StatelessWidget {
  final String emoji, label, name;
  final Color color;
  const _AwardChip(this.emoji, this.label, this.name, this.color);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 120),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: FifaLabel(label,
                  color: color.withValues(alpha: 0.6), fontSize: 9),
            ),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: color, fontSize: 13, fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

class _MissingVotesBanner extends StatelessWidget {
  final VoidCallback onVote;
  const _MissingVotesBanner({required this.onVote});

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.accentOrange;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.rate_review_outlined, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Mancano dei voti per questa partita',
                style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: onVote,
            child: FifaLabel('Vota', color: color, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

/// Intestazione di una squadra, con la media dei voti a destra.
class _TeamHeader extends StatelessWidget {
  final String title;
  final Color accent;
  final double? average;
  const _TeamHeader(this.title, this.accent, this.average);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Container(
                width: 3,
                height: 18,
                color: accent,
                margin: const EdgeInsets.only(right: 10)),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: FifaLabel(title, color: accent, fontSize: 11),
              ),
            ),
            if (average != null) ...[
              const SizedBox(width: 10),
              Text('MEDIA ',
                  style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5)),
              Text(average!.toStringAsFixed(1),
                  style: TextStyle(
                      color: _voteColor(average!),
                      fontSize: 14,
                      fontWeight: FontWeight.w900)),
            ],
          ],
        ),
      );
}

class _PlayerDetailTile extends StatelessWidget {
  final String playerId;
  final MatchModel match;
  const _PlayerDetailTile({required this.playerId, required this.match});

  @override
  Widget build(BuildContext context) {
    final player = Provider.of<DataService>(context, listen: false)
        .getPlayerById(playerId);
    final name = player?.name ?? 'Sconosciuto';
    final role = player?.role ?? '';
    final voto = match.votes[playerId] ?? 0.0;
    final commento = match.comments[playerId] ?? '';
    final goals = match.goals[playerId] ?? 0;
    final accent = _voteColor(voto);
    final isMvp = match.mvp == playerId;
    final isHustle = match.hustlePlayer == playerId;
    final isBestGoal = match.bestGoalPlayer == playerId;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isMvp
                ? AppTheme.accentGold.withValues(alpha: 0.4)
                : isHustle
                    ? AppTheme.accentOrange.withValues(alpha: 0.4)
                    : isBestGoal
                        ? AppTheme.accentGreen.withValues(alpha: 0.4)
                        : AppTheme.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // Tocco: scheda statistiche del giocatore
          onTap: player == null
              ? null
              : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => PlayerStatsScreen(player: player)),
                  ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    if (player != null)
                      PlayerAvatar(
                          name: player.name,
                          icon: player.icon,
                          imagePath: player.imagePath,
                          radius: 22)
                    else
                      const CircleAvatar(radius: 22, child: Icon(Icons.person)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(name.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: AppTheme.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2)),
                              ),
                              if (role.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                FifaBadge(role, color: _roleColor(role)),
                              ],
                              if (isMvp) ...[
                                const SizedBox(width: 4),
                                const Text('👑',
                                    style: TextStyle(fontSize: 14)),
                              ],
                              if (isHustle) ...[
                                const SizedBox(width: 4),
                                const Text('🔥',
                                    style: TextStyle(fontSize: 14)),
                              ],
                              if (isBestGoal) ...[
                                const SizedBox(width: 4),
                                const Text('⚽', style: TextStyle(fontSize: 14)),
                              ],
                            ],
                          ),
                          if (goals > 0) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Text('🥅',
                                    style: TextStyle(fontSize: 12)),
                                const SizedBox(width: 4),
                                Text(
                                  goals == 1 ? '1 gol' : '$goals gol',
                                  style: TextStyle(
                                    color: AppTheme.accentGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Voto (trattino se non ancora votato)
                    Container(
                      width: 50,
                      height: 50,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: voto > 0
                            ? accent.withValues(alpha: 0.1)
                            : AppTheme.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: voto > 0
                                ? accent.withValues(alpha: 0.4)
                                : AppTheme.border,
                            width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(voto > 0 ? voto.toStringAsFixed(1) : '—',
                            style: TextStyle(
                                color: voto > 0 ? accent : AppTheme.textMuted,
                                fontSize: 17,
                                fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ],
                ),
                if (commento.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _CommentQuote(commento,
                      color: voto > 0 ? accent : AppTheme.textMuted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  📰  MATCH NEWSPAPER SCREEN  ──  stile Gazzetta dello Sport
// ═══════════════════════════════════════════════════════════════

/// Contenuto testuale generato dall'AI (o dal fallback statico).
class _NewspaperContent {
  final String headline;
  final String subheadline;
  final String articleBody;
  final bool isAiGenerated;
  // mappa playerId → giudizio arricchito stile Gazzetta
  final Map<String, String> pagelle;

  const _NewspaperContent({
    required this.headline,
    required this.subheadline,
    required this.articleBody,
    required this.isAiGenerated,
    this.pagelle = const {},
    this.aiError,
  });

  /// Motivo del fallimento della generazione AI; null se l'AI ha risposto
  /// o se non c'è una chiave API configurata.
  final String? aiError;
}

class MatchNewspaperScreen extends StatefulWidget {
  final MatchModel match;
  const MatchNewspaperScreen({required this.match, super.key});

  @override
  State<MatchNewspaperScreen> createState() => _MatchNewspaperScreenState();
}

class _MatchNewspaperScreenState extends State<MatchNewspaperScreen> {
  final _openAiService = OpenAiService();

  _NewspaperContent? _content;
  bool _loading = true;

  // ── helpers ──────────────────────────────────────────────────

  String _resolveName(String id) => resolvePlayerName(id);

  String _resultLabel() {
    if (widget.match.scoreA > widget.match.scoreB) return 'Vittoria Bianchi';
    if (widget.match.scoreB > widget.match.scoreA) return 'Vittoria Colorati';
    return 'Pareggio';
  }

  // Fallback statico (nessuna chiave API)
  _NewspaperContent _staticContent({String? aiError}) {
    final diff = (widget.match.scoreA - widget.match.scoreB).abs();
    final mvp = _resolveName(widget.match.mvp);
    String headline;
    if (widget.match.scoreA == widget.match.scoreB) {
      headline = 'NESSUNO VINCE, NESSUNO PERDE';
    } else {
      final winner =
          widget.match.scoreA > widget.match.scoreB ? 'BIANCHI' : 'COLORATI';
      if (diff >= 4) {
        headline = '$winner DA URLO!';
      } else if (diff >= 2) {
        headline = '$winner DOMINANO';
      } else {
        headline = '$winner VINCONO DI MISURA';
      }
    }
    final sub = mvp.isNotEmpty
        ? 'Il trascinatore? $mvp in grande spolvero.'
        : 'Una partita da ricordare.';
    return _NewspaperContent(
      headline: headline,
      subheadline: sub,
      articleBody: '',
      isAiGenerated: false,
      aiError: aiError,
    );
  }

  // Dati dei giocatori e nome del campo per il prompt
  Map<String, ChroniclePlayer> _chroniclePlayers(DataService data) {
    final m = widget.match;
    return {
      for (final id in [...m.teamA, ...m.teamB])
        if (data.getPlayerById(id) case final p?)
          id: ChroniclePlayer(
            name: p.name,
            role: p.role,
            careerGoals: p.totalGoals,
            careerMvp: p.mvpCount,
          ),
    };
  }

  // Messaggio leggibile per il banner quando la generazione fallisce
  String _describeError(Object e) {
    if (e is TimeoutException) {
      return 'Tempo scaduto: OpenAI non ha risposto in tempo.';
    }
    if (e is OpenAiException) {
      return switch (e.statusCode) {
        401 => 'Chiave API OpenAI non valida o revocata.',
        429 => 'Limite di richieste o credito OpenAI esaurito.',
        _ => 'Errore OpenAI (${e.statusCode ?? 'rete'}).',
      };
    }
    if (e is FormatException) return 'Risposta AI non valida.';
    return 'Connessione non riuscita.';
  }

  // Chiamata OpenAI
  Future<void> _generateAiContent(String apiKey) async {
    final data = Provider.of<DataService>(context, listen: false);
    final players = _chroniclePlayers(data);
    final fieldName = data.getFieldById(widget.match.fieldLocation)?.name ??
        widget.match.fieldLocation;
    String? raw;
    try {
      raw = await _openAiService.chatCompletion(
        apiKey: apiKey,
        maxTokens: 1600, // margine per articolo + una pagella per giocatore
        jsonMode: true,
        // Con 10+ pagelle la generazione supera facilmente i 12s di default
        timeout: const Duration(seconds: 45),
        messages: [
          {
            'role': 'user',
            'content': buildChroniclePrompt(widget.match,
                players: players, fieldName: fieldName),
          }
        ],
      );

      final result = parseChronicleResponse(
        raw,
        nameById: {for (final e in players.entries) e.key: e.value.name},
      );

      if (mounted) {
        setState(() {
          _content = _NewspaperContent(
            headline: result.headline,
            subheadline: result.subheadline,
            articleBody: result.articleBody,
            isAiGenerated: true,
            pagelle: result.pagelle,
          );
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Cronaca AI fallita: $e');
      if (raw != null) debugPrint('Risposta AI grezza: $raw');
      _setStaticFallback(aiError: _describeError(e));
    }
  }

  void _setStaticFallback({String? aiError}) {
    if (mounted) {
      setState(() {
        _content = _staticContent(aiError: aiError);
        _loading = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final apiKey = await _openAiService.readApiKey();
    if (!mounted) return;
    if (apiKey != null && apiKey.isNotEmpty) {
      await _generateAiContent(apiKey);
    } else {
      _setStaticFallback();
    }
  }

  void _retry() {
    setState(() => _loading = true);
    _init();
  }

  // ── build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final dateStr = formatLongDate(widget.match.date);
    final timeStr = formatTime(widget.match.date);
    final mvpName = _resolveName(widget.match.mvp);
    final hustleName = _resolveName(widget.match.hustlePlayer);
    final bestGoalName = _resolveName(widget.match.bestGoalPlayer);

    final allPlayers = [...widget.match.teamA, ...widget.match.teamB];
    final scorers = allPlayers
        .where((id) => (widget.match.goals[id] ?? 0) > 0)
        .toList()
      ..sort((a, b) =>
          (widget.match.goals[b] ?? 0).compareTo(widget.match.goals[a] ?? 0));

    return Scaffold(
      backgroundColor: const Color(0xFFF5EFE0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFD40000),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'LA GAZZETTA DEL CALCETTO',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.w900,
            fontSize: 14,
            letterSpacing: 2,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        actions: [
          // Badge AI visibile quando il contenuto è generato dall'AI
          if (_content?.isAiGenerated == true)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.white38),
                  ),
                  child: const Text(
                    'AI ✦',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? _LoadingNewspaper(dateStr: dateStr, timeStr: timeStr)
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _NewspaperHeader(dateStr: dateStr, timeStr: timeStr),

                  if (_content!.aiError != null)
                    _AiErrorBanner(
                        message: _content!.aiError!, onRetry: _retry),

                  _HeadlineBlock(
                    scoreA: widget.match.scoreA,
                    scoreB: widget.match.scoreB,
                    headline: _content!.headline,
                    subheadline: _content!.subheadline,
                    resultLabel: _resultLabel(),
                  ),

                  // ── Articolo AI ────────────────────────────
                  if (_content!.articleBody.isNotEmpty)
                    _ArticleBody(text: _content!.articleBody),

                  _Ornament(),

                  if (mvpName.isNotEmpty ||
                      hustleName.isNotEmpty ||
                      bestGoalName.isNotEmpty)
                    _AwardsBlock(
                        mvpName: mvpName,
                        hustleName: hustleName,
                        bestGoalName: bestGoalName),

                  _Ornament(),

                  if (scorers.isNotEmpty)
                    _ScorersBlock(scorers: scorers, match: widget.match),

                  _TwoColumnRatings(
                    teamAIds: widget.match.teamA,
                    teamBIds: widget.match.teamB,
                    match: widget.match,
                    pagelle: _content?.pagelle ?? {},
                  ),
                ],
              ),
            ),
    );
  }
}

// ── Banner errore generazione AI ─────────────────────────────────

class _AiErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _AiErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFD40000).withValues(alpha: 0.08),
        border:
            Border.all(color: const Color(0xFFD40000).withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Color(0xFFD40000), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cronaca AI non disponibile. $message',
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontSize: 11,
                color: Color(0xFF1A1A1A),
                height: 1.3,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style:
                TextButton.styleFrom(foregroundColor: const Color(0xFFD40000)),
            child: const Text(
              'RIPROVA',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Widget di loading stile giornale ─────────────────────────────

class _LoadingNewspaper extends StatefulWidget {
  final String dateStr, timeStr;
  const _LoadingNewspaper({required this.dateStr, required this.timeStr});

  @override
  State<_LoadingNewspaper> createState() => _LoadingNewspaperState();
}

class _LoadingNewspaperState extends State<_LoadingNewspaper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NewspaperHeader(dateStr: widget.dateStr, timeStr: widget.timeStr),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                // Striscia rossa placeholder
                Container(
                  height: 16,
                  width: 120,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD40000).withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 16),
                // Titolone placeholder animato
                FadeTransition(
                  opacity: _fade,
                  child: Column(
                    children: [
                      _SkeletonLine(width: double.infinity, height: 34),
                      const SizedBox(height: 8),
                      _SkeletonLine(width: 220, height: 34),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Score placeholder
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _SkeletonLine(width: 70, height: 70),
                    const SizedBox(width: 28),
                    _SkeletonLine(width: 70, height: 70),
                  ],
                ),
                const SizedBox(height: 16),
                _SkeletonLine(width: 200, height: 14),
                const SizedBox(height: 32),
                _Ornament(),
                const SizedBox(height: 20),
                // Corpo articolo placeholder
                FadeTransition(
                  opacity: _fade,
                  child: Column(
                    children: [
                      _SkeletonLine(width: double.infinity, height: 13),
                      const SizedBox(height: 6),
                      _SkeletonLine(width: double.infinity, height: 13),
                      const SizedBox(height: 6),
                      _SkeletonLine(width: 260, height: 13),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Indicatore testuale
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: Color(0xFFD40000),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FadeTransition(
                      opacity: _fade,
                      child: const Text(
                        'IL CRONISTA STA SCRIVENDO...',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2,
                          color: Color(0xFFD40000),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  final double width, height;
  const _SkeletonLine({required this.width, required this.height});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(4),
        ),
      );
}

// ── Corpo articolo AI ─────────────────────────────────────────────

class _ArticleBody extends StatelessWidget {
  final String text;
  const _ArticleBody({required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drop cap sul primo carattere
            _buildBodyWithDropCap(text),
            const SizedBox(height: 6),
            // Firma redazione
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Redazione Gazzetta del Calcetto  ✦',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 9,
                  fontStyle: FontStyle.italic,
                  color: const Color(0xFFD40000).withValues(alpha: 0.7),
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildBodyWithDropCap(String text) {
    if (text.isEmpty) return const SizedBox.shrink();
    final first = text[0];
    final rest = text.length > 1 ? text.substring(1) : '';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Drop cap
        Text(
          first,
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontSize: 52,
            fontWeight: FontWeight.w900,
            color: Color(0xFFD40000),
            height: 0.85,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            rest,
            style: const TextStyle(
              fontFamily: 'Georgia',
              fontSize: 13.5,
              color: Color(0xFF2A2A2A),
              height: 1.55,
            ),
            textAlign: TextAlign.justify,
          ),
        ),
      ],
    );
  }
}

// ── Sub-widgets del giornale ─────────────────────────────────────

class _NewspaperHeader extends StatelessWidget {
  final String dateStr, timeStr;
  const _NewspaperHeader({required this.dateStr, required this.timeStr});

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFFD40000),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(dateStr.toUpperCase(),
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5)),
            const Text('⚽  IL GIORNALE DELLA PARTITA  ⚽',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2)),
            Text('ORE $timeStr',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5)),
          ],
        ),
      );
}

class _HeadlineBlock extends StatelessWidget {
  final int scoreA, scoreB;
  final String headline, subheadline, resultLabel;
  const _HeadlineBlock({
    required this.scoreA,
    required this.scoreB,
    required this.headline,
    required this.subheadline,
    required this.resultLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isWinA = scoreA > scoreB;
    final isDraw = scoreA == scoreB;
    return Container(
      color: const Color(0xFFF5EFE0),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(
        children: [
          // Striscia categoria
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFD40000),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(resultLabel.toUpperCase(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2)),
          ),
          const SizedBox(height: 12),
          // Titolone
          Text(headline,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1A1A1A),
                  height: 1.1,
                  letterSpacing: -0.5)),
          const SizedBox(height: 10),
          // Risultato enorme
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _BigScore(scoreA, highlight: isWinA, label: 'BIANCHI'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text('-',
                    style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w200,
                        color: Color(0xFF555555))),
              ),
              _BigScore(scoreB,
                  highlight: !isWinA && !isDraw, label: 'COLORATI'),
            ],
          ),
          const SizedBox(height: 10),
          Text(subheadline,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontStyle: FontStyle.italic,
                  fontSize: 13,
                  color: Color(0xFF555555))),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _BigScore extends StatelessWidget {
  final int score;
  final bool highlight;
  final String label;
  const _BigScore(this.score, {required this.highlight, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text('$score',
              style: TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w900,
                  color: highlight
                      ? const Color(0xFFD40000)
                      : const Color(0xFF888888),
                  height: 1)),
          Text(label,
              style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF888888),
                  letterSpacing: 1.5)),
        ],
      );
}

class _Ornament extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(child: Container(height: 1, color: const Color(0xFF1A1A1A))),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text('✦',
                style: TextStyle(color: Color(0xFFD40000), fontSize: 14)),
          ),
          Expanded(child: Container(height: 1, color: const Color(0xFF1A1A1A))),
        ]),
      );
}

class _AwardsBlock extends StatelessWidget {
  final String mvpName, hustleName, bestGoalName;
  const _AwardsBlock(
      {required this.mvpName,
      required this.hustleName,
      required this.bestGoalName});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          children: [
            const Text('I PREMI DELLA SERATA',
                style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    color: Color(0xFF1A1A1A))),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (mvpName.isNotEmpty)
                  _AwardTile('👑', 'MVP', mvpName, const Color(0xFFB8860B)),
                if (hustleName.isNotEmpty)
                  _AwardTile(
                      '🔥', 'COMBATTIVO', hustleName, const Color(0xFFD46000)),
                if (bestGoalName.isNotEmpty)
                  _AwardTile(
                      '⚽', 'BEST GOAL', bestGoalName, const Color(0xFF2E7D32)),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
}

class _AwardTile extends StatelessWidget {
  final String emoji, label, name;
  final Color color;
  const _AwardTile(this.emoji, this.label, this.name, this.color);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(height: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: color)),
          Text(name.toUpperCase(),
              style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF1A1A1A))),
        ],
      );
}

class _ScorersBlock extends StatelessWidget {
  final List<String> scorers;
  final MatchModel match;
  const _ScorersBlock({required this.scorers, required this.match});

  String _name(String id) => resolvePlayerName(id);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          children: [
            const Text('MARCATORI',
                style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    color: Color(0xFF1A1A1A))),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: scorers.map((id) {
                final g = match.goals[id] ?? 0;
                return RichText(
                  text: TextSpan(
                    style: const TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 13,
                        color: Color(0xFF1A1A1A)),
                    children: [
                      TextSpan(
                          text: _name(id).toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.w900)),
                      TextSpan(
                          text: ' ${'⚽' * g}',
                          style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
}

class _TwoColumnRatings extends StatelessWidget {
  final List<String> teamAIds, teamBIds;
  final MatchModel match;
  final Map<String, String> pagelle; // ← aggiunto
  const _TwoColumnRatings({
    required this.teamAIds,
    required this.teamBIds,
    required this.match,
    this.pagelle = const {},
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        children: [
          // intestazione colonne — invariata
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                    child: Center(
                        child: Text('BIANCHI',
                            style: const TextStyle(
                                fontFamily: 'Georgia',
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2,
                                fontSize: 11,
                                color: Color(0xFF1A1A1A))))),
                Container(width: 1, height: 20, color: const Color(0xFF1A1A1A)),
                Expanded(
                    child: Center(
                        child: Text('COLORATI',
                            style: const TextStyle(
                                fontFamily: 'Georgia',
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2,
                                fontSize: 11,
                                color: Color(0xFF1A1A1A))))),
              ],
            ),
          ),
          Container(height: 1, color: const Color(0xFF1A1A1A)),
          const SizedBox(height: 6),
          ...List.generate(
            [teamAIds.length, teamBIds.length].reduce((a, b) => a > b ? a : b),
            (i) {
              final idA = i < teamAIds.length ? teamAIds[i] : null;
              final idB = i < teamBIds.length ? teamBIds[i] : null;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start, // ← start per pagelle multiriga
                  children: [
                    Expanded(
                      child: idA != null
                          ? _RatingRow(idA, match,
                              alignRight: false,
                              paginaAi: pagelle[idA]) // ← passa pagella
                          : const SizedBox(),
                    ),
                    Container(width: 1, color: const Color(0xFFCCBB99)),
                    Expanded(
                      child: idB != null
                          ? _RatingRow(idB, match,
                              alignRight: true,
                              paginaAi: pagelle[idB]) // ← passa pagella
                          : const SizedBox(),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _RatingRow extends StatelessWidget {
  final String playerId;
  final MatchModel match;
  final bool alignRight;
  final String? paginaAi; // ← aggiunto

  const _RatingRow(
    this.playerId,
    this.match, {
    required this.alignRight,
    this.paginaAi, // ← aggiunto
  });

  Color _voteColor(double v) {
    if (v >= 8) return const Color(0xFF2E7D32);
    if (v >= 6.5) return const Color(0xFFB8860B);
    if (v >= 5) return const Color(0xFFD46000);
    return const Color(0xFFD40000);
  }

  @override
  Widget build(BuildContext context) {
    final player = Provider.of<DataService>(context, listen: false)
        .getPlayerById(playerId);
    final name = player?.name ?? 'Sconosciuto';
    final voto = match.votes[playerId] ?? 0.0;
    final goals = match.goals[playerId] ?? 0;
    final color = _voteColor(voto);
    final isMvp = match.mvp == playerId;

    final nameWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isMvp && !alignRight)
          const Text('👑 ', style: TextStyle(fontSize: 10)),
        Flexible(
          child: Text(name.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: Color(0xFF1A1A1A))),
        ),
        if (goals > 0)
          Text(' ${'⚽' * goals.clamp(0, 3)}',
              style: const TextStyle(fontSize: 9)),
        if (isMvp && alignRight)
          const Text(' 👑', style: TextStyle(fontSize: 10)),
      ],
    );

    final scoreWidget = voto > 0
        ? Container(
            width: 28,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              border: Border.all(color: color.withValues(alpha: 0.5)),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(voto.toStringAsFixed(1),
                style: TextStyle(
                    color: color, fontSize: 10, fontWeight: FontWeight.w900)),
          )
        : const SizedBox(width: 28);

    return Padding(
      padding: EdgeInsets.only(
          left: alignRight ? 8 : 4, right: alignRight ? 4 : 8, bottom: 4),
      child: Column(
        crossAxisAlignment:
            alignRight ? CrossAxisAlignment.start : CrossAxisAlignment.start,
        children: [
          // ── riga nome + voto (invariata) ──────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: alignRight
                ? [
                    scoreWidget,
                    const SizedBox(width: 6),
                    Expanded(child: nameWidget)
                  ]
                : [
                    Expanded(child: nameWidget),
                    const SizedBox(width: 6),
                    scoreWidget
                  ],
          ),
          // ── pagella AI (nuova) ────────────────────────────────
          if (paginaAi != null && paginaAi!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              paginaAi!,
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontStyle: FontStyle.italic,
                fontSize: 10,
                color: Color(0xFF555555),
                height: 1.4,
              ),
              textAlign: alignRight ? TextAlign.left : TextAlign.left,
            ),
          ],
        ],
      ),
    );
  }
}
// ═══════════════════════════════════════════════════════════════
//  🎨  MATCH IMAGE GENERATION SCREEN  ──  Generazione DALL-E
// ═══════════════════════════════════════════════════════════════

class MatchImageGenerationScreen extends StatefulWidget {
  final MatchModel match;
  const MatchImageGenerationScreen({required this.match, super.key});

  @override
  State<MatchImageGenerationScreen> createState() =>
      _MatchImageGenerationScreenState();
}

class _MatchImageGenerationScreenState
    extends State<MatchImageGenerationScreen> {
  final _openAiService = OpenAiService();

  bool _loading = true;
  String? _base64Image;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _generateImage();
  }

  String _buildImagePrompt() {
    final m = widget.match;

    // ── helper locale ──────────────────────────────────────────────
    String resolveName(String id) => resolvePlayerName(id);

    // ── Data ───────────────────────────────────────────────────────
    final dataStr = formatLongDate(m.date);

    // ── MVP / Premi ────────────────────────────────────────────────
    final mvpName = resolveName(m.mvp);
    final hustleName = resolveName(m.hustlePlayer);
    final bestGoalName = resolveName(m.bestGoalPlayer);

    // ── Goleador (tutti i giocatori con almeno 1 gol) ──────────────
    final allPlayers = [...m.teamA, ...m.teamB];
    final goleadorLines =
        allPlayers.where((id) => (m.goals[id] ?? 0) > 0).map((id) {
      final name = resolveName(id);
      final g = m.goals[id] ?? 0;
      return '$name ($g ${g == 1 ? 'gol' : 'gol'})';
    }).toList();
    final goleadorStr = goleadorLines.isEmpty
        ? 'nessun marcatore registrato'
        : goleadorLines.join(', ');

    // ── Prompt finale ──────────────────────────────────────────────
    return '''
Create a premium social media football match report graphic.

Aspect ratio: 4:5 vertical.

STYLE:
Modern sports broadcast graphics.
Champions League social media.
EA Sports FC Ultimate Team.
OneFootball premium.
Sofascore premium.
Ultra realistic.
High-end sports branding.
Clean layout.
Professional design.

MATCH DATA

Date:
$dataStr

Final Score:
BIANCHI ${m.scoreA} - ${m.scoreB} COLORATI

Winner:
${m.scoreA > m.scoreB ? 'BIANCHI' : m.scoreB > m.scoreA ? 'COLORATI' : 'DRAW'}

MVP:
${mvpName.isNotEmpty ? mvpName : 'N/A'}

Best Goal:
${bestGoalName.isNotEmpty ? bestGoalName : 'N/A'}

Most Combative Player:
${hustleName.isNotEmpty ? hustleName : 'N/A'}

Scorers:
$goleadorStr

LAYOUT

Top section:
MATCH REPORT

Center:
Large final score

Main visual:
Dynamic futsal action scene.
Victory celebration.
Indoor football atmosphere.

Award cards:
MVP
BEST GOAL
COMBATIVE PLAYER

Bottom section:
Scorers list

Small branding:
Powered by Calcetto AI

IMPORTANT

Minimal text.
Large typography.
Very readable.
No newspaper layout.
No article columns.
No long paragraphs.
No excessive statistics.
No tables.
No clutter.

Focus on visual impact, premium sports branding and social media shareability.

Looks like an official post-match graphic published by UEFA, Champions League, EA Sports FC or OneFootball.
''';
  }

  Future<void> _generateImage() async {
    final apiKey = await _openAiService.readApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      setState(() {
        _errorMsg = "Chiave API OpenAI non trovata nelle impostazioni.";
        _loading = false;
      });
      return;
    }

    try {
      final base64Image = await _openAiService.generateImageBase64(
        apiKey: apiKey,
        prompt: _buildImagePrompt(),
      );
      setState(() {
        _base64Image = base64Image;
        _loading = false;
      });
    } on OpenAiException catch (e) {
      setState(() {
        _errorMsg = e.message;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _errorMsg = "Errore di rete: $e";
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Copertina Illustrata AI',
            color: AppTheme.textPrimary, fontSize: 13),
        backgroundColor: AppTheme.surface,
      ),
      body: Center(
        child: _loading
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppTheme.accentGreen),
                  const SizedBox(height: 16),
                  Text(
                    'DALL-E STA DIPINGENDO LA COPERTINA...',
                    style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              )
            : _errorMsg != null
                ? Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(_errorMsg!,
                        style: TextStyle(color: AppTheme.accentRed),
                        textAlign: TextAlign.center),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            base64Decode(_base64Image!),
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "✦ Opera generata dall'intelligenza artificiale di OpenAI basata sui dati reali del match.",
                          style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 11,
                              fontStyle: FontStyle.italic),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _saving ? null : _saveToGallery,
                            icon: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Icon(Icons.download_rounded,
                                    color: Colors.black),
                            label: Text(
                              _saving
                                  ? 'SALVATAGGIO...'
                                  : 'SALVA NELLA GALLERIA',
                              style: const TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                                fontSize: 13,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentGreen,
                              disabledBackgroundColor:
                                  AppTheme.accentGreen.withValues(alpha: 0.4),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
      ),
    );
  }

  bool _saving = false;

  Future<void> _saveToGallery() async {
    if (_base64Image == null) return;
    setState(() => _saving = true);
    try {
      final bytes = base64Decode(_base64Image!);
      String? errorMessage;
      try {
        if (!await Gal.hasAccess()) await Gal.requestAccess();
        await Gal.putImageBytes(
          bytes,
          name: 'calcetto_copertina_${DateTime.now().millisecondsSinceEpoch}',
        );
      } on GalException catch (e) {
        errorMessage = e.type.message;
      }
      final success = errorMessage == null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor:
                success ? AppTheme.accentGreen : AppTheme.accentRed,
            content: Text(
              success
                  ? '✅ Copertina salvata nella galleria!'
                  : '❌ Salvataggio fallito: $errorMessage',
              style: const TextStyle(
                  color: Colors.black, fontWeight: FontWeight.bold),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.accentRed,
            content: Text('❌ Errore: $e',
                style: const TextStyle(color: Colors.black)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

/// Commento su un giocatore: riquadro a tutta larghezza con banda colorata e
/// virgolette, per staccarlo dal resto della riga.
class _CommentQuote extends StatelessWidget {
  final String text;
  final Color color;
  const _CommentQuote(this.text, {required this.color});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: AppTheme.surfaceAlt)),
            Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 3,
                child: ColoredBox(color: color)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.format_quote_rounded, color: color, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
