import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/player_avatar.dart';
import '../../../../widgets/player_search_field.dart';
import '../../domain/entities/player.dart';
import '../controllers/players_controller.dart';
import '../widgets/player_form_dialog.dart';

/// Schermata "Rosa Giocatori" — sostituisce `screens/players_screen.dart`,
/// stessa UI/UX, ma passa dal layer domain/data della feature Players
/// invece di leggere `DataService` direttamente.
///
/// Wrapper sottile che cabla il [PlayersController] tramite get_it; tutto
/// il contenuto vero e proprio è in [PlayersView], che non conosce get_it
/// e legge solo dal `Provider` — così è testabile iniettando un
/// controller fake/mock senza toccare il service locator.
class PlayersPage extends StatelessWidget {
  const PlayersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PlayersController>(
      create: (_) => getIt<PlayersController>()..load(),
      child: const PlayersView(),
    );
  }
}

/// Contenuto della schermata Giocatori. Legge [PlayersController] dal
/// `Provider` più vicino nell'albero — nei test viene fornito con
/// `ChangeNotifierProvider.value(value: fakeController)`.
class PlayersView extends StatelessWidget {
  const PlayersView({super.key});

  Future<String> _copyImageToAppDir(String sourcePath) async {
    final appDir = await getApplicationDocumentsDirectory();
    final fileName =
        'player_${DateTime.now().millisecondsSinceEpoch}${p.extension(sourcePath)}';
    final dest = p.join(appDir.path, fileName);
    await File(sourcePath).copy(dest);
    return dest;
  }

  Future<String?> _pickAndCopyImage() async {
    final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 512,
        maxHeight: 512);
    if (picked == null) return null;
    return _copyImageToAppDir(picked.path);
  }

  Future<void> _showAddDialog(
      BuildContext context, PlayersController controller) async {
    final result = await showDialog<PlayerFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PlayerFormDialog(pickImage: _pickAndCopyImage),
    );
    if (result == null) return;

    await controller.add(
      name: result.name,
      icon: 'person',
      role: result.role,
      imagePath: result.imagePath,
    );
  }

  Future<void> _showEditDialog(
      BuildContext context, PlayersController controller, Player player) async {
    final result = await showDialog<PlayerFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          PlayerFormDialog(pickImage: _pickAndCopyImage, initialPlayer: player),
    );
    if (result == null) return;

    await controller.update(player.copyWith(
      name: result.name,
      role: result.role,
      imagePath: result.imagePath,
    ));
  }

  Future<void> _confirmDelete(
      BuildContext context, PlayersController controller, Player player) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: AppTheme.accentRed.withValues(alpha: 0.4))),
        title: FifaLabel('Elimina Giocatore?',
            color: AppTheme.accentRed, fontSize: 11),
        content: Text('Il giocatore verrà rimosso da tutte le partite.',
            style: TextStyle(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: FifaLabel('No', color: AppTheme.textSecondary)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentRed,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINA'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    if (player.imagePath != null) {
      final f = File(player.imagePath!);
      if (await f.exists()) await f.delete();
    }
    await controller.remove(player.id);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayersController>();
    final groups = _groupByRole(controller.visiblePlayers);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Rosa Giocatori',
            color: AppTheme.textPrimary, fontSize: 13),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: controller.isLoading
          ? Center(
              child: CircularProgressIndicator(color: AppTheme.accentGreen))
          : controller.players.isEmpty
              ? const _EmptyState(
                  icon: Icons.people_outline, label: 'Nessun giocatore')
              : Column(
                  children: [
                    _RoleFilterBar(
                      total: controller.players.length,
                      counts: controller.roleCounts,
                      selected: controller.roleFilter,
                      onSelected: controller.setRoleFilter,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                      child: PlayerSearchField(onChanged: controller.setQuery),
                    ),
                    Expanded(
                      child: groups.isEmpty
                          ? const _EmptyState(
                              icon: Icons.search_off_rounded,
                              label: 'Nessun risultato')
                          : CustomScrollView(
                              slivers: [
                                for (final g in groups) ...[
                                  SliverPadding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    sliver: SliverToBoxAdapter(
                                      child: _RoleHeader(
                                          group: g.group,
                                          count: g.players.length),
                                    ),
                                  ),
                                  SliverPadding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    sliver: SliverGrid.builder(
                                      gridDelegate:
                                          SliverGridDelegateWithMaxCrossAxisExtent(
                                        // 3 figurine per riga sui telefoni
                                        // normali, 2 su quelli stretti
                                        maxCrossAxisExtent: 150,
                                        mainAxisSpacing: 10,
                                        crossAxisSpacing: 10,
                                        // l'altezza segue il testo ingrandito
                                        mainAxisExtent: 116 +
                                            MediaQuery.textScalerOf(context)
                                                .scale(36),
                                      ),
                                      itemCount: g.players.length,
                                      itemBuilder: (_, i) => _PlayerCard(
                                        player: g.players[i],
                                        onEdit: () => _showEditDialog(
                                            context, controller, g.players[i]),
                                        onDelete: () => _confirmDelete(
                                            context, controller, g.players[i]),
                                      ),
                                    ),
                                  ),
                                ],
                                // spazio in fondo: il FAB non copre l'ultima
                                // riga
                                const SliverToBoxAdapter(
                                    child: SizedBox(height: 88)),
                              ],
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddDialog(context, controller),
        child: const Icon(Icons.person_add_rounded),
      ),
    );
  }
}

/// Giocatori divisi per reparto, nell'ordine P, D, C, A; i ruoli sconosciuti
/// finiscono in fondo. I reparti vuoti sono omessi.
List<({String group, List<Player> players})> _groupByRole(
    List<Player> players) {
  return [
    for (final group in [...playerRoleGroups, otherRoleGroup])
      (
        group: group,
        players: players.where((p) => roleGroupOf(p.role) == group).toList()
      ),
  ].where((g) => g.players.isNotEmpty).toList();
}

Color _roleColor(String group) => switch (group) {
      'P' => AppTheme.accentGold,
      'D' => AppTheme.accentBlue,
      'C' => AppTheme.accentGreen,
      'A' => AppTheme.accentRed,
      _ => AppTheme.textMuted,
    };

/// Nome del reparto (plurale) e sigla usata nei filtri.
({String plural, String short}) _roleNames(String group) => switch (group) {
      'P' => (plural: 'Portieri', short: 'POR'),
      'D' => (plural: 'Difensori', short: 'DIF'),
      'C' => (plural: 'Centrocampisti', short: 'CEN'),
      'A' => (plural: 'Attaccanti', short: 'ATT'),
      _ => (plural: 'Altri', short: 'ALTRI'),
    };

/// Composizione della rosa per reparto; ogni voce filtra la lista.
class _RoleFilterBar extends StatelessWidget {
  const _RoleFilterBar({
    required this.total,
    required this.counts,
    required this.selected,
    required this.onSelected,
  });

  final int total;
  final Map<String, int> counts;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final groups = [
      ...playerRoleGroups,
      if (counts.containsKey(otherRoleGroup)) otherRoleGroup,
    ];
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
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                _RoleChip(
                  label: 'TUTTI',
                  count: total,
                  color: AppTheme.textPrimary,
                  selected: selected == null,
                  onTap: () => onSelected(null),
                ),
                for (final g in groups) ...[
                  const SizedBox(width: 8),
                  _RoleChip(
                    label: _roleNames(g).short,
                    count: counts[g] ?? 0,
                    color: _roleColor(g),
                    selected: selected == g,
                    onTap: () => onSelected(selected == g ? null : g),
                  ),
                ],
              ],
            ),
          ),
          // Barra di composizione: un segmento per reparto, largo quanto
          // il numero dei suoi giocatori.
          if (total > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 5,
                  child: Row(
                    children: [
                      for (final g in groups)
                        if ((counts[g] ?? 0) > 0)
                          Expanded(
                            flex: counts[g]!,
                            child: Container(
                              margin: const EdgeInsets.only(right: 2),
                              color: _roleColor(g).withValues(
                                  alpha: selected == null || selected == g
                                      ? 0.9
                                      : 0.25),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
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
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.15) : AppTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.6) : AppTheme.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? color : AppTheme.textSecondary,
                fontSize: 10,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleHeader extends StatelessWidget {
  const _RoleHeader({required this.group, required this.count});

  final String group;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = _roleColor(group);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      child: Row(
        children: [
          Container(
              width: 3,
              height: 18,
              color: color,
              margin: const EdgeInsets.only(right: 10)),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: FifaLabel(_roleNames(group).plural,
                  color: color, fontSize: 11),
            ),
          ),
          const SizedBox(width: 8),
          Text('$count',
              style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800)),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: AppTheme.border)),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppTheme.textMuted),
          const SizedBox(height: 12),
          FifaLabel(label, color: AppTheme.textMuted, fontSize: 12),
        ],
      ),
    );
  }
}

enum _PlayerAction { edit, delete }

/// "Figurina" del giocatore: foto in evidenza, nome e ruolo, nei colori del
/// reparto. Modifica ed elimina stanno nel menu ⋮ in alto a destra.
class _PlayerCard extends StatelessWidget {
  const _PlayerCard(
      {required this.player, required this.onEdit, required this.onDelete});

  final Player player;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = _roleColor(roleGroupOf(player.role));

    return Container(
      decoration: BoxDecoration(
        // colore del reparto in alto, che si spegne verso il basso
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.7],
          colors: [
            Color.alphaBlend(color.withValues(alpha: 0.22), AppTheme.surface),
            AppTheme.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
              child: Column(
                children: [
                  // Foto con anello del colore del reparto
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2),
                      boxShadow: [
                        BoxShadow(
                            color: color.withValues(alpha: 0.25),
                            blurRadius: 12),
                      ],
                    ),
                    child: PlayerAvatar(
                        name: player.name,
                        icon: player.icon,
                        imagePath: player.imagePath,
                        radius: 30),
                  ),
                  const Spacer(),
                  Text(
                    player.name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1),
                  ),
                  const SizedBox(height: 6),
                  FifaBadge(player.role, color: color),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SizedBox(
              width: 34,
              height: 34,
              child: PopupMenuButton<_PlayerAction>(
                tooltip: 'Azioni',
                padding: EdgeInsets.zero,
                iconSize: 18,
                color: AppTheme.surfaceAlt,
                icon: Icon(Icons.more_vert_rounded, color: AppTheme.textMuted),
                onSelected: (action) => switch (action) {
                  _PlayerAction.edit => onEdit(),
                  _PlayerAction.delete => onDelete(),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _PlayerAction.edit,
                    child: Row(
                      children: [
                        Icon(Icons.edit_rounded,
                            color: AppTheme.textSecondary, size: 18),
                        const SizedBox(width: 10),
                        Text('Modifica',
                            style: TextStyle(color: AppTheme.textPrimary)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: _PlayerAction.delete,
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded,
                            color: AppTheme.accentRed, size: 18),
                        const SizedBox(width: 10),
                        Text('Elimina',
                            style: TextStyle(color: AppTheme.accentRed)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
