import 'package:flutter/material.dart';
import 'player_stats_screen.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';
import '../services/leaderboard.dart';
import '../models/player_model.dart';
import '../widgets/player_avatar.dart';
import '../theme/app_theme.dart';
import '../core/util/player_search.dart';
import '../widgets/player_search_field.dart';

const _podiumColors = [
  Color(0xFFFFD700), // oro
  Color(0xFFB8B8B8), // argento
  Color(0xFFCD7F32), // bronzo
];

const _modes = [
  (value: LeaderboardMetric.avgVote, label: 'Voto Medio', emoji: '⭐'),
  (value: LeaderboardMetric.mvp, label: 'MVP', emoji: '👑'),
  (value: LeaderboardMetric.hustle, label: 'Più Combattivo', emoji: '🔥'),
  (value: LeaderboardMetric.bestGoal, label: 'Best Goal', emoji: '⚽'),
  (value: LeaderboardMetric.goals, label: 'Gol Segnati', emoji: '🥅'),
  (value: LeaderboardMetric.matches, label: 'Partite Giocate', emoji: '📊'),
];

Color _voteColor(double avg) {
  if (avg >= 8.0) return AppTheme.accentGreen;
  if (avg >= 6.5) return AppTheme.accentGold;
  if (avg >= 5.0) return AppTheme.accentOrange;
  return AppTheme.accentRed;
}

/// Colore del valore di [entry] nella metrica [metric].
Color _valueColor(LeaderboardMetric metric, LeaderboardEntry entry) =>
    switch (metric) {
      LeaderboardMetric.avgVote => _voteColor(entry.avgVote),
      LeaderboardMetric.mvp => AppTheme.accentGold,
      LeaderboardMetric.hustle => AppTheme.accentOrange,
      LeaderboardMetric.bestGoal => AppTheme.accentGreen,
      LeaderboardMetric.goals => AppTheme.accentRed,
      LeaderboardMetric.matches => AppTheme.accentBlue,
    };

String _valueLabel(LeaderboardMetric metric, LeaderboardEntry entry) =>
    metric == LeaderboardMetric.avgVote
        ? entry.avgVote.toStringAsFixed(1)
        : '${entry.valueFor(metric)}';

class StatsScreen extends StatefulWidget {
  /// Data di riferimento per il filtro "anno corrente" (iniettabile nei test).
  final DateTime? today;

  const StatsScreen({this.today, super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  LeaderboardMetric _mode = LeaderboardMetric.matches;
  LeaderboardPeriod _period = LeaderboardPeriod.allTime;
  String _query = '';

  Color _modeAccent() => switch (_mode) {
        LeaderboardMetric.avgVote => AppTheme.accentBlue,
        LeaderboardMetric.mvp => AppTheme.accentGold,
        LeaderboardMetric.hustle => AppTheme.accentOrange,
        LeaderboardMetric.bestGoal => AppTheme.accentGreen,
        LeaderboardMetric.goals => AppTheme.accentRed,
        LeaderboardMetric.matches => AppTheme.accentBlue,
      };

  void _openPlayer(PlayerModel player) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PlayerStatsScreen(player: player)),
      );

  /// Nota sotto i filtri: periodo vuoto o soglia del voto medio.
  String? _hint(Leaderboard board) {
    if (board.matchCount == 0) return 'Nessuna partita in questo periodo';
    if (_mode == LeaderboardMetric.avgVote && board.minVotes > 1) {
      return 'In classifica con almeno ${board.minVotes} voti';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final data = Provider.of<DataService>(context);
    final today = widget.today ?? DateTime.now();
    final board = Leaderboard.compute(
      players: data.getAllPlayers(),
      matches: data.getAllMatches(),
      metric: _mode,
      period: _period,
      today: today,
    );

    // Il podio c'è solo se i primi tre hanno un valore e non si sta cercando:
    // durante la ricerca ogni giocatore resta una riga con la sua posizione.
    final entries = board.entries;
    final showPodium = _query.isEmpty &&
        entries.length >= 3 &&
        entries.take(3).every((e) => e.qualified && e.valueFor(_mode) > 0);
    final rows = [
      for (final e in showPodium ? entries.skip(3) : entries)
        if (matchesPlayerQuery(e.player.name, _query)) e,
    ];

    final accent = _modeAccent();
    final hint = _hint(board);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Statistiche Giocatori',
            color: AppTheme.textPrimary, fontSize: 13),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: Column(
        children: [
          // ── Filtri: metrica + periodo ─────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              border: Border(bottom: BorderSide(color: AppTheme.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                        width: 3,
                        height: 18,
                        color: accent,
                        margin: const EdgeInsets.only(right: 10)),
                    // Etichetta e menu si dividono la riga: su schermi
                    // stretti o testo ingrandito l'etichetta si rimpicciolisce.
                    Expanded(
                      flex: 2,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: FifaLabel('Classifica per',
                            color: AppTheme.textSecondary, fontSize: 10),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(flex: 3, child: _buildModeDropdown(accent)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (i, p) in [
                      (LeaderboardPeriod.allTime, 'Sempre'),
                      (LeaderboardPeriod.thisYear, '${today.year}'),
                      (
                        LeaderboardPeriod.last10,
                        'Ultime ${Leaderboard.lastMatchesWindow}'
                      ),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _PeriodChip(
                          label: p.$2,
                          selected: _period == p.$1,
                          accent: accent,
                          onTap: () => setState(() => _period = p.$1),
                        ),
                      ),
                    ],
                  ],
                ),
                if (hint != null) ...[
                  const SizedBox(height: 8),
                  Text(hint,
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                ],
              ],
            ),
          ),

          // ── Ricerca giocatore ─────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child:
                PlayerSearchField(onChanged: (v) => setState(() => _query = v)),
          ),

          // ── Podio + lista giocatori ───────────────────────────
          Expanded(
            child: rows.isEmpty && !showPodium
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.search_off_rounded,
                            size: 48, color: AppTheme.textMuted),
                        const SizedBox(height: 12),
                        FifaLabel('Nessun risultato',
                            color: AppTheme.textMuted, fontSize: 12),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    itemCount: rows.length + (showPodium ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (showPodium && i == 0) {
                        return _Podium(
                          top: entries.take(3).toList(),
                          metric: _mode,
                          onTap: _openPlayer,
                        );
                      }
                      final entry = rows[i - (showPodium ? 1 : 0)];
                      return _LeaderboardRow(
                        entry: entry,
                        metric: _mode,
                        topValue: board.topValue,
                        onTap: () => _openPlayer(entry.player),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeDropdown(Color accent) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<LeaderboardMetric>(
            value: _mode,
            isDense: true,
            isExpanded: true,
            dropdownColor: AppTheme.surfaceAlt,
            icon: Icon(Icons.keyboard_arrow_down_rounded,
                color: accent, size: 18),
            items: [
              for (final m in _modes)
                DropdownMenuItem<LeaderboardMetric>(
                  value: m.value,
                  child: _ModeLabel(
                    emoji: m.emoji,
                    label: m.label,
                    color: m.value == _mode ? accent : AppTheme.textPrimary,
                    weight: FontWeight.w800,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _mode = v);
            },
            selectedItemBuilder: (_) => [
              for (final m in _modes)
                _ModeLabel(
                  emoji: m.emoji,
                  label: m.label,
                  color: accent,
                  weight: FontWeight.w900,
                ),
            ],
          ),
        ),
      );
}

class _ModeLabel extends StatelessWidget {
  final String emoji, label;
  final Color color;
  final FontWeight weight;
  const _ModeLabel({
    required this.emoji,
    required this.label,
    required this.color,
    required this.weight,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: weight,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      );
}

class _PeriodChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  const _PeriodChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color:
                selected ? accent.withValues(alpha: 0.15) : AppTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? accent.withValues(alpha: 0.6) : AppTheme.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? accent : AppTheme.textSecondary,
              fontSize: 10,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ),
      );
}

/// I primi tre su tre gradini: secondo a sinistra, primo al centro, terzo a
/// destra.
class _Podium extends StatelessWidget {
  final List<LeaderboardEntry> top;
  final LeaderboardMetric metric;
  final void Function(PlayerModel) onTap;
  const _Podium({required this.top, required this.metric, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final place in const [1, 0, 2])
              Expanded(
                child: _PodiumSpot(
                  entry: top[place],
                  place: place,
                  metric: metric,
                  onTap: () => onTap(top[place].player),
                ),
              ),
          ],
        ),
      );
}

class _PodiumSpot extends StatelessWidget {
  final LeaderboardEntry entry;
  final int place; // 0 = primo
  final LeaderboardMetric metric;
  final VoidCallback onTap;
  const _PodiumSpot({
    required this.entry,
    required this.place,
    required this.metric,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = _podiumColors[place];
    final player = entry.player;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(const ['🥇', '🥈', '🥉'][place],
              style: TextStyle(fontSize: place == 0 ? 22 : 18)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: place == 0 ? 0.35 : 0.2),
                  blurRadius: place == 0 ? 16 : 8,
                ),
              ],
            ),
            child: PlayerAvatar(
              name: player.name,
              icon: player.icon,
              imagePath: player.imagePath,
              radius: place == 0 ? 32 : 25,
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              player.name.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _valueLabel(metric, entry),
            style: TextStyle(
              color: _valueColor(metric, entry),
              fontSize: place == 0 ? 20 : 16,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: const [72.0, 52.0, 40.0][place],
            margin: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color.withValues(alpha: 0.38),
                  color.withValues(alpha: 0.08),
                ],
              ),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(10)),
              border: Border.all(color: color.withValues(alpha: 0.55)),
            ),
            child: Text(
              '${place + 1}',
              style: TextStyle(
                color: color,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  final LeaderboardEntry entry;
  final LeaderboardMetric metric;

  /// Valore del primo in classifica: la barra è proporzionale a questo.
  final num topValue;
  final VoidCallback onTap;
  const _LeaderboardRow({
    required this.entry,
    required this.metric,
    required this.topValue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final player = entry.player;
    final rank = entry.rank;
    final value = entry.valueFor(metric);
    final isEmpty = value == 0;
    // Fuori classifica o senza valore: riga neutra, niente medaglia né barra.
    final ranked = entry.qualified && !isEmpty;
    final podiumColor =
        ranked && rank != null && rank <= 3 ? _podiumColors[rank - 1] : null;
    final isFirst = rank == 1;
    final boxColor = _valueColor(metric, entry);
    final isAvg = metric == LeaderboardMetric.avgVote;

    final boxSub = switch (metric) {
      LeaderboardMetric.avgVote => 'MEDIA',
      LeaderboardMetric.mvp => '👑',
      LeaderboardMetric.hustle => '🔥',
      LeaderboardMetric.bestGoal => '⚽',
      LeaderboardMetric.goals => '🥅',
      LeaderboardMetric.matches => '📊',
    };

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          gradient: podiumColor != null
              ? LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    podiumColor.withValues(alpha: isFirst ? 0.18 : 0.10),
                    podiumColor.withValues(alpha: 0.04),
                  ],
                )
              : null,
          color: podiumColor == null ? AppTheme.surface : null,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: podiumColor != null
                ? podiumColor.withValues(alpha: isFirst ? 0.6 : 0.4)
                : AppTheme.border,
            width: podiumColor != null ? 1.5 : 1,
          ),
          boxShadow: podiumColor != null
              ? [
                  BoxShadow(
                    color: podiumColor.withValues(alpha: isFirst ? 0.20 : 0.10),
                    blurRadius: isFirst ? 20 : 10,
                  )
                ]
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            children: [
              Row(
                children: [
                  // Rank
                  SizedBox(
                    width: 28,
                    child: Text(
                      podiumColor != null
                          ? const ['🥇', '🥈', '🥉'][rank! - 1]
                          : ranked
                              ? '#$rank'
                              : '—',
                      style: TextStyle(
                        color: podiumColor ?? AppTheme.textMuted,
                        fontSize: podiumColor != null ? 20 : 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PlayerAvatar(
                      name: player.name,
                      icon: player.icon,
                      imagePath: player.imagePath,
                      radius: 24),
                  const SizedBox(width: 14),
                  // Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          player.name.toUpperCase(),
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            FifaBadge(player.role,
                                color: switch (player.role) {
                                  'P' => AppTheme.accentGold,
                                  'D' => AppTheme.accentBlue,
                                  'C' => AppTheme.accentGreen,
                                  'A' => AppTheme.accentRed,
                                  _ => AppTheme.textMuted,
                                }),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isAvg
                                    ? '${entry.games} partite · ${entry.votes} voti'
                                    : '${entry.games} partite',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        // Badge premi secondari + gol (nel periodo scelto)
                        if (entry.mvp > 0 ||
                            entry.hustle > 0 ||
                            entry.bestGoal > 0 ||
                            entry.goals > 0) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            children: [
                              if (entry.mvp > 0)
                                _AwardCounter(
                                    emoji: '👑',
                                    count: entry.mvp,
                                    color: AppTheme.accentGold,
                                    highlight: metric == LeaderboardMetric.mvp),
                              if (entry.hustle > 0)
                                _AwardCounter(
                                    emoji: '🔥',
                                    count: entry.hustle,
                                    color: AppTheme.accentOrange,
                                    highlight:
                                        metric == LeaderboardMetric.hustle),
                              if (entry.bestGoal > 0)
                                _AwardCounter(
                                    emoji: '⚽',
                                    count: entry.bestGoal,
                                    color: AppTheme.accentGreen,
                                    highlight:
                                        metric == LeaderboardMetric.bestGoal),
                              if (entry.goals > 0)
                                _AwardCounter(
                                    emoji: '🥅',
                                    count: entry.goals,
                                    color: AppTheme.accentRed,
                                    highlight:
                                        metric == LeaderboardMetric.goals),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Box metrica principale
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: ranked
                          ? boxColor.withValues(alpha: 0.1)
                          : AppTheme.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: ranked
                            ? boxColor.withValues(alpha: 0.45)
                            : AppTheme.border,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(3),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isEmpty ? '—' : _valueLabel(metric, entry),
                            style: TextStyle(
                              color: ranked ? boxColor : AppTheme.textMuted,
                              fontSize: isAvg ? 20 : 22,
                              fontWeight: FontWeight.w900,
                              height: 1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isEmpty ? '' : boxSub,
                            style: TextStyle(
                              color: ranked
                                  ? boxColor.withValues(alpha: 0.6)
                                  : AppTheme.textMuted,
                              fontSize: isAvg ? 9 : 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: isAvg ? 1.5 : 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              // Barra proporzionale al valore del primo in classifica
              if (ranked && topValue > 0) ...[
                const SizedBox(height: 10),
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: AppTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 300),
                    alignment: Alignment.centerLeft,
                    widthFactor: (value / topValue).clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: boxColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge con contatore e highlight quando è la modalità attiva
class _AwardCounter extends StatelessWidget {
  final String emoji;
  final int count;
  final Color color;
  final bool highlight;
  const _AwardCounter({
    required this.emoji,
    required this.count,
    required this.color,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: highlight
              ? color.withValues(alpha: 0.18)
              : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: highlight
                ? color.withValues(alpha: 0.6)
                : color.withValues(alpha: 0.25),
            width: highlight ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 11)),
            const SizedBox(width: 4),
            Text(
              '×$count',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: highlight ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}
