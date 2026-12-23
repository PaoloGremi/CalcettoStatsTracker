import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/util/seasonal_theme.dart';
import '../services/data_service.dart';
import '../services/festive_event.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/seasonal_overlay.dart';
import 'home_screen.dart';
import 'settings_screen.dart' show AppSettings, parseBirthDate;

class SplashScreen extends StatefulWidget {
  /// Forza un tema stagionale specifico, bypassando [resolveSeasonalTheme].
  /// Utile solo per QA manuale (es. `SplashScreen(debugForceTheme: ...)`
  /// temporaneo in main.dart) — non usato in produzione.
  final SeasonalTheme? debugForceTheme;

  /// Data da usare per le ricorrenze al posto di oggi: solo per prove.
  final DateTime? debugToday;

  const SplashScreen({super.key, this.debugForceTheme, this.debugToday});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _shieldCtrl;
  late final AnimationController _textCtrl;
  late final AnimationController _overlayCtrl;

  late final Animation<double> _shieldScale;
  late final Animation<double> _shieldOpacity;
  late final Animation<Offset> _shieldSlide;

  late final Animation<double> _titleOpacity;
  late final Animation<double> _subtitleOpacity;

  late final Animation<double> _overlayOpacity;

  late SeasonalTheme _seasonalTheme =
      widget.debugForceTheme ?? SeasonalTheme.none;

  @override
  void initState() {
    super.initState();

    if (widget.debugForceTheme == null &&
        context.read<ThemeController>().decorations) {
      _resolveTheme();
    }

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _shieldCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));

    _shieldScale =
        CurvedAnimation(parent: _shieldCtrl, curve: Curves.elasticOut)
          ..drive(Tween(begin: 0.4, end: 1.0));

    _shieldOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
            parent: _shieldCtrl,
            curve: const Interval(0.0, 0.5, curve: Curves.easeIn)));

    _shieldSlide = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero)
        .animate(
            CurvedAnimation(parent: _shieldCtrl, curve: Curves.easeOutCubic));

    _textCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));

    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(
        parent: _textCtrl,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOut)));

    _subtitleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
            parent: _textCtrl,
            curve: const Interval(0.3, 1.0, curve: Curves.easeOut)));

    _overlayCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));

    _overlayOpacity = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _overlayCtrl, curve: Curves.easeIn));

    _runSequence();
  }

  /// Le preferenze sono già in memoria da `main()`: il tema arriva prima che
  /// compaia il logo.
  Future<void> _resolveTheme() async {
    final settings = await AppSettings.load();
    if (!mounted) return;
    final data = context.read<DataService>();
    final event = resolveFestiveEvent(
      now: widget.debugToday,
      birthDate: parseBirthDate(settings.birthDate),
      player: data.getPlayerById(settings.mainPlayerId ?? ''),
      matches: data.getAllMatches(),
    );
    setState(() => _seasonalTheme = event.theme);
  }

  Future<void> _runSequence() async {
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;
    await _shieldCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    await _textCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    await _overlayCtrl.forward();
    if (!mounted) return;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const HomeScreen(),
        transitionDuration: Duration.zero,
      ),
    );
  }

  @override
  void dispose() {
    _shieldCtrl.dispose();
    _textCtrl.dispose();
    _overlayCtrl.dispose();
    super.dispose();
  }

  /// Colore del glow dietro il logo, in tema con la stagione corrente.
  /// [SeasonalTheme.none] riproduce lo stesso oro usato prima di introdurre
  /// gli effetti stagionali: nessuna regressione visiva fuori stagione.
  Color _seasonalGlowColor(SeasonalTheme theme) => switch (theme) {
        SeasonalTheme.christmas => AppTheme.accentRed,
        SeasonalTheme.halloween => AppTheme.accentOrange,
        SeasonalTheme.summer => AppTheme.accentBlue,
        SeasonalTheme.easter => AppTheme.accentGreen,
        SeasonalTheme.newYear => AppTheme.accentBlue,
        SeasonalTheme.carnival => AppTheme.accentOrange,
        SeasonalTheme.birthday => AppTheme.accentRed,
        SeasonalTheme.anniversary || SeasonalTheme.none => AppTheme.accentGold,
      };

  String get _tagline => switch (_seasonalTheme) {
        SeasonalTheme.christmas => '⚽ BUONE FESTE',
        SeasonalTheme.easter => '⚽ BUONA PASQUA',
        SeasonalTheme.newYear => '⚽ BUON ANNO',
        SeasonalTheme.carnival => '⚽ BUON CARNEVALE',
        SeasonalTheme.birthday => '⚽ BUON COMPLEANNO',
        SeasonalTheme.anniversary => '⚽ BUON ANNIVERSARIO',
        _ => '⚽ EMOZIONI DA SEGNARE',
      };

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Sfondo ───────────────────────────────────────────
          Image.asset(
            'assets/images/backgroundStadium.png',
            fit: BoxFit.cover,
          ),

          // ── Overlay gradiente ─────────────────────────────────
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.55),
                  const Color(0xFF001a00).withValues(alpha: 0.85),
                  Colors.black.withValues(alpha: 0.92),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),

          // ── Linee campo decorative ────────────────────────────
          CustomPaint(
            painter: _FieldLinesPainter(),
            size: size,
          ),

          // ── Effetti stagionali (neve, uova, zucche, sole...) ──
          SeasonalOverlay(
            theme: _seasonalTheme,
            topInset: MediaQuery.viewPaddingOf(context).top,
          ),

          // ── Contenuto centrale ────────────────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Spacer(flex: 2),

                        // Scudo animato
                        SlideTransition(
                          position: _shieldSlide,
                          child: FadeTransition(
                            opacity: _shieldOpacity,
                            child: ScaleTransition(
                              scale: _shieldScale,
                              child: SizedBox(
                                width: size.width * 0.52,
                                height: size.width * 0.52,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: size.width * 0.45,
                                      height: size.width * 0.45,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: _seasonalGlowColor(
                                                    _seasonalTheme)
                                                .withValues(alpha: 0.35),
                                            blurRadius: 60,
                                            spreadRadius: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Image.asset(
                                      'assets/icons/logo-removebg.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),

                        // Titolo
                        FadeTransition(
                          opacity: _titleOpacity,
                          child: Text(
                            'CHAMPIONS',
                            style: TextStyle(
                              color: AppTheme.accentGold,
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 8,
                              height: 1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FadeTransition(
                          opacity: _titleOpacity,
                          child: const Text(
                            'CALCETTO STATS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 5,
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Sottotitolo
                        FadeTransition(
                          opacity: _subtitleOpacity,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 5),
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color: AppTheme.accentGreen
                                      .withValues(alpha: 0.5)),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _tagline,
                              style: TextStyle(
                                color: AppTheme.accentGreen,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 3,
                              ),
                            ),
                          ),
                        ),

                        const Spacer(flex: 3),

                        // Indicatore di caricamento
                        FadeTransition(
                          opacity: _subtitleOpacity,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 48),
                            child: SizedBox(
                              width: 120,
                              child: LinearProgressIndicator(
                                backgroundColor: Colors.white10,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    AppTheme.accentGreen
                                        .withValues(alpha: 0.7)),
                                minHeight: 2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          // ── Flash nero per transizione ────────────────────────
          FadeTransition(
            opacity: _overlayOpacity,
            child: Container(color: Colors.black),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Painter per le linee campo decorative
// ─────────────────────────────────────────────────────────────
class _FieldLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final cx = size.width / 2;
    final cy = size.height / 2;

    canvas.drawCircle(Offset(cx, cy), size.width * 0.22, paint);

    final dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), 4, dotPaint);

    canvas.drawLine(Offset(0, cy), Offset(size.width, cy), paint);

    final areaW = size.width * 0.55;
    final areaH = size.height * 0.12;
    canvas.drawRect(
      Rect.fromLTWH((size.width - areaW) / 2, 0, areaW, areaH),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
          (size.width - areaW) / 2, size.height - areaH, areaW, areaH),
      paint,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}
