import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/util/date_formatters.dart';
import '../services/data_service.dart';
import '../services/match_history.dart';
import '../services/player_stats_summary.dart' show MatchOutcome;
import '../theme/app_theme.dart';
import '../widgets/match_card.dart';
import '../widgets/match_compact_row.dart';
import 'calendar_match_screen.dart';
import 'settings_screen.dart';

/// Storico delle partite: raggruppate per mese, filtrabili, in card o in
/// righe compatte.
class HistoryMatch extends StatefulWidget {
  const HistoryMatch({super.key, this.initialFieldId});

  /// Apre lo storico già filtrato su un campo.
  final String? initialFieldId;

  /// Preferenza (SharedPreferences) per la vista compatta.
  static const compactViewKey = 'history_compact_view';

  @override
  State<HistoryMatch> createState() => _HistoryMatchState();
}

class _HistoryMatchState extends State<HistoryMatch> {
  late MatchHistoryFilter _filter =
      MatchHistoryFilter(fieldId: widget.initialFieldId);
  String? _mainPlayerId;
  bool _compact = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final settings = await AppSettings.load();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _mainPlayerId = settings.mainPlayerId;
      _compact = prefs.getBool(HistoryMatch.compactViewKey) ?? false;
    });
  }

  Future<void> _toggleCompact() async {
    setState(() => _compact = !_compact);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(HistoryMatch.compactViewKey, _compact);
  }

  @override
  Widget build(BuildContext context) {
    final data = Provider.of<DataService>(context);
    final matches = data.getAllMatches();

    // Il giocatore principale conta solo se esiste ancora in rosa.
    final mainId = _mainPlayerId;
    final mainPlayerId = mainId != null &&
            mainId.isNotEmpty &&
            data.getPlayerById(mainId) != null
        ? mainId
        : null;

    final visible =
        MatchHistory.apply(matches, _filter, mainPlayerId: mainPlayerId);
    final groups = MatchHistory.groupByMonth(visible);
    final headerHeight = 30 + MediaQuery.textScalerOf(context).scale(14);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Storico Partite',
            color: AppTheme.textPrimary, fontSize: 13),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
        actions: [
          IconButton(
            icon: Icon(_compact
                ? Icons.view_agenda_outlined
                : Icons.view_list_rounded),
            tooltip: _compact ? 'Vista estesa' : 'Vista compatta',
            onPressed: _toggleCompact,
          ),
          IconButton(
            padding: const EdgeInsets.only(right: 16, left: 8),
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Vista Calendario',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CalendarMatchScreen(matches: matches),
              ),
            ),
          ),
        ],
      ),
      body: matches.isEmpty
          ? const _EmptyState(
              icon: Icons.sports_soccer_rounded,
              label: 'Nessuna partita registrata')
          : Column(
              children: [
                _FilterBar(
                  filter: _filter,
                  years: MatchHistory.years(matches),
                  fields: [
                    for (final id in MatchHistory.fieldIds(matches))
                      (id: id, name: _fieldName(data, id)),
                  ],
                  hasMainPlayer: mainPlayerId != null,
                  shown: visible.length,
                  total: matches.length,
                  onChanged: (f) => setState(() => _filter = f),
                ),
                Expanded(
                  child: groups.isEmpty
                      ? _EmptyState(
                          icon: Icons.search_off_rounded,
                          label: 'Nessun risultato',
                          actionLabel: 'Azzera filtri',
                          onAction: () => setState(
                              () => _filter = const MatchHistoryFilter()),
                        )
                      : CustomScrollView(
                          slivers: [
                            for (final g in groups)
                              // Intestazione del mese agganciata in alto
                              // finché scorrono le sue partite.
                              SliverMainAxisGroup(
                                slivers: [
                                  SliverPersistentHeader(
                                    pinned: true,
                                    delegate: _MonthHeaderDelegate(
                                      label: formatMonthYearFull(g.month),
                                      count: g.matches.length,
                                      height: headerHeight,
                                      isLight: AppTheme.isLight,
                                    ),
                                  ),
                                  SliverList.builder(
                                    itemCount: g.matches.length,
                                    itemBuilder: (_, i) => _compact
                                        ? MatchCompactRow(
                                            match: g.matches[i],
                                            mainPlayerId: mainPlayerId)
                                        : MatchCard(
                                            match: g.matches[i],
                                            mainPlayerId: mainPlayerId),
                                  ),
                                ],
                              ),
                            const SliverToBoxAdapter(
                                child: SizedBox(height: 24)),
                          ],
                        ),
                ),
              ],
            ),
    );
  }

  String _fieldName(DataService data, String id) {
    final field = data.getFieldById(id);
    if (field != null) return field.name;
    return id == 'Other' ? 'Campo Sportivo' : id;
  }
}

String _matchCount(int n) => n == 1 ? '1 partita' : '$n partite';

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.label,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String label;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppTheme.textMuted),
          const SizedBox(height: 12),
          FifaLabel(label, color: AppTheme.textMuted, fontSize: 12),
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: onAction,
              child: FifaLabel(actionLabel!,
                  color: AppTheme.accentBlue, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}

/// Filtri dello storico: anno, campo e — se c'è un giocatore principale —
/// "solo le mie" ed esito.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filter,
    required this.years,
    required this.fields,
    required this.hasMainPlayer,
    required this.shown,
    required this.total,
    required this.onChanged,
  });

  final MatchHistoryFilter filter;
  final List<int> years;
  final List<({String id, String name})> fields;
  final bool hasMainPlayer;
  final int shown, total;
  final ValueChanged<MatchHistoryFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final fieldName =
        fields.where((f) => f.id == filter.fieldId).firstOrNull?.name;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              spacing: 8,
              children: [
                if (years.length > 1)
                  _MenuChip<int>(
                    label: filter.year?.toString() ?? 'Anno',
                    selected: filter.year != null,
                    // 0 = tutti: un PopupMenu non può restituire null
                    items: [
                      (value: 0, label: 'Tutti gli anni'),
                      for (final y in years) (value: y, label: '$y'),
                    ],
                    onSelected: (y) =>
                        onChanged(filter.withYear(y == 0 ? null : y)),
                  ),
                if (fields.length > 1)
                  _MenuChip<String>(
                    label: fieldName ?? 'Campo',
                    selected: filter.fieldId != null,
                    // '' = tutti
                    items: [
                      (value: '', label: 'Tutti i campi'),
                      for (final f in fields) (value: f.id, label: f.name),
                    ],
                    onSelected: (id) =>
                        onChanged(filter.withField(id.isEmpty ? null : id)),
                  ),
                if (hasMainPlayer) ...[
                  _ToggleChip(
                    label: 'Solo le mie',
                    color: AppTheme.accentBlue,
                    selected: filter.onlyMine,
                    onTap: () =>
                        onChanged(filter.withOnlyMine(!filter.onlyMine)),
                  ),
                  for (final (outcome, label, color) in [
                    (MatchOutcome.win, 'Vinte', AppTheme.accentGreen),
                    (MatchOutcome.draw, 'Pari', AppTheme.accentGold),
                    (MatchOutcome.loss, 'Perse', AppTheme.accentRed),
                  ])
                    _ToggleChip(
                      label: label,
                      color: color,
                      selected: filter.outcome == outcome,
                      onTap: () => onChanged(filter.withOutcome(
                          filter.outcome == outcome ? null : outcome)),
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(
              filter.isActive
                  ? '$shown di ${_matchCount(total)}'
                  : _matchCount(total),
              style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _chipDecoration(Color color, bool selected) => BoxDecoration(
      color: selected ? color.withValues(alpha: 0.15) : AppTheme.surfaceAlt,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: selected ? color.withValues(alpha: 0.6) : AppTheme.border,
        width: selected ? 1.5 : 1,
      ),
    );

TextStyle _chipTextStyle(Color color, bool selected) => TextStyle(
      color: selected ? color : AppTheme.textSecondary,
      fontSize: 10,
      fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
      letterSpacing: 1.2,
    );

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: _chipDecoration(color, selected),
        child:
            Text(label.toUpperCase(), style: _chipTextStyle(color, selected)),
      ),
    );
  }
}

/// Chip che apre un menu di scelta (anno, campo).
class _MenuChip<T extends Object> extends StatelessWidget {
  const _MenuChip({
    required this.label,
    required this.selected,
    required this.items,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final List<({T value, String label})> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.accentBlue;
    return PopupMenuButton<T>(
      tooltip: '',
      color: AppTheme.surfaceAlt,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final item in items)
          PopupMenuItem<T>(
            value: item.value,
            child:
                Text(item.label, style: TextStyle(color: AppTheme.textPrimary)),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 5, 6, 5),
        decoration: _chipDecoration(color, selected),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _chipTextStyle(color, selected),
              ),
            ),
            Icon(Icons.arrow_drop_down_rounded,
                size: 18, color: selected ? color : AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _MonthHeaderDelegate extends SliverPersistentHeaderDelegate {
  _MonthHeaderDelegate({
    required this.label,
    required this.count,
    required this.height,
    required this.isLight,
  });

  final String label;
  final int count;
  final double height;

  /// Solo per [shouldRebuild]: i colori di `AppTheme` cambiano col tema.
  final bool isLight;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: AppTheme.bg,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Container(
              width: 3,
              height: 16,
              color: AppTheme.accentGreen,
              margin: const EdgeInsets.only(right: 10)),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child:
                  FifaLabel(label, color: AppTheme.textPrimary, fontSize: 11),
            ),
          ),
          const SizedBox(width: 10),
          Text(_matchCount(count),
              style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: AppTheme.border)),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_MonthHeaderDelegate old) =>
      old.label != label ||
      old.count != count ||
      old.height != height ||
      old.isLight != isLight;
}
