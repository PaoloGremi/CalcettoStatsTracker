import 'package:flutter/material.dart';

import '../services/festive_event.dart';

/// Augurio per una ricorrenza personale, sopra la foto dello stadio in home.
/// Se [event] non ha un testo non occupa spazio.
class FestiveGreeting extends StatelessWidget {
  const FestiveGreeting({super.key, required this.event});

  final FestiveEvent event;

  static const _shadows = [Shadow(color: Colors.black, blurRadius: 6)];

  @override
  Widget build(BuildContext context) {
    final title = event.title;
    if (title == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      // Un nome lungo o il testo grande rimpiccioliscono, senza andare a capo:
      // sotto c'è la card del giocatore.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFFFFD700),
                fontSize: 16,
                fontWeight: FontWeight.w900,
                shadows: _shadows,
              ),
            ),
            if (event.subtitle != null)
              Text(
                event.subtitle!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  shadows: _shadows,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
