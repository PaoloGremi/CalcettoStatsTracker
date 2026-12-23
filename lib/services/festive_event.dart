import '../core/util/seasonal_theme.dart';
import '../models/match_model.dart';
import '../models/player_model.dart';

/// Cosa si festeggia oggi: la decorazione da mostrare e, per le ricorrenze
/// personali, il testo per la home.
class FestiveEvent {
  const FestiveEvent(this.theme, {this.title, this.subtitle});

  static const none = FestiveEvent(SeasonalTheme.none);

  final SeasonalTheme theme;
  final String? title, subtitle;
}

/// Vince la ricorrenza più personale: compleanno, poi anniversario della
/// prima partita, poi le festività di [resolveSeasonalTheme].
///
/// [player] è il giocatore principale; senza di lui l'anniversario non c'è.
FestiveEvent resolveFestiveEvent({
  DateTime? now,
  DateTime? birthDate,
  PlayerModel? player,
  List<MatchModel> matches = const [],
}) {
  final today = now ?? DateTime.now();

  if (birthDate != null) {
    final age = _yearsToday(birthDate, today);
    if (age != null) {
      final name = player?.name.trim() ?? '';
      return FestiveEvent(
        SeasonalTheme.birthday,
        title: name.isEmpty ? 'Buon compleanno!' : 'Buon compleanno, $name!',
        subtitle: 'Oggi sono $age',
      );
    }
  }

  if (player != null) {
    final played = [
      for (final m in matches)
        if (!m.date.isAfter(today) &&
            (m.teamA.contains(player.id) || m.teamB.contains(player.id)))
          m.date,
    ];
    if (played.isNotEmpty) {
      final first = played.reduce((a, b) => a.isBefore(b) ? a : b);
      final years = _yearsToday(first, today);
      if (years != null) {
        return FestiveEvent(
          SeasonalTheme.anniversary,
          title: '${years == 1 ? 'Un anno' : '$years anni'} '
              'dalla tua prima partita',
          subtitle: played.length == 1
              ? '1 partita giocata finora'
              : '${played.length} partite giocate finora',
        );
      }
    }
  }

  return FestiveEvent(resolveSeasonalTheme(today));
}

/// Anni compiuti proprio oggi da [date]; null se oggi non ricorre. Il 29
/// febbraio, negli anni non bisestili, ricorre il 28.
int? _yearsToday(DateTime date, DateTime today) {
  final years = today.year - date.year;
  if (years < 1) return null;
  final leapYear = DateTime(today.year, 2, 29).month == 2;
  final day = date.month == 2 && date.day == 29 && !leapYear ? 28 : date.day;
  return today.month == date.month && today.day == day ? years : null;
}
