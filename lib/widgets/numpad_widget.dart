import 'package:flutter/material.dart';

/// Ergonomic numeric keypad for entering financial amounts.
class NumpadWidget extends StatelessWidget {
  final ValueChanged<String> onKeyPress;
  final VoidCallback onDelete;
  final VoidCallback onClear;

  const NumpadWidget({
    super.key,
    required this.onKeyPress,
    required this.onDelete,
    required this.onClear,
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
      children: keys.map((row) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: row.map((key) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4.0),
                child: Material(
                  color: key == '⌫'
                      ? Colors.red.withOpacity(0.15)
                      : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      if (key == '⌫') {
                        onDelete();
                      } else {
                        onKeyPress(key);
                      }
                    },
                    onLongPress: () {
                      if (key == '⌫') {
                        onClear();
                      }
                    },
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      child: key == '⌫'
                          ? const Icon(Icons.backspace_outlined, color: Colors.redAccent, size: 22)
                          : Text(
                              key,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      }).toList(),
    );
  }
}
