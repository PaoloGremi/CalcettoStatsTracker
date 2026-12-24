import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/services/match_news.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Il protagonista è l'ultimo dei 30 registrati: prima ne partivano solo 12.
  final players = [
    for (var i = 1; i <= 30; i++)
      PlayerModel(id: 'p$i', name: 'Nome$i', role: 'C', icon: 'person'),
  ];
  MatchModel match(int day) => MatchModel(
        id: 'm$day',
        date: DateTime(2026, 11, day),
        teamA: ['p30', 'p2'],
        teamB: ['p3'],
        scoreA: 4,
        scoreB: 1,
        goals: {'p30': 2, 'p3': 0},
        votes: {'p30': 8, 'p2': 6},
        comments: {'p2': 'commento privato'},
        fieldLocation: 'f',
        mvp: 'p30',
        hustlePlayer: '',
      );

  String? prompt(List<MatchModel> matches) => buildNewsPrompt(
        players: players,
        matches: matches,
        today: DateTime(2026, 12, 24),
        nameOf: (id) => id.replaceFirst('p', 'Nome'),
      );

  test('parla dei protagonisti, ovunque siano nell\'elenco', () {
    final text = prompt([for (var d = 1; d <= 7; d++) match(d)])!;
    expect(text, contains('- Gol: Nome30 14\n'));
    expect(text, contains('Voto medio: Nome30 8.0, Nome2 6.0'));
    // Chi non ha mai giocato non è una notizia.
    expect(text, isNot(contains('Nome12')));
  });

  test('ultime cinque partite, dalla più recente', () {
    final text = prompt([for (var d = 1; d <= 7; d++) match(d)])!;
    expect(
        text,
        contains('- 2026-11-07: Bianchi (Nome30, Nome2) 4-1 Colorati (Nome3); '
            'gol registrati: Nome30 2; MVP: Nome30\n- 2026-11-06'));
    expect(text, contains('2026-11-03'));
    expect(text, isNot(contains('2026-11-02')));
  });

  test('i commenti non partono e senza partite non si chiede niente', () {
    expect(prompt([match(1)]), isNot(contains('commento privato')));
    expect(prompt([]), isNull);
  });

  group('parseNews', () {
    test('separati da |, a capo o numerati', () {
      expect(parseNews('Uno | Due|Tre |'), ['Uno', 'Due', 'Tre']);
      expect(
          parseNews('1. Uno\n2) **Due**\n- "Tre"\n\n'), ['Uno', 'Due', 'Tre']);
    });

    test('i numeri del titolo restano, i doppioni no', () {
      expect(parseNews('10 gol per Ada | 4-1 ai Colorati | 10 GOL PER ADA'),
          ['10 gol per Ada', '4-1 ai Colorati']);
      expect(parseNews(''), isEmpty);
    });
  });
}
