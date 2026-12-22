import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/match_model.dart';
import '../widgets/player_avatar.dart';
import '../theme/app_theme.dart';
import '../services/data_service.dart';
import '../widgets/goal_feedback.dart';

class VoteScreen extends StatefulWidget {
  final MatchModel match;

  /// Se mostrare gli obiettivi avanzati dopo il salvataggio. Chi crea la
  /// partita lo disattiva: alla fine mostra lui un messaggio unico.
  final bool announceGoals;

  const VoteScreen({
    required this.match,
    this.announceGoals = true,
    super.key,
  });

  @override
  State<VoteScreen> createState() => _VoteScreenState();
}

class _VoteScreenState extends State<VoteScreen> {
  late final Map<String, TextEditingController> _commentControllers;
  late final Map<String, TextEditingController> _goalControllers;

  // Copie di lavoro: la partita ricevuta è la stessa istanza tenuta dal box
  // Hive, quindi modificarla in place la cambierebbe anche senza salvare e
  // impedirebbe a `updateMatch` di vedere i valori precedenti.
  late final Map<String, double> _votes;
  late final Map<String, int> _goals;
  late final Map<String, String> _comments;

  @override
  void initState() {
    super.initState();
    _votes = Map.of(widget.match.votes);
    _goals = Map.of(widget.match.goals);
    _comments = Map.of(widget.match.comments);
    final allPlayers = [...widget.match.teamA, ...widget.match.teamB];
    _commentControllers = {};
    _goalControllers = {};
    for (final id in allPlayers) {
      if (!_votes.containsKey(id)) _votes[id] = 5.0;
      if (!_goals.containsKey(id)) _goals[id] = 0;
      _commentControllers[id] =
          TextEditingController(text: _comments[id] ?? '');
      final savedGoals = _goals[id] ?? 0;
      _goalControllers[id] = TextEditingController(
        text: savedGoals > 0 ? '$savedGoals' : '',
      );
    }
  }

  @override
  void dispose() {
    for (final c in _commentControllers.values) {
      c.dispose();
    }
    for (final c in _goalControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ✅ Totale gol della partita (scoreA + scoreB)
  int get _matchTotalGoals => widget.match.scoreA + widget.match.scoreB;

  // ✅ Gol gia' assegnati ai giocatori
  int get _assignedGoals => _goals.values.fold(0, (sum, g) => sum + g);

  // ✅ Gol ancora disponibili
  int get _remainingGoals => (_matchTotalGoals - _assignedGoals).clamp(0, 99);

  Color _voteColor(double v) {
    if (v >= 8) return AppTheme.accentGreen;
    if (v >= 6.5) return AppTheme.accentGold;
    if (v >= 5) return AppTheme.accentOrange;
    return AppTheme.accentRed;
  }

  Widget _buildGoalCounter(String id) {
    final goals = _goals[id] ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🥅', style: TextStyle(fontSize: 14)),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            if (goals > 0) {
              setState(() {
                _goals[id] = goals - 1;
                final newVal = goals - 1;
                _goalControllers[id]!.text = newVal > 0 ? '$newVal' : '';
              });
            }
          },
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: goals > 0
                  ? AppTheme.accentRed.withValues(alpha: 0.15)
                  : AppTheme.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: goals > 0
                    ? AppTheme.accentRed.withValues(alpha: 0.4)
                    : AppTheme.border,
              ),
            ),
            child: Icon(Icons.remove_rounded,
                size: 16,
                color: goals > 0 ? AppTheme.accentRed : AppTheme.textMuted),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 36,
          child: TextField(
            controller: _goalControllers[id],
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: goals > 0 ? AppTheme.accentGreen : AppTheme.textMuted,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
            decoration: InputDecoration(
              hintText: '0',
              hintStyle: TextStyle(color: AppTheme.textMuted, fontSize: 18),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            onChanged: (text) {
              final val = int.tryParse(text) ?? 0;
              // ✅ non superare il totale gol della partita
              final currentOther = _assignedGoals - (_goals[id] ?? 0);
              final maxAllowed = _matchTotalGoals - currentOther;
              setState(() => _goals[id] = val.clamp(0, maxAllowed));
              // correggi il testo se il valore e' stato clampato
              final clamped = val.clamp(0, maxAllowed);
              if (clamped != val) {
                _goalControllers[id]!.text = clamped > 0 ? '$clamped' : '';
                _goalControllers[id]!.selection = TextSelection.collapsed(
                    offset: _goalControllers[id]!.text.length);
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            // ✅ blocca se non ci sono gol disponibili
            if (_remainingGoals <= 0) return;
            setState(() {
              final newVal = goals + 1;
              _goals[id] = newVal;
              _goalControllers[id]!.text = '$newVal';
            });
          },
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: _remainingGoals > 0
                  ? AppTheme.accentGreen.withValues(alpha: 0.15)
                  : AppTheme.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _remainingGoals > 0
                    ? AppTheme.accentGreen.withValues(alpha: 0.4)
                    : AppTheme.border,
              ),
            ),
            child: Icon(Icons.add_rounded,
                size: 16,
                color: _remainingGoals > 0
                    ? AppTheme.accentGreen
                    : AppTheme.textMuted),
          ),
        ),
      ],
    );
  }

  Widget _buildTeamSection(
      String teamLabel, List<String> playerIds, Color sectionAccent) {
    final data = Provider.of<DataService>(context, listen: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FifaSectionHeader(teamLabel, accent: sectionAccent),
        ...playerIds.map((id) {
          final player = data.getPlayerById(id);
          final name = player?.name ?? 'Sconosciuto';
          final voto = _votes[id]?.toDouble() ?? 5.0;
          final accent = _voteColor(voto);

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (player != null)
                        PlayerAvatar(
                            name: player.name,
                            icon: player.icon,
                            imagePath: player.imagePath,
                            radius: 20),
                      if (player == null)
                        const CircleAvatar(
                            radius: 20, child: Icon(Icons.person)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(name.toUpperCase(),
                            style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5)),
                      ),
                      _buildGoalCounter(id),
                      const SizedBox(width: 10),
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: accent.withValues(alpha: 0.45),
                              width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(voto.toStringAsFixed(1),
                                style: TextStyle(
                                    color: accent,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    height: 1)),
                            Text('VOTO',
                                style: TextStyle(
                                    color: accent.withValues(alpha: 0.6),
                                    fontSize: 8,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: accent,
                      thumbColor: accent,
                      overlayColor: accent.withValues(alpha: 0.15),
                      inactiveTrackColor: AppTheme.border,
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: voto,
                      min: 1,
                      max: 10,
                      divisions: 18,
                      label: voto.toStringAsFixed(1),
                      onChanged: (val) => setState(() => _votes[id] = val),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        FifaLabel('1', color: AppTheme.accentRed, fontSize: 9),
                        FifaLabel('5', color: AppTheme.textMuted, fontSize: 9),
                        FifaLabel('10',
                            color: AppTheme.accentGreen, fontSize: 9),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _commentControllers[id],
                    onChanged: (text) => _comments[id] = text,
                    maxLines: 2,
                    style: TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Commento opzionale...',
                      hintStyle:
                          TextStyle(color: AppTheme.textMuted, fontSize: 12),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: FifaLabel('Vota i Giocatori',
            color: AppTheme.textPrimary, fontSize: 13),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // ✅ Indicatore gol assegnati / totali
          if (_matchTotalGoals > 0) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _remainingGoals == 0
                      ? AppTheme.accentGreen.withValues(alpha: 0.4)
                      : AppTheme.accentGold.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Text('🥅', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FifaLabel('Gol assegnati',
                            color: AppTheme.textSecondary, fontSize: 9),
                        const SizedBox(height: 2),
                        Text(
                          '$_assignedGoals / $_matchTotalGoals',
                          style: TextStyle(
                            color: _remainingGoals == 0
                                ? AppTheme.accentGreen
                                : AppTheme.accentGold,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_remainingGoals > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGold.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: AppTheme.accentGold.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        '$_remainingGoals rimasti',
                        style: TextStyle(
                          color: AppTheme.accentGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color:
                                AppTheme.accentGreen.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        'Completo ✓',
                        style: TextStyle(
                          color: AppTheme.accentGreen,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          _buildTeamSection(
              'Squadra Bianca', widget.match.teamA, AppTheme.accentBlue),
          _buildTeamSection(
              'Squadra Colorata', widget.match.teamB, AppTheme.accentOrange),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          border: Border(top: BorderSide(color: AppTheme.border)),
        ),
        child: ElevatedButton(
          onPressed: () async {
            // ✅ updateMatch aggiorna anche totalGoals sui giocatori
            final dataService =
                Provider.of<DataService>(context, listen: false);
            final m = widget.match;
            await dataService.updateMatch(MatchModel(
              id: m.id,
              date: m.date,
              teamA: m.teamA,
              teamB: m.teamB,
              scoreA: m.scoreA,
              scoreB: m.scoreB,
              votes: _votes,
              comments: _comments,
              fieldLocation: m.fieldLocation,
              mvp: m.mvp,
              hustlePlayer: m.hustlePlayer,
              bestGoalPlayer: m.bestGoalPlayer,
              goals: _goals,
            ));
            if (!mounted) return;
            // ignore: use_build_context_synchronously
            final navigator = Navigator.of(context)..pop();
            if (widget.announceGoals) {
              announceMatchGoals(navigator, dataService,
                  matchId: m.id, previous: m);
            }
          },
          child: const Text('SALVA VOTI, GOL E COMMENTI'),
        ),
      ),
    );
  }
}
