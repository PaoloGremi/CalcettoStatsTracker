import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../core/util/player_lookup.dart';
import '../models/match_model.dart';
import '../models/player_model.dart';
import '../services/data_service.dart';
import '../services/match_checks.dart';
import '../widgets/confirm_doubts.dart';
import '../widgets/fifa_card.dart';
import '../widgets/match_form_fields.dart';
import '../widgets/team_selector.dart';
import '../theme/app_theme.dart';
import 'vote_screen.dart';
import 'fields_screen.dart';

class EditMatchScreen extends StatefulWidget {
  final MatchModel match;
  const EditMatchScreen({required this.match, super.key});

  @override
  State<EditMatchScreen> createState() => _EditMatchScreenState();
}

class _EditMatchScreenState extends State<EditMatchScreen> {
  late final Map<String, bool> selectedA;
  late final Map<String, bool> selectedB;
  late String? fieldId;
  late DateTime selectedDateTime;
  late String? mvpPlayerId;
  late String? hustlePlayerId;
  late String? bestGoalPlayerId;
  late final TextEditingController _scoreACtrl;
  late final TextEditingController _scoreBCtrl;
  final _scroll = ScrollController();
  bool _showErrors = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.match;
    // Pre-popola squadre
    selectedA = {for (final id in m.teamA) id: true};
    selectedB = {for (final id in m.teamB) id: true};
    // Pre-popola punteggio
    _scoreACtrl = TextEditingController(text: '${m.scoreA}');
    _scoreBCtrl = TextEditingController(text: '${m.scoreB}');
    // Pre-popola campo e data
    fieldId = m.fieldLocation.isNotEmpty ? m.fieldLocation : null;
    selectedDateTime = m.date;
    // Pre-popola premi
    mvpPlayerId = m.mvp.isNotEmpty ? m.mvp : null;
    hustlePlayerId = m.hustlePlayer.isNotEmpty ? m.hustlePlayer : null;
    bestGoalPlayerId = m.bestGoalPlayer.isNotEmpty ? m.bestGoalPlayer : null;
  }

  @override
  void dispose() {
    _scoreACtrl.dispose();
    _scoreBCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<PlayerModel> _selectedPlayers(List<PlayerModel> allPlayers) {
    final selectedIds = {
      ...selectedA.entries.where((e) => e.value).map((e) => e.key),
      ...selectedB.entries.where((e) => e.value).map((e) => e.key),
    };
    return allPlayers.where((p) => selectedIds.contains(p.id)).toList();
  }

  /// Premio salvato per chi non era in rosa, vuoto se era in rosa.
  String _former(String award) {
    final m = widget.match;
    return m.teamA.contains(award) || m.teamB.contains(award) ? '' : award;
  }

  /// La data già salvata non si ricontrolla: conta solo se la si cambia.
  String? get _dateError => selectedDateTime == widget.match.date
      ? null
      : MatchChecks.dateError(selectedDateTime, DateTime.now());

  /// Gol assegnati in più rispetto al risultato scritto, se la modifica
  /// peggiora le cose: si sistemano solo rivotando.
  String? _excessError(MatchModel updated) {
    final excess = MatchChecks.excessGoals(updated);
    if (excess <= MatchChecks.excessGoals(widget.match)) return null;
    return 'I giocatori hanno $excess gol in più di questo risultato: '
        'correggilo, oppure salva e rivota per toglierli.';
  }

  Future<void> _save(DataService data, MatchModel updated,
      {required bool revote}) async {
    if (_saving) return;
    if (_dateError != null ||
        MatchChecks.scoreError(_scoreACtrl.text) != null ||
        MatchChecks.scoreError(_scoreBCtrl.text) != null ||
        (!revote && _excessError(updated) != null)) {
      setState(() => _showErrors = true);
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    _saving = true;
    try {
      final old = widget.match;
      final doubts = [
        ...MatchChecks.doubts(updated, old: old, all: data.getAllMatches()),
        // Rivotando, i marcatori si controllano alla fine dei voti.
        if (!revote)
          ...MatchChecks.goalDoubts(updated,
              old: old, nameOf: resolvePlayerName),
      ];
      if (!await confirmDoubts(context, doubts) || !mounted) return;

      // Con gol di troppo la partita si salva solo insieme ai voti corretti.
      final saveNow = !revote || MatchChecks.excessGoals(updated) == 0;
      if (saveNow) await data.updateMatch(updated);
      if (!mounted) return;
      if (revote) {
        final voted = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              builder: (_) => VoteScreen(match: updated, previous: old)),
        );
        if (!mounted || (!saveNow && voted != true)) return;
      }
      Navigator.pop(context);
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = Provider.of<DataService>(context);
    final allPlayers = data.getAllPlayers()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final allFields = data.getAllFields();

    // Se il campo selezionato è stato eliminato, resetta
    if (fieldId != null && !allFields.any((f) => f.id == fieldId)) {
      fieldId = null;
    }

    // Un campo eliminato resta come nome sulla partita: senza sceglierne un
    // altro, salvare non deve cancellarlo.
    final original = widget.match.fieldLocation;
    final formerField = data.getFieldById(original) == null &&
            !Uuid.isValidUUID(fromString: original)
        ? original
        : '';
    final fieldLocation = fieldId ?? formerField;

    final selectedField = fieldId != null
        ? allFields.where((f) => f.id == fieldId).firstOrNull
        : null;

    final teamAIds =
        selectedA.entries.where((e) => e.value).map((e) => e.key).toList();
    final teamBIds =
        selectedB.entries.where((e) => e.value).map((e) => e.key).toList();
    final canSave = teamAIds.isNotEmpty && teamBIds.isNotEmpty;
    final participatingPlayers = _selectedPlayers(allPlayers);

    // Se MVP/Hustle/BestGoal non sono più nella partita, resetta. Un premio
    // che era già di chi non è in rosa resta finché non lo si cambia.
    final formerMvp = _former(widget.match.mvp);
    final formerHustle = _former(widget.match.hustlePlayer);
    final formerBestGoal = _former(widget.match.bestGoalPlayer);
    if (mvpPlayerId != null &&
        mvpPlayerId != formerMvp &&
        !participatingPlayers.any((p) => p.id == mvpPlayerId)) {
      mvpPlayerId = null;
    }
    if (hustlePlayerId != null &&
        hustlePlayerId != formerHustle &&
        !participatingPlayers.any((p) => p.id == hustlePlayerId)) {
      hustlePlayerId = null;
    }
    if (bestGoalPlayerId != null &&
        bestGoalPlayerId != formerBestGoal &&
        !participatingPlayers.any((p) => p.id == bestGoalPlayerId)) {
      bestGoalPlayerId = null;
    }

    final roster = [...teamAIds, ...teamBIds];
    final updated = MatchModel(
      id: widget.match.id,
      date: selectedDateTime,
      teamA: teamAIds,
      teamB: teamBIds,
      scoreA: int.tryParse(_scoreACtrl.text) ?? 0,
      scoreB: int.tryParse(_scoreBCtrl.text) ?? 0,
      votes: MatchChecks.onlyRoster(widget.match.votes, roster),
      comments: MatchChecks.onlyRoster(widget.match.comments, roster),
      goals: MatchChecks.onlyRoster(widget.match.goals, roster),
      fieldLocation: fieldLocation,
      mvp: mvpPlayerId ?? '',
      hustlePlayer: hustlePlayerId ?? '',
      bestGoalPlayer: bestGoalPlayerId ?? '',
    );
    final errorA =
        _showErrors ? MatchChecks.scoreError(_scoreACtrl.text) : null;
    final errorB =
        _showErrors ? MatchChecks.scoreError(_scoreBCtrl.text) : null;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Modifica Partita',
            color: AppTheme.textPrimary, fontSize: 13),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          // ── CAMPO ─────────────────────────────────────────────
          const FifaSectionHeader('Campo'),
          if (selectedField != null &&
              selectedField.imagePath != null &&
              File(selectedField.imagePath!).existsSync())
            Container(
              height: 110,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.file(
                File(selectedField.imagePath!),
                fit: BoxFit.cover,
                width: double.infinity,
              ),
            ),
          FifaCard(
            child: Row(
              children: [
                Expanded(
                  child: allFields.isEmpty
                      ? GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const FieldsScreen()),
                          ).then((_) => setState(() {})),
                          child: Row(
                            children: [
                              Icon(Icons.stadium_rounded,
                                  color: AppTheme.textMuted, size: 18),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Nessun campo — tocca + per aggiungerne uno',
                                  style: TextStyle(
                                      color: AppTheme.textMuted, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        )
                      : DropdownButtonFormField<String>(
                          initialValue: fieldId,
                          dropdownColor: AppTheme.surfaceAlt,
                          decoration: const InputDecoration(
                            labelText: 'SELEZIONA CAMPO',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                          hint: Text(
                              formerField.isEmpty || formerField == 'Other'
                                  ? '— Nessuno —'
                                  : formerField,
                              style: TextStyle(
                                  color: AppTheme.textMuted, fontSize: 13)),
                          items: allFields
                              .map((f) => DropdownMenuItem(
                                    value: f.id,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (f.imagePath != null &&
                                            File(f.imagePath!).existsSync())
                                          Container(
                                            width: 28,
                                            height: 28,
                                            margin:
                                                const EdgeInsets.only(right: 8),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              image: DecorationImage(
                                                image: FileImage(
                                                    File(f.imagePath!)),
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          )
                                        else
                                          Padding(
                                            padding: EdgeInsets.only(right: 8),
                                            child: Icon(Icons.stadium_rounded,
                                                color: AppTheme.textMuted,
                                                size: 20),
                                          ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(f.name,
                                                style: TextStyle(
                                                    color: AppTheme.textPrimary,
                                                    fontSize: 13,
                                                    fontWeight:
                                                        FontWeight.w700)),
                                            if (f.address.isNotEmpty)
                                              Text(f.address,
                                                  style: TextStyle(
                                                      color: AppTheme.textMuted,
                                                      fontSize: 10)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(() => fieldId = v),
                        ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FieldsScreen()),
                  ).then((_) => setState(() {})),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGreen.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: AppTheme.accentGreen.withValues(alpha: 0.35)),
                    ),
                    child: Icon(
                      Icons.add_location_alt_rounded,
                      color: AppTheme.accentGreen,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── DATA E ORA ────────────────────────────────────────
          const FifaSectionHeader('Data e Ora'),
          MatchDateField(
            value: selectedDateTime,
            error: _dateError,
            onChanged: (d) => setState(() => selectedDateTime = d),
          ),

          // ── PUNTEGGIO ─────────────────────────────────────────
          const FifaSectionHeader('Punteggio Finale'),
          MatchScoreFields(
            scoreA: _scoreACtrl,
            scoreB: _scoreBCtrl,
            errorA: errorA,
            errorB: errorB,
            error: _showErrors && errorA == null && errorB == null
                ? _excessError(updated)
                : null,
            onChanged: () => setState(() {}),
          ),

          // ── SQUADRA BIANCA ────────────────────────────────────
          FifaSectionHeader('Squadra Bianca (${teamAIds.length})',
              accent: AppTheme.accentBlue),
          TeamSelector(
            players: allPlayers,
            selected: selectedA,
            accent: AppTheme.accentBlue,
            onToggle: (id, val) => setState(() {
              selectedA[id] = val;
              if (val && (selectedB[id] ?? false)) selectedB[id] = false;
            }),
          ),

          // ── SQUADRA COLORATA ──────────────────────────────────
          FifaSectionHeader('Squadra Colorata (${teamBIds.length})',
              accent: AppTheme.accentOrange),
          TeamSelector(
            players: allPlayers,
            selected: selectedB,
            accent: AppTheme.accentOrange,
            onToggle: (id, val) => setState(() {
              selectedB[id] = val;
              if (val && (selectedA[id] ?? false)) selectedA[id] = false;
            }),
          ),

          // ── PREMI ─────────────────────────────────────────────
          const FifaSectionHeader('Premi Partita'),
          FifaCard(
            child: participatingPlayers.isEmpty
                ? Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Seleziona i giocatori prima di assegnare i premi',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                  )
                : Column(
                    children: [
                      AwardDropdown(
                        emoji: '👑',
                        label: 'MVP DELLA PARTITA',
                        accentColor: AppTheme.accentGold,
                        players: participatingPlayers,
                        selectedId: mvpPlayerId,
                        former: formerMvp,
                        onChanged: (id) => setState(() => mvpPlayerId = id),
                      ),
                      const FifaDivider(),
                      AwardDropdown(
                        emoji: '🔥',
                        label: 'GIOCATORE PIÙ COMBATTIVO',
                        accentColor: AppTheme.accentOrange,
                        players: participatingPlayers,
                        selectedId: hustlePlayerId,
                        former: formerHustle,
                        onChanged: (id) => setState(() => hustlePlayerId = id),
                      ),
                      const FifaDivider(),
                      AwardDropdown(
                        emoji: '⚽',
                        label: 'BEST GOAL',
                        accentColor: AppTheme.accentGreen,
                        players: participatingPlayers,
                        selectedId: bestGoalPlayerId,
                        former: formerBestGoal,
                        onChanged: (id) =>
                            setState(() => bestGoalPlayerId = id),
                      ),
                    ],
                  ),
          ),

          const SizedBox(height: 16),
        ],
      ),

      // ── Bottone salva ─────────────────────────────────────────
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          border: Border(
            top: BorderSide(
              color: canSave
                  ? AppTheme.accentGold.withValues(alpha: 0.3)
                  : AppTheme.border,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Bottone salva e rivota
            ElevatedButton(
              onPressed:
                  canSave ? () => _save(data, updated, revote: true) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    canSave ? AppTheme.accentGold : AppTheme.border,
                foregroundColor: canSave ? Colors.black : AppTheme.textMuted,
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.how_to_vote_rounded, size: 18),
                  SizedBox(width: 8),
                  Flexible(
                      child: Text('SALVA E RIVOTA GIOCATORI',
                          textAlign: TextAlign.center)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Bottone salva senza revotare
            OutlinedButton(
              onPressed:
                  canSave ? () => _save(data, updated, revote: false) : null,
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    canSave ? AppTheme.textPrimary : AppTheme.textMuted,
                side: BorderSide(
                  color: canSave ? AppTheme.border : AppTheme.border,
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.save_rounded, size: 18),
                  SizedBox(width: 8),
                  Flexible(
                      child: Text('SALVA SENZA REVOTARE',
                          textAlign: TextAlign.center)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
