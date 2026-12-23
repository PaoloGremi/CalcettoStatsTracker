import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/hive_boxes.dart';
import '../features/trainings/data/training_csv.dart';
import 'backup_csv.dart';
import 'backup_import.dart';
import 'backup_settings.dart';

/// Backup in CSV: crea i file e li consegna (condivisione sul telefono,
/// download nel browser), legge quelli scelti e li ripristina.
class CsvService {
  final _importer =
      BackupImporter(photoExists: (path) => !kIsWeb && File(path).existsSync());

  // ── Esportazione ──────────────────────────────────────────────

  /// Consegna i file [kinds]; false se la condivisione è stata annullata.
  ///
  /// [origin] è il punto da cui si apre il riquadro di condivisione: su iPad
  /// è obbligatorio.
  Future<bool> export(List<BackupKind> kinds, {Rect? origin}) async {
    final files = [
      for (final kind in kinds) (kind.fileName, await content(kind)),
    ];

    if (kIsWeb) {
      for (final (i, (name, text)) in files.indexed) {
        // Un download alla volta: tutti insieme, il browser ne perde.
        if (i > 0) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
        await XFile.fromData(utf8.encode(text),
                name: name, mimeType: 'text/csv')
            .saveTo(name);
      }
      return true;
    }

    final base = await getApplicationDocumentsDirectory();
    final dir = await Directory('${base.path}/exports').create(recursive: true);
    final shared = <XFile>[];
    for (final (name, text) in files) {
      final file = File('${dir.path}/$name');
      await file.writeAsString(text, flush: true);
      shared.add(XFile(file.path, mimeType: 'text/csv'));
    }
    final result = await Share.shareXFiles(
      shared,
      subject: 'Calcetto Tracker — Backup dati '
          '${DateFormat('dd-MM-yyyy').format(DateTime.now())}',
      sharePositionOrigin: origin,
    );
    return result.status != ShareResultStatus.dismissed;
  }

  /// Testo del file [kind], con i dati di adesso.
  Future<String> content(BackupKind kind) async => encodeCsv(switch (kind) {
        BackupKind.players => _players(),
        BackupKind.fields => _fields(),
        BackupKind.matches => _matches(),
        BackupKind.votes => _votes(),
        BackupKind.trainings =>
          trainingsToCsvRows(HiveBoxes.trainingsBox.values.toList()),
        BackupKind.settings => [
            ['key', 'value'],
            ...await BackupSettings.rows(),
          ],
        BackupKind.stats => _stats(),
      });

  List<List<dynamic>> _players() => [
        ['id', 'name', 'role', 'icon', 'imagePath'],
        for (final p in HiveBoxes.playersBox.values)
          [p.id, p.name, p.role, p.icon, p.imagePath ?? ''],
      ];

  List<List<dynamic>> _fields() => [
        ['id', 'name', 'address', 'imagePath'],
        for (final f in HiveBoxes.fieldsBox.values)
          [f.id, f.name, f.address, f.imagePath ?? ''],
      ];

  List<List<dynamic>> _matches() => [
        [
          'id', 'date', 'fieldLocation', 'scoreA', 'scoreB', 'teamA', 'teamB',
          'mvp', 'hustlePlayer', 'bestGoalPlayer', 'goals', //
        ],
        for (final m in HiveBoxes.matchesBox.values)
          [
            m.id,
            formatBackupDate(m.date),
            m.fieldLocation,
            m.scoreA,
            m.scoreB,
            m.teamA.join('|'),
            m.teamB.join('|'),
            m.mvp,
            m.hustlePlayer,
            m.bestGoalPlayer,
            // "playerId:gol|playerId:gol", solo chi ha segnato
            [
              for (final e in m.goals.entries)
                if (e.value > 0) '${e.key}:${e.value}',
            ].join('|'),
          ],
      ];

  List<List<dynamic>> _votes() => [
        [
          'matchId', 'matchDate', 'playerId', 'playerName', 'vote', 'comment',
          'goals', //
        ],
        for (final m in HiveBoxes.matchesBox.values)
          for (final id in {...m.teamA, ...m.teamB})
            [
              m.id,
              formatBackupDate(m.date),
              id,
              HiveBoxes.playersBox.get(id)?.name ?? 'Sconosciuto',
              m.votes[id] ?? '',
              m.comments[id] ?? '',
              m.goals[id] ?? 0,
            ],
      ];

  List<List<dynamic>> _stats() {
    final players = HiveBoxes.playersBox.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [
      [
        'playerId', 'playerName', 'role', 'gamesPlayed', 'votesReceived',
        'avgVote', 'bestVote', 'worstVote', 'totalGoals', //
      ],
      for (final player in players)
        _statsRow(player.id, player.name, player.role),
    ];
  }

  List<dynamic> _statsRow(String id, String name, String role) {
    final played = [
      for (final m in HiveBoxes.matchesBox.values)
        if (m.teamA.contains(id) || m.teamB.contains(id)) m,
    ];
    final votes = [
      for (final m in played)
        if (m.votes[id] != null) m.votes[id]!,
    ]..sort();
    final average =
        votes.isEmpty ? 0.0 : votes.reduce((a, b) => a + b) / votes.length;
    return [
      id,
      name,
      role,
      played.length,
      votes.length,
      average.toStringAsFixed(2),
      votes.isEmpty ? '' : votes.last.toStringAsFixed(1),
      votes.isEmpty ? '' : votes.first.toStringAsFixed(1),
      played.fold(0, (sum, m) => sum + (m.goals[id] ?? 0)),
    ];
  }

  // ── Importazione ──────────────────────────────────────────────

  /// Fa scegliere uno o più CSV e li controlla, senza scrivere nulla; null
  /// se l'utente annulla.
  Future<BackupPlan?> pickBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      allowMultiple: true,
      withData: true,
      dialogTitle: 'Scegli i file del backup',
    );
    if (result == null || result.files.isEmpty) return null;
    return _importer.read([
      for (final f in result.files)
        // Nel browser il percorso non esiste: ci sono solo i byte.
        (name: f.name, bytes: f.bytes ?? await File(f.path!).readAsBytes()),
    ]);
  }

  Future<void> restore(BackupPlan plan) => _importer.apply(plan);
}
