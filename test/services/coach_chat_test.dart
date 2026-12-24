import 'dart:convert';

import 'package:calcetto_tracker/services/coach_chat.dart';
import 'package:flutter_test/flutter_test.dart';

const _chart = '{"type":"chart","chartType":"bar","title":"Gol per mese",'
    '"data":[{"x":"Gen","y":12},{"x":"Feb","y":20}]}';

void _expectChart(CoachReply reply) {
  expect(reply.charts, hasLength(1));
  expect(reply.charts.single.points.map((p) => (p.label, p.value)),
      [('Gen', 12.0), ('Feb', 20.0)]);
  expect(reply.notice, isNull);
}

void main() {
  group('parseCoachReply: testo', () {
    test('un testo normale resta identico', () {
      const text = 'Ada ha segnato 3 gol [MVP].\n\n• Media: 7,5 {circa}';
      final reply = parseCoachReply(text);
      expect(reply.text, text);
      expect(reply.charts, isEmpty);
      expect(reply.notice, isNull);
    });

    test('la risposta chiusa in un JSON diventa testo', () {
      for (final raw in [
        '{"type":"text","content":"Ada ha 3 gol"}',
        '```json\n{"risposta":"Ada ha 3 gol"}\n```',
        '{"role":"assistant","message":{"text":"Ada ha 3 gol"}}',
      ]) {
        expect(parseCoachReply(raw).text, 'Ada ha 3 gol', reason: raw);
      }
    });

    test('un altro JSON viene reso leggibile, senza perdere dati', () {
      expect(parseCoachReply('{"giocatore":"Ada","gol_totali":3}').text,
          'Giocatore: Ada\nGol totali: 3');
      expect(
          parseCoachReply('Ecco:\n[{"nome":"Ada","gol":3},'
                  '{"nome":"Bo","gol":null}]')
              .text,
          'Ecco:\n• Nome: Ada, Gol: 3\n• Nome: Bo, Gol: –');
    });

    test('un JSON troncato o rotto non si vede e viene segnalato', () {
      for (final raw in ['Ecco: {"nome":"Ad', 'Ecco: {"nome" "Ada"}']) {
        final reply = parseCoachReply(raw);
        expect(reply.text, 'Ecco:', reason: raw);
        expect(reply.notice, isNotNull, reason: raw);
      }
    });
  });

  group('parseCoachReply: grafici', () {
    test('solo il JSON', () {
      final reply = parseCoachReply(_chart);
      _expectChart(reply);
      expect(reply.text, isEmpty);
      expect(reply.charts.single.title, 'Gol per mese');
      expect(reply.charts.single.kind, CoachChartKind.bar);
    });

    test('in un blocco di codice e in mezzo al testo', () {
      final reply =
          parseCoachReply('Ecco il grafico:\n```json\n$_chart\n```\nFebbraio è '
              'il mese migliore.');
      _expectChart(reply);
      expect(reply.text, 'Ecco il grafico:\n\nFebbraio è il mese migliore.');
    });

    test('una virgola di troppo non lo rompe', () {
      _expectChart(parseCoachReply(_chart.replaceAll('}]}', '},]}')));
    });

    test('parentesi e virgolette dentro il titolo', () {
      final json = jsonEncode({
        'type': 'chart',
        'title': 'Gol "belli" }]',
        'data': [
          {'x': 'Gen', 'y': 12},
          {'x': 'Feb', 'y': 20},
        ],
      });
      final reply = parseCoachReply(json);
      _expectChart(reply);
      expect(reply.charts.single.title, 'Gol "belli" }]');
    });

    test('un tipo non previsto diventa a barre', () {
      final reply = parseCoachReply(_chart.replaceAll('"bar"', '"pie"'));
      _expectChart(reply);
      expect(reply.charts.single.kind, CoachChartKind.bar);
    });

    test('numeri scritti come testo', () {
      final reply = parseCoachReply('{"type":"chart","chartType":"line","data":'
          '[{"x":"Ada","y":"7,5"},{"x":"Bo","y":"66.7%"}]}');
      expect(reply.charts.single.points.map((p) => p.value), [7.5, 66.7]);
    });

    test('un valore assente si salta, uno illeggibile non si inventa', () {
      final skipped =
          parseCoachReply(_chart.replaceAll('}]}', '},{"x":"Mar","y":null}]}'));
      _expectChart(skipped);

      final broken = parseCoachReply(_chart.replaceAll('12', '"boh"'));
      expect(broken.charts, isEmpty);
      expect(broken.text, isEmpty);
      expect(broken.notice, contains('grafico'));
    });

    test('dati mancanti o vuoti: avviso, niente codice', () {
      for (final raw in [
        '{"type":"chart"}',
        '{"type":"chart","data":[]}',
        '{"type":"chart","data":"nessuno"}',
        '{"type":"chart","data":[1,2]}',
      ]) {
        final reply = parseCoachReply(raw);
        expect(reply.charts, isEmpty, reason: raw);
        expect(reply.text, isEmpty, reason: raw);
        expect(reply.notice, contains('grafico'), reason: raw);
      }
    });

    test('due grafici nella stessa risposta', () {
      expect(parseCoachReply('$_chart\n$_chart').charts, hasLength(2));
    });
  });

  test('mentre arriva non mostra mai codice, a qualunque punto', () {
    const raw = 'Ecco il grafico:\n```json\n$_chart\n```\nBene così.';
    for (var i = 0; i <= raw.length; i++) {
      final reply = parseCoachReply(raw.substring(0, i), streaming: true);
      expect(reply.text, isNot(matches(RegExp(r'[{}\[\]`"]|chart|json'))),
          reason: 'dopo $i caratteri');
      expect(reply.notice, isNull);
    }
    final half = raw.substring(0, raw.indexOf('"data"'));
    expect(parseCoachReply(half, streaming: true).chartPending, isTrue);
    expect(parseCoachReply(raw, streaming: true).chartPending, isFalse);
  });

  group('coachTextSpans', () {
    String show(String text) =>
        coachTextSpans(text).map((s) => s.bold ? '<${s.text}>' : s.text).join();

    test('grassetto, titoli ed elenchi', () {
      expect(show('**Ada** è in forma'), '<Ada> è in forma');
      expect(
          show('## I **migliori**\n- Ada\n* Bo'), '<I migliori>\n• Ada\n• Bo');
    });

    test('asterischi non chiusi (testo in arrivo) spariscono', () {
      expect(show('Ecco **Ad'), 'Ecco Ad');
      expect(show('3 * 2 = 6'), '3 * 2 = 6');
    });
  });

  test('formatChartValue scrive i numeri all\'italiana', () {
    expect([12.0, 7.5, 66.666, -2.0, 0.0].map(formatChartValue),
        ['12', '7,5', '66,67', '-2', '0']);
  });

  test('describe riassume il grafico per la memoria del coach', () {
    expect(parseCoachReply(_chart).charts.single.describe(),
        'grafico a barre «Gol per mese»: Gen 12, Feb 20');
  });

  group('buildCoachPrompt', () {
    final prompt = buildCoachPrompt(
      data: {
        'partite': [
          {'gol': 3}
        ]
      },
      today: DateTime(2026, 12, 23),
      mainPlayer: 'Ada',
    );

    test('oggi, chi scrive e i dati', () {
      expect(prompt, contains('2026-12-23'));
      expect(prompt, contains('Ada'));
      expect(prompt, contains('{"partite":[{"gol":3}]}'));
    });

    test('testo come regola, grafico solo su richiesta', () {
      expect(prompt, contains('testo semplice'));
      expect(prompt, contains('SOLO se'));
      expect(prompt, isNot(contains('Non includere testo fuori dal JSON')));
    });

    test("l'esempio di grafico è leggibile dall'app", () {
      final example =
          prompt.split('\n').firstWhere((l) => l.startsWith('{"type":"chart"'));
      expect(parseCoachReply(example).charts, hasLength(1));
    });

    test('senza giocatore principale invita a chiedere chi è', () {
      final anonymous =
          buildCoachPrompt(data: const {}, today: DateTime(2026, 12, 23));
      expect(anonymous, isNot(contains('null')));
      expect(anonymous, contains('chiedi'));
    });
  });
}
