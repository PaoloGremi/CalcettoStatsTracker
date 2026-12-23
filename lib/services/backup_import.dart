import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import '../data/hive_boxes.dart';
import '../features/trainings/data/models/training_model.dart';
import '../features/trainings/data/training_csv.dart';
import '../models/field_model.dart';
import '../models/match_model.dart';
import '../models/player_model.dart';
import 'backup_csv.dart';
import 'backup_settings.dart';

typedef BackupSource = ({String name, Uint8List bytes});

/// Cosa contiene un file scelto dall'utente.
class BackupFileReport {
  BackupFileReport(this.fileName, {this.kind, this.rejected});

  final String fileName;
  final BackupKind? kind;

  /// Perché il file non verrà usato; null se è buono.
  final String? rejected;

  /// Elementi validi, e quanti di questi ci sono già nell'app.
  int count = 0, existing = 0;

  /// Righe saltate, con il motivo.
  final List<String> problems = [];
}

/// Tutto ciò che un ripristino scriverebbe. Si costruisce senza toccare i
/// dati, così si può mostrare il riepilogo prima di confermare.
class BackupPlan {
  final List<BackupFileReport> files = [];
  final Map<String, PlayerModel> players = {};
  final Map<String, FieldModel> fields = {};
  final Map<String, MatchModel> matches = {};
  final Map<String, TrainingModel> trainings = {};
  final List<({String matchId, String playerId, double? vote, String comment})>
      votes = [];
  final Map<String, Object> settings = {};

  /// Giocatori nelle partite del backup che non ci sono né lì né nell'app.
  int missingPlayers = 0;

  bool get isEmpty =>
      players.isEmpty &&
      fields.isEmpty &&
      matches.isEmpty &&
      trainings.isEmpty &&
      votes.isEmpty &&
      settings.isEmpty;
}

class BackupImporter {
  BackupImporter({required this.photoExists});

  /// Una foto vale solo se c'è su questo dispositivo: il backup ne contiene
  /// il percorso, non l'immagine.
  final bool Function(String path) photoExists;

  static const _uuid = Uuid();

  // ── Lettura e controlli ───────────────────────────────────────

  BackupPlan read(List<BackupSource> sources) {
    final plan = BackupPlan();
    final tables = <BackupKind, (BackupFileReport, List<List<String>>)>{};

    for (final source in sources) {
      void reject(String why, [BackupKind? kind]) => plan.files
          .add(BackupFileReport(source.name, kind: kind, rejected: why));

      final rows = decodeCsv(source.bytes);
      final kind = rows.isEmpty ? null : BackupKind.recognise(rows.first);
      if (kind == null) {
        reject('Non è un file di backup di questa app');
      } else if (kind == BackupKind.stats) {
        reject('Solo da consultare: non serve per il ripristino', kind);
      } else if (tables.containsKey(kind)) {
        reject('Hai già scelto un altro file di ${kind.many}', kind);
      } else {
        final report = BackupFileReport(source.name, kind: kind);
        plan.files.add(report);
        tables[kind] = (report, rows);
      }
    }

    // Nell'ordine di BackupKind: voti e profilo guardano ciò che c'è prima.
    for (final kind in BackupKind.values) {
      final table = tables[kind];
      if (table == null) continue;
      final (report, rows) = table;
      for (final (i, row) in rows.indexed.skip(1)) {
        final cells = [for (final c in row) c.trim()];
        if (cells.every((c) => c.isEmpty)) continue;
        final problem = cells.length < kind.firstColumns.length
            ? 'dati mancanti'
            : switch (kind) {
                BackupKind.players => _player(plan, report, cells),
                BackupKind.fields => _field(plan, report, cells),
                BackupKind.matches => _match(plan, report, cells),
                BackupKind.votes => _vote(plan, report, cells),
                BackupKind.trainings => _training(plan, report, row),
                BackupKind.settings => _setting(plan, report, cells),
                BackupKind.stats => null,
              };
        if (problem != null) report.problems.add('riga ${i + 1}: $problem');
      }
    }

    plan.missingPlayers = {
      for (final m in plan.matches.values) ...[...m.teamA, ...m.teamB],
    }
        .where((id) =>
            !plan.players.containsKey(id) &&
            !HiveBoxes.playersBox.containsKey(id))
        .length;
    return plan;
  }

  static String _cell(List<String> cells, int i) =>
      i < cells.length ? cells[i] : '';

  String? _photo(String path, String? current) =>
      path.isNotEmpty && photoExists(path) ? path : current;

  // Ogni metodo aggiunge la riga al piano, o dice perché non può.

  String? _player(BackupPlan plan, BackupFileReport report, List<String> c) {
    if (c[1].isEmpty) return 'manca il nome';
    final id = c[0].isEmpty ? _uuid.v4() : c[0];
    final old = HiveBoxes.playersBox.get(id);
    final icon = _cell(c, 3);
    plan.players[id] = PlayerModel(
      id: id,
      name: c[1],
      role: c[2],
      icon: icon.isEmpty ? 'person' : icon,
      imagePath: _photo(_cell(c, 4), old?.imagePath),
      // I contatori si ricalcolano dalle partite, in apply().
    );
    report.count = plan.players.length;
    if (old != null) report.existing++;
    return null;
  }

  String? _field(BackupPlan plan, BackupFileReport report, List<String> c) {
    if (c[1].isEmpty) return 'manca il nome';
    final id = c[0].isEmpty ? _uuid.v4() : c[0];
    final old = HiveBoxes.fieldsBox.get(id);
    plan.fields[id] = FieldModel(
      id: id,
      name: c[1],
      address: c[2],
      imagePath: _photo(_cell(c, 3), old?.imagePath),
    );
    report.count = plan.fields.length;
    if (old != null) report.existing++;
    return null;
  }

  String? _match(BackupPlan plan, BackupFileReport report, List<String> c) {
    final date = parseBackupDate(c[1]);
    if (date == null) return 'data non valida "${c[1]}"';
    final scoreA = int.tryParse(c[3]), scoreB = int.tryParse(c[4]);
    if (scoreA == null || scoreB == null) return 'risultato non valido';
    List<String> ids(String cell) => [
          for (final id in cell.split('|'))
            if (id.trim().isNotEmpty) id.trim(),
        ];

    final id = c[0].isEmpty ? _uuid.v4() : c[0];
    final old = HiveBoxes.matchesBox.get(id);
    // Colonne assenti nei backup più vecchi: resta ciò che c'è nell'app.
    var goals = {...?old?.goals};
    if (c.length > 10) {
      goals = {};
      for (final part in c[10].split('|')) {
        final kv = part.split(':');
        final n = kv.length == 2 ? int.tryParse(kv[1].trim()) ?? 0 : 0;
        if (n > 0 && kv[0].trim().isNotEmpty) goals[kv[0].trim()] = n;
      }
    }
    plan.matches[id] = MatchModel(
      id: id,
      date: date,
      teamA: ids(c[5]),
      teamB: ids(c[6]),
      scoreA: scoreA,
      scoreB: scoreB,
      votes: {...?old?.votes},
      comments: {...?old?.comments},
      fieldLocation: c[2],
      mvp: _cell(c, 7),
      hustlePlayer: _cell(c, 8),
      bestGoalPlayer: c.length > 9 ? c[9] : old?.bestGoalPlayer ?? '',
      goals: goals,
    );
    report.count = plan.matches.length;
    if (old != null) report.existing++;
    return null;
  }

  String? _vote(BackupPlan plan, BackupFileReport report, List<String> c) {
    final comment = _cell(c, 5);
    // Il file ha una riga per ogni giocatore in campo, anche senza voto.
    if (c[4].isEmpty && comment.isEmpty) return null;
    final match = plan.matches[c[0]] ?? HiveBoxes.matchesBox.get(c[0]);
    if (match == null) return 'la partita non c\'è (serve matches.csv)';
    if (!match.teamA.contains(c[2]) && !match.teamB.contains(c[2])) {
      return 'il giocatore non era in quella partita';
    }
    final vote = parseBackupNumber(c[4]);
    if (c[4].isNotEmpty && (vote == null || vote < 0 || vote > 10)) {
      return 'voto non valido "${c[4]}"';
    }
    plan.votes
        .add((matchId: c[0], playerId: c[2], vote: vote, comment: comment));
    report.count++;
    final old = HiveBoxes.matchesBox.get(c[0]);
    if (old != null &&
        (old.votes.containsKey(c[2]) || old.comments.containsKey(c[2]))) {
      report.existing++;
    }
    return null;
  }

  String? _training(BackupPlan plan, BackupFileReport report, List<String> r) {
    final model = trainingFromCsvRow(r);
    if (model == null) return 'allenamento non valido';
    report.count++;
    // Quelli già presenti restano come sono.
    if (HiveBoxes.trainingsBox.containsKey(model.id)) {
      report.existing++;
    } else {
      plan.trainings[model.id] = model;
    }
    return null;
  }

  String? _setting(BackupPlan plan, BackupFileReport report, List<String> c) {
    final value = BackupSettings.parse(c[0], c[1]);
    if (value == null) return '"${c[0]}" non valido';
    if (c[0] == BackupSettings.mainPlayerKey &&
        !plan.players.containsKey(value) &&
        !HiveBoxes.playersBox.containsKey(value)) {
      return 'il giocatore principale non c\'è (serve players.csv)';
    }
    plan.settings[c[0]] = value;
    report.count = plan.settings.length;
    return null;
  }

  // ── Scrittura ─────────────────────────────────────────────────

  /// Scrive il piano. Chi chiama avvisa poi `DataService`.
  Future<void> apply(BackupPlan plan) async {
    await HiveBoxes.playersBox.putAll(plan.players);
    await HiveBoxes.fieldsBox.putAll(plan.fields);

    final touched = {...plan.matches};
    for (final v in plan.votes) {
      final match = touched[v.matchId] ?? HiveBoxes.matchesBox.get(v.matchId);
      if (match == null) continue;
      touched[v.matchId] = match;
      if (v.vote != null) match.votes[v.playerId] = v.vote!;
      if (v.comment.isNotEmpty) match.comments[v.playerId] = v.comment;
    }
    await HiveBoxes.matchesBox.putAll(touched);

    await HiveBoxes.trainingsBox.putAll(plan.trainings);
    await BackupSettings.write(plan.settings);

    // Anche dopo i soli giocatori: potrebbero arrivare dopo le partite.
    if (plan.players.isNotEmpty || plan.matches.isNotEmpty) {
      await _recalculateCounters();
    }
  }

  /// MVP, combattivo, best goal e gol in carriera, ricontati dalle partite.
  Future<void> _recalculateCounters() async {
    final mvp = <String, int>{}, hustle = <String, int>{};
    final best = <String, int>{}, goals = <String, int>{};
    void add(Map<String, int> counter, String id, [int n = 1]) =>
        counter[id] = (counter[id] ?? 0) + n;
    for (final m in HiveBoxes.matchesBox.values) {
      add(mvp, m.mvp);
      add(hustle, m.hustlePlayer);
      add(best, m.bestGoalPlayer);
      m.goals.forEach((id, n) => add(goals, id, n));
    }
    final players = HiveBoxes.playersBox.toMap().cast<String, PlayerModel>();
    players.forEach((_, p) => p
      ..mvpCount = mvp[p.id] ?? 0
      ..hustleCount = hustle[p.id] ?? 0
      ..bestGoalCount = best[p.id] ?? 0
      ..totalGoals = goals[p.id] ?? 0);
    await HiveBoxes.playersBox.putAll(players);
  }
}
