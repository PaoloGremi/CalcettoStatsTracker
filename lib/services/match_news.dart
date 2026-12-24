import '../models/match_model.dart';
import '../models/player_model.dart';
import 'leaderboard.dart';

/// Istruzioni e lettura dei titoli AI nel ticker della home. Funzioni pure.

const _newsCount = 15;
const _latestMatches = 5;

/// I protagonisti arrivano dalle classifiche dell'app, calcolate su tutti i
/// giocatori: così i titoli parlano di chi conta davvero e la richiesta resta
/// corta anche con un gruppo numeroso. `null` senza partite: non ci sarebbe
/// niente di vero da raccontare.
String? buildNewsPrompt({
  required List<PlayerModel> players,
  required List<MatchModel> matches,
  required DateTime today,
  required String Function(String id) nameOf,
}) {
  if (players.isEmpty || matches.isEmpty) return null;

  String? ranking(String title, LeaderboardMetric metric,
      {LeaderboardPeriod period = LeaderboardPeriod.allTime}) {
    final board = Leaderboard.compute(
      players: players,
      matches: matches,
      metric: metric,
      period: period,
      today: today,
    );
    final top = [
      for (final e in board.entries.take(5))
        if (e.qualified && e.valueFor(metric) > 0)
          metric == LeaderboardMetric.avgVote
              ? '${e.player.name} ${e.avgVote.toStringAsFixed(1)}'
              : '${e.player.name} ${e.valueFor(metric)}',
    ];
    return top.isEmpty ? null : '- $title: ${top.join(', ')}';
  }

  String team(List<String> ids) => ids.map(nameOf).join(', ');

  String match(MatchModel m) {
    final scorers = [
      for (final e in m.goals.entries)
        if (e.value > 0) '${nameOf(e.key)} ${e.value}',
    ];
    return [
      '- ${m.date.toIso8601String().substring(0, 10)}: '
          'Bianchi (${team(m.teamA)}) ${m.scoreA}-${m.scoreB} '
          'Colorati (${team(m.teamB)})',
      if (scorers.isNotEmpty) 'gol registrati: ${scorers.join(', ')}',
      if (m.mvp.isNotEmpty) 'MVP: ${nameOf(m.mvp)}',
    ].join('; ');
  }

  const recent = LeaderboardPeriod.last10;
  final latest = [...matches]..sort((a, b) => b.date.compareTo(a.date));
  final always = [
    ranking('Gol', LeaderboardMetric.goals),
    ranking('Voto medio', LeaderboardMetric.avgVote),
    ranking('Premi MVP', LeaderboardMetric.mvp),
    ranking('Premi Combattivo', LeaderboardMetric.hustle),
    ranking('Partite giocate', LeaderboardMetric.matches),
  ].nonNulls;
  final form = [
    ranking('Gol', LeaderboardMetric.goals, period: recent),
    ranking('Voto medio', LeaderboardMetric.avgVote, period: recent),
  ].nonNulls;

  return '''
Sei il ticker di Sky Sport 24 e racconti una lega di calcetto amatoriale tra amici.
Scrivi ESATTAMENTE $_newsCount titoli brevi (max 22 parole ciascuno) in stile breaking news, in ordine sparso: 5 su risultati e partite, 5 su classifiche e forma, 5 curiosità scherzose.

REGOLE:
- Nomi e numeri SOLO dai dati qui sotto, scritti esattamente come sono.
- Le curiosità possono essere inventate, ma leggere e bonarie: niente vita privata, niente offese e nessun numero inventato.
- I gol registrati non sono tutti quelli segnati: non dedurre chi ha fatto gli altri.
- Tono giornalistico-sportivo italiano, senza emoji.

DATI (oggi è il ${today.toIso8601String().substring(0, 10)}):
Partite giocate dal gruppo: ${matches.length}

CLASSIFICHE DI SEMPRE:
${always.join('\n')}

NELLE ULTIME ${Leaderboard.lastMatchesWindow} PARTITE:
${form.isEmpty ? '- nessun dato' : form.join('\n')}

ULTIME PARTITE (dalla più recente):
${latest.take(_latestMatches).map(match).join('\n')}

Rispondi solo con i titoli separati dal carattere | su una sola riga, senza numerarli.''';
}

/// I titoli della risposta, anche se il modello va a capo o li numera.
List<String> parseNews(String raw) {
  final seen = <String>{};
  return [
    for (final part in raw.split(RegExp(r'[|\n]')))
      if (_cleanTitle(part) case final title
          when title.isNotEmpty && seen.add(title.toLowerCase()))
        title,
  ];
}

String _cleanTitle(String part) => part
    .replaceAll('**', '')
    .trim()
    .replaceFirst(RegExp(r'^(?:\d{1,2}[.)]\s+|[-•*]\s+)'), '')
    .replaceFirstMapped(RegExp(r'^"(.*)"$'), (m) => m[1]!)
    .trim();
