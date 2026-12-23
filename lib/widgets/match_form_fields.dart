import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/util/date_formatters.dart';
import '../core/util/player_lookup.dart';
import '../models/player_model.dart';
import '../theme/app_theme.dart';
import 'fifa_card.dart';
import 'player_avatar.dart';

/// Campi comuni a "Nuova partita" e "Modifica partita".

/// Errore sotto un campo; non occupa spazio se [text] è null.
class FieldError extends StatelessWidget {
  const FieldError(this.text, {super.key});

  final String? text;

  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(text!,
                style: TextStyle(
                    color: AppTheme.accentRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ),
        );
}

/// Data e ora della partita. Il calendario si ferma a oggi.
class MatchDateField extends StatelessWidget {
  const MatchDateField({
    super.key,
    required this.value,
    required this.error,
    required this.onChanged,
  });

  final DateTime? value;
  final String? error;
  final ValueChanged<DateTime> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final start = value == null || value!.isAfter(now) ? now : value!;
    final first = DateTime(2020);
    final date = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: start.isBefore(first) ? start : first,
      lastDate: now,
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(value ?? now));
    if (time == null || !context.mounted) return;
    onChanged(
        DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) => FifaCard(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _pick(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.calendar_today_rounded,
                      color: error == null
                          ? AppTheme.accentGreen
                          : AppTheme.accentRed,
                      size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      value == null
                          ? 'Seleziona data e ora'
                          : formatFullDateTime(value!),
                      style: TextStyle(
                        color: value == null
                            ? AppTheme.textMuted
                            : AppTheme.textPrimary,
                        fontSize: 13,
                        fontWeight:
                            value == null ? FontWeight.normal : FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: AppTheme.textMuted, size: 18),
                ],
              ),
              FieldError(error),
            ],
          ),
        ),
      );
}

/// Risultato: un punteggio per squadra, solo cifre. Vuoto non vale zero.
class MatchScoreFields extends StatelessWidget {
  const MatchScoreFields({
    super.key,
    required this.scoreA,
    required this.scoreB,
    required this.onChanged,
    this.errorA,
    this.errorB,
    this.error,
  });

  final TextEditingController scoreA, scoreB;
  final VoidCallback onChanged;
  final String? errorA, errorB;

  /// Errore che riguarda il risultato nel suo insieme.
  final String? error;

  @override
  Widget build(BuildContext context) => FifaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _input('score_a_field', 'BIANCHI', scoreA, errorA)),
                Container(
                  width: 1,
                  height: 50,
                  color: AppTheme.border,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                ),
                Expanded(
                    child: _input('score_b_field', 'COLORATI', scoreB, errorB)),
              ],
            ),
            FieldError(error),
          ],
        ),
      );

  Widget _input(String key, String label, TextEditingController controller,
          String? error) =>
      Column(
        children: [
          FifaLabel(label, color: AppTheme.textSecondary),
          const SizedBox(height: 8),
          TextField(
            key: Key(key),
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 28,
                fontWeight: FontWeight.w900),
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              // Non "0": sembrerebbe già scritto.
              hintText: '–',
              hintStyle: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 28,
                  fontWeight: FontWeight.w900),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          FieldError(error),
        ],
      );
}

/// Assegna un premio della partita a uno dei [players].
class AwardDropdown extends StatelessWidget {
  const AwardDropdown({
    super.key,
    required this.emoji,
    required this.label,
    required this.accentColor,
    required this.players,
    required this.selectedId,
    required this.onChanged,
    this.former = '',
  });

  final String emoji;
  final String label;
  final Color accentColor;
  final List<PlayerModel> players;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  /// Premio già salvato per chi non è in rosa (un nome scritto a mano, o un
  /// giocatore tolto): resta tra le scelte, così non si perde salvando.
  final String former;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppTheme.textMuted, fontSize: 13);
    final nameStyle = TextStyle(
        color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.w700);
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: selectedId,
            isExpanded: true,
            dropdownColor: AppTheme.surfaceAlt,
            decoration: InputDecoration(
              labelText: label,
              labelStyle: TextStyle(
                color: accentColor.withValues(alpha: 0.7),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            hint: Text('— Nessuno —', style: muted),
            items: [
              DropdownMenuItem<String>(
                value: null,
                child: Text('— Nessuno —', style: muted),
              ),
              if (former.isNotEmpty && !players.any((p) => p.id == former))
                DropdownMenuItem<String>(
                  value: former,
                  child: Text('${resolvePlayerName(former)} (non in rosa)',
                      overflow: TextOverflow.ellipsis, style: nameStyle),
                ),
              for (final p in players)
                DropdownMenuItem<String>(
                  value: p.id,
                  child: Row(
                    children: [
                      PlayerAvatar(
                          name: p.name,
                          icon: p.icon,
                          imagePath: p.imagePath,
                          radius: 12),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(p.name,
                            overflow: TextOverflow.ellipsis, style: nameStyle),
                      ),
                    ],
                  ),
                ),
            ],
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
