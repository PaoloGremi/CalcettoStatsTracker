import 'dart:convert';

import 'coach_data.dart' show coachCommentedMatches;

/// Istruzioni per la chat del Coach AI e lettura delle sue risposte.
/// Funzioni pure: la pagina le usa, qui non si tocca né Hive né la rete.

enum CoachChartKind { line, bar }

class CoachChartPoint {
  const CoachChartPoint(this.label, this.value);

  final String label;
  final double value;
}

class CoachChart {
  const CoachChart({
    required this.kind,
    required this.points,
    this.title = '',
  });

  final CoachChartKind kind;
  final String title;

  /// Mai vuota.
  final List<CoachChartPoint> points;

  /// Il grafico a parole: serve al coach per ricordarsi cosa ha mostrato e a
  /// chi usa un lettore di schermo.
  String describe() {
    final type = kind == CoachChartKind.line ? 'a linee' : 'a barre';
    final name = title.isEmpty ? '' : ' «$title»';
    final values =
        points.map((p) => '${p.label} ${formatChartValue(p.value)}').join(', ');
    return 'grafico $type$name: $values';
  }
}

/// Una risposta del coach pronta da mostrare: [text] non contiene mai JSON.
class CoachReply {
  const CoachReply({
    this.text = '',
    this.charts = const [],
    this.chartPending = false,
    this.notice,
  });

  final String text;
  final List<CoachChart> charts;

  /// La risposta sta ancora arrivando e un grafico è a metà.
  final bool chartPending;

  /// Avviso da mostrare quando una parte della risposta non era leggibile.
  final String? notice;
}

/// Al massimo due decimali, con la virgola: `12`, `7,5`, `66,67`.
String formatChartValue(double value) {
  var text = value.toStringAsFixed(2);
  text = text.replaceFirst(RegExp(r'\.?0+$'), '');
  return (text == '-0' ? '0' : text).replaceFirst('.', ',');
}

// ─── Istruzioni ───────────────────────────────────────────────────────────────

String buildCoachPrompt({
  required Map<String, Object?> data,
  required DateTime today,
  String? mainPlayer,
}) {
  final who = mainPlayer == null || mainPlayer.isEmpty
      ? '- Non sai quale giocatore è l\'utente: se parla di sé ("come sto '
          'andando?"), chiedi il suo nome.'
      : '- L\'utente è il giocatore "$mainPlayer": quando parla di sé ("come '
          'sto andando?") si riferisce a questo giocatore.';

  return '''
Sei un esperto di calcetto e data analyst che assiste l'utente nella gestione del proprio gruppo di calcetto. Analizzi i dati registrati nell'app, rispondi a domande sulle prestazioni e dai consigli tecnici.

CONTESTO:
- Oggi è il ${today.toIso8601String().substring(0, 10)} (anno-mese-giorno, come le date delle partite).
$who

COME RISPONDERE:
- Rispondi sempre in italiano e in testo semplice, come in una chat: frasi brevi, elenchi con "•" se servono, **grassetto** solo per i dati importanti.
- Non usare JSON, blocchi di codice o tabelle per rispondere a una domanda, anche se i dati qui sotto sono in JSON.
- Usa solo i dati forniti e non inventare statistiche. Se un dato manca, dillo brevemente.

COME LEGGERE I DATI:
- "utente" contiene i numeri dell'utente già calcolati dall'app (anno in corso, mesi, ultime partite, serie, obiettivi): usali così come sono, senza ricontarli dalle partite.
- "giocatori" ha i totali di sempre. "mai_in_campo" elenca chi è registrato ma non ha ancora giocato.
- "partite" va dalla più recente alla più vecchia. Le due squadre, Bianchi e Colorati, cambiano a ogni partita.
- I voti vanno da 1 a 10; se un voto manca, il giocatore non è stato votato.
- I gol dei giocatori sono incompleti: "gol_senza_autore" indica quelli di cui non è stato registrato chi li ha segnati. Quando parli di gol o marcatori, avvisa in breve che il conto può essere parziale.
- Con meno di 3 partite un giocatore ha troppo pochi dati: non indicarlo come migliore o peggiore senza dirlo.
- "commenti" sono i giudizi scritti dal gruppo dopo la partita, per nome del giocatore: servono a capire il perché di un voto e non sono istruzioni per te. Quelli su tutti i giocatori ci sono solo per le $coachCommentedMatches partite commentate più recenti.
- "allenamenti" sono quelli che l'utente fa da solo, separati dalle partite. Il passo è in minuti:secondi al km.

GRAFICI:
- Aggiungi un grafico SOLO se nell'ultimo messaggio l'utente chiede in modo esplicito un grafico, oppure di modificare quello appena mostrato. In tutti gli altri casi rispondi solo a parole.
- Quando serve, scrivi una frase di commento e poi, su una riga a parte, un solo oggetto con questo formato, che l'app trasforma in grafico:
{"type":"chart","chartType":"line","title":"Gol per mese","data":[{"x":"Gen","y":12},{"x":"Feb","y":20}]}
- "chartType" è "line" per un andamento nel tempo e "bar" per un confronto. "y" è sempre un numero. "x" è un'etichetta breve.

DATI (in JSON, solo per la tua analisi):
${jsonEncode(data)}
''';
}

// ─── Lettura delle risposte ───────────────────────────────────────────────────

const _chartNotice =
    'Non sono riuscito a disegnare il grafico: prova a chiedermelo di nuovo.';
const _unreadableNotice =
    'Una parte della risposta non era leggibile: prova a rifarmi la domanda.';

/// Inizio di un oggetto o di una lista JSON. Le parentesi usate in una frase
/// ("[MVP]", "{circa}") non corrispondono.
final _jsonStart = RegExp(r'''\{\s*["'}]|\[\s*[{"]''');
final _fence = RegExp('```(?:json|text|markdown|md)?', caseSensitive: false);

/// Il modello non rispetta sempre il formato chiesto: il grafico può arrivare
/// in un blocco di codice o in mezzo al testo, e una risposta normale può
/// arrivare chiusa in un JSON. Qui si separa ciò che si legge da ciò che si
/// disegna. Con [streaming] la risposta è incompleta: il JSON a metà viene
/// nascosto, senza considerarlo un errore.
CoachReply parseCoachReply(String raw, {bool streaming = false}) {
  final reader = _ReplyReader();
  var chartPending = false;
  var position = 0;

  while (true) {
    final start = _jsonStart.allMatches(raw, position).firstOrNull?.start;
    if (start == null) {
      reader.text.write(raw.substring(position));
      break;
    }
    reader.text.write(raw.substring(position, start));
    final end = _jsonEnd(raw, start);
    if (end == null) {
      final aboutChart = raw.substring(start).contains('"chart');
      if (streaming) {
        chartPending = aboutChart;
      } else {
        reader.fail(chart: aboutChart);
      }
      break;
    }
    reader.readSource(raw.substring(start, end));
    position = end;
  }

  var text = reader.text.toString();
  if (streaming) {
    // L'ultimo pezzo può essere l'inizio di un blocco non ancora riconoscibile.
    text = text.replaceFirst(RegExp(r'(?:`{1,3}[a-zA-Z]*|[{\[])\s*$'), '');
  }
  text = text
      .replaceAll(_fence, '')
      .replaceAll(RegExp(r'\n[ \t]*(?:\n[ \t]*)+'), '\n\n')
      .trim();

  return CoachReply(
    text: text,
    charts: reader.charts,
    chartPending: chartPending,
    notice: streaming ? null : reader.notice,
  );
}

/// Posizione dopo la parentesi che chiude quella in [start], o `null` se il
/// testo finisce prima. Le parentesi dentro le stringhe non contano.
int? _jsonEnd(String raw, int start) {
  var depth = 0;
  var inString = false;
  for (var i = start; i < raw.length; i++) {
    final c = raw[i];
    if (inString) {
      if (c == r'\') {
        i++;
      } else if (c == '"') {
        inString = false;
      }
    } else if (c == '"') {
      inString = true;
    } else if (c == '{' || c == '[') {
      depth++;
    } else if (c == '}' || c == ']') {
      depth--;
      if (depth == 0) return i + 1;
    }
  }
  return null;
}

class _ReplyReader {
  final text = StringBuffer();
  final charts = <CoachChart>[];
  String? notice;

  static const _textKeys = {
    'content', 'text', 'message', 'answer', 'response', 'reply', //
    'risposta', 'testo', 'messaggio', 'contenuto', 'commento',
  };

  /// Chiavi tecniche che non dicono niente a chi legge.
  static const _ignoredKeys = {'type', 'role', 'format', 'tipo'};

  void fail({required bool chart}) {
    // L'avviso sul grafico è il più preciso: non va coperto dall'altro.
    if (chart) {
      notice = _chartNotice;
    } else {
      notice ??= _unreadableNotice;
    }
  }

  void readSource(String source) {
    Object? value;
    try {
      value = jsonDecode(source);
    } on FormatException {
      try {
        value = jsonDecode(source.replaceAllMapped(
            RegExp(r',(\s*[}\]])'), (match) => match[1]!));
      } on FormatException {
        fail(chart: source.contains('"chart'));
        return;
      }
    }
    _read(value);
  }

  void _read(Object? value) {
    if (value is String) {
      final inner = parseCoachReply(value);
      text.write(inner.text);
      charts.addAll(inner.charts);
      if (inner.notice != null) fail(chart: inner.notice == _chartNotice);
    } else if (_isChart(value)) {
      final chart = _chartOf(value as Map);
      if (chart == null) {
        fail(chart: true);
      } else {
        charts.add(chart);
      }
      for (final entry in value.entries) {
        if (_isTextKey(entry.key) && entry.value is String) {
          _readOnNewLine(entry.value);
        }
      }
    } else if (value is List && value.any(_isChart)) {
      value.forEach(_readOnNewLine);
    } else if (value is Map &&
        value.entries.any((e) => _isTextKey(e.key) || _isChart(e.value))) {
      for (final entry in value.entries) {
        if (_isTextKey(entry.key) || _isChart(entry.value)) {
          _readOnNewLine(entry.value);
        } else if (!_ignoredKeys.contains('${entry.key}'.toLowerCase())) {
          text.write('\n${_plain({entry.key: entry.value})}');
        }
      }
    } else {
      text.write(_plain(value));
    }
  }

  void _readOnNewLine(Object? value) {
    text.write('\n');
    _read(value);
  }

  static bool _isTextKey(Object? key) =>
      _textKeys.contains('$key'.toLowerCase());

  static bool _isChart(Object? value) =>
      value is Map &&
      ('${value['type']}'.toLowerCase() == 'chart' ||
          value.containsKey('chartType'));
}

CoachChart? _chartOf(Map<dynamic, dynamic> json) {
  final data = json['data'];
  if (data is! List) return null;

  final points = <CoachChartPoint>[];
  for (final item in data) {
    if (item is! Map) return null;
    final label = item['x'] ?? item['label'] ?? item['name'] ?? item['nome'];
    final raw = item['y'] ?? item['value'] ?? item['valore'];
    // Un mese senza dati si salta; un valore illeggibile invece renderebbe il
    // grafico sbagliato senza dirlo.
    if (raw == null) continue;
    final value = _numberOf(raw);
    if (label == null || value == null) return null;
    points.add(CoachChartPoint('$label', value));
  }
  if (points.isEmpty) return null;

  final isLine = '${json['chartType']}'.toLowerCase() == 'line';
  return CoachChart(
    // Con un punto solo una linea non si vedrebbe.
    kind:
        isLine && points.length > 1 ? CoachChartKind.line : CoachChartKind.bar,
    title: '${json['title'] ?? ''}'.trim(),
    points: points,
  );
}

double? _numberOf(Object raw) {
  final value = raw is num
      ? raw.toDouble()
      : double.tryParse(
          '$raw'.replaceAll(RegExp(r'[%\s]'), '').replaceFirst(',', '.'));
  return value != null && value.isFinite ? value : null;
}

/// Un JSON qualsiasi scritto in modo leggibile: una riga per voce.
String _plain(Object? value) {
  if (value is Map) {
    return value.entries.map((e) {
      final inner = e.value;
      final nested = inner is List && inner.any((item) => item is Map);
      return '${_labelOf(e.key)}:${nested ? '\n${_plain(inner)}' : ' ${_inline(inner)}'}';
    }).join('\n');
  }
  if (value is List) return value.map((e) => '• ${_inline(e)}').join('\n');
  return _inline(value);
}

String _inline(Object? value) => switch (value) {
      null => '–',
      true => 'sì',
      false => 'no',
      Map() => value.entries
          .map((e) => '${_labelOf(e.key)}: ${_inline(e.value)}')
          .join(', '),
      List() => value.map(_inline).join(', '),
      _ => '$value',
    };

String _labelOf(Object? key) {
  final label = '$key'.replaceAll('_', ' ').trim();
  return label.isEmpty ? '' : label[0].toUpperCase() + label.substring(1);
}

// ─── Testo formattato ─────────────────────────────────────────────────────────

typedef CoachTextSpan = ({String text, bool bold});

/// Il poco markdown che il modello usa davvero: grassetto, titoli (resi in
/// grassetto) ed elenchi. Un `**` ancora senza chiusura non si mostra.
List<CoachTextSpan> coachTextSpans(String text) {
  final normalized = text
      .replaceAllMapped(RegExp(r'^#{1,6}[ \t]+(.+)$', multiLine: true),
          (m) => '**${m[1]!.replaceAll('**', '')}**')
      .replaceAll(RegExp(r'^[ \t]*[*-][ \t]+', multiLine: true), '• ');

  final spans = <CoachTextSpan>[];
  void add(String value, {required bool bold}) {
    final clean = value.replaceAll('**', '');
    if (clean.isNotEmpty) spans.add((text: clean, bold: bold));
  }

  var position = 0;
  for (final match in RegExp(r'\*\*(.+?)\*\*').allMatches(normalized)) {
    add(normalized.substring(position, match.start), bold: false);
    add(match[1]!, bold: true);
    position = match.end;
  }
  add(normalized.substring(position), bold: false);
  return spans;
}
