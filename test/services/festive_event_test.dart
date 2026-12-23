import 'package:calcetto_tracker/core/util/seasonal_theme.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/services/festive_event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final paolo = PlayerModel(id: 'me', name: 'Paolo', role: 'A', icon: 'star');

  MatchModel match(DateTime date, {String player = 'me', bool inB = false}) =>
      MatchModel(
        id: '$date',
        date: date,
        teamA: [inB ? 'x' : player],
        teamB: [inB ? player : 'y'],
        scoreA: 0,
        scoreB: 0,
        fieldLocation: '',
        mvp: '',
        hustlePlayer: '',
      );

  group('compleanno', () {
    final birth = DateTime(1991, 12, 10);

    test('vince sulla stagione solo quel giorno, con nome ed età', () {
      final e = resolveFestiveEvent(
          now: DateTime(2026, 12, 10, 22), birthDate: birth, player: paolo);
      expect(e.theme, SeasonalTheme.birthday);
      expect(e.title, 'Buon compleanno, Paolo!');
      expect(e.subtitle, 'Oggi sono 35');

      final next =
          resolveFestiveEvent(now: DateTime(2026, 12, 11), birthDate: birth);
      expect(next.theme, SeasonalTheme.christmas);
      expect(next.title, isNull);
    });

    test('senza giocatore principale resta l\'augurio', () {
      final e =
          resolveFestiveEvent(now: DateTime(2026, 12, 10), birthDate: birth);
      expect(e.title, 'Buon compleanno!');
    });

    test('il 29 febbraio si festeggia il 28 negli anni non bisestili', () {
      SeasonalTheme on(DateTime now) =>
          resolveFestiveEvent(now: now, birthDate: DateTime(1992, 2, 29)).theme;
      expect(on(DateTime(2026, 2, 28)), SeasonalTheme.birthday);
      expect(on(DateTime(2026, 3, 1)), SeasonalTheme.none);
      expect(on(DateTime(2028, 2, 28)), isNot(SeasonalTheme.birthday));
      expect(on(DateTime(2028, 2, 29)), SeasonalTheme.birthday);
    });
  });

  group('anniversario della prima partita', () {
    final matches = [
      match(DateTime(2025, 1, 10, 21)),
      match(DateTime(2023, 5, 15, 21), inB: true),
      // Prima, ma senza il giocatore principale.
      match(DateTime(2022, 5, 14, 21), player: 'altro'),
      // Già in agenda: non è ancora stata giocata.
      match(DateTime(2027, 1, 1, 21)),
    ];
    FestiveEvent on(DateTime now, {DateTime? birthDate, bool main = true}) =>
        resolveFestiveEvent(
            now: now,
            birthDate: birthDate,
            player: main ? paolo : null,
            matches: matches);

    test('conta gli anni e le partite giocate', () {
      final e = on(DateTime(2026, 5, 15, 9));
      expect(e.theme, SeasonalTheme.anniversary);
      expect(e.title, '3 anni dalla tua prima partita');
      expect(e.subtitle, '2 partite giocate finora');
      expect(
          on(DateTime(2024, 5, 15)).title, 'Un anno dalla tua prima partita');
      expect(on(DateTime(2024, 5, 15)).subtitle, '1 partita giocata finora');
    });

    test('non c\'è il giorno stesso, né senza giocatore principale', () {
      expect(on(DateTime(2023, 5, 15, 23)).theme, SeasonalTheme.none);
      expect(on(DateTime(2026, 5, 14)).theme, SeasonalTheme.none);
      expect(on(DateTime(2026, 5, 15), main: false).theme, SeasonalTheme.none);
    });

    test('lascia il posto al compleanno', () {
      final e = on(DateTime(2026, 5, 15), birthDate: DateTime(1990, 5, 15));
      expect(e.theme, SeasonalTheme.birthday);
    });
  });

  test('negli altri giorni segue le festività', () {
    expect(resolveFestiveEvent(now: DateTime(2026, 12, 31)).theme,
        SeasonalTheme.newYear);
    expect(resolveFestiveEvent(now: DateTime(2026, 5, 15)).theme,
        SeasonalTheme.none);
  });
}
