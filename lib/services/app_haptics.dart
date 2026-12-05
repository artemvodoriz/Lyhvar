import 'package:flutter/services.dart';

/// Centralized service for tactile haptic feedback across the application.
class AppHaptics {
  /// Triggers a brief, crisp tactile click feedback mimicking a physical button click.
  ///
  /// Uses [HapticFeedback.lightImpact], which maps to:
  /// - Android: `HapticFeedbackConstants.VIRTUAL_KEY` / `EFFECT_CLICK` (instant ~10ms pulse without lingering vibration)
  /// - iOS: `UIImpactFeedbackGenerator(style: .light)` (crisp mechanical click)
  static Future<void> buttonClick() async {
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {
      // Gracefully ignored on unsupported platforms or during headless testing.
    }
  }

  /// Optional ultra-light micro-tick for subtle selection events.
  static Future<void> selectionTick() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {
      // Gracefully ignored on unsupported platforms or during headless testing.
    }
  }
}
