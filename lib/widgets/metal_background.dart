import 'package:flutter/material.dart';
import '../services/theme_service.dart';

/// Static backdrop with a pre-rendered header wallpaper from [ThemeService]
/// localized strictly to the upper portion of the screen, seamlessly meeting the
/// solid [deepMetal] (#171A24) surface below.
class MetalBackground extends StatelessWidget {
  /// Default header wallpaper asset.
  static const String wallpaperAsset = 'assets/textures/wallpaper1.webp';

  /// Main base anodized aluminum color (#171A24) used below the header zone.
  static const Color deepMetal = Color(0xFF171A24);

  final Widget child;

  /// Kept for backwards compatibility with existing callers.
  final double grainOpacity;
  final double grainSize;
  final Color grainTint;
  final double fadeStartPx;

  /// Distance in logical pixels from the top (excluding safe area padding)
  /// spanned by the upper wallpaper zone. Defaults to 407.0 (top edge of filter tabs).
  final double fadeEndPx;

  const MetalBackground({
    super.key,
    required this.child,
    this.grainOpacity = 0.10,
    this.grainSize = 0.75,
    this.grainTint = const Color(0xFF9EACB8),
    this.fadeStartPx = 295.0,
    this.fadeEndPx = 407.0,
  });

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;

    return ValueListenableBuilder<AppThemePreset>(
      valueListenable: ThemeService.currentTheme,
      builder: (context, theme, _) {
        final baseColor = theme.deepMetalColor;

        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final totalHeight = constraints.maxHeight;
                  if (totalHeight <= 0 || !totalHeight.isFinite) {
                    return ColoredBox(color: baseColor);
                  }

                  final endY = (safeTop + fadeEndPx).clamp(0.0, totalHeight);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // 1. Solid base color (#171A24) across the entire screen
                      ColoredBox(
                        key: const ValueKey('metal_background_surface'),
                        color: baseColor,
                      ),

                      // 2. Single non-tiled header wallpaper in the upper section with smooth bottom alpha fade
                      if (endY > 0)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: endY,
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (Rect bounds) {
                              return const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFFFFFFFF),
                                  Color(0xFFFFFFFF),
                                  Color(0x00FFFFFF),
                                ],
                                stops: [0.0, 0.55, 1.0],
                              ).createShader(bounds);
                            },
                            child: Image.asset(
                              theme.wallpaperAsset,
                              key: ValueKey('metal_background_wallpaper_${theme.id}'),
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              filterQuality: FilterQuality.medium,
                            ),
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
      },
    );
  }
}
