import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Wraps the application on Web desktop viewports in a centered, fixed-aspect
/// calculator frame with smart scaling for high-resolution (4K) monitors.
class WebFrameWrapper extends StatelessWidget {
  final Widget child;

  const WebFrameWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return child;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // On actual mobile device browsers or narrow viewports, utilize full screen
        if (constraints.maxWidth <= 480) {
          return child;
        }

        // Base calculator dimensions matching macOS MainFlutterWindow
        const baseWidth = 450.0;
        const baseHeight = 900.0;

        // Adaptive scaling for large/4K desktop viewports
        double scale = 1.0;
        if (constraints.maxHeight >= 1400 || constraints.maxWidth >= 3000) {
          scale = 1.25; // 4K / ultra-wide displays (562.5 x 1125 pt)
        } else if (constraints.maxHeight >= 1200) {
          scale = 1.15; // 1440p / iMac 24" displays (517.5 x 1035 pt)
        }

        var targetWidth = baseWidth * scale;
        var targetHeight = baseHeight * scale;

        // Ensure frame never overflows the browser window vertically (leaving comfortable margin)
        final maxAllowedHeight = constraints.maxHeight - 32;
        if (targetHeight > maxAllowedHeight && maxAllowedHeight > 400) {
          final ratio = maxAllowedHeight / targetHeight;
          targetHeight = maxAllowedHeight;
          targetWidth *= ratio;
        }

        final frameSize = Size(targetWidth, targetHeight);

        return Container(
          color: const Color(0xFF0D0F17), // Deep matte backdrop around floating frame
          alignment: Alignment.center,
          child: Container(
            width: targetWidth,
            height: targetHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFF171A24),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 40,
                  spreadRadius: 2,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: frameSize,
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

