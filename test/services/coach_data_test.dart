import 'dart:convert';

import 'package:calcetto_tracker/features/trainings/domain/entities/training.dart';
import 'package:calcetto_tracker/models/match_model.dart';
import 'package:calcetto_tracker/models/player_model.dart';
import 'package:calcetto_tracker/services/annual_goals.dart';
import 'package:calcetto_tracker/services/coach_data.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 12, 24);

PlayerModel _player(String id, String name, {String role = 'C'}) =>
    PlayerModel(id: id, name: name, role: role, icon: 'person');

final _players = [
  _player('a', 'Ada', role: 'A'),
  _player('b', 'Bo', role: 'P'),
  _player('c', 'Cleo', role: 'jolly'),
  _player('z', 'Zoe'),
];

MatchModel _match(
  DateTime date, {
  int scoreA = 3,
  int scoreB = 1,
  Map<String, double> votes = const {},
  Map<String, int> goals = const {},
  Map<String, String> comments = const {},
  String mvp = '',
}) =>
    MatchModel(
      id: date.toIso8601String(),
      date: date,
      teamA: ['a', 'b'],
      teamB: ['c'],
      scoreA: scoreA,
      scoreB: scoreB,
      votes: votes,
      goals: goals,
      comments: comments,
      fieldLocation: 'f1',
      mvp: mvp,
      hustlePlayer: '',
      bestGoalPlayer: '',
    );

Map<String, dynamic> _data({
  List<MatchModel> matches = const [],
  List<Training>? trainings = const [],
  Map<AnnualGoalKind, int> targets = const {},
  bool main = true,
}) {
  final data = buildCoachData(
    players: _players,
    // Come DataService: dalla più recente.
    matches: [...matches]..sort((a, b) => b.date.compareTo(a.date)),
    trainings: trainings,
    goalTargets: targets,
    today: _today,
    mainPlayer: main ? _players.first : null,
    nameOf: (id) =>
        _players.where((p) => p.id == id).firstOrNull?.name ??
        (id.isEmpty ? '' : id),
    fieldNameOf: (_) => 'Arena',
  );
  // Quello che parte davvero: deve essere JSON valido.
  return jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
}

void main() {
  group('utente', () {
    final matches = [
      _match(DateTime(2025, 5, 1), votes: {'a': 5}),
      _match(DateTime(2026, 1, 10),
          votes: {'a': 7, 'b': 6}, goals: {'a': 2}, mvp: 'a'),
      _match(DateTime(2026, 1, 20), scoreA: 0, votes: {'a': 6}),
      _match(DateTime(2026, 3, 5), scoreA: 0),
    ];

    test("l'anno in corso è già calcolato e non mescola gli altri anni", () {
      final user = _data(matches: matches)['utente'] as Map;
      expect(user['nome'], 'Ada');
      final year = user['anno_in_corso'] as Map;
      expect(year['anno'], 2026);
      expect(year['partite'], 3);
      expect(year['vittorie'], 1);
      expect(year['sconfitte'], 2);
      expect(year['voto_medio'], 6.5);
      expect(year['gol'], 2);
      expect(year['premi_mvp'], 1);
      expect((user['anni_precedenti'] as List).single['anno'], 2025);
    });

    test('mesi, ultime partite e serie in corso', () {
      final user = _data(matches: matches)['utente'] as Map;
      expect(user['per_mese']['2026-01'],
          {'partite': 2, 'vittorie': 1, 'gol': 2, 'voto_medio': 6.5});
      // Mese senza voti: manca il dato, non uno zero.
      expect(
          user['per_mese']['2026-03'], {'partite': 1, 'vittorie': 0, 'gol': 0});
      expect(user['ultime_partite'][0],
          {'data': '2026-03-05', 'esito': 'sconfitta', 'gol': 0});
      expect(user['ultime_partite'][2]['voto'], 7);
      expect(user['serie_in_corso'], '2 sconfitte di fila');
    });

    test('obiettivi con lo stesso stato mostrato in home', () {
      final goals = _data(matches: matches, targets: {
        AnnualGoalKind.matches: 2,
        AnnualGoalKind.wins: 10,
      })['utente']['obiettivi_2026'] as List;
      expect(goals, hasLength(2));
      expect(goals[0]['obiettivo'], 'Partite');
      expect(goals[0]['fatto'], 3);
      expect(goals[0]['traguardo'], 2);
      expect(goals[0]['stato'], startsWith('Raggiunto'));
      expect(goals[1]['stato'], contains('9'));
    });

    test('nessuna partita, nessun obiettivo: niente numeri inventati', () {
      final user = _data()['utente'] as Map;
      expect(user['anno_in_corso'], {'anno': 2026, 'partite': 0});
      expect(user.containsKey('serie_in_corso'), isFalse);
      expect(user['obiettivi_2026'], 'nessuno impostato');
    });

    test('senza giocatore principale la scheda non c\'è', () {
      expect(
          _data(matches: matches, main: false).containsKey('utente'), isFalse);
    });
  });

  group('giocatori e partite', () {
    final data = _data(matches: [
      _match(DateTime(2026, 1, 10),
          votes: {'a': 7}, goals: {'a': 1, 'c': 1}, mvp: 'a'),
    ]);

    test('chi non ha mai giocato resta solo come nome', () {
      expect((data['giocatori'] as List).map((p) => p['nome']),
          ['Ada', 'Bo', 'Cleo']);
      expect(data['mai_in_campo'], ['Zoe']);
    });

    test('ruoli per esteso, quelli liberi restano come sono', () {
      expect((data['giocatori'] as List).map((p) => p['ruolo']),
          ['Attaccante', 'Portiere', 'jolly']);
    });

    test('risultato con i nomi delle squadre e gol senza autore', () {
      final match = (data['partite'] as List).single as Map;
      expect(match['risultato'], 'Bianchi 3 - Colorati 1');
      expect(match['gol'], {'Ada': 1, 'Cleo': 1});
      expect(match['gol_senza_autore'], 2);
      expect(match['campo'], 'Arena');
      expect(match.containsKey('Combattivo'), isFalse);
      expect(data['riepilogo']['gol_totali'], 4);
      expect(data['riepilogo']['gol_con_autore'], 2);
    });

    test('chi non è stato votato non ha un voto', () {
      expect((data['giocatori'] as List)[1].containsKey('voto_medio'), isFalse);
    });
  });

  test('commenti: i miei tutti, gli altri dalle 20 partite più recenti', () {
    final matches = [
      for (var i = 1; i <= 25; i++)
        _match(DateTime(2026, 1, i), comments: {'a': 'io $i', 'b': 'bo $i'}),
      _match(DateTime(2026, 2, 1), comments: {'b': '  '}),
    ];
    final sent = _data(matches: matches)['partite'] as List;
    expect(sent.first.containsKey('commenti'), isFalse);
    expect(sent[1]['commenti'], {'Ada': 'io 25', 'Bo': 'bo 25'});
    expect(sent[20]['commenti'], {'Ada': 'io 6', 'Bo': 'bo 6'});
    expect(sent[21]['commenti'], {'Ada': 'io 5'});
    expect(sent.last['commenti'], {'Ada': 'io 1'});
  });

  group('allenamenti', () {
    Training run(DateTime date, {double km = 5, int seconds = 1500}) =>
        Training(
          id: '$date',
          date: date,
          type: TrainingType.running,
          distanceKm: km,
          runSeconds: seconds,
          details: const RunDetails(
              effort: 6, avgHeartRate: 150, surface: RunSurface.trail),
        );

    test('riepilogo e ultime uscite, con i formati dell\'app', () {
      final trainings = _data(trainings: [
        run(DateTime(2026, 12, 20)),
        Training(
          id: 't',
          date: DateTime(2026, 12, 22),
          type: TrainingType.technical,
          durationMinutes: 40,
          categories: const {TechnicalCategory.shots},
          notes: 'Punizioni',
        ),
        run(DateTime(2025, 6, 1), km: 8, seconds: 2880),
      ])['allenamenti'] as Map;
      expect(trainings['totale'], 3);
      expect(trainings['quest_anno'], 2);
      expect(trainings['km_corsi_quest_anno'], 5);
      expect(trainings['corsa_piu_lunga_km'], 8);
      expect(trainings['miglior_passo'], '5:00');
      final latest = trainings['ultimi'] as List;
      expect(latest[0], {
        'data': '2026-12-22',
        'tipo': 'Tecnico',
        'durata_minuti': 40,
        'categorie': ['Tiri'],
        'note': 'Punizioni',
      });
      expect(latest[1]['passo'], '5:00');
      expect(latest[1]['battito_medio'], 150);
      expect(latest[1]['percorso'], 'Sterrato');
    });

    test('al massimo 15 uscite, le più recenti', () {
      final latest = _data(trainings: [
        for (var i = 1; i <= 20; i++) run(DateTime(2026, 11, i)),
      ])['allenamenti']['ultimi'] as List;
      expect(latest, hasLength(15));
      expect(latest.first['data'], '2026-11-20');
    });

    test('nessun allenamento e lettura fallita sono due cose diverse', () {
      expect(_data()['allenamenti'], 'nessuno registrato');
      expect(_data(trainings: null)['allenamenti'], 'dati non disponibili');
    });
  });
}
