import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'vfd_display.dart';

/// Which part of a fixed-slot VFD display should blink during amount entry.
enum VfdInputBlinkTarget { none, units, cents }

/// Holds the parsed state of VFD display slots for rendering optical frame reflections.
@immutable
class VfdSlotsData {
  /// 7 fixed integer slots [Millions, 100k, 10k, 1k, 100s, 10s, Units].
  final List<String?> intSlots;

  /// Overflow digits for numbers with 8 or more integer digits.
  final List<String> overflow;

  /// Whether the decimal separator dot is illuminated.
  final bool isDotActive;

  /// Tenths slot character (e.g. '0').
  final String? decSlot0;

  /// Hundredths slot character (e.g. '5').
  final String? decSlot1;

  const VfdSlotsData({
    required this.intSlots,
    this.overflow = const [],
    required this.isDotActive,
    this.decSlot0,
    this.decSlot1,
  });

  /// Completely blank slots representation (no lit segments).
  static const empty = VfdSlotsData(
    intSlots: [null, null, null, null, null, null, null],
    overflow: [],
    isDotActive: false,
    decSlot0: null,
    decSlot1: null,
  );

  /// Constructs slots representation by parsing a raw number or input string.
  factory VfdSlotsData.fromValue(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return empty;
    }
    final parsed = VfdDisplay.parseFixedSlots(value);
    return VfdSlotsData(
      intSlots: parsed.intSlots,
      overflow: parsed.overflow,
      isDotActive: parsed.isDotActive,
      decSlot0: parsed.decSlot0,
      decSlot1: parsed.decSlot1,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VfdSlotsData &&
        listEquals(other.intSlots, intSlots) &&
        listEquals(other.overflow, overflow) &&
        other.isDotActive == isDotActive &&
        other.decSlot0 == decSlot0 &&
        other.decSlot1 == decSlot1;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(intSlots),
        Object.hashAll(overflow),
        isDotActive,
        decSlot0,
        decSlot1,
      );
}

/// Represents a subline item (e.g. income or expense) that emits specular highlights onto the bottom rail.
@immutable
class VfdSublineHighlight {
  /// Color of the subline highlight (e.g. green for income, red for expense).
  final Color color;

  /// Text representation of the amount (e.g. '32.66 €').
  final String text;

  /// Whether the item includes a leading directional icon.
  final bool hasIcon;

  /// Width of the leading icon in dp (defaults to 20.0).
  final double iconWidth;

  /// Gap between icon and text in dp (defaults to 4.0).
  final double iconGap;

  const VfdSublineHighlight({
    required this.color,
    required this.text,
    this.hasIcon = true,
    this.iconWidth = 20.0,
    this.iconGap = 4.0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VfdSublineHighlight &&
          other.color == color &&
          other.text == text &&
          other.hasIcon == hasIcon &&
          other.iconWidth == iconWidth &&
          other.iconGap == iconGap;

  @override
  int get hashCode => Object.hash(color, text, hasIcon, iconWidth, iconGap);
}

/// Custom painter that renders a thin inner bezel frame inside a VFD display card
/// and simulates optical glass bloom reflections emitted from active digits.
class VfdInnerFramePainter extends CustomPainter {
  /// Theme/filter accent color of the VFD phosphor.
  final Color accentColor;

  /// Optional notifier providing real-time slot state (e.g. during analog rolls).
  final ValueNotifier<VfdSlotsData>? slotsNotifier;

  /// Static slots data fallback if notifier is omitted.
  final VfdSlotsData? slots;

  /// Optional list of subline indicators (e.g. income and expense amounts)
  /// that emit solid specular highlights onto the bottom rail.
  final List<VfdSublineHighlight>? sublineHighlights;

  /// Offset from card outer bounds to inner frame (in dp).
  final double inset;

  /// Outer card corner radius (defaults to 16.0).
  final double outerRadius;

  /// Thickness of the inner bezel line (defaults to 1.0).
  final double baseStrokeWidth;

  /// Opacity of the unlit base inner bezel line (defaults to 0.38).
  final double baseOpacity;

  /// Horizontal padding of the content inside the card (defaults to 16.0).
  final double cardHorizontalPadding;

  /// Top padding of the content inside the card (defaults to 25.0).
  final double cardTopPadding;

  /// Font size of the 14-segment digits (defaults to 72.0).
  final double fontSize;

  /// Whether this display is in dual-row transfer mode.
  final bool isTransferMode;

  /// Top row slot state for transfer mode (leaving funds).
  final VfdSlotsData? transferTopSlots;

  /// Bottom row slot state for transfer mode (entering funds).
  final VfdSlotsData? transferBottomSlots;

  /// Phosphor color for the top row reflection.
  final Color? transferTopColor;

  /// Phosphor color for the bottom row reflection (can reflect blinking validation state).
  final Color? transferBottomColor;

  /// Optical brightness/opacity for the top row reflection.
  final double transferTopOpacity;

  /// Optical brightness/opacity for the bottom row reflection.
  final double transferBottomOpacity;

  /// Active input blink target (none, units/euro, or cents).
  final VfdInputBlinkTarget inputBlinkTarget;

  /// Shared phosphor-decay animation synchronized with the active VFD digits.
  final Animation<double>? inputBlinkAnimation;

  /// Active transfer row index (0 = top, 1 = bottom) when [isTransferMode] is true.
  final int activeTransferRow;

  VfdInnerFramePainter({
    required this.accentColor,
    this.slotsNotifier,
    this.slots,
    this.sublineHighlights,
    this.inset = 5.0,
    this.outerRadius = 16.0,
    this.baseStrokeWidth = 1.0,
    this.baseOpacity = 0.38,
    this.cardHorizontalPadding = 16.0,
    this.cardTopPadding = 25.0,
    this.fontSize = 72.0,
    this.isTransferMode = false,
    this.transferTopSlots,
    this.transferBottomSlots,
    this.transferTopColor,
    this.transferBottomColor,
    this.transferTopOpacity = 1.0,
    this.transferBottomOpacity = 1.0,
    this.inputBlinkTarget = VfdInputBlinkTarget.none,
    this.inputBlinkAnimation,
    this.activeTransferRow = 0,
    Listenable? repaint,
  }) : super(repaint: repaint ?? slotsNotifier);

  /// Resolves the current slot state.
  VfdSlotsData get currentSlots => slotsNotifier?.value ?? slots ?? VfdSlotsData.empty;

  /// Builds row layout elements for a given slot representation.
  static List<({String? char, double unscaledWidth, bool isDigit})> buildRowLayoutElements(
    VfdSlotsData slots,
    double fontSize,
  ) {
    const double letterSpacing = 2.0;
    final double fontScale = fontSize / 72.0;
    final double digitWidth = 58.752 * fontScale + letterSpacing;
    final double spaceWidth = 14.400 * fontScale + letterSpacing;
    const double dotWidth = letterSpacing;

    final overflow = slots.overflow;
    final intSlots = slots.intSlots;
    final dec0 = slots.decSlot0;
    final dec1 = slots.decSlot1;

    return <({String? char, double unscaledWidth, bool isDigit})>[
      for (final char in overflow)
        (char: char, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.isNotEmpty ? intSlots[0] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: null, unscaledWidth: spaceWidth, isDigit: false),
      (char: intSlots.length > 1 ? intSlots[1] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 2 ? intSlots[2] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 3 ? intSlots[3] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: null, unscaledWidth: spaceWidth, isDigit: false),
      (char: intSlots.length > 4 ? intSlots[4] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 5 ? intSlots[5] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 6 ? intSlots[6] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: null, unscaledWidth: dotWidth, isDigit: false),
      (char: null, unscaledWidth: spaceWidth, isDigit: false),
      (char: dec0, unscaledWidth: digitWidth, isDigit: true),
      (char: dec1, unscaledWidth: digitWidth, isDigit: true),
    ];
  }

  /// Finds rightmost active character for side reflection calculations.
  static String? findRightmostChar(VfdSlotsData slots) {
    if (slots.decSlot1 != null && slots.decSlot1 != ' ') {
      return slots.decSlot1;
    } else if (slots.decSlot0 != null && slots.decSlot0 != ' ') {
      return slots.decSlot0;
    } else {
      for (int i = slots.intSlots.length - 1; i >= 0; i--) {
        final c = slots.intSlots[i];
        if (c != null && c != ' ') return c;
      }
    }
    return null;
  }

  /// Returns optical top and bottom emission weights for a given character.
  /// Characters with top bars emit strong top reflections; characters with bottom
  /// bars or bottom dots emit strong bottom reflections.
  static ({double top, double bottom}) getCharWeights(String char) {
    switch (char) {
      case '0':
        return (top: 1.0, bottom: 1.0);
      case '1':
        return (top: 0.40, bottom: 0.40);
      case '2':
        return (top: 1.0, bottom: 1.0);
      case '3':
        return (top: 1.0, bottom: 1.0);
      case '4':
        return (top: 0.55, bottom: 0.30);
      case '5':
        return (top: 1.0, bottom: 1.0);
      case '6':
        return (top: 0.95, bottom: 1.0);
      case '7':
        return (top: 1.0, bottom: 0.30);
      case '8':
        return (top: 1.0, bottom: 1.0);
      case '9':
        return (top: 1.0, bottom: 0.90);
      case '-':
        return (top: 0.45, bottom: 0.45);
      case '.':
        return (top: 0.0, bottom: 0.0);
      case 'E':
        return (top: 1.0, bottom: 1.0);
      default:
        return (top: 0.50, bottom: 0.50);
    }
  }

  /// Returns optical emission weight, vertical offset factor, and span factor for side rail reflections.
  /// [isRightSide] is true for the right rail (opposite segments B & C),
  /// false for the left rail (opposite segments F & E).
  static ({double weight, double verticalOffsetFactor, double spanFactor}) getSideCharMetrics(
    String char, {
    required bool isRightSide,
  }) {
    if (isRightSide) {
      switch (char) {
        case '0':
        case '3':
        case '4':
        case '7':
        case '8':
        case '9':
          return (weight: 1.0, verticalOffsetFactor: 0.0, spanFactor: 1.0);
        case '1':
          // '1' is situated on the far right vertical segments (B & C)
          return (weight: 1.0, verticalOffsetFactor: 0.0, spanFactor: 1.0);
        case '2':
          // Top-right segment (B) lit, bottom-right unlit -> shifted upward
          return (weight: 0.70, verticalOffsetFactor: -0.22, spanFactor: 0.65);
        case '5':
        case '6':
          // Bottom-right segment (C) lit, top-right unlit -> shifted downward
          return (weight: 0.70, verticalOffsetFactor: 0.22, spanFactor: 0.65);
        case '-':
          // Only middle horizontal bar
          return (weight: 0.35, verticalOffsetFactor: 0.0, spanFactor: 0.35);
        default:
          return (weight: 0.50, verticalOffsetFactor: 0.0, spanFactor: 0.75);
      }
    } else {
      // Left rail (opposite segments F & E)
      switch (char) {
        case '0':
        case '6':
        case '8':
          // Full left vertical segments (F & E) lit
          return (weight: 1.0, verticalOffsetFactor: 0.0, spanFactor: 1.0);
        case '4':
        case '5':
        case '9':
          // Top-left segment (F) lit, bottom-left unlit -> shifted upward
          return (weight: 0.70, verticalOffsetFactor: -0.22, spanFactor: 0.65);
        case '2':
          // Bottom-left segment (E) lit, top-left unlit -> shifted downward
          return (weight: 0.70, verticalOffsetFactor: 0.22, spanFactor: 0.65);
        case '1':
          // '1' uses segments B & C on opposite (right) edge of cell -> very faint emission on left
          return (weight: 0.20, verticalOffsetFactor: 0.0, spanFactor: 0.50);
        case '3':
        case '7':
          // No vertical left segment -> faint horizontal emission
          return (weight: 0.30, verticalOffsetFactor: 0.0, spanFactor: 0.50);
        case '-':
          // Middle bar
          return (weight: 0.40, verticalOffsetFactor: 0.0, spanFactor: 0.35);
        default:
          return (weight: 0.50, verticalOffsetFactor: 0.0, spanFactor: 0.75);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final innerRadius = (outerRadius - inset).clamp(0.0, size.height / 2);
    final innerRect = Rect.fromLTWH(
      inset,
      inset,
      size.width - 2 * inset,
      size.height - 2 * inset,
    );
    final innerRRect = RRect.fromRectAndRadius(innerRect, Radius.circular(innerRadius));

    // 1. Draw base 1px inner bezel frame
    final basePaint = Paint()
      ..color = accentColor.withValues(alpha: baseOpacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = baseStrokeWidth;
    canvas.drawRRect(innerRRect, basePaint);

    // 2. Compute slot layout geometry matching VfdDisplay / FittedBox
    final activeSlots = currentSlots;
    final overflow = activeSlots.overflow;
    final intSlots = activeSlots.intSlots;
    final dec0 = activeSlots.decSlot0;
    final dec1 = activeSlots.decSlot1;

    // DSEG14 Classic font metrics with letterSpacing
    // At fontSize = 72.0: glyph advance is 58.752, space advance is 14.400, dot advance is 0.0
    const double letterSpacing = 2.0;
    final double fontScale = fontSize / 72.0;
    final double digitWidth = 58.752 * fontScale + letterSpacing;
    final double spaceWidth = 14.400 * fontScale + letterSpacing;
    const double dotWidth = letterSpacing;

    // Build row layout elements matching VfdDisplay.fixed structure:
    // Overflow digits (N) + Millions (1) + Space + Thousands (3) + Space + Units (3) + Dot + Space + Decimals (2)
    final elements = <({String? char, double unscaledWidth, bool isDigit})>[
      // Overflow cells (if number has >= 8 integer digits)
      for (final char in overflow)
        (char: char, unscaledWidth: digitWidth, isDigit: true),

      // Millions (Slot 0)
      (char: intSlots.isNotEmpty ? intSlots[0] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: null, unscaledWidth: spaceWidth, isDigit: false),

      // Thousands (Slots 1, 2, 3)
      (char: intSlots.length > 1 ? intSlots[1] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 2 ? intSlots[2] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 3 ? intSlots[3] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: null, unscaledWidth: spaceWidth, isDigit: false),

      // Units (Slots 4, 5, 6)
      (char: intSlots.length > 4 ? intSlots[4] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 5 ? intSlots[5] : null, unscaledWidth: digitWidth, isDigit: true),
      (char: intSlots.length > 6 ? intSlots[6] : null, unscaledWidth: digitWidth, isDigit: true),

      // Decimal dot separator (Slot 7) - advance is dotWidth (2.0), no specular highlight
      (char: null, unscaledWidth: dotWidth, isDigit: false),
      (char: null, unscaledWidth: spaceWidth, isDigit: false),

      // Decimals (Slots 8, 9)
      (char: dec0, unscaledWidth: digitWidth, isDigit: true),
      (char: dec1, unscaledWidth: digitWidth, isDigit: true),
    ];

    double unscaledRowWidth = 0.0;
    for (final elem in elements) {
      unscaledRowWidth += elem.unscaledWidth;
    }

    final availableWidth = (size.width - 2 * cardHorizontalPadding).clamp(0.0, size.width);
    final scale = (unscaledRowWidth > availableWidth && unscaledRowWidth > 0)
        ? (availableWidth / unscaledRowWidth)
        : 1.0;

    // Straight line horizontal and vertical boundaries of the inner rounded rectangle
    final minX = inset + innerRadius;
    final maxX = size.width - (inset + innerRadius);
    final minY = inset + innerRadius;
    final maxY = size.height - (inset + innerRadius);

    if (maxX <= minX || maxY <= minY) return;

    final topY = inset;
    final leftX = inset;
    final rightX = size.width - inset;

    // Reusable paint instances
    final bloomPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);

    final corePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    void drawHighlightLine(
      double x1,
      double x2,
      double y,
      double weight, {
      Color? color,
    }) {
      if (weight <= 0.05) return;

      final highlightColor = color ?? accentColor;
      final clampedX1 = x1.clamp(minX, maxX);
      final clampedX2 = x2.clamp(minX, maxX);
      if (clampedX2 - clampedX1 < 1.0) return;

      final p1 = Offset(clampedX1, y);
      final p2 = Offset(clampedX2, y);

      final coreColor = Color.lerp(highlightColor, Colors.white, 0.45) ?? highlightColor;

      // Layer 1: Ambient bloom halo
      final bloomAlpha = (0.35 * weight).clamp(0.0, 1.0);
      bloomPaint.shader = ui.Gradient.linear(
        p1,
        p2,
        [
          highlightColor.withValues(alpha: 0.0),
          highlightColor.withValues(alpha: bloomAlpha),
          highlightColor.withValues(alpha: 0.0),
        ],
        const [0.0, 0.5, 1.0],
      );
      canvas.drawLine(p1, p2, bloomPaint);

      // Layer 2: Focused inner glow
      final glowAlpha = (0.55 * weight).clamp(0.0, 1.0);
      glowPaint.shader = ui.Gradient.linear(
        p1,
        p2,
        [
          highlightColor.withValues(alpha: 0.0),
          highlightColor.withValues(alpha: glowAlpha),
          highlightColor.withValues(alpha: 0.0),
        ],
        const [0.0, 0.5, 1.0],
      );
      canvas.drawLine(p1, p2, glowPaint);

      // Layer 3: Hot 1px incandescent filament core
      final coreAlpha = (0.90 * weight).clamp(0.0, 1.0);
      corePaint.shader = ui.Gradient.linear(
        p1,
        p2,
        [
          highlightColor.withValues(alpha: 0.0),
          coreColor.withValues(alpha: coreAlpha),
          highlightColor.withValues(alpha: 0.0),
        ],
        const [0.08, 0.5, 0.92],
      );
      canvas.drawLine(p1, p2, corePaint);
    }

    void drawVerticalHighlightLine(
      double x,
      double y1,
      double y2,
      double weight, {
      Color? color,
    }) {
      if (weight <= 0.05) return;

      final highlightColor = color ?? accentColor;
      final clampedY1 = y1.clamp(minY, maxY);
      final clampedY2 = y2.clamp(minY, maxY);
      if (clampedY2 - clampedY1 < 1.0) return;

      final p1 = Offset(x, clampedY1);
      final p2 = Offset(x, clampedY2);

      final coreColor = Color.lerp(highlightColor, Colors.white, 0.45) ?? highlightColor;

      // Layer 1: Ambient bloom halo
      final bloomAlpha = (0.35 * weight).clamp(0.0, 1.0);
      bloomPaint.shader = ui.Gradient.linear(
        p1,
        p2,
        [
          highlightColor.withValues(alpha: 0.0),
          highlightColor.withValues(alpha: bloomAlpha),
          highlightColor.withValues(alpha: 0.0),
        ],
        const [0.0, 0.5, 1.0],
      );
      canvas.drawLine(p1, p2, bloomPaint);

      // Layer 2: Focused inner glow
      final glowAlpha = (0.55 * weight).clamp(0.0, 1.0);
      glowPaint.shader = ui.Gradient.linear(
        p1,
        p2,
        [
          highlightColor.withValues(alpha: 0.0),
          highlightColor.withValues(alpha: glowAlpha),
          highlightColor.withValues(alpha: 0.0),
        ],
        const [0.0, 0.5, 1.0],
      );
      canvas.drawLine(p1, p2, glowPaint);

      // Layer 3: Hot 1px incandescent filament core
      final coreAlpha = (0.90 * weight).clamp(0.0, 1.0);
      corePaint.shader = ui.Gradient.linear(
        p1,
        p2,
        [
          highlightColor.withValues(alpha: 0.0),
          coreColor.withValues(alpha: coreAlpha),
          highlightColor.withValues(alpha: 0.0),
        ],
        const [0.08, 0.5, 0.92],
      );
      canvas.drawLine(p1, p2, corePaint);
    }

    VfdSlotsData resolveSlotsWithCentsFallback(VfdSlotsData raw, bool isCentsBlinking) {
      if (!isCentsBlinking) return raw;
      final dec0 = (raw.decSlot0 == null || raw.decSlot0 == ' ') ? '0' : raw.decSlot0;
      final dec1 = (raw.decSlot1 == null || raw.decSlot1 == ' ') ? '0' : raw.decSlot1;
      if (dec0 == raw.decSlot0 && dec1 == raw.decSlot1) return raw;
      return VfdSlotsData(
        intSlots: raw.intSlots,
        overflow: raw.overflow,
        isDotActive: raw.isDotActive,
        decSlot0: dec0,
        decSlot1: dec1,
      );
    }

    bool isNumericChar(String ch) {
      if (ch.isEmpty) return false;
      final code = ch.codeUnitAt(0);
      return code >= 48 && code <= 57;
    }

    final double blinkFactor = inputBlinkAnimation?.value ?? 1.0;

    if (isTransferMode) {
      final topBlink = activeTransferRow == 0 ? inputBlinkTarget : VfdInputBlinkTarget.none;
      final bottomBlink = activeTransferRow == 1 ? inputBlinkTarget : VfdInputBlinkTarget.none;
      final effectiveTopSlots = transferTopSlots != null
          ? resolveSlotsWithCentsFallback(transferTopSlots!, topBlink == VfdInputBlinkTarget.cents)
          : null;
      final effectiveBottomSlots = transferBottomSlots != null
          ? resolveSlotsWithCentsFallback(transferBottomSlots!, bottomBlink == VfdInputBlinkTarget.cents)
          : null;

      // 1. Top row reflections on TOP rail only (from transferTopSlots)
      if (effectiveTopSlots != null) {
        final topElements = buildRowLayoutElements(effectiveTopSlots, fontSize);
        double unscaledTopWidth = 0.0;
        for (final elem in topElements) {
          unscaledTopWidth += elem.unscaledWidth;
        }
        final availableWidth = (size.width - 2 * cardHorizontalPadding).clamp(0.0, size.width);
        final topScale = (unscaledTopWidth > availableWidth && unscaledTopWidth > 0)
            ? (availableWidth / unscaledTopWidth)
            : 1.0;
        final scaledTopWidth = unscaledTopWidth * topScale;
        final topRowStartX = (size.width - scaledTopWidth) / 2.0;

        double currentX = 0.0;
        for (int i = 0; i < topElements.length; i++) {
          final elem = topElements[i];
          final elemX = currentX;
          currentX += elem.unscaledWidth;

          if (!elem.isDigit || elem.char == null || elem.char == ' ') continue;
          final weights = getCharWeights(elem.char!);
          if (weights.top <= 0.05) continue;

          final isCentsElem = i >= topElements.length - 2;
          final isEuroDigit = !isCentsElem && isNumericChar(elem.char!);
          final rowBlinkFactor = ((isEuroDigit && topBlink == VfdInputBlinkTarget.units) ||
                  (isCentsElem && topBlink == VfdInputBlinkTarget.cents))
              ? blinkFactor
              : 1.0;

          final startX = topRowStartX + elemX * topScale;
          final width = elem.unscaledWidth * topScale;
          final xShift = (elem.char == '1') ? (width * 0.32) : 0.0;
          final centerX = startX + width / 2.0 + xShift;
          final span = (elem.char == '1') ? (width * 0.65) : (width * 1.15);
          final x1 = centerX - span / 2.0;
          final x2 = centerX + span / 2.0;

          drawHighlightLine(
            x1,
            x2,
            topY,
            weights.top * transferTopOpacity * rowBlinkFactor,
            color: transferTopColor ?? accentColor,
          );
        }
      }

      // 2. Right rail reflections (Top row rightmost char at top, Bottom row rightmost char at bottom)
      final availableWidth = (size.width - 2 * cardHorizontalPadding).clamp(0.0, size.width);

      // Top row right rail reflection
      if (effectiveTopSlots != null) {
        final topElements = buildRowLayoutElements(effectiveTopSlots, fontSize);
        double unscaledTopWidth = 0.0;
        for (final elem in topElements) {
          unscaledTopWidth += elem.unscaledWidth;
        }
        final topScale = (unscaledTopWidth > availableWidth && unscaledTopWidth > 0)
            ? (availableWidth / unscaledTopWidth)
            : 1.0;
        final scaledDigitHeight = fontSize * topScale;
        final topDigitCenterY = cardTopPadding + scaledDigitHeight / 2.0;

        final rightCharTop = findRightmostChar(effectiveTopSlots);
        if (rightCharTop != null) {
          final topMetrics = getSideCharMetrics(rightCharTop, isRightSide: true);
          if (topMetrics.weight > 0.05) {
            final rightIsCents = (effectiveTopSlots.decSlot1 != null && effectiveTopSlots.decSlot1 != ' ') ||
                (effectiveTopSlots.decSlot0 != null && effectiveTopSlots.decSlot0 != ' ');
            final rightBlinkFactor = ((rightIsCents && topBlink == VfdInputBlinkTarget.cents) ||
                    (!rightIsCents && topBlink == VfdInputBlinkTarget.units))
                ? blinkFactor
                : 1.0;
            final rightWeight = topMetrics.weight * 0.65 * transferTopOpacity * rightBlinkFactor;
            final rightY = topDigitCenterY + topMetrics.verticalOffsetFactor * scaledDigitHeight;
            final rightSpan = scaledDigitHeight * 0.95 * topMetrics.spanFactor;
            final ry1 = rightY - rightSpan / 2.0;
            final ry2 = rightY + rightSpan / 2.0;
            drawVerticalHighlightLine(
              rightX,
              ry1,
              ry2,
              rightWeight,
              color: transferTopColor ?? accentColor,
            );
          }
        }
      }

      // Bottom row right rail reflection
      if (effectiveBottomSlots != null) {
        final topElements = effectiveTopSlots != null
            ? buildRowLayoutElements(effectiveTopSlots, fontSize)
            : const <({String? char, double unscaledWidth, bool isDigit})>[];
        double unscaledTopWidth = 0.0;
        for (final elem in topElements) {
          unscaledTopWidth += elem.unscaledWidth;
        }
        final topScale = (unscaledTopWidth > availableWidth && unscaledTopWidth > 0)
            ? (availableWidth / unscaledTopWidth)
            : 1.0;

        final bottomElements = buildRowLayoutElements(effectiveBottomSlots, fontSize);
        double unscaledBottomWidth = 0.0;
        for (final elem in bottomElements) {
          unscaledBottomWidth += elem.unscaledWidth;
        }
        final bottomScale = (unscaledBottomWidth > availableWidth && unscaledBottomWidth > 0)
            ? (availableWidth / unscaledBottomWidth)
            : 1.0;

        final scaledTopHeight = fontSize * topScale;
        final scaledBottomHeight = fontSize * bottomScale;
        final bottomDigitCenterY = cardTopPadding + scaledTopHeight + 14.0 + scaledBottomHeight / 2.0;

        final rightCharBottom = findRightmostChar(effectiveBottomSlots);
        if (rightCharBottom != null) {
          final bottomMetrics = getSideCharMetrics(rightCharBottom, isRightSide: true);
          if (bottomMetrics.weight > 0.05) {
            final rightIsCents = (effectiveBottomSlots.decSlot1 != null && effectiveBottomSlots.decSlot1 != ' ') ||
                (effectiveBottomSlots.decSlot0 != null && effectiveBottomSlots.decSlot0 != ' ');
            final rightBlinkFactor = ((rightIsCents && bottomBlink == VfdInputBlinkTarget.cents) ||
                    (!rightIsCents && bottomBlink == VfdInputBlinkTarget.units))
                ? blinkFactor
                : 1.0;
            final rightWeight = bottomMetrics.weight * 0.65 * transferBottomOpacity * rightBlinkFactor;
            final rightY = bottomDigitCenterY + bottomMetrics.verticalOffsetFactor * scaledBottomHeight;
            final rightSpan = scaledBottomHeight * 0.95 * bottomMetrics.spanFactor;
            final ry1 = rightY - rightSpan / 2.0;
            final ry2 = rightY + rightSpan / 2.0;
            drawVerticalHighlightLine(
              rightX,
              ry1,
              ry2,
              rightWeight,
              color: transferBottomColor ?? accentColor,
            );
          }
        }
      }

      return;
    }

    // Single-row mode: ensure cents fallback matches VfdDisplay when blinking cents
    final effectiveSlots = resolveSlotsWithCentsFallback(
      activeSlots,
      inputBlinkTarget == VfdInputBlinkTarget.cents,
    );
    final effectiveElements = buildRowLayoutElements(effectiveSlots, fontSize);
    double effectiveUnscaledWidth = 0.0;
    for (final elem in effectiveElements) {
      effectiveUnscaledWidth += elem.unscaledWidth;
    }
    final effectiveScale = (effectiveUnscaledWidth > availableWidth && effectiveUnscaledWidth > 0)
        ? (availableWidth / effectiveUnscaledWidth)
        : 1.0;
    final effectiveRowStartX = (size.width - effectiveUnscaledWidth * effectiveScale) / 2.0;

    // Iterate through all row elements and render reflections for active characters
    double currentUnscaledX = 0.0;
    for (int i = 0; i < effectiveElements.length; i++) {
      final elem = effectiveElements[i];
      final elemUnscaledX = currentUnscaledX;
      currentUnscaledX += elem.unscaledWidth;

      if (!elem.isDigit || elem.char == null || elem.char == ' ') {
        continue;
      }

      final char = elem.char!;
      final weights = getCharWeights(char);
      if (weights.top <= 0.05) continue;

      final isCentsElem = i >= effectiveElements.length - 2;
      final isEuroElem = !isCentsElem;
      final elemBlinkFactor = ((isEuroElem && inputBlinkTarget == VfdInputBlinkTarget.units) ||
              (isCentsElem && inputBlinkTarget == VfdInputBlinkTarget.cents))
          ? blinkFactor
          : 1.0;

      final startX = effectiveRowStartX + elemUnscaledX * effectiveScale;
      final width = elem.unscaledWidth * effectiveScale;

      // In 14-segment displays, '1' is illuminated only on the right vertical segments (B and C),
      // shifting its physical center of emission to ~82% of the cell width (+32% from cell center).
      final xShift = (char == '1') ? (width * 0.32) : 0.0;
      final centerX = startX + width / 2.0 + xShift;

      // Span of highlight: more focused for '1' to match its single vertical stroke
      final span = (char == '1') ? (width * 0.65) : (width * 1.15);
      final x1 = centerX - span / 2.0;
      final x2 = centerX + span / 2.0;

      // Draw top rail reflection
      drawHighlightLine(x1, x2, topY, weights.top * elemBlinkFactor);
    }

    // Render side rail reflections (left & right)
    final scaledDigitHeight = fontSize * effectiveScale;
    final digitCenterY = cardTopPadding + scaledDigitHeight / 2.0;

    // 1. Right rail reflection (persistent from the rightmost active digit)
    String? rightChar;
    bool rightIsCents = false;
    if (effectiveSlots.decSlot1 != null && effectiveSlots.decSlot1 != ' ') {
      rightChar = effectiveSlots.decSlot1;
      rightIsCents = true;
    } else if (effectiveSlots.decSlot0 != null && effectiveSlots.decSlot0 != ' ') {
      rightChar = effectiveSlots.decSlot0;
      rightIsCents = true;
    } else {
      for (int i = effectiveSlots.intSlots.length - 1; i >= 0; i--) {
        final c = effectiveSlots.intSlots[i];
        if (c != null && c != ' ') {
          rightChar = c;
          break;
        }
      }
    }

    if (rightChar != null) {
      final rightMetrics = getSideCharMetrics(rightChar, isRightSide: true);
      if (rightMetrics.weight > 0.05) {
        final rightBlinkFactor = ((rightIsCents && inputBlinkTarget == VfdInputBlinkTarget.cents) ||
                (!rightIsCents && inputBlinkTarget == VfdInputBlinkTarget.units))
            ? blinkFactor
            : 1.0;
        final rightWeight = rightMetrics.weight * 0.65 * rightBlinkFactor;
        final rightY = digitCenterY + rightMetrics.verticalOffsetFactor * scaledDigitHeight;
        final rightSpan = scaledDigitHeight * 0.95 * rightMetrics.spanFactor;
        final ry1 = rightY - rightSpan / 2.0;
        final ry2 = rightY + rightSpan / 2.0;
        drawVerticalHighlightLine(rightX, ry1, ry2, rightWeight);
      }
    }

    // 2. Left rail reflection (illuminated only when there is a million in the account)
    final hasMillion = effectiveSlots.overflow.isNotEmpty ||
        (effectiveSlots.intSlots.isNotEmpty &&
            effectiveSlots.intSlots[0] != null &&
            effectiveSlots.intSlots[0] != ' ');
    if (hasMillion) {
      final leftChar = effectiveSlots.overflow.isNotEmpty
          ? effectiveSlots.overflow.first
          : effectiveSlots.intSlots[0]!;
      final leftMetrics = getSideCharMetrics(leftChar, isRightSide: false);
      if (leftMetrics.weight > 0.05) {
        final leftBlinkFactor =
            inputBlinkTarget == VfdInputBlinkTarget.units ? blinkFactor : 1.0;
        final leftWeight = leftMetrics.weight * 0.65 * leftBlinkFactor;
        final leftY = digitCenterY + leftMetrics.verticalOffsetFactor * scaledDigitHeight;
        final leftSpan = scaledDigitHeight * 0.95 * leftMetrics.spanFactor;
        final ly1 = leftY - leftSpan / 2.0;
        final ly2 = leftY + leftSpan / 2.0;
        drawVerticalHighlightLine(leftX, ly1, ly2, leftWeight);
      }
    }
  }

  @override
  bool shouldRepaint(covariant VfdInnerFramePainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.slotsNotifier != slotsNotifier ||
        oldDelegate.slots != slots ||
        !listEquals(oldDelegate.sublineHighlights, sublineHighlights) ||
        oldDelegate.inset != inset ||
        oldDelegate.outerRadius != outerRadius ||
        oldDelegate.baseStrokeWidth != baseStrokeWidth ||
        oldDelegate.baseOpacity != baseOpacity ||
        oldDelegate.cardHorizontalPadding != cardHorizontalPadding ||
        oldDelegate.cardTopPadding != cardTopPadding ||
        oldDelegate.fontSize != fontSize ||
        oldDelegate.isTransferMode != isTransferMode ||
        oldDelegate.transferTopSlots != transferTopSlots ||
        oldDelegate.transferBottomSlots != transferBottomSlots ||
        oldDelegate.transferTopColor != transferTopColor ||
        oldDelegate.transferBottomColor != transferBottomColor ||
        oldDelegate.transferTopOpacity != transferTopOpacity ||
        oldDelegate.transferBottomOpacity != transferBottomOpacity ||
        oldDelegate.inputBlinkTarget != inputBlinkTarget ||
        oldDelegate.inputBlinkAnimation != inputBlinkAnimation ||
        oldDelegate.activeTransferRow != activeTransferRow;
  }
}

