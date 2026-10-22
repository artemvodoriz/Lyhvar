import 'package:flutter/material.dart';

/// A widget that renders numbers in the style of a Vacuum Fluorescent Display (VFD)
/// or 14-segment LCD using the DSEG14 font.
///
/// Features:
/// - Replaces '€' with 'E' for segment display compatibility.
/// - In [VfdDisplay.fixed] mode:
///   - Formats strictly as `X XXX XXX. XX` (no trailing currency symbol).
///   - Uses cell-based stacking where each digit's active character is rendered
///     in the exact same widget stack as its unlit '~' underlay.
///   - Digits NEVER shift, jump, or misalign from their corresponding underlays.
///   - Unlit background segments are visible at 20% opacity.
class VfdDisplay extends StatelessWidget {
  /// Default fixed template matching "X XXX XXX. XX"
  static const String defaultFixedTemplate = '~ ~~~ ~~~. ~~';

  /// Raw text for generic / legacy mode
  final String text;

  /// Dynamic value for fixed mode ([double], [int], or [String])
  final dynamic value;

  /// Whether this instance uses the fixed-slot digital layout (X XXX XXX. XX)
  final bool isFixedLayout;

  /// Optional fixed template for the unlit background layer (legacy mode).
  final String? backgroundTemplate;

  /// Font size for the 14-segment characters.
  final double fontSize;

  /// Color of the illuminated segments.
  final Color color;

  /// Font weight (defaults to [FontWeight.normal]).
  final FontWeight fontWeight;

  /// Letter spacing between segment positions.
  final double letterSpacing;

  /// Alignment within the display stack.
  final AlignmentGeometry alignment;

  /// Optional custom font family override (defaults to 'DSEG14').
  final String fontFamily;

  /// Whether to add a subtle ambient phosphor glow shadow to the lit segments.
  final bool enableGlow;

  /// Opacity for the unlit background segments (strictly 20% by default).
  final double backgroundOpacity;

  const VfdDisplay({
    super.key,
    required this.text,
    this.backgroundTemplate,
    required this.fontSize,
    required this.color,
    this.fontWeight = FontWeight.normal,
    this.letterSpacing = 1.0,
    this.alignment = Alignment.centerLeft,
    this.fontFamily = 'DSEG14',
    this.enableGlow = true,
    this.backgroundOpacity = 0.20,
  })  : value = null,
        isFixedLayout = false;

  /// Factory constructor for a fixed-slot digital VFD display matching "X XXX XXX. XX".
  /// Digits occupy strictly stationary positions, right-aligned, with 20% opacity underlays.
  VfdDisplay.fixed({
    super.key,
    required this.value,
    String currency = 'EUR',
    bool padDecimals = true,
    required this.fontSize,
    required this.color,
    this.fontWeight = FontWeight.normal,
    this.letterSpacing = 1.0,
    this.alignment = Alignment.center,
    this.fontFamily = 'DSEG14',
    this.enableGlow = true,
    this.backgroundOpacity = 0.20,
    this.backgroundTemplate = defaultFixedTemplate,
  })  : isFixedLayout = true,
        text = formatFixedSlot(value, padDecimals: padDecimals);

  /// Converts input text for the foreground layer:
  /// - Maps Euro symbol '€' (U+20AC) to 'E' (U+0045).
  static String formatForeground(String input) {
    return input.replaceAll('€', 'E');
  }

  /// Generates the matching background underlay string:
  /// - Spaces (' ') and colons (':') retain their widths.
  /// - Decimal periods ('.') stay as '.' (zero advance width in DSEG14).
  /// - Any other character (digit, letter, sign, '$', 'E', '~') becomes '~' (all 14 segments on).
  static String formatBackground(String formattedForeground) {
    final buffer = StringBuffer();
    for (int i = 0; i < formattedForeground.length; i++) {
      final char = formattedForeground[i];
      if (char == ' ') {
        buffer.write(' ');
      } else if (char == '.') {
        buffer.write('.');
      } else if (char == ':') {
        buffer.write(':');
      } else {
        buffer.write('~');
      }
    }
    return buffer.toString();
  }

  /// Parses a value into 7 integer slots (millions, thousands group, units group)
  /// and 2 decimal slots for pixel-perfect cell-based alignment.
  static ({
    List<String?> intSlots,
    List<String> overflow,
    bool isDotActive,
    String? decSlot0,
    String? decSlot1,
    String semanticLabel,
  }) parseFixedSlots(dynamic value) {
    bool isNegative = false;
    String raw = '';

    if (value == null) {
      raw = '';
    } else if (value is num) {
      if (value < 0) {
        isNegative = true;
        raw = value.abs().toStringAsFixed(2);
      } else {
        raw = value.toStringAsFixed(2);
      }
    } else {
      raw = value.toString().trim();
      raw = raw.replaceAll('€', '').replaceAll('\$', '').replaceAll('E', '').replaceAll('₴', '').trim();
      if (raw.startsWith('-')) {
        isNegative = true;
        raw = raw.substring(1).trim();
      } else if (raw.startsWith('+')) {
        raw = raw.substring(1).trim();
      }
    }

    if (raw.isEmpty) {
      return (
        intSlots: [null, null, null, null, null, null, '0'],
        overflow: <String>[],
        isDotActive: true,
        decSlot0: '0',
        decSlot1: '0',
        semanticLabel: '0.00',
      );
    }

    final hasDot = raw.contains('.');
    final parts = raw.split('.');
    String intDigits = parts[0].replaceAll(' ', '');
    if (intDigits.isEmpty) intDigits = '0';

    final List<String> activeIntChars = [];
    if (isNegative) {
      activeIntChars.add('-');
    }
    for (int i = 0; i < intDigits.length; i++) {
      activeIntChars.add(intDigits[i]);
    }

    final List<String?> intSlots = List.filled(7, null);
    final List<String> overflow = [];

    if (activeIntChars.length <= 7) {
      final offset = 7 - activeIntChars.length;
      for (int i = 0; i < activeIntChars.length; i++) {
        intSlots[offset + i] = activeIntChars[i];
      }
    } else {
      final overflowCount = activeIntChars.length - 7;
      overflow.addAll(activeIntChars.sublist(0, overflowCount));
      for (int i = 0; i < 7; i++) {
        intSlots[i] = activeIntChars[overflowCount + i];
      }
    }

    String? dec0;
    String? dec1;
    bool dotActive = true;

    if (hasDot) {
      final decPart = parts.length > 1 ? parts[1].replaceAll(' ', '') : '';
      if (decPart.isEmpty) {
        dec0 = null;
        dec1 = null;
      } else if (decPart.length == 1) {
        dec0 = decPart[0];
        dec1 = null;
      } else {
        dec0 = decPart[0];
        dec1 = decPart[1];
      }
    } else {
      dec0 = '0';
      dec1 = '0';
    }

    final label = '${isNegative ? '-' : ''}$intDigits.${dec0 ?? '0'}${dec1 ?? '0'}';

    return (
      intSlots: intSlots,
      overflow: overflow,
      isDotActive: dotActive,
      decSlot0: dec0,
      decSlot1: dec1,
      semanticLabel: label,
    );
  }

  /// Formats an amount ([double], [int], or [String]) into `X XXX XXX. XX`
  /// with leading spaces matching the 13-character fixed template `~ ~~~ ~~~. ~~`.
  static String formatFixedSlot(
    dynamic value, {
    String currency = 'EUR',
    bool padDecimals = true,
  }) {
    final parsed = parseFixedSlots(value);

    final buffer = StringBuffer();

    // Millions
    buffer.write(parsed.intSlots[0] ?? ' ');
    buffer.write(' ');

    // Thousands
    buffer.write(parsed.intSlots[1] ?? ' ');
    buffer.write(parsed.intSlots[2] ?? ' ');
    buffer.write(parsed.intSlots[3] ?? ' ');
    buffer.write(' ');

    // Units
    buffer.write(parsed.intSlots[4] ?? ' ');
    buffer.write(parsed.intSlots[5] ?? ' ');
    buffer.write(parsed.intSlots[6] ?? ' ');

    // Dot + space
    buffer.write(parsed.isDotActive ? '.' : ' ');
    buffer.write(' ');

    // Decimals
    buffer.write(parsed.decSlot0 ?? ' ');
    buffer.write(parsed.decSlot1 ?? ' ');

    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: 1.0,
    );

    final backgroundStyle = baseStyle.copyWith(
      color: color.withOpacity(backgroundOpacity),
    );

    final foregroundStyle = baseStyle.copyWith(
      color: color,
      shadows: enableGlow
          ? [
              Shadow(
                color: color.withOpacity(0.35),
                blurRadius: fontSize * 0.12,
              ),
            ]
          : null,
    );

    if (isFixedLayout) {
      final parsed = parseFixedSlots(value);

      Widget buildDigitCell(String? char) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Text('~', style: backgroundStyle),
            if (char != null && char != ' ')
              Text(char, style: foregroundStyle),
          ],
        );
      }

      Widget buildDotCell(bool active) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Text('.', style: backgroundStyle),
            if (active)
              Text('.', style: foregroundStyle),
          ],
        );
      }

      return Semantics(
        label: parsed.semanticLabel,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Overflow cells (if number has >= 8 digits)
              for (final char in parsed.overflow)
                buildDigitCell(char),

              // Millions (Slot 0)
              buildDigitCell(parsed.intSlots[0]),
              Text(' ', style: baseStyle),

              // Thousands (Slots 1, 2, 3)
              buildDigitCell(parsed.intSlots[1]),
              buildDigitCell(parsed.intSlots[2]),
              buildDigitCell(parsed.intSlots[3]),
              Text(' ', style: baseStyle),

              // Units (Slots 4, 5, 6)
              buildDigitCell(parsed.intSlots[4]),
              buildDigitCell(parsed.intSlots[5]),
              buildDigitCell(parsed.intSlots[6]),

              // Dot (Slot 7)
              buildDotCell(parsed.isDotActive),
              Text(' ', style: baseStyle),

              // Decimals (Slots 8, 9)
              buildDigitCell(parsed.decSlot0),
              buildDigitCell(parsed.decSlot1),
            ],
          ),
        ),
      );
    }

    // Generic / Legacy Stack mode
    final foreground = formatForeground(text);
    final String bgSource = backgroundTemplate ?? foreground;
    final String adjustedBgSource;
    if (bgSource.length < foreground.length) {
      adjustedBgSource = '~' * (foreground.length - bgSource.length) + bgSource;
    } else {
      adjustedBgSource = bgSource;
    }
    final background = formatBackground(formatForeground(adjustedBgSource));

    return Semantics(
      label: text.trim(),
      child: Stack(
        alignment: alignment,
        children: [
          Text(
            background,
            key: const ValueKey('vfd_background'),
            style: backgroundStyle,
            textAlign: TextAlign.left,
          ),
          Text(
            foreground,
            key: const ValueKey('vfd_foreground'),
            style: foregroundStyle,
            textAlign: TextAlign.left,
          ),
        ],
      ),
    );
  }
}
