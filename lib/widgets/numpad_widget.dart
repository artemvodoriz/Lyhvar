import 'package:flutter/material.dart';
import '../services/app_haptics.dart';

/// Ergonomic numeric keypad for entering financial amounts.
class NumpadWidget extends StatelessWidget {
  final ValueChanged<String> onKeyPress;
  final VoidCallback onDelete;
  final VoidCallback onClear;
  final double buttonHeight;

  const NumpadWidget({
    super.key,
    required this.onKeyPress,
    required this.onDelete,
    required this.onClear,
    this.buttonHeight = 44.0,
  });

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['.', '0', '⌫'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (int j = 0; j < keys[i].length; j++) ...[
                if (j > 0) const SizedBox(width: 8),
                Expanded(
                  child: _buildKey(context, keys[i][j]),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildKey(BuildContext context, String key) {
    return Material(
      color: key == '⌫'
          ? Colors.red.withValues(alpha: 0.15)
          : const Color(0xFF1E293B),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          AppHaptics.buttonClick();
          if (key == '⌫') {
            onDelete();
          } else {
            onKeyPress(key);
          }
        },
        onLongPress: () {
          if (key == '⌫') {
            AppHaptics.buttonClick();
            onClear();
          }
        },
        child: Container(
          height: buttonHeight,
          alignment: Alignment.center,
          child: key == '⌫'
              ? const Icon(Icons.backspace_outlined, color: Colors.redAccent, size: 20)
              : Text(
                  key,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
        ),
      ),
    );
  }
}
