import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/util/seasonal_theme.dart';
import 'seasonal_painters.dart';

/// Decorazione animata di una festività, da posare sopra la foto dello stadio
/// e dietro al contenuto: a tutto schermo all'avvio, [compact] in home.
///
/// Con "Riduci movimento" attivo resta ferma. In una schermata coperta da
/// un'altra il ticker si sospende da solo (`TickerMode`).
class SeasonalOverlay extends StatefulWidget {
  const SeasonalOverlay({
    super.key,
    required this.theme,
    this.compact = false,
    this.topInset = 0,
  });

  final SeasonalTheme theme;
  final bool compact;
  final double topInset;

  @override
  State<SeasonalOverlay> createState() => _SeasonalOverlayState();
}

class _SeasonalOverlayState extends State<SeasonalOverlay>
    with SingleTickerProviderStateMixin {
  final _seconds = ValueNotifier<double>(0);
  late final Ticker _ticker =
      createTicker((elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateTicker();
  }

  @override
  void didUpdateWidget(SeasonalOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateTicker();
  }

  void _updateTicker() {
    final animate = widget.theme != SeasonalTheme.none &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate == _ticker.isActive) return;
    animate ? _ticker.start() : _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.theme == SeasonalTheme.none) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: SeasonalScenePainter(
            theme: widget.theme,
            time: _seconds,
            compact: widget.compact,
            topInset: widget.topInset,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}
