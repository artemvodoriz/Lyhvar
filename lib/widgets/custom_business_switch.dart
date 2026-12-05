import 'package:flutter/material.dart';
import '../services/app_haptics.dart';

/// Compact, stylish switch matching the Lyhvar design language.
/// Off: subtle dark-red background with red outline, circular rim thumb on left.
/// On: slides smoothly to right, turning into sleek emerald green with glow.
class CustomBusinessSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color activeColor;
  final Color? activeThumbColor;

  const CustomBusinessSwitch({
    super.key,
    required this.value,
    this.onChanged,
    this.activeColor = const Color(0xFF10B981),
    this.activeThumbColor,
  });

  @override
  Widget build(BuildContext context) {
    final onColor = activeColor;
    final onThumbColor = activeThumbColor ?? activeColor;

    final bgColor = value
        ? onColor.withValues(alpha: 0.20)
        : const Color(0xFFEF4444).withValues(alpha: 0.16);
    final borderColor = value
        ? onColor.withValues(alpha: 0.65)
        : const Color(0xFFEF4444).withValues(alpha: 0.50);
    final thumbBorderColor = value
        ? onThumbColor
        : const Color(0xFFF87171);
    final thumbBgColor = value
        ? onColor
        : const Color(0xFF1E293B);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onChanged != null
            ? () {
                AppHaptics.buttonClick();
                onChanged!(!value);
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeInOut,
          width: 44,
          height: 24,
          padding: const EdgeInsets.all(2.0),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: 1.2),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeInOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeInOut,
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: thumbBgColor,
                border: Border.all(color: thumbBorderColor, width: 1.6),
                boxShadow: value
                    ? [
                        BoxShadow(
                          color: onColor.withValues(alpha: 0.5),
                          blurRadius: 4,
                          spreadRadius: 0.5,
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 2,
                        ),
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

