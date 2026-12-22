import 'package:flutter/material.dart';

import '../services/annual_goals.dart';
import '../theme/app_theme.dart';

IconData annualGoalIcon(AnnualGoalKind kind) => switch (kind) {
      AnnualGoalKind.matches => Icons.sports_soccer_rounded,
      AnnualGoalKind.wins => Icons.emoji_events_rounded,
      AnnualGoalKind.goals => Icons.sports_score_rounded,
      AnnualGoalKind.mvp => Icons.workspace_premium_rounded,
      AnnualGoalKind.trainings => Icons.directions_run_rounded,
    };

Color annualGoalColor(AnnualGoalKind kind) => switch (kind) {
      AnnualGoalKind.matches => AppTheme.accentBlue,
      AnnualGoalKind.wins => AppTheme.accentGold,
      AnnualGoalKind.goals => AppTheme.accentGreen,
      AnnualGoalKind.mvp => AppTheme.accentOrange,
      AnnualGoalKind.trainings => AppTheme.accentCyan,
    };

/// Sezione obiettivi della home. Mostra, in ordine di precedenza: gli
/// obiettivi di quest'anno; il riepilogo dell'anno chiuso, se quest'anno non
/// ne ha ancora; l'invito a sceglierne.
class AnnualGoalsCard extends StatelessWidget {
  const AnnualGoalsCard({
    super.key,
    required this.current,
    required this.previous,
    required this.onSetGoals,
  });

  final AnnualGoals current, previous;
  final VoidCallback onSetGoals;

  @override
  Widget build(BuildContext context) {
    if (current.goals.isNotEmpty) return _InProgress(current);
    if (previous.goals.isNotEmpty) {
      return _Recap(previous, nextYear: current.year, onSetGoals: onSetGoals);
    }
    return _Invite(year: current.year, onTap: onSetGoals);
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => FifaLabel(text, fontSize: 10);
}

class _InProgress extends StatelessWidget {
  const _InProgress(this.data);
  final AnnualGoals data;

  @override
  Widget build(BuildContext context) {
    final nearest = data.nearest;
    final headline = data.allReached
        ? 'Tutti raggiunti. Che annata!'
        : nearest == null
            ? null
            : 'Il più vicino: ${nearest.kind.label}, '
                '${nearest.remaining == 1 ? 'ne manca 1' : 'ne mancano ${nearest.remaining}'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Title('Obiettivi ${data.year}'),
        if (headline != null) ...[
          const SizedBox(height: 4),
          Text(
            headline,
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
        const SizedBox(height: 10),
        for (final g in data.goals) _GoalRow(g),
      ],
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow(this.goal);
  final AnnualGoal goal;

  @override
  Widget build(BuildContext context) {
    final color = annualGoalColor(goal.kind);
    final done = goal.isReached;
    return Semantics(
      label: '${goal.kind.label}: ${goal.current} di ${goal.target}. '
          '${goal.status}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(annualGoalIcon(goal.kind), color: color, size: 14),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    goal.kind.label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                Text(
                  '${done ? '✓ ' : ''}${goal.current}/${goal.target}',
                  style: TextStyle(
                    color: done ? AppTheme.accentGreen : AppTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            _PaceBar(goal: goal, color: done ? AppTheme.accentGreen : color),
            const SizedBox(height: 4),
            Text(
              goal.status,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra con una tacca dove si dovrebbe essere oggi a ritmo costante.
class _PaceBar extends StatelessWidget {
  const _PaceBar({required this.goal, required this.color});
  final AnnualGoal goal;
  final Color color;

  static const double _height = 6, _tick = 12;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: _tick,
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            alignment: Alignment.centerLeft,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: goal.fraction,
                  minHeight: _height,
                  backgroundColor: color.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
              if (!goal.isReached)
                Positioned(
                  key: const ValueKey('goal_pace_tick'),
                  left: (box.maxWidth * goal.paceFraction - 1)
                      .clamp(0.0, box.maxWidth - 2),
                  child: Container(
                      width: 2, height: _tick, color: AppTheme.textPrimary),
                ),
            ],
          ),
        ),
      );
}

/// Riepilogo dell'anno chiuso, finché non si scelgono i nuovi obiettivi.
class _Recap extends StatelessWidget {
  const _Recap(this.data, {required this.nextYear, required this.onSetGoals});
  final AnnualGoals data;
  final int nextYear;
  final VoidCallback onSetGoals;

  @override
  Widget build(BuildContext context) {
    final reached = data.reachedCount, total = data.goals.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Title('Il tuo ${data.year}'),
        const SizedBox(height: 4),
        Text(
          total == 1
              ? (reached == 1 ? 'Obiettivo raggiunto' : 'Com\'è andata')
              : reached == 0
                  ? 'Com\'è andata'
                  : reached == 1
                      ? '1 obiettivo su $total raggiunto'
                      : '$reached obiettivi su $total raggiunti',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        for (final g in data.goals)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(annualGoalIcon(g.kind),
                    color: annualGoalColor(g.kind), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(g.kind.label,
                      style:
                          TextStyle(color: AppTheme.textPrimary, fontSize: 13)),
                ),
                Text(
                  '${g.isReached ? '✓ ' : ''}${g.current}/${g.target}',
                  style: TextStyle(
                    color: g.isReached
                        ? AppTheme.accentGreen
                        : AppTheme.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onSetGoals,
            child: Text('SCEGLI GLI OBIETTIVI $nextYear',
                textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}

class _Invite extends StatelessWidget {
  const _Invite({required this.year, required this.onTap});
  final int year;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppTheme.accentGreen.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.accentGreen.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.flag_rounded, color: AppTheme.accentGreen, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Datti un obiettivo per il $year',
                          style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('Partite, vittorie, gol, MVP o allenamenti',
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary, size: 20),
              ],
            ),
          ),
        ),
      );
}
