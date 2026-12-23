import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';

/// I file del backup, nell'ordine in cui vanno ripristinati: le partite
/// prima dei voti, il profilo dopo i giocatori.
enum BackupKind {
  players('players.csv', 'giocatore', 'giocatori', ['id', 'name', 'role']),
  fields('fields.csv', 'campo', 'campi', ['id', 'name', 'address']),
  matches('matches.csv', 'partita', 'partite',
      ['id', 'date', 'fieldLocation', 'scoreA', 'scoreB', 'teamA', 'teamB']),
  votes('votes_comments.csv', 'voto o commento', 'voti e commenti',
      ['matchId', 'matchDate', 'playerId', 'playerName', 'vote']),
  trainings('trainings.csv', 'allenamento', 'allenamenti',
      ['id', 'date', 'type', 'duration_min']),
  settings('profile_goals.csv', 'dato di profilo e obiettivi',
      'dati di profilo e obiettivi', ['key', 'value']),

  /// Solo da consultare: si ricava dagli altri e non si ripristina.
  stats('stats.csv', 'statistica', 'statistiche',
      ['playerId', 'playerName', 'role', 'gamesPlayed']);

  const BackupKind(this.fileName, this.one, this.many, this.firstColumns);

  final String fileName, one, many;

  /// Prime colonne: uguali in tutte le versioni dell'app (le altre sono state
  /// aggiunte in coda) e diverse da un file all'altro.
  final List<String> firstColumns;

  String count(int n) => n == 1 ? '1 $one' : '$n $many';

  /// Riconosce il file dall'intestazione, qualunque nome abbia.
  static BackupKind? recognise(List<String> header) {
    final cells = [for (final h in header) h.trim().toLowerCase()];
    for (final kind in values) {
      final first = kind.firstColumns;
      if (cells.length >= first.length &&
          first.indexed.every((c) => cells[c.$1] == c.$2.toLowerCase())) {
        return kind;
      }
    }
    return null;
  }
}

String encodeCsv(List<List<dynamic>> rows) =>
    const ListToCsvConverter(eol: '\n').convert(rows);

/// Legge un CSV dell'app, anche risalvato da Excel: codifica Windows, fine
/// riga `\r\n`, separatore `;`.
List<List<String>> decodeCsv(Uint8List bytes) {
  String raw;
  try {
    raw = utf8.decode(bytes);
  } on FormatException {
    raw = latin1.decode(bytes);
  }
  raw = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  // Nelle intestazioni dell'app non ci sono né virgole né punti e virgola.
  final header = raw.split('\n').first;
  final delimiter = header.contains(';') && !header.contains(',') ? ';' : ',';
  return [
    for (final row in CsvToListConverter(
      fieldDelimiter: delimiter,
      eol: '\n',
      shouldParseNumbers: false,
    ).convert(raw))
      [for (final cell in row) '$cell'],
  ];
}

final _dateTime = DateFormat('dd/MM/yyyy HH:mm');

String formatBackupDate(DateTime date) => _dateTime.format(date);

/// "05/03/2026 21:30" (anche "5/3/2026 9:30" o con i secondi); null se non è
/// una data valida.
DateTime? parseBackupDate(String text) {
  for (final pattern in const ['d/M/yyyy H:mm', 'd/M/yyyy H:mm:ss']) {
    try {
      final date = DateFormat(pattern).parseStrict(text.trim());
      // Con l'anno a due cifre "26" diventerebbe l'anno 26.
      return date.year < 1900 ? null : date;
    } on FormatException {
      continue;
    }
  }
  return null;
}

/// Numero con il punto o, da Excel in italiano, con la virgola.
double? parseBackupNumber(String text) {
  final n = double.tryParse(text.trim().replaceAll(',', '.'));
  return n != null && n.isFinite ? n : null;
}
