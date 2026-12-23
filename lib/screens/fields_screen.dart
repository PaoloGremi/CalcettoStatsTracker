import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/util/date_formatters.dart';
import '../models/field_model.dart';
import '../services/data_service.dart';
import '../services/field_usage.dart';
import '../theme/app_theme.dart';
import '../widgets/edit_delete_menu.dart';
import '../widgets/field_form_dialog.dart';
import '../widgets/field_header.dart';
import '../widgets/player_search_field.dart';
import 'history_match.dart';
import 'settings_screen.dart' show AppSettings;

/// Campi di gioco, dal più usato, con le partite giocate su ognuno.
class FieldsScreen extends StatefulWidget {
  const FieldsScreen({super.key});

  /// Oltre questo numero di campi compare la ricerca.
  static const searchThreshold = 5;

  @override
  State<FieldsScreen> createState() => _FieldsScreenState();
}

class _FieldsScreenState extends State<FieldsScreen> {
  String? _mainPlayerId;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadMainPlayer();
  }

  Future<void> _loadMainPlayer() async {
    final settings = await AppSettings.load();
    if (mounted) setState(() => _mainPlayerId = settings.mainPlayerId);
  }

  Future<String?> _pickAndCopyImage() async {
    final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 768);
    if (picked == null) return null;
    final appDir = await getApplicationDocumentsDirectory();
    final fileName =
        'field_${DateTime.now().millisecondsSinceEpoch}${p.extension(picked.path)}';
    final dest = p.join(appDir.path, fileName);
    await File(picked.path).copy(dest);
    return dest;
  }

  Future<FieldFormResult?> _showForm([FieldModel? initial]) =>
      showDialog<FieldFormResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            FieldFormDialog(pickImage: _pickAndCopyImage, initial: initial),
      );

  Future<void> _add(DataService data) async {
    final result = await _showForm();
    if (result == null) return;
    await data.addField(result.name, result.address,
        imagePath: result.imagePath);
  }

  Future<void> _edit(DataService data, FieldModel field) async {
    final result = await _showForm(field);
    if (result == null) return;
    field
      ..name = result.name
      ..address = result.address
      ..imagePath = result.imagePath;
    await data.updateField(field);
  }

  Future<void> _delete(DataService data, FieldModel field, int matches) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: AppTheme.accentRed.withValues(alpha: 0.4)),
        ),
        title: FifaLabel('Elimina Campo?',
            color: AppTheme.accentRed, fontSize: 11),
        content: Text(
          matches == 0
              ? 'Vuoi eliminare "${field.name}"?'
              : '"${field.name}" è usato in ${_matchCount(matches)}. '
                  '${matches == 1 ? 'La partita resta e ne conserva' : 'Le partite restano e ne conservano'} '
                  'il nome.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: FifaLabel('No', color: AppTheme.textSecondary),
          ),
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
    if (ok != true) return;

    final imagePath = field.imagePath;
    await data.deleteField(field.id);
    if (imagePath != null) {
      final f = File(imagePath);
      if (await f.exists()) await f.delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = Provider.of<DataService>(context);
    final usage =
        FieldUsage.byField(data.getAllMatches(), mainPlayerId: _mainPlayerId);
    final fields = FieldUsage.sortByUse(data.getAllFields(), usage);
    final canSearch = fields.length > FieldsScreen.searchThreshold;
    final visible = canSearch ? FieldUsage.search(fields, _query) : fields;
    final totalMatches =
        fields.fold(0, (sum, f) => sum + (usage[f.id]?.matches ?? 0));

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Campi di Gioco',
            color: AppTheme.textPrimary, fontSize: 13),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: fields.isEmpty
          ? const _EmptyState(
              icon: Icons.stadium_outlined,
              label: 'Nessun campo',
              hint: 'Tocca + per aggiungere il primo')
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    border: Border(bottom: BorderSide(color: AppTheme.border)),
                  ),
                  child: Text(
                    '${fields.length == 1 ? '1 campo' : '${fields.length} campi'}'
                    ' · ${_matchCount(totalMatches)}',
                    style:
                        TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                  ),
                ),
                if (canSearch)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    child: PlayerSearchField(
                      hintText: 'Cerca campo...',
                      onChanged: (q) => setState(() => _query = q),
                    ),
                  ),
                Expanded(
                  child: visible.isEmpty
                      ? const _EmptyState(
                          icon: Icons.search_off_rounded,
                          label: 'Nessun risultato')
                      : ListView.builder(
                          // In fondo, spazio perché il + non copra l'ultima.
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
                          itemCount: visible.length,
                          itemBuilder: (context, i) {
                            final field = visible[i];
                            final u = usage[field.id] ?? const FieldUsage();
                            return _FieldCard(
                              field: field,
                              usage: u,
                              onTap: u.matches == 0
                                  ? null
                                  : () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => HistoryMatch(
                                              initialFieldId: field.id),
                                        ),
                                      ),
                              onEdit: () => _edit(data, field),
                              onDelete: () => _delete(data, field, u.matches),
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nuovo campo',
        onPressed: () => _add(data),
        child: const Icon(Icons.add_rounded),
      ),
    );
  }
}

String _matchCount(int n) => n == 1 ? '1 partita' : '$n partite';

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.label, this.hint});

  final IconData icon;
  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppTheme.textMuted),
            const SizedBox(height: 12),
            FifaLabel(label, color: AppTheme.textMuted, fontSize: 12),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint!,
                  style:
                      TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            ],
          ],
        ),
      );
}

/// Un campo: testata con la foto, indirizzo, partite giocate e bilancio del
/// giocatore principale. Il tocco apre lo Storico di quel campo.
class _FieldCard extends StatelessWidget {
  const _FieldCard({
    required this.field,
    required this.usage,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final FieldModel field;
  final FieldUsage usage;

  /// Null se non ci sono partite da mostrare.
  final VoidCallback? onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final last = usage.lastDate;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppTheme.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FieldHeader(
                imagePath: field.imagePath,
                name: field.name,
                trailing: EditDeleteMenu(
                  iconColor: Colors.white,
                  iconSize: 22,
                  onEdit: onEdit,
                  onDelete: onDelete,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (field.address.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Icon(Icons.location_on_rounded,
                                      color: AppTheme.textSecondary, size: 14),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      field.address,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: AppTheme.textSecondary,
                                          fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Text(
                            last == null
                                ? 'Ancora nessuna partita'
                                : '${_matchCount(usage.matches)} · '
                                    'ultima ${formatDayMonthYear(last)}',
                            style: TextStyle(
                                color: last == null
                                    ? AppTheme.textSecondary
                                    : AppTheme.textPrimary,
                                fontSize: 13,
                                fontWeight: last == null
                                    ? FontWeight.w500
                                    : FontWeight.w700),
                          ),
                          if (usage.hasRecord) ...[
                            const SizedBox(height: 10),
                            _Record(usage: usage),
                          ],
                        ],
                      ),
                    ),
                    if (onTap != null)
                      Icon(Icons.chevron_right_rounded,
                          color: AppTheme.textMuted),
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

class _Record extends StatelessWidget {
  const _Record({required this.usage});

  final FieldUsage usage;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FifaLabel('Le tue', color: AppTheme.textSecondary, fontSize: 9),
          FifaBadge(usage.wins == 1 ? '1 vinta' : '${usage.wins} vinte',
              color: AppTheme.accentGreen),
          FifaBadge('${usage.draws} pari', color: AppTheme.accentGold),
          FifaBadge(usage.losses == 1 ? '1 persa' : '${usage.losses} perse',
              color: AppTheme.accentRed),
        ],
      );
}
