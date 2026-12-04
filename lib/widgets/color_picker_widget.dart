import 'package:flutter/material.dart';
import '../services/color_catalog.dart';

/// Interactive color selector widget supporting both base palette and parent-derived shades.
class ColorPickerWidget extends StatelessWidget {
  /// The currently selected color in hex format (e.g., '#6366F1').
  final String? selectedHex;

  /// Optional parent category color. If provided, subcategory shades are shown instead of base palette.
  final Color? parentColor;

  /// Callback when a color is picked.
  final ValueChanged<String> onColorSelected;

  /// Optional label above the palette.
  final String? label;

  const ColorPickerWidget({
    super.key,
    required this.selectedHex,
    required this.onColorSelected,
    this.parentColor,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = parentColor != null
        ? ColorCatalog.generateSubcategoryShades(parentColor!)
        : ColorCatalog.baseColors.map((hex) => ColorCatalog.fromHex(hex)).toList();

    final currentSelectedColor = ColorCatalog.fromHex(selectedHex);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: colors.map((c) {
            final hex = ColorCatalog.toHex(c);
            final isSelected = _isSameColor(currentSelectedColor, c);

            return InkWell(
              onTap: () => onColorSelected(hex),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? Colors.white : Colors.white24,
                    width: isSelected ? 3.0 : 1.2,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: c.withValues(alpha: 0.6),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ]
                      : null,
                ),
                child: isSelected
                    ? Icon(
                        Icons.check,
                        size: 20,
                        color: _getContrastingTextColor(c),
                      )
                    : null,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  bool _isSameColor(Color a, Color b) {
    // Compare RGB channels ignoring minor alpha diffs
    return (a.toARGB32() & 0x00FFFFFF) == (b.toARGB32() & 0x00FFFFFF);
  }

  Color _getContrastingTextColor(Color bg) {
    // Calculate luminance
    final lum = bg.computeLuminance();
    return lum > 0.55 ? Colors.black87 : Colors.white;
  }
}
