import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Renders the official Lyhvar geometric monogram logo.
/// Features the signature dual-ribbon geometry with luminescent VFD-green
/// phosphor glow and 3D depth against dark surfaces.
class LyhvarLogo extends StatelessWidget {
  final double size;
  final bool glow;
  final Color? color;

  const LyhvarLogo({
    super.key,
    this.size = 24.0,
    this.glow = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          size: Size(size, size),
          painter: _LyhvarLogoPainter(
            glow: glow,
            overrideColor: color,
          ),
        ),
      ),
    );
  }
}

class _LyhvarLogoPainter extends CustomPainter {
  final bool glow;
  final Color? overrideColor;

  static Path? _cachedBackPath;
  static Path? _cachedFrontPath;

  _LyhvarLogoPainter({
    required this.glow,
    this.overrideColor,
  });

  static Path _getBackRibbonPath() {
    if (_cachedBackPath != null) return _cachedBackPath!;
    final path = Path();
    path.moveTo(284.16, 250.00);
    path.lineTo(271.35, 260.67);
    path.lineTo(258.54, 275.62);
    path.lineTo(256.40, 284.16);
    path.lineTo(269.21, 309.78);
    path.lineTo(282.02, 361.01);
    path.lineTo(286.29, 395.17);
    path.lineTo(286.29, 437.87);
    path.lineTo(388.76, 437.87);
    path.lineTo(388.76, 397.30);
    path.lineTo(328.99, 395.17);
    path.lineTo(326.85, 361.01);
    path.lineTo(316.18, 311.91);
    path.lineTo(297.00, 267.08);
    path.close();
    _cachedBackPath = path;
    return path;
  }

  static Path _getFrontRibbonPath() {
    if (_cachedFrontPath != null) return _cachedFrontPath!;
    final path = Path();
    path.moveTo(280.00, 64.16);
    path.lineTo(265.06, 59.89);
    path.lineTo(222.36, 62.02);
    path.lineTo(194.61, 76.97);
    path.lineTo(173.26, 104.72);
    path.lineTo(166.85, 126.07);
    path.lineTo(168.99, 164.49);
    path.lineTo(192.47, 209.33);
    path.lineTo(213.82, 230.67);
    path.lineTo(241.57, 200.79);
    path.lineTo(211.69, 158.09);
    path.lineTo(209.55, 128.20);
    path.lineTo(213.82, 119.66);
    path.lineTo(233.03, 102.58);
    path.lineTo(262.92, 102.58);
    path.lineTo(284.27, 121.80);
    path.lineTo(288.54, 145.28);
    path.lineTo(271.46, 181.57);
    path.lineTo(218.09, 241.35);
    path.lineTo(188.20, 290.45);
    path.lineTo(175.39, 331.01);
    path.lineTo(168.99, 388.65);
    path.lineTo(164.72, 397.30);
    path.lineTo(109.21, 397.30);
    path.lineTo(109.21, 437.87);
    path.lineTo(209.55, 437.87);
    path.lineTo(213.82, 363.15);
    path.lineTo(230.90, 301.24);
    path.lineTo(250.11, 269.21);
    path.lineTo(303.48, 209.33);
    path.lineTo(322.70, 177.30);
    path.lineTo(328.99, 155.96);
    path.lineTo(328.99, 126.07);
    path.lineTo(320.45, 100.45);
    path.lineTo(303.48, 79.10);
    path.close();
    _cachedFrontPath = path;
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final scaleX = size.width / 500.0;
    final scaleY = size.height / 500.0;

    canvas.save();
    canvas.scale(scaleX, scaleY);

    final backPath = _getBackRibbonPath();
    final frontPath = _getFrontRibbonPath();

    if (overrideColor != null) {
      final solidPaint = Paint()
        ..color = overrideColor!
        ..style = PaintingStyle.fill;

      canvas.drawPath(backPath, solidPaint);
      canvas.drawPath(frontPath, solidPaint);
      canvas.restore();
      return;
    }

    // 1. Neon phosphor glow layers across the entire logo (both ribbons)
    if (glow) {
      final combinedPath = Path()
        ..addPath(backPath, Offset.zero)
        ..addPath(frontPath, Offset.zero);

      final glowPaintWide = Paint()
        ..color = const Color(0x3310B981)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18)
        ..style = PaintingStyle.fill;
      canvas.drawPath(combinedPath, glowPaintWide);

      final glowPaintCore = Paint()
        ..color = const Color(0x6634D399)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..style = PaintingStyle.fill;
      canvas.drawPath(combinedPath, glowPaintCore);
    }

    // Shared radiant luminescent VFD emerald gradient for full ribbon continuity
    final ribbonGradient = ui.Gradient.linear(
      const Offset(160, 60),
      const Offset(330, 440),
      const [
        Color(0xFF4ADE80),
        Color(0xFF34D399),
        Color(0xFF10B981),
      ],
      const [0.0, 0.45, 1.0],
    );

    // 2. Back ribbon (right leg): vibrant luminescent VFD emerald gradient
    final backPaint = Paint()
      ..shader = ribbonGradient
      ..style = PaintingStyle.fill;
    canvas.drawPath(backPath, backPaint);

    // 3. Subtle depth separation shadow underneath the front ribbon crossing
    final dropShadowPaint = Paint()
      ..color = const Color(0xAA080B11)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.translate(-2, 3);
    canvas.drawPath(frontPath, dropShadowPaint);
    canvas.restore();

    // 4. Foreground ribbon: vibrant luminescent VFD emerald gradient
    final frontPaint = Paint()
      ..shader = ribbonGradient
      ..style = PaintingStyle.fill;
    canvas.drawPath(frontPath, frontPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LyhvarLogoPainter oldDelegate) {
    return oldDelegate.glow != glow || oldDelegate.overrideColor != overrideColor;
  }
}
