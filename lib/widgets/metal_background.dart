import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Static anodized-aluminum backdrop: a soft vertical light falloff and a tiled,
/// pre-generated grain texture localized strictly to the upper portion of the screen.
///
/// Layout choreography:
/// * Grain and top illumination are vivid at the top (header and digital VFD display).
/// * Fades / covers starting at the lower edge of the display with numbers (~[fadeStartPx]).
/// * Fully covered by solid [deepMetal] (#171A24) at the top edge of the filter tabs (~[fadeEndPx]).
/// * From the tabs downwards (feed, bottom bar), the background is 100% solid color with zero grain.
///
/// Performance notes:
/// * The grain is a tiny 256x256 asset decoded once and cached by [ImageCache];
///   it is only tiled down to [fadeEndPx] instead of the full screen height.
/// * The backdrop lives in its own [RepaintBoundary] layer behind [child], so
///   scrolling lists and animations above it never cause it to be repainted.
class MetalBackground extends StatelessWidget {
  /// Shared texture provider so every screen hits the same cached image.
  static const AssetImage grainTexture = AssetImage('assets/textures/aluminum_grain.png');

  /// Gradient stops emulating light falling onto the metal panel strictly from above.
  static const Color topLight = Color(0xFF282F3E);   // Header subtle illumination
  static const Color displayZone = Color(0xFF202431); // Soft falloff around the VFD display
  static const Color deepMetal = Color(0xFF171A24);   // Main base anodized aluminum color (#171A24)

  final Widget child;

  /// Overall grain visibility in the upper area (0 = invisible, 1 = full texture strength).
  final double grainOpacity;

  /// Size of one texture pixel in logical pixels.
  final double grainSize;

  /// Tint applied to the lightening grain specks.
  final Color grainTint;

  /// Distance in logical pixels from the top (excluding safe area padding) where the grain
  /// starts being covered by the solid base color. Defaults to 295.0 (bottom edge of VFD display).
  final double fadeStartPx;

  /// Distance in logical pixels from the top (excluding safe area padding) where the grain
  /// is completely covered by the solid base color. Defaults to 405.0 (top edge of filter tabs).
  final double fadeEndPx;

  const MetalBackground({
    super.key,
    required this.child,
    this.grainOpacity = 0.10,
    this.grainSize = 0.75,
    this.grainTint = const Color(0xFF9EACB8),
    this.fadeStartPx = 295.0,
    this.fadeEndPx = 405.0,
  });

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final totalHeight = constraints.maxHeight;
              if (totalHeight <= 0 || !totalHeight.isFinite) {
                return const ColoredBox(color: deepMetal);
              }

              final startY = (safeTop + fadeStartPx).clamp(0.0, totalHeight);
              final endY = (safeTop + fadeEndPx).clamp(startY, totalHeight);

              return Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Solid base anodized aluminum metal across the entire screen
                  const ColoredBox(
                    key: ValueKey('metal_background_surface'),
                    color: deepMetal,
                  ),

                  // 2. Grain and lighting layer, strictly bounded to the upper section
                  if (endY > 0)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: endY,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Top lighting falloff
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: const [topLight, displayZone, deepMetal],
                                stops: [
                                  0.0,
                                  (startY * 0.55 / endY).clamp(0.0, 1.0),
                                  1.0,
                                ],
                              ),
                            ),
                          ),

                          // Tiled grain texture
                          DecoratedBox(
                            decoration: BoxDecoration(
                              image: DecorationImage(
                                image: grainTexture,
                                repeat: ImageRepeat.repeat,
                                alignment: Alignment.topLeft,
                                scale: 1.0 / grainSize,
                                opacity: grainOpacity,
                                filterQuality: FilterQuality.medium,
                                colorFilter: ColorFilter.mode(grainTint, BlendMode.modulate),
                              ),
                            ),
                          ),

                          // Covering gradient: transparent above startY (bottom of VFD display),
                          // smoothly covering grain until 100% opaque deepMetal at endY (top of tabs).
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: const [
                                  Colors.transparent,
                                  Colors.transparent,
                                  deepMetal,
                                ],
                                stops: [
                                  0.0,
                                  (startY / endY).clamp(0.0, 1.0),
                                  1.0,
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        child,
      ],
    );
  }
}
