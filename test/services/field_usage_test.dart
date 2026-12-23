import 'package:calcetto_tracker/models/field_model.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/services/field_usage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MatchModel match(String field, DateTime date, int a, int b,
          {List<String> teamA = const ['me'],
          List<String> teamB = const ['x']}) =>
      MatchModel(
        id: '$field$date',
        date: date,
        teamA: teamA,
        teamB: teamB,
        scoreA: a,
        scoreB: b,
        fieldLocation: field,
        mvp: '',
        hustlePlayer: '',
      );
  FieldModel field(String id, String name, [String address = '']) =>
      FieldModel(id: id, name: name, address: address);

  final matches = [
    match('f1', DateTime(2026, 3, 1), 3, 1),
    match('f1', DateTime(2026, 5, 1), 2, 2),
    match('f1', DateTime(2026, 4, 1), 5, 0,
        teamA: const ['x'], teamB: const ['me']),
    match('f1', DateTime(2025, 4, 1), 1, 0, teamA: const ['y']),
    match('f2', DateTime(2026, 1, 1), 1, 0),
  ];

  test('conta le partite, l\'ultima data e il bilancio del giocatore', () {
    final u = FieldUsage.byField(matches, mainPlayerId: 'me')['f1']!;
    expect(u.matches, 4);
    expect(u.lastDate, DateTime(2026, 5, 1));
    expect((u.wins, u.draws, u.losses), (1, 1, 1));
  });

  test('senza giocatore principale non c\'è bilancio', () {
    final u = FieldUsage.byField(matches)['f1']!;
    expect(u.matches, 4);
    expect(u.hasRecord, isFalse);
  });

  test('ordina dal più usato, poi in ordine alfabetico', () {
    final sorted = FieldUsage.sortByUse([
      field('f4', 'zeta'),
      field('f2', 'Due'),
      field('f3', 'Alfa'),
      field('f1', 'Uno'),
    ], FieldUsage.byField(matches));
    expect(sorted.map((f) => f.id), ['f1', 'f2', 'f3', 'f4']);
  });

  test('cerca nel nome e nell\'indirizzo', () {
    final fields = [field('a', 'Centrale', 'Via Roma'), field('b', 'Oratorio')];
    expect(FieldUsage.search(fields, ' ROMA ').single.id, 'a');
    expect(FieldUsage.search(fields, 'orat').single.id, 'b');
    expect(FieldUsage.search(fields, ''), hasLength(2));
  });
}
