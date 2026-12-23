part of 'seasonal_painters.dart';

/// Scene delle ricorrenze: compleanno, anniversario della prima partita,
/// Capodanno e Carnevale.
extension _EventScenes on SeasonalScenePainter {
  static const _party = [
    Color(0xFFFF4D6D),
    Color(0xFFFFD54A),
    Color(0xFF36E07C),
    Color(0xFF4FB6FF),
    Color(0xFFB57BFF),
    Color(0xFFFF9A3D),
  ];

  static const _golds = [
    Color(0xFFFFD700),
    Color(0xFFFFE98A),
    Color(0xFFE0A526),
    Color(0xFFFFF6D6),
  ];

  /// Posizione orizzontale (0–1): in home la card copre il centro, quindi
  /// gli elementi grandi stanno ai lati.
  double _side(Random rnd, int i) {
    final u = rnd.nextDouble();
    if (!compact) return 0.06 + 0.88 * u;
    return i.isEven ? 0.05 + 0.17 * u : 0.78 + 0.17 * u;
  }

  // ── Coriandoli ────────────────────────────────────────────────

  void _confetti(Canvas canvas, Size size, double t, List<Color> colors) {
    final rnd = _random;
    final paint = Paint();
    for (var i = 0; i < (compact ? 44 : 84); i++) {
      final depth = rnd.nextDouble();
      final phase = rnd.nextDouble() * 2 * pi;
      final x = rnd.nextDouble() * size.width +
          sin(t * 0.9 + phase) * (6 + 12 * depth);
      final y = SeasonalScenePainter._loop(
          rnd.nextDouble(), t * (18 + 34 * depth), size.height);
      final r = 2 + 2.6 * depth;
      paint.color =
          colors[i % colors.length].withValues(alpha: 0.5 + 0.45 * depth);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(phase + t * 0.8)
        // Si gira su se stesso mentre cade.
        ..scale(1, 0.25 + 0.75 * cos(t * 2.1 + phase).abs());
      if (i % 4 == 0) {
        canvas.drawCircle(Offset.zero, r, paint);
      } else {
        canvas.drawRect(
            Rect.fromCenter(
                center: Offset.zero, width: r * 2.2, height: r * 1.3),
            paint);
      }
      canvas.restore();
    }
  }

  // ── Compleanno ────────────────────────────────────────────────

  void _balloons(Canvas canvas, Size size, double t) {
    final rnd = _random;
    final count = compact ? 8 : 11;
    final string = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.05;
    for (var i = 0; i < count; i++) {
      final depth = rnd.nextDouble();
      final phase = rnd.nextDouble() * 2 * pi;
      final r = (compact ? 13.0 : 21.0) + (compact ? 6 : 11) * depth;
      // All'avvio stanno ai margini, per non passare dietro al titolo.
      final edge = 0.05 + (compact ? 0.17 : 0.05) * rnd.nextDouble();
      final x = (i.isEven ? edge : 1 - edge) * size.width +
          sin(t * 0.6 + phase) * (compact ? 6 : 4);
      // Salgono alla stessa velocità, a distanze regolari: non si ammassano.
      final y = SeasonalScenePainter._loop(
          i / count, -t * (compact ? 11 : 18), size.height, r * 4);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(sin(t * 0.8 + phase) * 0.09)
        ..scale(r)
        ..drawPath(
            Path()
              ..moveTo(0, 1.3)
              ..cubicTo(0.35, 1.9, -0.35, 2.4, 0.1 * sin(t + phase), 3.1),
            string);
      // Due palloncini, uno per lato, sono palloni da calcio.
      if (i == 2 || i == 5) {
        _football(canvas);
      } else {
        final color = _party[i % _party.length];
        final paint = Paint()..color = color;
        canvas
          ..drawPath(
              Path()
                ..moveTo(0, 1.1)
                ..lineTo(0.16, 1.36)
                ..lineTo(-0.16, 1.36)
                ..close(),
              paint)
          ..drawPath(
              Path()
                ..moveTo(0, -1.12)
                ..cubicTo(0.62, -1.12, 0.98, -0.65, 0.98, -0.1)
                ..cubicTo(0.98, 0.5, 0.42, 0.95, 0, 1.18)
                ..cubicTo(-0.42, 0.95, -0.98, 0.5, -0.98, -0.1)
                ..cubicTo(-0.98, -0.65, -0.62, -1.12, 0, -1.12)
                ..close(),
              paint);
        SeasonalScenePainter._soft(
            canvas, const Offset(-0.34, -0.48), 0.38, 0.46, Colors.white, 0.65);
      }
      canvas.restore();
    }
  }

  /// Pallone da calcio di raggio 1, centrato.
  static void _football(Canvas canvas) {
    const dark = Color(0xFF20242B);
    final white = Paint()..color = const Color(0xFFF7F9FC);
    final ink = Paint()..color = dark;
    final seam = Paint()
      ..color = dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.07;
    Offset polar(double r, double turns) =>
        Offset(sin(turns * 2 * pi) * r, -cos(turns * 2 * pi) * r);
    canvas
      ..save()
      ..drawCircle(Offset.zero, 1, white)
      ..clipPath(
          Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 1)))
      ..drawPath(
          Path()
            ..addPolygon(
                [for (var k = 0; k < 5; k++) polar(0.36, k / 5)], true),
          ink);
    for (var k = 0; k < 5; k++) {
      final u = k / 5;
      canvas
        ..drawLine(polar(0.36, u), polar(0.74, u), seam)
        ..drawLine(polar(0.74, u), polar(0.8, u + 0.1), seam)
        ..drawLine(polar(0.74, u), polar(0.8, u - 0.1), seam)
        ..drawPath(
            Path()
              ..addPolygon([
                polar(0.74, u),
                polar(0.88, u + 0.055),
                polar(1.1, u + 0.045),
                polar(1.1, u - 0.045),
                polar(0.88, u - 0.055),
              ], true),
            ink);
    }
    canvas.restore();
    SeasonalScenePainter._soft(
        canvas, const Offset(0.35, 0.45), 0.7, 0.6, Colors.black, 0.22);
  }

  // ── Anniversario ──────────────────────────────────────────────

  void _trophy(Canvas canvas, Size size, double t) {
    final r = compact ? 21.0 : 38.0;
    final at =
        Offset(size.width * (compact ? 0.115 : 0.8), size.height - r * 1.5);
    final glow = 0.85 + 0.15 * sin(t * 1.1);
    SeasonalScenePainter._soft(
        canvas, at, r * 2.6, r * 2.6, const Color(0xFFFFC83D), 0.5 * glow);
    const box = Rect.fromLTRB(-1, -1.3, 1, 1.4);
    final gold = Paint()
      ..shader = const LinearGradient(colors: [
        Color(0xFFB87A12),
        Color(0xFFFFD84F),
        Color(0xFFFFF3B8),
        Color(0xFFF2B927),
        Color(0xFF9C6410),
      ], stops: [
        0,
        0.28,
        0.42,
        0.65,
        1
      ]).createShader(box);
    final handle = Paint()
      ..color = const Color(0xFFDFA323)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.17;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(r);
    for (final s in const [-1.0, 1.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(s * 0.7, -0.95)
            ..cubicTo(s * 1.4, -1.05, s * 1.25, -0.1, s * 0.45, 0.05),
          handle);
    }
    canvas
      ..drawPath(
          Path()
            ..moveTo(-0.8, -1.2)
            ..lineTo(0.8, -1.2)
            ..cubicTo(0.78, -0.3, 0.55, 0.2, 0.16, 0.36)
            ..lineTo(0.13, 0.75)
            ..quadraticBezierTo(0.2, 0.92, 0.48, 0.98)
            ..lineTo(-0.48, 0.98)
            ..quadraticBezierTo(-0.2, 0.92, -0.13, 0.75)
            ..lineTo(-0.16, 0.36)
            ..cubicTo(-0.55, 0.2, -0.78, -0.3, -0.8, -1.2)
            ..close(),
          gold)
      ..drawOval(
          Rect.fromCenter(
              center: const Offset(0, -1.2), width: 1.6, height: 0.26),
          Paint()..color = const Color(0xFF8A5A0C))
      ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTRB(-0.62, 0.96, 0.62, 1.4),
              const Radius.circular(0.08)),
          Paint()..color = const Color(0xFF3A2A1C))
      ..drawRect(const Rect.fromLTRB(-0.32, 1.08, 0.32, 1.26), gold)
      ..drawPath(
          Path()
            ..addPolygon([
              for (var k = 0; k < 10; k++)
                Offset(sin(k * pi / 5) * (k.isEven ? 0.34 : 0.14),
                    -0.5 - cos(k * pi / 5) * (k.isEven ? 0.34 : 0.14)),
            ], true),
          Paint()..color = const Color(0xFFFFFBE6))
      ..restore();

    // Pallone dall'altro lato, a bilanciare.
    final b = compact ? 15.0 : 26.0;
    canvas
      ..save()
      ..translate(size.width * (compact ? 0.89 : 0.17), size.height - b * 1.15)
      ..rotate(0.35)
      ..scale(b);
    _football(canvas);
    canvas.restore();

    // Luccichii attorno alla coppa: si accendono e si spengono piano.
    final rnd = _random;
    final sparkle = Path()..moveTo(0, -1);
    for (var k = 1; k <= 4; k++) {
      final a = k * pi / 2;
      sparkle.quadraticBezierTo(0, 0, sin(a), -cos(a));
    }
    for (var i = 0; i < 6; i++) {
      final a = i / 6 * 2 * pi + rnd.nextDouble();
      final power = max(0.0, sin(t * 1.6 + i * 2.1));
      final where = at +
          Offset(cos(a), sin(a) * 0.95) * r * (1.25 + 0.4 * rnd.nextDouble());
      canvas
        ..save()
        ..translate(where.dx, where.dy)
        ..scale(r * 0.24 * power)
        ..drawPath(sparkle,
            Paint()..color = const Color(0xFFFFF8D8).withValues(alpha: power))
        ..restore();
    }
  }

  // ── Capodanno ─────────────────────────────────────────────────

  void _fireworks(Canvas canvas, Size size, double t) {
    const shells = 7;
    const rise = 0.24; // parte del ciclo in cui il razzo sale
    for (var i = 0; i < shells; i++) {
      final period = 3.8 + i * 0.37;
      // Sfasati: anche il primo fotogramma ne ha qualcuno già aperto.
      final cycles = t / period + 0.36 + i * 0.29;
      final u = cycles % 1;
      // Ogni lancio ha posto, colore e grandezza suoi.
      final rnd = Random(cycles.floor() * 31 + i * 977 + 5);
      final target = Offset(
          _side(rnd, i) * size.width,
          topInset +
              (size.height - topInset) * (compact ? 0.16 : 0.07) +
              size.height * (compact ? 0.42 : 0.3) * rnd.nextDouble());
      final color = _party[rnd.nextInt(_party.length)];
      final reach = (compact ? 40.0 : 78.0) * (0.75 + 0.5 * rnd.nextDouble());

      if (u < rise) {
        final v = Curves.easeOut.transform(u / rise);
        final y = size.height + 10 + (target.dy - size.height - 10) * v;
        canvas.drawLine(
            Offset(target.dx, y),
            Offset(target.dx, y + (compact ? 14 : 26) * (1 - v) + 2),
            Paint()
              ..color = const Color(0xFFFFE6A8).withValues(alpha: 0.8)
              ..strokeWidth = compact ? 1.4 : 2
              ..strokeCap = StrokeCap.round);
        continue;
      }

      final v = (u - rise) / (1 - rise);
      final open = 1 - pow(1 - v, 4).toDouble();
      final fade = pow(1 - v, 0.8).toDouble();
      // Alone tenue che nasce e muore piano: nessun lampo.
      SeasonalScenePainter._soft(canvas, target, reach * 1.3, reach * 1.3,
          color, 0.5 * fade * min(1, v * 8));
      final fall = Offset(0, reach * 0.42 * v * v);
      for (final (ring, rays) in const [(1.0, 22), (0.58, 13)]) {
        final trails = Path();
        final tips = <Offset>[];
        for (var k = 0; k < rays; k++) {
          final a = (k + rnd.nextDouble() * 0.5) / rays * 2 * pi;
          final far = reach * ring * (0.86 + 0.14 * rnd.nextDouble()) * open;
          final dir = Offset(cos(a), sin(a));
          final tip = target + dir * far + fall;
          final tail = target + dir * far * (0.55 + 0.4 * v) + fall * 0.6;
          trails
            ..moveTo(tail.dx, tail.dy)
            ..lineTo(tip.dx, tip.dy);
          tips.add(tip);
        }
        final hue = ring == 1 ? color : Color.lerp(color, Colors.white, 0.6)!;
        canvas.drawPath(
            trails,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = compact ? 1.4 : 2.0
              ..color = hue.withValues(alpha: 0.95 * fade));
        final dot = Paint()
          ..color =
              Color.lerp(hue, Colors.white, 0.55)!.withValues(alpha: fade);
        for (final p in tips) {
          canvas.drawCircle(p, compact ? 1.5 : 2.3, dot);
        }
      }
    }
  }

  // ── Carnevale ─────────────────────────────────────────────────

  void _streamers(Canvas canvas, Size size, double t) {
    final spots = compact
        ? const [0.03, 0.11, 0.2, 0.81, 0.89, 0.97]
        : const [0.05, 0.16, 0.29, 0.71, 0.84, 0.95];
    final rnd = _random;
    for (final (i, x) in spots.indexed) {
      final color = _party[i % _party.length];
      final length = (size.height - topInset) *
          ((compact ? 0.34 : 0.2) + (compact ? 0.24 : 0.16) * rnd.nextDouble());
      final width = compact ? 6.0 : 10.0;
      final turn = compact ? 17.0 : 27.0;
      final phase = rnd.nextDouble() * 2 * pi;
      // Stella filante arricciata: metà giro davanti, metà dietro, più scura.
      final front = Path(), back = Path();
      Offset at(double y) {
        final u = y / length;
        return Offset(
            x * size.width +
                sin(y / turn * 2 * pi + phase) * width * (0.5 + 0.5 * u) +
                sin(t * 0.9 + phase + u * 2) * 7 * u,
            topInset + y);
      }

      const step = 1.5;
      for (var y = 0.0; y < length; y += step) {
        final a = at(y), b = at(y + step);
        (cos(y / turn * 2 * pi + phase) > 0 ? front : back)
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      }
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = compact ? 2.8 : 4.4
        ..color = Color.lerp(color, Colors.black, 0.42)!;
      canvas
        ..drawPath(back, paint)
        ..drawPath(front, paint..color = color);
    }
  }

  void _masks(Canvas canvas, Size size, double t) {
    final r = compact ? 23.0 : 42.0;
    final spots = compact
        ? const [
            (0.12, -0.16, Color(0xFF8E3BD6), Color(0xFF36E07C)),
            (0.88, 0.16, Color(0xFFE02D5B), Color(0xFF4FB6FF)),
          ]
        : const [
            (0.18, -0.16, Color(0xFF8E3BD6), Color(0xFF36E07C)),
            (0.82, 0.16, Color(0xFFE02D5B), Color(0xFF4FB6FF)),
          ];
    const trim = Color(0xFFFFD54A);
    // Mascherina con i due occhi a mandorla ritagliati.
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(0, -0.34)
      ..cubicTo(0.3, -0.62, 0.8, -0.66, 1.12, -0.52)
      ..cubicTo(1.08, 0.12, 0.78, 0.5, 0.46, 0.46)
      ..cubicTo(0.24, 0.44, 0.14, 0.24, 0, 0.18)
      ..cubicTo(-0.14, 0.24, -0.24, 0.44, -0.46, 0.46)
      ..cubicTo(-0.78, 0.5, -1.08, 0.12, -1.12, -0.52)
      ..cubicTo(-0.8, -0.66, -0.3, -0.62, 0, -0.34)
      ..close();
    for (final s in const [-1.0, 1.0]) {
      mask
        ..moveTo(s * 0.22, 0.02)
        ..quadraticBezierTo(s * 0.46, -0.36, s * 0.8, -0.2)
        ..quadraticBezierTo(s * 0.62, 0.2, s * 0.22, 0.02)
        ..close();
    }
    final border = Paint()
      ..color = trim
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 0.075;
    for (final (i, (x, tilt, color, plume)) in spots.indexed) {
      canvas
        ..save()
        ..translate(size.width * x, size.height - r * (compact ? 0.85 : 1.1))
        ..rotate(tilt + sin(t * 0.9 + i * 2) * 0.05)
        ..scale(r);
      // Piume dietro la fronte, mosse appena.
      for (final (k, lean) in const [-0.5, 0.5, 0.0].indexed) {
        final tip = Offset(
            lean * 1.1 + sin(t * 1.3 + k + i) * 0.05, -1.5 + lean.abs() * 0.5);
        canvas.drawPath(
            Path()
              ..moveTo(0, -0.3)
              ..quadraticBezierTo(
                  lean * 0.8 - 0.32, tip.dy * 0.65, tip.dx, tip.dy)
              ..quadraticBezierTo(lean * 0.8 + 0.32, tip.dy * 0.55, 0, -0.3)
              ..close(),
            Paint()..color = k == 2 ? plume : Color.lerp(plume, trim, 0.55)!);
      }
      canvas
        ..drawPath(mask, Paint()..color = color)
        ..drawPath(mask, border)
        ..drawCircle(const Offset(0, -0.3), 0.13, Paint()..color = trim)
        ..drawCircle(const Offset(0, -0.3), 0.07,
            Paint()..color = const Color(0xFFFFFBE6))
        ..restore();
    }
  }
}
