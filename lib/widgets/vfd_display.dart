import 'package:flutter/material.dart';

/// A widget that renders numbers and currency symbols in the style of a
/// Vacuum Fluorescent Display (VFD) or 14-segment LCD using the DSEG14 font.
///
/// Features:
/// - Replaces '€' (U+20AC) with 'E' (U+0045) because 14-segment displays represent
///   Euro with the 14-segment 'E' glyph.
/// - Keeps '$' (U+0024) as standard 14-segment dollar glyph.
/// - Renders an unlit segment background underlay using '~' (U+007E, all 14 segments lit)
///   at 10% opacity with the exact same color, giving the visual depth of an illuminated VFD display.
/// - Zero-width decimal points ('.') attach naturally to the preceding segment position
///   in both foreground and background layers.
class VfdDisplay extends StatelessWidget {
  /// The raw text string to display (e.g. "+250.00 €", "125.50 $", "0.00").
  final String text;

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

  /// Opacity for the unlit background segments (strictly 10% by default).
  final double backgroundOpacity;

  const VfdDisplay({
    super.key,
    required this.text,
    required this.fontSize,
    required this.color,
    this.fontWeight = FontWeight.normal,
    this.letterSpacing = 1.0,
    this.alignment = Alignment.centerLeft,
    this.fontFamily = 'DSEG14',
    this.enableGlow = true,
    this.backgroundOpacity = 0.10,
  });

  /// Converts input text for the foreground layer:
  /// - Maps Euro symbol '€' (U+20AC) to 'E' (U+0045).
  static String formatForeground(String input) {
    return input.replaceAll('€', 'E');
  }

  /// Generates the matching background underlay string:
  /// - Spaces (' ') and colons (':') retain their widths.
  /// - Decimal periods ('.') stay as '.' (zero advance width in DSEG14).
  /// - Any other character (digit, letter, sign, '$', 'E') becomes '~' (U+007E, all 14 segments on).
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

  @override
  Widget build(BuildContext context) {
    final foreground = formatForeground(text);
    final background = formatBackground(foreground);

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

    return Semantics(
      label: text,
      child: Stack(
        alignment: alignment,
        children: [
          // Background layer: unlit 14-segment masks at 10% opacity
          Text(
            background,
            key: const ValueKey('vfd_background'),
            style: backgroundStyle,
            textAlign: TextAlign.left,
          ),
          // Foreground layer: active illuminated segments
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
