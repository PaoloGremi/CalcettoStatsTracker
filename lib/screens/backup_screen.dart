import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/backup_csv.dart';
import '../services/backup_import.dart';
import '../services/csv_service.dart';
import '../services/data_service.dart';
import '../widgets/backup_plan_dialog.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key, this.service});

  /// Sostituibile nei test.
  final CsvService? service;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  late final CsvService _csvService = widget.service ?? CsvService();
  bool _isLoading = false;

  static const _exports = [
    (
      BackupKind.players,
      Icons.people_rounded,
      'Esporta Giocatori',
      'players.csv — nome, ruolo, icona'
    ),
    (
      BackupKind.fields,
      Icons.stadium_rounded,
      'Esporta Campi',
      'fields.csv — nome, indirizzo'
    ),
    (
      BackupKind.matches,
      Icons.sports_soccer_rounded,
      'Esporta Partite',
      'matches.csv — data, campo, punteggi, squadre'
    ),
    (
      BackupKind.votes,
      Icons.star_rounded,
      'Esporta Voti & Commenti',
      'votes_comments.csv — voti e commenti per partita'
    ),
    (
      BackupKind.trainings,
      Icons.directions_run_rounded,
      'Esporta Allenamenti',
      'trainings.csv — data, tipo, km, tempi, categorie, altri dati'
    ),
    (
      BackupKind.settings,
      Icons.flag_rounded,
      'Esporta Profilo & Obiettivi',
      'profile_goals.csv — i tuoi dati e gli obiettivi annuali'
    ),
    (
      BackupKind.stats,
      Icons.bar_chart_rounded,
      'Esporta Statistiche',
      'stats.csv — solo da consultare, non serve per il ripristino'
    ),
  ];

  // ── Azioni ────────────────────────────────────────────────────

  /// Mostra l'attesa durante [action]; null se fallisce (e avvisa).
  Future<T?> _run<T>(Future<T> Function() action, String onError) async {
    setState(() => _isLoading = true);
    try {
      return await action();
    } catch (e, stack) {
      debugPrint('Backup: $e\n$stack');
      if (mounted) _showSnack(onError, isError: true);
      return null;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(color: Colors.white)),
          backgroundColor: isError ? Colors.red[700] : Colors.green[700],
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// [card] è la card toccata: su iPad la condivisione si apre da lì.
  Future<void> _export(BuildContext card, List<BackupKind> kinds) async {
    final box = card.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final done = await _run(() => _csvService.export(kinds, origin: origin),
        'Esportazione non riuscita. I dati nell\'app non sono cambiati.');
    if (done != true || !mounted) return;
    _showSnack(kinds.length == 1
        ? '${kinds.single.fileName} esportato'
        : '${kinds.length} file esportati');
  }

  Future<void> _import() async {
    // Senza attesa a schermo: il selettore dei file la coprirebbe comunque.
    final BackupPlan? plan;
    try {
      plan = await _csvService.pickBackup();
    } catch (e, stack) {
      debugPrint('Backup: $e\n$stack');
      if (mounted) {
        _showSnack('Non riesco a leggere i file scelti.', isError: true);
      }
      return;
    }
    if (plan == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => BackupPlanDialog(plan: plan!),
    );
    if (confirmed != true || !mounted) return;

    final data = Provider.of<DataService>(context, listen: false);
    final done = await _run(() async {
      try {
        await _csvService.restore(plan!);
      } finally {
        // Anche a metà: le altre schermate devono vedere ciò che è cambiato.
        data.invalidate();
      }
      return true;
    }, 'Ripristino interrotto. Riprova con gli stessi file.');
    if (done == true && mounted) _showSnack('Ripristino completato');
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Ripristino')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // ── EXPORT ──────────────────────────────────────────
              const _SectionHeader(
                icon: Icons.upload_rounded,
                title: 'Esporta dati',
                color: Colors.green,
              ),
              const SizedBox(height: 8),
              _ActionCard(
                icon: Icons.file_download_rounded,
                title: 'Esporta tutto',
                subtitle: 'Il backup completo: ${BackupKind.values.length} '
                    'file CSV. Le foto non sono incluse',
                color: Colors.green,
                onTap: (card) => _export(card, BackupKind.values),
              ),
              const SizedBox(height: 32),

              // ── IMPORT ──────────────────────────────────────────
              const _SectionHeader(
                icon: Icons.download_rounded,
                title: 'Importa dati',
                color: Colors.orange,
              ),
              const SizedBox(height: 8),
              _ActionCard(
                icon: Icons.restore_rounded,
                title: 'Importa backup',
                subtitle: 'Scegli insieme i file CSV, anche solo alcuni. '
                    'Prima di importare vedi un riepilogo',
                color: Colors.orange,
                onTap: (_) => _import(),
              ),
              const SizedBox(height: 32),

              // ── EXPORT SINGOLI ──────────────────────────────────
              const _SectionHeader(
                icon: Icons.description_rounded,
                title: 'Un file alla volta',
                color: Colors.blue,
              ),
              for (final (kind, icon, title, subtitle) in _exports) ...[
                const SizedBox(height: 10),
                _ActionCard(
                  icon: icon,
                  title: title,
                  subtitle: subtitle,
                  color: Colors.blue,
                  onTap: (card) => _export(card, [kind]),
                ),
              ],
            ],
          ),

          // ── Loading overlay ────────────────────────────────────
          if (_isLoading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Elaborazione in corso...',
                        style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Widgets locali
// ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  /// Riceve il contesto della card.
  final void Function(BuildContext card) onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onTap(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[500])),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey[600]),
            ],
          ),
        ),
      ),
    );
  }
}
