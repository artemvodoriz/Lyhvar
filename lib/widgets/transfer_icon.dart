import 'package:flutter/material.dart';

/// Renders the transfer action icon composed of two diagonal arrows:
/// one diagonal arrow pointing down-left (Icons.south_west) and
/// one diagonal arrow pointing up-right (Icons.north_east),
/// matching the exact size, line weight, and chevron style of the income and expense buttons.
class TransferIcon extends StatelessWidget {
  final double size;
  final Color color;
  final List<Shadow>? shadows;

  const TransferIcon({
    super.key,
    this.size = 28,
    required this.color,
    this.shadows,
  });

  @override
  Widget build(BuildContext context) {
    // Offset perpendicular to the diagonal to place the two arrows on parallel tracks
    final double offset = size * 0.16;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Arrow pointing up-right in the upper track
          Transform.translate(
            offset: Offset(-offset, -offset),
            child: Icon(
              Icons.north_east,
              size: size,
              color: color,
              shadows: shadows,
            ),
          ),
          // Arrow pointing down-left in the lower track
          Transform.translate(
            offset: Offset(offset, offset),
            child: Icon(
              Icons.south_west,
              size: size,
              color: color,
              shadows: shadows,
            ),
          ),
        ],
      ),
    );
  }
}
