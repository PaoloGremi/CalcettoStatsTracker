import 'dart:io';

import 'package:flutter/material.dart';

/// Testata con la foto del campo scurita e il nome sopra, condivisa tra la
/// card di una partita e quella di un campo. Senza foto usa lo sfondo
/// generico col pallone.
class FieldHeader extends StatelessWidget {
  const FieldHeader({
    super.key,
    required this.imagePath,
    required this.name,
    this.trailing,
  });

  static const fallbackAsset = 'assets/images/sfondoPalloneGenerico.png';

  final String? imagePath;
  final String name;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    return SizedBox(
      height: 88,
      child: Stack(
        fit: StackFit.expand,
        children: [
          path != null && File(path).existsSync()
              ? Image.file(File(path), fit: BoxFit.cover)
              : Image.asset(fallbackAsset, fit: BoxFit.cover),

          // Overlay scurito
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.3),
                  Colors.black.withValues(alpha: 0.82),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.sports_soccer, color: Colors.white, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    name.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 10),
                  trailing!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
