import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A custom painter that renders a square matrix of dots (perforated / tactile grid)
/// matching the button's accent color.
///
/// Features:
/// - Orthogonally centered: The square matrix is precisely centered at (width / 2, height / 2).
/// - Radial dissolve: The dots are most active in the center and smoothly dissolve
///   to zero opacity towards the button borders using a smoothstep falloff.
/// - Tactile materiality: Imparts physical texture without overpowering the foreground label or icon.
class ButtonDotGridPainter extends CustomPainter {
  /// Base accent color for the dot matrix.
  final Color color;

  /// Maximum opacity at the exact center of the button (0.0 to 1.0).
  final double maxAlpha;

  /// Grid pitch / interval between dot centers in logical pixels.
  final double spacing;

  /// Radius of individual dots.
  final double dotRadius;

  const ButtonDotGridPainter({
    required this.color,
    this.maxAlpha = ButtonDotGrid.defaultActiveAlpha,
    this.spacing = ButtonDotGrid.defaultSpacing,
    this.dotRadius = ButtonDotGrid.defaultDotRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || maxAlpha <= 0) return;

    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final halfW = size.width * 0.5;
    final halfH = size.height * 0.5;

    final paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    final maxKx = (cx / spacing).floor() + 1;
    final maxKy = (cy / spacing).floor() + 1;

    for (int ky = -maxKy; ky <= maxKy; ky++) {
      final y = cy + ky * spacing;
      if (y < 0 || y > size.height) continue;
      final dy = (y - cy).abs();
      final ny = dy / halfH;

      for (int kx = -maxKx; kx <= maxKx; kx++) {
        final x = cx + kx * spacing;
        if (x < 0 || x > size.width) continue;
        final dx = (x - cx).abs();
        final nx = dx / halfW;

        // Normalized distance from center (0.0 in center to 1.0+ at boundaries)
        final dist = math.sqrt(nx * nx + ny * ny);
        if (dist >= 1.0) continue;

        final factor = 1.0 - dist;
        // Hermite smoothstep curve for natural, elegant dissolution outward
        final alphaFactor = factor * factor * (3.0 - 2.0 * factor);
        final alpha = (maxAlpha * alphaFactor).clamp(0.0, 1.0);
        if (alpha <= 0.01) continue;

        paint.color = color.withValues(alpha: alpha);
        canvas.drawCircle(Offset(x, y), dotRadius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ButtonDotGridPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.maxAlpha != maxAlpha ||
        oldDelegate.spacing != spacing ||
        oldDelegate.dotRadius != dotRadius;
  }
}

/// A lightweight widget that displays a tactile square dot pattern
/// inside interactive buttons.
class ButtonDotGrid extends StatelessWidget {
  /// Standard alpha for active buttons (brightened for optimal readability and tactile feel).
  static const double defaultActiveAlpha = 0.44;

  /// Standard alpha for inactive or disabled buttons.
  static const double defaultInactiveAlpha = 0.20;

  /// Default grid spacing between dots.
  static const double defaultSpacing = 7.0;

  /// Default dot radius in logical pixels.
  static const double defaultDotRadius = 1.25;

  /// Base accent color for the dot matrix.
  final Color color;

  /// Maximum opacity at the center of the button.
  final double maxAlpha;

  /// Grid pitch / interval between dot centers in logical pixels.
  final double spacing;

  /// Radius of individual dots.
  final double dotRadius;

  const ButtonDotGrid({
    super.key,
    required this.color,
    this.maxAlpha = defaultActiveAlpha,
    this.spacing = defaultSpacing,
    this.dotRadius = defaultDotRadius,
  });

  @override
  Widget build(BuildContext context) {
    if (maxAlpha <= 0) return const SizedBox.shrink();

    return IgnorePointer(
      child: CustomPaint(
        painter: ButtonDotGridPainter(
          color: color,
          maxAlpha: maxAlpha,
          spacing: spacing,
          dotRadius: dotRadius,
        ),
      ),
    );
  }
}
