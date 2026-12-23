import 'dart:convert';
import 'dart:typed_data';

import 'package:calcetto_tracker/services/backup_csv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BackupKind.recognise', () {
    test('riconosce i file di oggi e quelli delle prime versioni', () {
      BackupKind? of(String header) => BackupKind.recognise(header.split(','));
      expect(of('id,name,role,icon,imagePath'), BackupKind.players);
      expect(of('id,name,address,imagePath'), BackupKind.fields);
      expect(
          of('id,date,fieldLocation,scoreA,scoreB,teamA,teamB,mvp,hustlePlayer'),
          BackupKind.matches);
      expect(of('matchId,matchDate,playerId,playerName,vote,comment'),
          BackupKind.votes);
      expect(
          of('playerId,playerName,role,gamesPlayed,votesReceived,avgVote,bestVote,worstVote'),
          BackupKind.stats);
      expect(
          of('id,date,type,duration_min,distance_km,run_seconds,categories,notes'),
          BackupKind.trainings);
      expect(of('key,value'), BackupKind.settings);
    });

    test('rifiuta il resto', () {
      expect(BackupKind.recognise(['nome', 'cognome']), isNull);
      expect(BackupKind.recognise(['id', 'name']), isNull);
      expect(BackupKind.recognise([]), isNull);
    });
  });

  group('decodeCsv', () {
    const rows = [
      ['id', 'name'],
      ['1', 'Nicolò "Muro", D\'Àmico; ok\nriga 2'],
      ['007', ''],
    ];

    test('rilegge ciò che encodeCsv scrive', () {
      expect(decodeCsv(utf8.encode(encodeCsv(rows))), rows);
    });

    test('legge i file risalvati da Excel in italiano', () {
      const text = 'id;name\r\n1;"Nicolò; 7,5"\r\n';
      const expected = [
        ['id', 'name'],
        ['1', 'Nicolò; 7,5'],
      ];
      expect(decodeCsv(latin1.encode(text)), expected);
      expect(decodeCsv(utf8.encode('\uFEFF$text')), expected);
    });

    test('un file vuoto o binario non dà errori', () {
      expect(BackupKind.recognise(decodeCsv(Uint8List(0)).firstOrNull ?? []),
          isNull);
      final junk = Uint8List.fromList(List.generate(500, (i) => i * 7 % 256));
      expect(BackupKind.recognise(decodeCsv(junk).firstOrNull ?? []), isNull);
    });
  });

  test('le date valide si leggono, le altre non diventano oggi', () {
    final date = DateTime(2026, 3, 5, 21, 30);
    expect(parseBackupDate(formatBackupDate(date)), date);
    expect(parseBackupDate('5/3/2026 21:30'), date);
    expect(parseBackupDate('05/03/2026 21:30:00'), date);
    for (final bad in [
      '',
      '2026-03-05 21:30',
      '05/03/26 21:30',
      '31/02/2026 21:30'
    ]) {
      expect(parseBackupDate(bad), isNull, reason: bad);
    }
  });

  test('i numeri accettano punto e virgola decimali', () {
    expect(parseBackupNumber('7.5'), 7.5);
    expect(parseBackupNumber('7,5'), 7.5);
    expect(parseBackupNumber('07-mag'), isNull);
    expect(parseBackupNumber('NaN'), isNull);
  });
}
