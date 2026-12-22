import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/match_model.dart';
import '../screens/settings_screen.dart' show AppSettings;
import '../services/annual_goals.dart';
import '../services/data_service.dart';
import '../theme/app_theme.dart';
import 'annual_goals_card.dart' show annualGoalColor, annualGoalIcon;

/// Dopo il salvataggio di una partita mostra gli obiettivi avanzati. Il
/// "prima" è l'archivio senza quella partita, oppure con [previous] al suo
/// posto se è stata solo modificata.
///
/// Riceve il [navigator] e non un context: la schermata che ha salvato di
/// solito si è già chiusa. È un extra: se le preferenze non si leggono non
/// mostra nulla, la partita è comunque salvata.
Future<void> announceMatchGoals(
  NavigatorState navigator,
  DataService data, {
  required String matchId,
  MatchModel? previous,
  DateTime? today,
}) async {
  final year = (today ?? DateTime.now()).year;
  final String? playerId;
  final Map<AnnualGoalKind, int> targets;
  try {
    playerId = (await AppSettings.load()).mainPlayerId;
    targets = await AnnualGoalTargets.load(year);
  } catch (_) {
    return;
  }
  if (playerId == null || playerId.isEmpty || !navigator.mounted) return;

  Map<AnnualGoalKind, int> totals(List<MatchModel> matches) =>
      AnnualGoals.totals(
          playerId: playerId!,
          matches: matches,
          trainingDates: const [],
          year: year);
  final after = data.getAllMatches();
  final before = [
    ...after.where((m) => m.id != matchId),
    if (previous != null) previous,
  ];
  showGoalSteps(
    navigator,
    AnnualGoals.steps(
        before: totals(before), after: totals(after), targets: targets),
  );
}

/// Un messaggio in basso per i passi normali, una piccola festa se è stata
/// superata una tappa.
void showGoalSteps(NavigatorState navigator, List<GoalStep> steps) {
  if (steps.isEmpty || !navigator.mounted) return;
  if (steps.any((s) => s.milestone != null)) {
    HapticFeedback.mediumImpact();
    showDialog<void>(
      context: navigator.context,
      builder: (_) => GoalCelebration(steps: steps),
    );
    return;
  }
  ScaffoldMessenger.maybeOf(navigator.context)?.showSnackBar(
    SnackBar(
      backgroundColor: AppTheme.accentGreen,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      content: Text(
        steps.map((s) => s.text).join('\n'),
        style:
            const TextStyle(color: Colors.black, fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class GoalCelebration extends StatefulWidget {
  const GoalCelebration({super.key, required this.steps});

  final List<GoalStep> steps;

  @override
  State<GoalCelebration> createState() => _GoalCelebrationState();
}

class _GoalCelebrationState extends State<GoalCelebration>
    with SingleTickerProviderStateMixin {
  late final _confetti = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Con "Riduci movimento" attivo la festa resta senza coriandoli.
    if (!MediaQuery.disableAnimationsOf(context) && _confetti.value == 0) {
      _confetti.forward();
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Prima le tappe, dalla più alta: la prima dà il titolo.
    final steps = [...widget.steps]
      ..sort((a, b) => (b.milestone ?? 0).compareTo(a.milestone ?? 0));
    final top = steps.first;
    final color = annualGoalColor(top.kind);
    final title = switch (top.milestone) {
      100 => 'Obiettivo raggiunto!',
      75 => 'Tre quarti fatti!',
      50 => 'Metà strada!',
      _ => 'Primo quarto fatto!',
    };
    return Dialog(
      backgroundColor: AppTheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.5)),
      ),
      child: CustomPaint(
        foregroundPainter: _ConfettiPainter(_confetti),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(annualGoalIcon(top.kind), color: color, size: 56),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              for (final s in steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    s.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: s.milestone != null
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                      fontSize: 14,
                      fontWeight: s.milestone != null
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('AVANTI COSÌ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.progress)
      : _isLight = AppTheme.isLight,
        super(repaint: progress);

  final Animation<double> progress;
  final bool _isLight;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t == 0 || t == 1) return;
    final random = math.Random(7); // stessa pioggia a ogni fotogramma
    final colors = [
      AppTheme.accentGreen,
      AppTheme.accentGold,
      AppTheme.accentBlue,
      AppTheme.accentOrange,
    ];
    final paint = Paint();
    for (var i = 0; i < 40; i++) {
      final x = random.nextDouble() * size.width;
      final start = -random.nextDouble() * size.height * 0.6;
      final speed = size.height * (1.1 + random.nextDouble() * 0.7);
      final spin = random.nextDouble() * math.pi * 6;
      paint.color = colors[i % colors.length].withValues(alpha: 1 - t);
      canvas
        ..save()
        ..translate(x, start + speed * t)
        ..rotate(spin * t)
        ..drawRect(const Rect.fromLTWH(-3, -5, 6, 10), paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.progress != progress || old._isLight != _isLight;
}
