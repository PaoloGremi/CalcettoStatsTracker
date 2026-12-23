import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/util/seasonal_theme.dart';

part 'seasonal_painters_events.dart';

/// Disegna la scena di una festività. Tutto è vettoriale e senza emoji: sul
/// web il loro font arriva quando l'animazione è già partita e al loro posto
/// resterebbero dei quadratini.
///
/// I colori sono fissi perché la scena sta sempre sulla foto dello stadio,
/// scura in entrambi i temi.
class SeasonalScenePainter extends CustomPainter {
  SeasonalScenePainter({
    required this.theme,
    required this.time,
    this.compact = false,
    this.topInset = 0,
  }) : super(repaint: time);

  final SeasonalTheme theme;

  /// Secondi trascorsi: ogni movimento ne è una funzione continua.
  final ValueListenable<double> time;

  /// Versione ridotta per il riquadro della home.
  final bool compact;

  /// Spazio in alto da lasciare libero (tacca, barra di stato).
  final double topInset;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    final t = time.value;
    switch (theme) {
      case SeasonalTheme.christmas:
        _snow(canvas, size, t);
        if (!compact) _snowGround(canvas, size);
        _garland(canvas, size, t);
      case SeasonalTheme.halloween:
        _bats(canvas, size, t);
        _pumpkins(canvas, size, t);
        _fog(canvas, size, t);
      case SeasonalTheme.easter:
        _petals(canvas, size, t);
        _eggs(canvas, size, t);
      case SeasonalTheme.summer:
        _sun(canvas, size, t);
        _motes(canvas, size, t);
      case SeasonalTheme.newYear:
        _fireworks(canvas, size, t);
      case SeasonalTheme.carnival:
        _confetti(canvas, size, t, _EventScenes._party);
        _streamers(canvas, size, t);
        _masks(canvas, size, t);
      case SeasonalTheme.birthday:
        _balloons(canvas, size, t);
        _confetti(canvas, size, t, _EventScenes._party);
      case SeasonalTheme.anniversary:
        _confetti(canvas, size, t, _EventScenes._golds);
        _trophy(canvas, size, t);
      case SeasonalTheme.none:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SeasonalScenePainter old) =>
      old.theme != theme ||
      old.time != time ||
      old.compact != compact ||
      old.topInset != topInset;

  // Stessa disposizione a ogni fotogramma.
  Random get _random => Random(theme.index * 1000 + 7);

  /// Posizione lungo un percorso ciclico, con un margine fuori dai bordi per
  /// non far comparire gli elementi di colpo.
  static double _loop(double start, double travelled, double length,
          [double margin = 16]) =>
      (start * (length + margin * 2) + travelled) % (length + margin * 2) -
      margin;

  static final _softShaders = <Color, Shader>{};

  /// Macchia di luce sfumata fino a zero. La sfumatura si prepara una volta
  /// per colore e poi si scala: costa molto meno di una sfocatura.
  static void _soft(Canvas canvas, Offset at, double rx, double ry, Color color,
      double alpha) {
    final shader = _softShaders[color] ??= RadialGradient(
      colors: [
        color,
        color.withValues(alpha: 0.45),
        color.withValues(alpha: 0)
      ],
      stops: const [0, 0.4, 1],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(rx, ry)
      ..drawCircle(
          Offset.zero,
          1,
          Paint()
            ..shader = shader
            ..color = Colors.black.withValues(alpha: alpha))
      ..restore();
  }

  // ── Natale ────────────────────────────────────────────────────

  void _snow(Canvas canvas, Size size, double t) {
    final rnd = _random;
    final arms = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < (compact ? 42 : 80); i++) {
      final depth = rnd.nextDouble(); // 0 lontano, 1 vicino
      final phase = rnd.nextDouble() * 2 * pi;
      final x = rnd.nextDouble() * size.width +
          sin(t * 0.7 + phase) * (4 + 12 * depth);
      final y = _loop(rnd.nextDouble(), t * (14 + 42 * depth), size.height);
      if (depth > 0.8) {
        final r = (compact ? 4.0 : 5.5) + (depth - 0.8) * 14;
        arms
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = r * 0.16;
        canvas
          ..save()
          ..translate(x, y)
          ..rotate(phase + t * 0.3);
        for (var a = 0; a < 6; a++) {
          canvas
            ..drawLine(Offset.zero, Offset(0, -r), arms)
            ..drawLine(Offset(0, -r * 0.55), Offset(r * 0.28, -r * 0.85), arms)
            ..drawLine(Offset(0, -r * 0.55), Offset(-r * 0.28, -r * 0.85), arms)
            ..rotate(pi / 3);
        }
        canvas.restore();
      } else {
        final r = 1.6 + 3.4 * depth;
        _soft(canvas, Offset(x, y), r, r, Colors.white, 0.45 + 0.5 * depth);
      }
    }
  }

  void _snowGround(Canvas canvas, Size size) {
    void layer(double height, double waves, double phase, Color color) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 40; i++) {
        final u = i / 40;
        path.lineTo(
            u * size.width,
            size.height -
                height * (0.7 + 0.3 * sin(u * 2 * pi * waves + phase)));
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    layer(38, 1.2, 0.5, const Color(0xFF9FB6CC).withValues(alpha: 0.7));
    layer(27, 1.7, 2.6, const Color(0xFFE8F1FA).withValues(alpha: 0.92));
  }

  static const _bulbs = [
    Color(0xFFFF3B4E),
    Color(0xFFFFD54A),
    Color(0xFF36E07C),
    Color(0xFF4FB6FF),
  ];

  void _garland(Canvas canvas, Size size, double t) {
    const swags = 4;
    final sag = compact ? 12.0 : 24.0;
    final bulb = compact ? 3.0 : 4.2;
    final top = topInset + 2;
    final w = size.width / swags;

    final wire = Path()..moveTo(0, top);
    for (var s = 0; s < swags; s++) {
      wire.quadraticBezierTo(w * (s + 0.5), top + sag * 2, w * (s + 1), top);
    }
    canvas.drawPath(
        wire,
        Paint()
          ..color = const Color(0xFF2F6B45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = compact ? 1.2 : 1.6);

    const spots = [0.14, 0.38, 0.62, 0.86];
    final paint = Paint();
    for (var i = 0; i < swags * spots.length; i++) {
      final u = spots[i % spots.length];
      final at = Offset(w * (i ~/ spots.length + u),
          top + 4 * sag * u * (1 - u) + bulb * 1.6);
      // Si accendono a turno, un colore dopo l'altro.
      final glow = 0.5 + 0.5 * sin(t * 2.2 - (i % _bulbs.length) * pi / 2);
      final color = _bulbs[i % _bulbs.length];
      _soft(canvas, at, bulb * 4.2, bulb * 4.2, color, 0.25 + 0.55 * glow);
      paint.color = const Color(0xFF1D4A2E);
      canvas.drawRect(
          Rect.fromCenter(
              center: at.translate(0, -bulb * 1.3),
              width: bulb,
              height: bulb * 0.9),
          paint);
      paint.color = Color.lerp(color.withValues(alpha: 0.65),
          Color.lerp(color, Colors.white, 0.35), glow)!;
      canvas.drawOval(
          Rect.fromCenter(center: at, width: bulb * 1.7, height: bulb * 2.5),
          paint);
    }
  }

  // ── Halloween ─────────────────────────────────────────────────

  void _bats(Canvas canvas, Size size, double t) {
    final rnd = _random;
    for (var i = 0; i < (compact ? 6 : 10); i++) {
      final depth = rnd.nextDouble();
      final phase = rnd.nextDouble() * 2 * pi;
      final span = (compact ? 9 : 13) + 11 * depth;
      final direction = i.isEven ? 1 : -1;
      final x = _loop(rnd.nextDouble(), direction * t * (22 + 34 * depth),
          size.width, span);
      final y = topInset +
          (size.height - topInset) * (0.06 + 0.6 * rnd.nextDouble()) +
          sin(t * 1.3 + phase) * 10;
      canvas
        ..save()
        ..translate(x, y)
        ..scale(span)
        ..drawPath(
            _bat(sin(t * 9 + phase)),
            Paint()
              ..color =
                  const Color(0xFFA58BD6).withValues(alpha: 0.45 + 0.4 * depth))
        ..restore();
    }
  }

  /// Pipistrello con ali larghe 2, centrato; [flap] tra -1 e 1.
  static Path _bat(double flap) {
    final tip = -0.15 - 0.4 * flap;
    final path = Path()
      ..addOval(Rect.fromCenter(
          center: const Offset(0, 0.02), width: 0.26, height: 0.46));
    for (final s in const [-1.0, 1.0]) {
      path
        ..moveTo(0, -0.12)
        ..quadraticBezierTo(s * 0.45, tip - 0.25, s, tip)
        ..quadraticBezierTo(s * 0.76, tip * 0.5 + 0.02, s * 0.64, 0.16)
        ..quadraticBezierTo(s * 0.46, 0, s * 0.32, 0.2)
        ..quadraticBezierTo(s * 0.18, 0.06, 0, 0.18)
        ..close()
        ..moveTo(s * 0.02, -0.16)
        ..lineTo(s * 0.12, -0.34)
        ..lineTo(s * 0.13, -0.08)
        ..close();
    }
    return path;
  }

  void _pumpkins(Canvas canvas, Size size, double t) {
    final spots = compact
        ? const [(0.10, 17.0), (0.90, 20.0)]
        : const [(0.13, 27.0), (0.72, 20.0), (0.87, 34.0)];
    for (final (x, r) in spots) {
      // Fiammella: due onde lente sovrapposte, senza lampeggi.
      final flame =
          0.75 + 0.15 * sin(t * 5 + x * 20) + 0.1 * sin(t * 7.7 + x * 9);
      canvas
        ..save()
        ..translate(size.width * x, size.height - r * 0.92)
        ..scale(r);
      _soft(
          canvas, Offset.zero, 2.1, 2.1, const Color(0xFFFF8A1E), 0.45 * flame);
      final paint = Paint()..color = const Color(0xFF4E7A2B);
      canvas.drawPath(
          Path()
            ..moveTo(-0.12, -0.68)
            ..quadraticBezierTo(-0.06, -0.95, 0.16, -1.05)
            ..lineTo(0.26, -0.92)
            ..quadraticBezierTo(0.12, -0.85, 0.13, -0.66)
            ..close(),
          paint);
      for (final (dx, w, color) in const [
        (-0.55, 0.9, Color(0xFFC4570B)),
        (0.55, 0.9, Color(0xFFC4570B)),
        (-0.28, 0.95, Color(0xFFE26A10)),
        (0.28, 0.95, Color(0xFFE26A10)),
        (0.0, 0.85, Color(0xFFF57F1C)),
      ]) {
        paint.color = color;
        canvas.drawOval(
            Rect.fromCenter(center: Offset(dx, 0), width: w, height: 1.5),
            paint);
      }
      paint.color =
          Color.lerp(const Color(0xFFFFB300), const Color(0xFFFFF176), flame)!;
      final face = Path();
      for (final s in const [-1.0, 1.0]) {
        face
          ..moveTo(s * 0.18, -0.1)
          ..lineTo(s * 0.52, -0.1)
          ..lineTo(s * 0.35, -0.38)
          ..close();
      }
      face
        ..moveTo(-0.55, 0.12)
        ..quadraticBezierTo(0, 0.42, 0.55, 0.12)
        ..quadraticBezierTo(0.3, 0.56, 0.12, 0.54)
        ..lineTo(0.08, 0.42)
        ..lineTo(-0.08, 0.42)
        ..lineTo(-0.12, 0.54)
        ..quadraticBezierTo(-0.3, 0.56, -0.55, 0.12)
        ..close();
      canvas
        ..drawPath(face, paint)
        ..restore();
    }
  }

  void _fog(Canvas canvas, Size size, double t) {
    final rnd = _random;
    final height = compact ? 34.0 : 70.0;
    const banks = 6;
    for (var i = 0; i < banks; i++) {
      final half = size.width * (0.4 + 0.2 * rnd.nextDouble());
      // Banchi distribuiti in modo regolare, alla stessa velocità: non si
      // ammassano mai in un punto.
      final x = _loop(i / banks, t * 9, size.width, half);
      final y = size.height - height * (0.1 + 0.4 * rnd.nextDouble());
      _soft(canvas, Offset(x, y), half, height, const Color(0xFFCFC3E6), 0.2);
    }
  }

  // ── Pasqua ────────────────────────────────────────────────────

  void _petals(Canvas canvas, Size size, double t) {
    final rnd = _random;
    final petal = Path()
      ..moveTo(0, -1)
      ..quadraticBezierTo(0.85, -0.45, 0.15, 0.95)
      ..lineTo(0, 0.78)
      ..lineTo(-0.15, 0.95)
      ..quadraticBezierTo(-0.85, -0.45, 0, -1)
      ..close();
    for (var i = 0; i < (compact ? 20 : 36); i++) {
      final depth = rnd.nextDouble();
      final phase = rnd.nextDouble() * 2 * pi;
      final x = rnd.nextDouble() * size.width +
          sin(t * 0.8 + phase) * (10 + 16 * depth);
      final y = _loop(rnd.nextDouble(), t * (12 + 24 * depth), size.height);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(phase + sin(t * 0.9 + phase) * 1.2)
        // Il petalo si gira su se stesso mentre cade.
        ..scale((3 + 4 * depth) * (0.45 + 0.55 * cos(t * 1.1 + phase).abs()),
            3 + 4 * depth)
        ..drawPath(
            petal,
            Paint()
              ..color = Color.lerp(const Color(0xFFFF9EC4),
                      const Color(0xFFFFE3EE), rnd.nextDouble())!
                  .withValues(alpha: 0.4 + 0.45 * depth))
        ..restore();
    }
  }

  void _eggs(Canvas canvas, Size size, double t) {
    final spots = compact
        ? const [(0.07, 11.0), (0.16, 14.0), (0.86, 14.0), (0.95, 11.0)]
        : const [(0.09, 17.0), (0.21, 23.0), (0.79, 20.0), (0.91, 26.0)];
    const colors = [
      (Color(0xFF7FD3FF), Color(0xFFFFF3B0)),
      (Color(0xFFFF9EC4), Color(0xFFFFFFFF)),
      (Color(0xFFFFE066), Color(0xFFFF8A65)),
      (Color(0xFFB79CFF), Color(0xFFC8F7C5)),
    ];
    final egg = Path()
      ..moveTo(0, -1.3)
      ..cubicTo(0.6, -1.3, 0.95, -0.35, 0.95, 0.15)
      ..cubicTo(0.95, 0.75, 0.52, 1.05, 0, 1.05)
      ..cubicTo(-0.52, 1.05, -0.95, 0.75, -0.95, 0.15)
      ..cubicTo(-0.95, -0.35, -0.6, -1.3, 0, -1.3)
      ..close();
    for (final (i, (x, r)) in spots.indexed) {
      final (base, trim) = colors[i];
      final paint = Paint()..color = base;
      canvas
        ..save()
        ..translate(size.width * x, size.height - r * 1.05)
        ..rotate(i.isEven ? -0.14 : 0.12)
        ..scale(r)
        ..drawPath(egg, paint)
        ..clipPath(egg);
      final zigzag = Path()..moveTo(-1, 0.1);
      for (var k = 1; k <= 8; k++) {
        zigzag.lineTo(-1 + k * 0.25, k.isOdd ? -0.12 : 0.1);
      }
      canvas.drawPath(
          zigzag,
          Paint()
            ..color = trim
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.13);
      paint.color = trim;
      for (var k = -2; k <= 2; k++) {
        canvas
          ..drawCircle(Offset(k * 0.36, 0.5), 0.1, paint)
          ..drawCircle(Offset(k * 0.3, -0.55), 0.08, paint);
      }
      paint.color = Colors.white.withValues(alpha: 0.35);
      canvas
        ..drawOval(const Rect.fromLTWH(-0.55, -0.95, 0.3, 0.55), paint)
        ..restore();
    }

    // Erba davanti alle uova, mossa appena dal vento.
    final rnd = _random;
    final height = compact ? 9.0 : 16.0;
    final blade = Paint();
    for (var x = -4.0; x < size.width + 4; x += compact ? 5 : 6) {
      final h = height * (0.55 + 0.6 * rnd.nextDouble());
      final lean =
          (rnd.nextDouble() - 0.5) * 5 + sin(t * 1.2 + x * 0.05) * h * 0.14;
      blade.color = Color.lerp(
          const Color(0xFF2E7D32), const Color(0xFF66BB6A), rnd.nextDouble())!;
      canvas.drawPath(
          Path()
            ..moveTo(x - 2.4, size.height)
            ..quadraticBezierTo(
                x, size.height - h * 0.5, x + lean, size.height - h)
            ..quadraticBezierTo(
                x + 2, size.height - h * 0.4, x + 3, size.height)
            ..close(),
          blade);
    }
  }

  // ── Estate ────────────────────────────────────────────────────

  void _sun(Canvas canvas, Size size, double t) {
    final sun = Offset(size.width * 0.88, topInset + (compact ? 18 : 46));
    final reach = compact ? size.width * 0.75 : size.width * 1.1;
    final breath = 0.9 + 0.1 * sin(t * 0.8);
    final area = Rect.fromCircle(center: sun, radius: reach);
    canvas.drawRect(
        area,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFFF3C4).withValues(alpha: 0.75 * breath),
            const Color(0xFFFFC04D).withValues(alpha: 0.32 * breath),
            const Color(0xFFFF8A3D).withValues(alpha: 0.12 * breath),
            const Color(0xFFFF8A3D).withValues(alpha: 0),
          ], stops: const [
            0,
            0.14,
            0.45,
            1
          ]).createShader(area));

    final ray = Paint()
      ..shader = RadialGradient(colors: [
        const Color(0xFFFFE9A8).withValues(alpha: 0.11),
        const Color(0xFFFFE9A8).withValues(alpha: 0),
      ]).createShader(Rect.fromCircle(center: Offset.zero, radius: reach));
    canvas
      ..save()
      ..translate(sun.dx, sun.dy)
      ..rotate(t * 0.04);
    for (var i = 0; i < 12; i++) {
      final half = i.isEven ? 0.07 : 0.04;
      canvas
        ..drawPath(
            Path()
              ..moveTo(0, 0)
              ..lineTo(cos(half) * reach, sin(half) * reach)
              ..lineTo(cos(half) * reach, -sin(half) * reach)
              ..close(),
            ray)
        ..rotate(pi / 6);
    }
    canvas.restore();

    // Riflessi dell'obiettivo, sulla linea dal sole verso il centro.
    final toCentre = size.center(Offset.zero) - sun;
    for (final (k, r, color, alpha) in const [
      (0.55, 9.0, Color(0xFFFFD27A), 0.16),
      (1.05, 20.0, Color(0xFF7FE0C3), 0.09),
      (1.45, 12.0, Color(0xFFFFA36B), 0.14),
      (1.85, 28.0, Color(0xFFFFE9A8), 0.08),
    ]) {
      canvas.drawCircle(sun + toCentre * k, compact ? r * 0.8 : r * 1.4,
          Paint()..color = color.withValues(alpha: alpha * breath));
    }
  }

  void _motes(Canvas canvas, Size size, double t) {
    final rnd = _random;
    for (var i = 0; i < (compact ? 22 : 40); i++) {
      final depth = rnd.nextDouble();
      final phase = rnd.nextDouble() * 2 * pi;
      final at = Offset(
          rnd.nextDouble() * size.width + sin(t * 0.5 + phase) * 14,
          _loop(rnd.nextDouble(), -t * (6 + 14 * depth), size.height));
      final alpha = (0.25 + 0.5 * depth) * (0.6 + 0.4 * sin(t * 1.4 + phase));
      final r = 2 + 4 * depth;
      _soft(canvas, at, r, r, const Color(0xFFFFE3A6), alpha);
    }
  }
}

/// Neve posata sul bordo alto di una card con angoli arrotondati.
class SnowCapPainter extends CustomPainter {
  const SnowCapPainter();

  /// Quanto scende ogni sbuffo: resta sopra il contenuto della card.
  static const _drips = [6.0, 9.0, 5.0, 8.0, 4.5, 9.5, 6.0, 8.5, 5.0];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final path = Path()
      ..moveTo(1, 13)
      ..quadraticBezierTo(1, -3, 17, -4);
    const bumps = 4;
    final bump = (w - 34) / bumps;
    for (var i = 0; i < bumps; i++) {
      path.quadraticBezierTo(
          17 + bump * (i + 0.5), i.isEven ? -10 : -7, 17 + bump * (i + 1), -4);
    }
    path.quadraticBezierTo(w - 1, -3, w - 1, 13);
    final step = (w - 2) / _drips.length;
    for (final (i, drip) in _drips.indexed) {
      final x = w - 1 - step * i;
      final end = i == _drips.length - 1 ? 13.0 : 3.0;
      path.cubicTo(
          x - step * 0.1, drip + 3, x - step * 0.75, drip + 3, x - step, end);
    }
    path.close();
    canvas
      ..drawPath(path.shift(const Offset(0, 1.5)),
          Paint()..color = const Color(0xFF7D93A8).withValues(alpha: 0.55))
      ..drawPath(path, Paint()..color = const Color(0xFFF4F9FF));
  }

  @override
  bool shouldRepaint(SnowCapPainter oldDelegate) => false;
}
