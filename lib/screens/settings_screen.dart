import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/annual_goals.dart';
import '../services/data_service.dart';
import '../widgets/annual_goals_card.dart' show annualGoalColor, annualGoalIcon;
import '../widgets/fifa_card.dart';
import '../widgets/player_avatar.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import 'api_key_setup_page.dart';
import 'backup_screen.dart';
import 'fields_screen.dart';

// ─────────────────────────────────────────────────────────────
// Chiavi SharedPreferences
// ─────────────────────────────────────────────────────────────
class SettingsKeys {
  static const mainPlayerId = 'main_player_id';
  static const birthDate = 'info_birth_date';
  static const foot = 'info_foot';
  static const nationality = 'info_nationality';
  static const favoriteTeam = 'info_favorite_team';
  static const jerseyNumber = 'info_jersey_number';
}

// ─────────────────────────────────────────────────────────────
// Helper per leggere le impostazioni da SharedPreferences
// ─────────────────────────────────────────────────────────────
class AppSettings {
  final String? mainPlayerId;
  final String birthDate, foot, nationality, favoriteTeam, jerseyNumber;

  const AppSettings({
    this.mainPlayerId,
    this.birthDate = '',
    this.foot = 'Destro',
    this.nationality = '',
    this.favoriteTeam = '',
    this.jerseyNumber = '',
  });

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      mainPlayerId: prefs.getString(SettingsKeys.mainPlayerId),
      birthDate: prefs.getString(SettingsKeys.birthDate) ?? '',
      foot: prefs.getString(SettingsKeys.foot) ?? 'Destro',
      nationality: prefs.getString(SettingsKeys.nationality) ?? '',
      favoriteTeam: prefs.getString(SettingsKeys.favoriteTeam) ?? '',
      jerseyNumber: prefs.getString(SettingsKeys.jerseyNumber) ?? '',
    );
  }

  static Future<void> save({
    String? mainPlayerId,
    String? birthDate,
    String? foot,
    String? nationality,
    String? favoriteTeam,
    String? jerseyNumber,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (mainPlayerId != null) {
      await prefs.setString(SettingsKeys.mainPlayerId, mainPlayerId);
    }
    if (birthDate != null) {
      await prefs.setString(SettingsKeys.birthDate, birthDate);
    }
    if (foot != null) await prefs.setString(SettingsKeys.foot, foot);
    if (nationality != null) {
      await prefs.setString(SettingsKeys.nationality, nationality);
    }
    if (favoriteTeam != null) {
      await prefs.setString(SettingsKeys.favoriteTeam, favoriteTeam);
    }
    if (jerseyNumber != null) {
      await prefs.setString(SettingsKeys.jerseyNumber, jerseyNumber);
    }
  }
}

// ─────────────────────────────────────────────────────────────
// Schermata Impostazioni
// ─────────────────────────────────────────────────────────────
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.trainingDates = const [],
    this.showGoals = false,
    this.today,
  });

  /// Date degli allenamenti, per l'avanzamento del relativo obiettivo.
  final List<DateTime> trainingDates;

  /// Apre la schermata già sugli obiettivi annuali.
  final bool showGoals;

  /// "Oggi", iniettabile nei test.
  final DateTime? today;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _loading = true;

  // Giocatore principale
  String? _mainPlayerId;

  // Info personali
  final _birthCtrl = TextEditingController();
  String _nationality = '';
  final _teamCtrl = TextEditingController();
  final _jerseyCtrl = TextEditingController();
  String _foot = 'Destro';

  // Obiettivi dell'anno in corso
  late final int _year = (widget.today ?? DateTime.now()).year;
  final _goalCtrls = {
    for (final k in AnnualGoalKind.values) k: TextEditingController(),
  };
  final _goalsKey = GlobalKey();

  /// Valori al caricamento: servono a capire se ci sono modifiche non salvate.
  String _savedSnapshot = '';

  String _snapshot() => [
        _mainPlayerId ?? '',
        _birthCtrl.text.trim(),
        _foot,
        _nationality,
        _teamCtrl.text.trim(),
        _jerseyCtrl.text.trim(),
        for (final c in _goalCtrls.values) c.text.trim(),
      ].join('\u0000');

  @override
  void initState() {
    super.initState();
    // il numero di maglia compare anche nell'intestazione del profilo
    _jerseyCtrl.addListener(_onJerseyChanged);
    _loadSettings();
  }

  void _onJerseyChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSettings() async {
    final s = await AppSettings.load();
    final targets = await AnnualGoalTargets.load(_year);
    if (!mounted) return;
    setState(() {
      _mainPlayerId = s.mainPlayerId;
      _birthCtrl.text = s.birthDate;
      _foot = s.foot;
      _nationality = s.nationality;
      _teamCtrl.text = s.favoriteTeam;
      _jerseyCtrl.text = s.jerseyNumber;
      _goalCtrls.forEach((k, c) {
        final target = targets[k] ?? 0;
        c.text = target > 0 ? '$target' : '';
      });
      _loading = false;
      _savedSnapshot = _snapshot();
    });
    if (widget.showGoals) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final goals = _goalsKey.currentContext;
        if (goals != null) Scrollable.ensureVisible(goals);
      });
    }
  }

  Future<void> _openBackup() async {
    final unsaved = _snapshot() != _savedSnapshot;
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const BackupScreen()));
    // Un ripristino può aver cambiato profilo e obiettivi: senza rileggerli,
    // Salva rimetterebbe quelli di prima. Le modifiche in corso restano.
    if (mounted && !unsaved) _loadSettings();
  }

  /// Uscita dalla schermata: chiede conferma se ci sono modifiche non
  /// salvate (tema e foto si applicano subito e non contano).
  Future<void> _confirmLeave() async {
    if (_loading || _snapshot() == _savedSnapshot) {
      Navigator.pop(context);
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side:
                BorderSide(color: AppTheme.accentGold.withValues(alpha: 0.4))),
        title: FifaLabel('Modifiche non salvate',
            color: AppTheme.accentGold, fontSize: 11),
        content: Text('Vuoi uscire senza salvare le modifiche?',
            style: TextStyle(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: FifaLabel('Resta', color: AppTheme.textSecondary)),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ESCI'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parseBirthDate(_birthCtrl.text) ?? DateTime(now.year - 30),
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _birthCtrl.text = formatBirthDate(picked));
    }
  }

  Future<void> _save() async {
    await AppSettings.save(
      mainPlayerId: _mainPlayerId ?? '',
      birthDate: _birthCtrl.text.trim(),
      foot: _foot,
      nationality: _nationality,
      favoriteTeam: _teamCtrl.text.trim(),
      jerseyNumber: _jerseyCtrl.text.trim(),
    );
    await AnnualGoalTargets.save(_year, {
      for (final e in _goalCtrls.entries)
        e.key: int.tryParse(e.value.text.trim()) ?? 0,
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.accentGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: const Row(children: [
          Icon(Icons.check_circle_rounded, color: Colors.black, size: 18),
          SizedBox(width: 8),
          Text('Impostazioni salvate',
              style:
                  TextStyle(color: Colors.black, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
    Navigator.pop(context, true); // true = aggiorna la home
  }

  Future<void> _pickAvatarForMainPlayer() async {
    if (_mainPlayerId == null) return;
    final data = Provider.of<DataService>(context, listen: false);
    final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 512,
        maxHeight: 512);
    if (picked == null) return;
    final appDir = await getApplicationDocumentsDirectory();
    final fileName =
        'player_${DateTime.now().millisecondsSinceEpoch}${p.extension(picked.path)}';
    final dest = p.join(appDir.path, fileName);
    await File(picked.path).copy(dest);
    final player =
        data.getAllPlayers().firstWhere((p) => p.id == _mainPlayerId);
    player.imagePath = dest;
    await data.updatePlayer(player);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _removeAvatarOfMainPlayer() async {
    final data = Provider.of<DataService>(context, listen: false);
    final player = data.getPlayerById(_mainPlayerId ?? '');
    final path = player?.imagePath;
    if (player == null || path == null) return;
    player.imagePath = null;
    await data.updatePlayer(player);
    final file = File(path);
    if (await file.exists()) await file.delete();
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _jerseyCtrl.removeListener(_onJerseyChanged);
    _birthCtrl.dispose();
    _teamCtrl.dispose();
    _jerseyCtrl.dispose();
    for (final c in _goalCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = Provider.of<DataService>(context);
    final players = data.getAllPlayers()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final mainPlayer = _mainPlayerId != null
        ? players.where((p) => p.id == _mainPlayerId).firstOrNull
        : null;

    // Avanzamento verso gli obiettivi: gli stessi numeri della card in home.
    Map<AnnualGoalKind, int>? totalsOf(int year) => mainPlayer == null
        ? null
        : AnnualGoals.totals(
            playerId: mainPlayer.id,
            matches: data.getAllMatches(),
            trainingDates: widget.trainingDates,
            year: year);
    final thisYear = totalsOf(_year), lastYear = totalsOf(_year - 1);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: AppTheme.bg,
        appBar: AppBar(
          title: FifaLabel('Impostazioni',
              color: AppTheme.textPrimary, fontSize: 13),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: AppTheme.border),
          ),
        ),
        body: _loading
            ? Center(
                child: CircularProgressIndicator(color: AppTheme.accentGreen))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                children: [
                  // ── PROFILO ───────────────────────────────────────
                  _ProfileHeader(
                    player: mainPlayer,
                    jerseyNumber: _jerseyCtrl.text.trim(),
                    onPickPhoto: _pickAvatarForMainPlayer,
                    onRemovePhoto: _removeAvatarOfMainPlayer,
                  ),

                  // ── GIOCATORE PRINCIPALE ──────────────────────────
                  FifaSectionHeader('Giocatore Principale',
                      accent: AppTheme.accentGold),
                  FifaCard(
                    child: DropdownButtonFormField<String>(
                      // '' = nessuno (anche se l'id salvato non esiste più)
                      initialValue: mainPlayer?.id ?? '',
                      isExpanded: true,
                      dropdownColor: AppTheme.surfaceAlt,
                      decoration: const InputDecoration(
                        labelText: 'SELEZIONA GIOCATORE',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: Text('Nessuno',
                              style: TextStyle(
                                  color: AppTheme.textSecondary, fontSize: 13)),
                        ),
                        for (final p in players)
                          DropdownMenuItem(
                            value: p.id,
                            child: Row(children: [
                              PlayerAvatar(
                                  name: p.name,
                                  icon: p.icon,
                                  imagePath: p.imagePath,
                                  radius: 14),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: AppTheme.textPrimary,
                                        fontSize: 13)),
                              ),
                            ]),
                          ),
                      ],
                      onChanged: (v) => setState(() => _mainPlayerId = v ?? ''),
                    ),
                  ),

                  // ── ASPETTO ───────────────────────────────────────
                  FifaSectionHeader('Aspetto', accent: AppTheme.accentBlue),
                  const FifaCard(
                    child: Column(
                      children: [_ThemeSelector(), _DecorationsSwitch()],
                    ),
                  ),

                  // ── OBIETTIVI ANNUALI ─────────────────────────────
                  FifaSectionHeader('Obiettivi $_year',
                      key: _goalsKey, accent: AppTheme.accentGreen),
                  FifaCard(
                    child: Column(
                      children: [
                        for (final k in AnnualGoalKind.values) ...[
                          if (k != AnnualGoalKind.values.first)
                            const FifaDivider(),
                          _InfoField(
                            label: switch (k) {
                              AnnualGoalKind.matches => 'PARTITE GIOCATE',
                              AnnualGoalKind.mvp => 'PREMI MVP',
                              _ => k.label.toUpperCase(),
                            },
                            controller: _goalCtrls[k]!,
                            hint: switch (k) {
                              AnnualGoalKind.matches => 'es. 50',
                              AnnualGoalKind.mvp => 'es. 5',
                              _ => 'es. 30',
                            },
                            icon: annualGoalIcon(k),
                            iconColor: annualGoalColor(k),
                            digitsOnly: true,
                            maxLength: 4,
                            current: thisYear?[k],
                          ),
                          _GoalSuggestion(
                            lastYear: _year - 1,
                            total: lastYear?[k] ?? 0,
                            controller: _goalCtrls[k]!,
                          ),
                          _GoalWarning(
                            kind: k,
                            target: _goalCtrls[k]!,
                            matches: _goalCtrls[AnnualGoalKind.matches]!,
                            played: thisYear?[AnnualGoalKind.matches] ?? 0,
                          ),
                        ],
                      ],
                    ),
                  ),

                  // ── INFO PERSONALI ────────────────────────────────
                  FifaSectionHeader('Info Personali',
                      accent: AppTheme.accentBlue),
                  FifaCard(
                    child: Column(
                      children: [
                        _DateField(
                          label: 'DATA DI NASCITA',
                          value: _birthCtrl.text,
                          onTap: _pickBirthDate,
                          onClear: () => setState(_birthCtrl.clear),
                        ),
                        const FifaDivider(),
                        _FootSelector(
                          value: _foot,
                          onChanged: (v) => setState(() => _foot = v),
                        ),
                        const FifaDivider(),
                        _NationalityDropdown(
                          value: _nationality,
                          onChanged: (v) =>
                              setState(() => _nationality = v ?? ''),
                        ),
                        const FifaDivider(),
                        _InfoField(
                            label: 'SQUADRA DEL CUORE',
                            controller: _teamCtrl,
                            hint: 'es. Juventus',
                            icon: Icons.favorite_rounded,
                            iconColor: AppTheme.accentRed),
                        const FifaDivider(),
                        _InfoField(
                            label: 'NUMERO DI MAGLIA',
                            controller: _jerseyCtrl,
                            hint: 'es. 10',
                            icon: Icons.tag_rounded,
                            digitsOnly: true,
                            maxLength: 2),
                      ],
                    ),
                  ),

                  // ── ALTRO ─────────────────────────────────────────
                  FifaSectionHeader('Altro', accent: AppTheme.textSecondary),
                  FifaCard(
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: Icons.stadium_rounded,
                          label: 'Campi',
                          subtitle: 'Aggiungi o modifica i campi da gioco',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const FieldsScreen())),
                        ),
                        const FifaDivider(),
                        _LinkRow(
                          icon: Icons.backup_rounded,
                          label: 'Backup e ripristino',
                          subtitle: 'Esporta o importa i dati in CSV',
                          onTap: _openBackup,
                        ),
                        const FifaDivider(),
                        _LinkRow(
                          icon: Icons.key_rounded,
                          label: 'Chiave OpenAI',
                          subtitle: 'Per AI Coach e Prima Pagina',
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const ApiKeySetupPage())),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),
                ],
              ),

        // ── Bottone salva ─────────────────────────────────────────
        bottomNavigationBar: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            border: Border(top: BorderSide(color: AppTheme.border)),
          ),
          child: ElevatedButton(
            onPressed: _save,
            child: const Text('SALVA IMPOSTAZIONI'),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Widget locali
// ─────────────────────────────────────────────────────────────

class _InfoField extends StatelessWidget {
  final String label, hint;
  final TextEditingController controller;
  final IconData icon;
  final Color? iconColor;

  /// Campo numerico: tastiera numerica e solo cifre accettate.
  final bool digitsOnly;
  final int? maxLength;

  /// Valore raggiunto finora (per gli obiettivi); mostrato a destra.
  final int? current;

  const _InfoField({
    required this.label,
    required this.controller,
    required this.hint,
    required this.icon,
    this.iconColor,
    this.digitsOnly = false,
    this.maxLength,
    this.current,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, color: iconColor ?? AppTheme.textMuted, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType:
                  digitsOnly ? TextInputType.number : TextInputType.text,
              inputFormatters: [
                if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
                if (maxLength != null)
                  LengthLimitingTextInputFormatter(maxLength),
              ],
              style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                hintStyle: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (current != null) ...[
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('FINORA',
                    style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5)),
                Text('$current',
                    style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w900)),
              ],
            ),
          ],
        ],
      );
}

/// "Nel 2025: 41" e il pulsante che propone un traguardo un po' più alto.
/// Nascosto se l'anno scorso non c'è nulla da confrontare.
class _GoalSuggestion extends StatelessWidget {
  const _GoalSuggestion({
    required this.lastYear,
    required this.total,
    required this.controller,
  });

  final int lastYear, total;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final suggestion = AnnualGoals.suggestionFor(total);
    if (suggestion == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.only(left: 30),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text('Nel $lastYear: $total',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            if (controller.text.trim() != '$suggestion')
              TextButton(
                onPressed: () => controller.text = '$suggestion',
                child: Text('Prova $suggestion',
                    style: TextStyle(
                        color: AppTheme.accentGreen,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Avvisa, mentre si scrive, se un obiettivo richiede più partite di quelle
/// messe in obiettivo. Non impedisce di salvare.
class _GoalWarning extends StatelessWidget {
  const _GoalWarning({
    required this.kind,
    required this.target,
    required this.matches,
    required this.played,
  });

  final AnnualGoalKind kind;
  final TextEditingController target, matches;
  final int played;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([target, matches]),
        builder: (context, _) {
          final warning = AnnualGoals.outOfReach(kind,
              target: int.tryParse(target.text) ?? 0,
              matches: int.tryParse(matches.text) ?? 0,
              played: played);
          if (warning == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(left: 30, top: 4, bottom: 4),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    size: 16, color: AppTheme.accentOrange),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(warning,
                      style: TextStyle(
                          color: AppTheme.accentOrange, fontSize: 12)),
                ),
              ],
            ),
          );
        },
      );
}

const _monthsIt = [
  'Gennaio', 'Febbraio', 'Marzo', 'Aprile', 'Maggio', 'Giugno', 'Luglio',
  'Agosto', 'Settembre', 'Ottobre', 'Novembre', 'Dicembre', //
];

/// Es. "10 Agosto 1991": lo stesso formato suggerito finora dal campo libero.
String formatBirthDate(DateTime date) =>
    '${date.day} ${_monthsIt[date.month - 1]} ${date.year}';

/// Interpreta una data di nascita salvata come testo ("10 Agosto 1991",
/// "10/08/1991"); `null` se non è riconoscibile.
DateTime? parseBirthDate(String text) {
  final t = text.trim();
  final words =
      RegExp(r'^(\d{1,2})\s+(\p{L}+)\s+(\d{4})$', unicode: true).firstMatch(t);
  if (words != null) {
    final month = _monthsIt
        .indexWhere((m) => m.toLowerCase() == words.group(2)!.toLowerCase());
    if (month >= 0) {
      return DateTime(
          int.parse(words.group(3)!), month + 1, int.parse(words.group(1)!));
    }
  }
  try {
    return DateFormat('d/M/yyyy').parseStrict(t);
  } on FormatException {
    return null;
  }
}

/// Data di nascita: si sceglie dal calendario invece di scriverla.
class _DateField extends StatelessWidget {
  final String label, value;
  final VoidCallback onTap, onClear;
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Icon(Icons.cake_rounded, color: AppTheme.textMuted, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 10)),
                  const SizedBox(height: 4),
                  Text(
                    value.isEmpty ? 'Scegli una data' : value,
                    style: TextStyle(
                      color: value.isEmpty
                          ? AppTheme.textMuted
                          : AppTheme.textPrimary,
                      fontSize: 13,
                      fontWeight:
                          value.isEmpty ? FontWeight.w400 : FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (value.isNotEmpty)
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Cancella data',
                icon: Icon(Icons.close_rounded,
                    color: AppTheme.textMuted, size: 18),
                onPressed: onClear,
              )
            else
              Icon(Icons.calendar_today_rounded,
                  color: AppTheme.textMuted, size: 16),
          ],
        ),
      );
}

/// Piede dominante: tre pulsanti affiancati.
class _FootSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _FootSelector({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sports_soccer_rounded,
                  color: AppTheme.textMuted, size: 18),
              const SizedBox(width: 12),
              Text('PIEDE',
                  style:
                      TextStyle(color: AppTheme.textSecondary, fontSize: 10)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, foot)
                  in const ['Destro', 'Sinistro', 'Entrambi'].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onChanged(foot),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value == foot
                            ? AppTheme.accentBlue.withValues(alpha: 0.15)
                            : AppTheme.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: value == foot
                              ? AppTheme.accentBlue.withValues(alpha: 0.6)
                              : AppTheme.border,
                          width: value == foot ? 1.5 : 1,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          foot.toUpperCase(),
                          style: TextStyle(
                            color: value == foot
                                ? AppTheme.accentBlue
                                : AppTheme.textSecondary,
                            fontSize: 10,
                            fontWeight: value == foot
                                ? FontWeight.w900
                                : FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
}

/// Intestazione con foto grande, nome, ruolo e numero di maglia del
/// giocatore principale; da qui si cambia o si rimuove la foto.
class _ProfileHeader extends StatelessWidget {
  final dynamic player; // PlayerModel?
  final String jerseyNumber;
  final VoidCallback onPickPhoto, onRemovePhoto;
  const _ProfileHeader({
    required this.player,
    required this.jerseyNumber,
    required this.onPickPhoto,
    required this.onRemovePhoto,
  });

  @override
  Widget build(BuildContext context) {
    final gold = AppTheme.accentGold;
    if (player == null) {
      return FifaCard(
        child: Row(
          children: [
            Icon(Icons.person_outline_rounded,
                color: AppTheme.textMuted, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Nessun giocatore principale: sceglilo qui sotto per '
                'vedere il tuo profilo in home.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    final hasPhoto =
        player.imagePath != null && (player.imagePath as String).isNotEmpty;
    final role = player.role as String;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(gold.withValues(alpha: 0.16), AppTheme.surface),
            AppTheme.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: gold, width: 2),
              boxShadow: [
                BoxShadow(color: gold.withValues(alpha: 0.25), blurRadius: 16),
              ],
            ),
            child: PlayerAvatar(
                name: player.name as String,
                icon: player.icon as String,
                imagePath: player.imagePath as String?,
                radius: 44),
          ),
          const SizedBox(height: 12),
          Text(
            (player.name as String).toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (role.isNotEmpty)
                FifaBadge(role,
                    color: switch (role) {
                      'P' => AppTheme.accentGold,
                      'D' => AppTheme.accentBlue,
                      'C' => AppTheme.accentGreen,
                      'A' => AppTheme.accentRed,
                      _ => AppTheme.textMuted,
                    }),
              if (jerseyNumber.isNotEmpty)
                FifaBadge('#$jerseyNumber', color: AppTheme.textSecondary),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _PhotoButton(
                icon: Icons.photo_camera_rounded,
                label: hasPhoto ? 'Cambia foto' : 'Aggiungi foto',
                color: gold,
                onTap: onPickPhoto,
              ),
              if (hasPhoto)
                _PhotoButton(
                  icon: Icons.delete_outline_rounded,
                  label: 'Rimuovi foto',
                  color: AppTheme.accentRed,
                  onTap: onRemovePhoto,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhotoButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _PhotoButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Text(label.toUpperCase(),
                  style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5)),
            ],
          ),
        ),
      );
}

/// Riga che apre un'altra schermata (campi, backup, chiave OpenAI).
class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label, subtitle;
  final VoidCallback onTap;
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: AppTheme.textMuted, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 11)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
          ],
        ),
      );
}

// ─────────────────────────────────────────────────────────────
// Selettore tema chiaro/scuro (applicato subito, senza "Salva")
// ─────────────────────────────────────────────────────────────

class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    return Row(
      children: [
        Expanded(
          child: _ThemeOption(
            label: 'SCURO',
            icon: Icons.dark_mode_rounded,
            selected: !controller.isLight,
            onTap: () => controller.setLight(false),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ThemeOption(
            label: 'CHIARO',
            icon: Icons.light_mode_rounded,
            selected: controller.isLight,
            onTap: () => controller.setLight(true),
          ),
        ),
      ],
    );
  }
}

/// Decorazioni festive, applicate subito come il tema.
class _DecorationsSwitch extends StatelessWidget {
  const _DecorationsSwitch();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        contentPadding: const EdgeInsets.only(top: 6),
        title: Text('Decorazioni festive',
            style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700)),
        subtitle: Text(
            "Festività, compleanno e anniversario della prima partita, all'avvio e in home",
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
        activeThumbColor: AppTheme.accentGreen,
        value: controller.decorations,
        onChanged: controller.setDecorations,
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.accentBlue : AppTheme.textSecondary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.accentBlue.withValues(alpha: 0.1)
              : AppTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected
                  ? AppTheme.accentBlue.withValues(alpha: 0.5)
                  : AppTheme.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            // si rimpicciolisce su schermi stretti o testo ingrandito
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Dropdown Nazionalità con bandiera emoji
// ─────────────────────────────────────────────────────────────

const List<(String, String)> kCountries = [
  ('🇦🇫', 'Afghana'),
  ('🇦🇱', 'Albanese'),
  ('🇩🇿', 'Algerina'),
  ('🇦🇩', 'Andorrana'),
  ('🇦🇴', 'Angolana'),
  ('🇦🇬', 'Antiguiana'),
  ('🇦🇷', 'Argentina'),
  ('🇦🇲', 'Armena'),
  ('🇦🇺', 'Australiana'),
  ('🇦🇹', 'Austriaca'),
  ('🇦🇿', 'Azerbaigiana'),
  ('🇧🇸', 'Bahamense'),
  ('🇧🇭', 'Bahreinia'),
  ('🇧🇩', 'Bangladese'),
  ('🇧🇧', 'Barbadiana'),
  ('🇧🇾', 'Bielorussa'),
  ('🇧🇪', 'Belga'),
  ('🇧🇿', 'Beliziana'),
  ('🇧🇯', 'Beninese'),
  ('🇧🇹', 'Bhutanese'),
  ('🇧🇴', 'Boliviana'),
  ('🇧🇦', 'Bosniaca'),
  ('🇧🇼', 'Botswaniana'),
  ('🇧🇷', 'Brasiliana'),
  ('🇧🇳', 'Bruneiese'),
  ('🇧🇬', 'Bulgara'),
  ('🇧🇫', 'Burkinabè'),
  ('🇧🇮', 'Burundese'),
  ('🇰🇭', 'Cambogiana'),
  ('🇨🇲', 'Camerunense'),
  ('🇨🇦', 'Canadese'),
  ('🇨🇻', 'Capoverdiana'),
  ('🇨🇫', 'Centrafricana'),
  ('🇹🇩', 'Ciadiana'),
  ('🇨🇱', 'Cilena'),
  ('🇨🇳', 'Cinese'),
  ('🇨🇾', 'Cipriota'),
  ('🇨🇴', 'Colombiana'),
  ('🇰🇲', 'Comoriana'),
  ('🇨🇬', 'Congolese'),
  ('🇰🇷', 'Coreana del Sud'),
  ('🇰🇵', 'Coreana del Nord'),
  ('🇨🇷', 'Costaricana'),
  ('🇭🇷', 'Croata'),
  ('🇨🇺', 'Cubana'),
  ('🇩🇰', 'Danese'),
  ('🇩🇯', 'Gibutiana'),
  ('🇩🇲', 'Dominicana'),
  ('🇪🇨', 'Ecuadoriana'),
  ('🇪🇬', 'Egiziana'),
  ('🇸🇻', 'Salvadoregna'),
  ('🇦🇪', 'Emiratina'),
  ('🇪🇷', 'Eritrea'),
  ('🇪🇪', 'Estone'),
  ('🇸🇿', 'Swazilande'),
  ('🇪🇹', 'Etiope'),
  ('🇫🇯', 'Figiana'),
  ('🇵🇭', 'Filippina'),
  ('🇫🇮', 'Finlandese'),
  ('🇫🇷', 'Francese'),
  ('🇬🇦', 'Gabonese'),
  ('🇬🇲', 'Gambiana'),
  ('🇬🇪', 'Georgiana'),
  ('🇩🇪', 'Tedesca'),
  ('🇬🇭', 'Ghanese'),
  ('🇯🇲', 'Giamaicana'),
  ('🇯🇵', 'Giapponese'),
  ('🇬🇮', 'Gibraltana'),
  ('🇬🇷', 'Greca'),
  ('🇬🇩', 'Grenadina'),
  ('🇬🇹', 'Guatemalteca'),
  ('🇬🇳', 'Guineana'),
  ('🇬🇼', 'Guinea-Bissau'),
  ('🇬🇾', 'Guyanese'),
  ('🇭🇹', 'Haitiana'),
  ('🇭🇳', 'Honduregna'),
  ('🇮🇳', 'Indiana'),
  ('🇮🇩', 'Indonesiana'),
  ('🇮🇷', 'Iraniana'),
  ('🇮🇶', 'Irachena'),
  ('🇮🇪', 'Irlandese'),
  ('🇮🇸', 'Islandese'),
  ('🇮🇱', 'Israeliana'),
  ('🇮🇹', 'Italiana'),
  ('🇰🇿', 'Kazaka'),
  ('🇰🇪', 'Keniota'),
  ('🇰🇬', 'Kirghisa'),
  ('🇰🇮', 'Kiribatiana'),
  ('🇽🇰', 'Kosovara'),
  ('🇰🇼', 'Kuwaitiana'),
  ('🇱🇦', 'Laotiana'),
  ('🇱🇻', 'Lettone'),
  ('🇱🇧', 'Libanese'),
  ('🇱🇷', 'Liberiana'),
  ('🇱🇾', 'Libica'),
  ('🇱🇮', 'Liechtensteiniana'),
  ('🇱🇹', 'Lituana'),
  ('🇱🇺', 'Lussemburghese'),
  ('🇲🇰', 'Macedone'),
  ('🇲🇬', 'Malgascia'),
  ('🇲🇼', 'Malawiana'),
  ('🇲🇾', 'Malese'),
  ('🇲🇻', 'Maldiviana'),
  ('🇲🇱', 'Maliana'),
  ('🇲🇹', 'Maltese'),
  ('🇲🇦', 'Marocchina'),
  ('🇲🇷', 'Mauritana'),
  ('🇲🇺', 'Mauriziana'),
  ('🇲🇽', 'Messicana'),
  ('🇫🇲', 'Micronesiana'),
  ('🇲🇩', 'Moldava'),
  ('🇲🇨', 'Monegasca'),
  ('🇲🇳', 'Mongola'),
  ('🇲🇪', 'Montenegrina'),
  ('🇲🇿', 'Mozambicana'),
  ('🇲🇲', 'Birmana'),
  ('🇳🇦', 'Namibiana'),
  ('🇳🇷', 'Nauruiana'),
  ('🇳🇵', 'Nepalese'),
  ('🇳🇮', 'Nicaraguense'),
  ('🇳🇪', 'Nigerina'),
  ('🇳🇬', 'Nigeriana'),
  ('🇳🇴', 'Norvegese'),
  ('🇳🇿', 'Neozelandese'),
  ('🇴🇲', 'Omanita'),
  ('🇳🇱', 'Olandese'),
  ('🇵🇰', 'Pakistana'),
  ('🇵🇼', 'Palauiana'),
  ('🇵🇦', 'Panamense'),
  ('🇵🇬', 'Papua'),
  ('🇵🇾', 'Paraguaiana'),
  ('🇵🇪', 'Peruviana'),
  ('🇵🇱', 'Polacca'),
  ('🇵🇹', 'Portoghese'),
  ('🇶🇦', 'Qatariota'),
  ('🇬🇧', 'Britannica'),
  ('🇨🇿', 'Ceca'),
  ('🇷🇴', 'Rumena'),
  ('🇷🇼', 'Ruandese'),
  ('🇷🇺', 'Russa'),
  ('🇰🇳', 'Kittitiana'),
  ('🇱🇨', 'Santa Luciana'),
  ('🇻🇨', 'Vincenziana'),
  ('🇼🇸', 'Samoana'),
  ('🇸🇲', 'Sammarinese'),
  ('🇸🇹', 'Santomasense'),
  ('🇸🇦', 'Saudita'),
  ('🇸🇳', 'Senegalese'),
  ('🇷🇸', 'Serba'),
  ('🇸🇨', 'Seychellese'),
  ('🇸🇱', 'Sierra Leonese'),
  ('🇸🇬', 'Singaporiana'),
  ('🇸🇾', 'Siriana'),
  ('🇸🇰', 'Slovacca'),
  ('🇸🇮', 'Slovena'),
  ('🇸🇴', 'Somala'),
  ('🇪🇸', 'Spagnola'),
  ('🇱🇰', 'Sri Lankese'),
  ('🇺🇸', 'Americana'),
  ('🇿🇦', 'Sudafricana'),
  ('🇸🇩', 'Sudanese'),
  ('🇸🇸', 'Sud Sudanese'),
  ('🇸🇪', 'Svedese'),
  ('🇨🇭', 'Svizzera'),
  ('🇸🇷', 'Surinamese'),
  ('🇹🇯', 'Tagika'),
  ('🇹🇿', 'Tanzaniana'),
  ('🇹🇭', 'Tailandese'),
  ('🇹🇱', 'Timorese'),
  ('🇹🇬', 'Togolese'),
  ('🇹🇴', 'Tongana'),
  ('🇹🇹', 'Trinidadiana'),
  ('🇹🇳', 'Tunisina'),
  ('🇹🇷', 'Turca'),
  ('🇹🇲', 'Turkmena'),
  ('🇹🇻', 'Tuvaluana'),
  ('🇺🇦', 'Ucraina'),
  ('🇺🇬', 'Ugandese'),
  ('🇭🇺', 'Ungherese'),
  ('🇺🇾', 'Uruguaiana'),
  ('🇺🇿', 'Uzbeka'),
  ('🇻🇺', 'Vanuatuana'),
  ('🇻🇪', 'Venezuelana'),
  ('🇻🇳', 'Vietnamita'),
  ('🇾🇪', 'Yemenita'),
  ('🇿🇲', 'Zambiana'),
  ('🇿🇼', 'Zimbabwese'),
];

class _NationalityDropdown extends StatefulWidget {
  final String value;
  final ValueChanged<String?> onChanged;
  const _NationalityDropdown({required this.value, required this.onChanged});

  @override
  State<_NationalityDropdown> createState() => _NationalityDropdownState();
}

class _NationalityDropdownState extends State<_NationalityDropdown> {
  void _openPicker() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CountryPickerSheet(selected: widget.value),
    );
    if (!mounted) return;
    if (result != null) widget.onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = widget.value.isNotEmpty;
    return GestureDetector(
      onTap: _openPicker,
      child: Row(
        children: [
          Icon(Icons.flag_rounded,
              color: hasValue ? AppTheme.accentBlue : AppTheme.textMuted,
              size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('NAZIONALITÀ',
                    style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11,
                        letterSpacing: 0.5)),
                const SizedBox(height: 2),
                Text(
                  hasValue ? widget.value : 'Seleziona paese…',
                  style: TextStyle(
                    color: hasValue ? AppTheme.textPrimary : AppTheme.textMuted,
                    fontSize: 13,
                    fontWeight: hasValue ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded,
              color: AppTheme.textMuted, size: 18),
        ],
      ),
    );
  }
}

class _CountryPickerSheet extends StatefulWidget {
  final String selected;
  const _CountryPickerSheet({required this.selected});

  @override
  State<_CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<_CountryPickerSheet> {
  String _query = '';

  List<(String, String)> get _filtered {
    if (_query.isEmpty) return kCountries;
    final q = _query.toLowerCase();
    return kCountries.where((c) => c.$2.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, controller) => Column(
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              autofocus: true,
              style: TextStyle(color: AppTheme.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Cerca paese…',
                hintStyle: TextStyle(color: AppTheme.textMuted, fontSize: 14),
                prefixIcon: Icon(Icons.search_rounded,
                    color: AppTheme.textMuted, size: 20),
                filled: true,
                fillColor: AppTheme.surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Divider(color: AppTheme.border, height: 1),
          // Lista
          Expanded(
            child: ListView.builder(
              controller: controller,
              itemCount: _filtered.length,
              itemBuilder: (_, i) {
                final (flag, name) = _filtered[i];
                final label = '$flag $name';
                final isSelected = widget.selected == label;
                return ListTile(
                  dense: true,
                  leading: Text(flag, style: const TextStyle(fontSize: 22)),
                  title: Text(name,
                      style: TextStyle(
                        color: isSelected
                            ? AppTheme.accentGreen
                            : AppTheme.textPrimary,
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w900 : FontWeight.w500,
                      )),
                  trailing: isSelected
                      ? Icon(Icons.check_rounded,
                          color: AppTheme.accentGreen, size: 18)
                      : null,
                  onTap: () => Navigator.pop(context, label),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
