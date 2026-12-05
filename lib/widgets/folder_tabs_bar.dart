import 'package:flutter/material.dart';
import 'vfd_display.dart';

/// Item descriptor for folder-style tab bar.
class FolderTabItem {
  final String key;
  final IconData? icon;
  final Widget Function(Color color, List<Shadow>? shadows)? customIconBuilder;
  final Color color;
  final String tooltip;

  const FolderTabItem({
    required this.key,
    this.icon,
    this.customIconBuilder,
    required this.color,
    this.tooltip = '',
  });
}

/// Custom painter that draws tactile folder tabs with neon contours and
/// branching baseline lines that match the active tab.
class FolderTabsPainter extends CustomPainter {
  final int selectedIndex;
  final int? hoveredIndex;
  final List<Color> tabColors;
  final double gap;
  final double radius;

  const FolderTabsPainter({
    required this.selectedIndex,
    this.hoveredIndex,
    required this.tabColors,
    required this.gap,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final int count = tabColors.length;
    if (count == 0) return;
    final double tabWidth = (w - (count - 1) * gap) / count;
    final int clampedSelected = selectedIndex.clamp(0, count - 1);
    final double baselineY = h - 0.5;

    Path buildTabPath(double left, double right) {
      return Path()
        ..moveTo(left, baselineY - 0.5)
        ..lineTo(left, radius)
        ..arcToPoint(Offset(left + radius, 0.5), radius: Radius.circular(radius))
        ..lineTo(right - radius, 0.5)
        ..arcToPoint(Offset(right, radius), radius: Radius.circular(radius))
        ..lineTo(right, baselineY - 0.5);
    }

    // 1. Draw unselected tabs outlines (dimmer contour, sits on top of continuous baseline without overlapping)
    for (int i = 0; i < count; i++) {
      if (i == clampedSelected) continue;
      final double left = i * (tabWidth + gap);
      final double right = left + tabWidth;

      final isHovered = i == hoveredIndex;
      final tabColor = tabColors[i];
      final baseAccent = tabColor.alpha < 255 ? Colors.white : tabColor;

      final path = buildTabPath(left, right);

      if (isHovered) {
        // Neon contour glow on hover without interior gradient fill
        final glowPaint = Paint()
          ..color = baseAccent.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.butt
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
        canvas.drawPath(path, glowPaint);
      }

      final unselectedColor = isHovered
          ? (tabColor.alpha < 255 ? Colors.white.withValues(alpha: 0.65) : tabColor.withValues(alpha: 0.80))
          : (tabColor.alpha < 255 ? tabColor.withValues(alpha: 0.12) : tabColor.withValues(alpha: 0.35));

      final paint = Paint()
        ..color = unselectedColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isHovered ? 1.0 : 0.65
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(path, paint);
    }

    // 2. Draw active tab contour and continuous baseline running on both sides
    final activeColor = tabColors[clampedSelected];
    final double selLeft = clampedSelected * (tabWidth + gap);
    final double selRight = selLeft + tabWidth;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round;

    final glowPaint = Paint()
      ..color = activeColor.alpha < 255
          ? activeColor.withValues(alpha: 0.12)
          : activeColor.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);

    final baselinePath = Path();

    // Continuous baseline line to the left of the active tab
    if (clampedSelected > 0) {
      baselinePath.moveTo(0, baselineY);
      baselinePath.lineTo(selLeft, baselineY);
      baselinePath.lineTo(selLeft, radius);
    } else {
      baselinePath.moveTo(selLeft, baselineY);
      baselinePath.lineTo(selLeft, radius);
    }

    // Active tab contour
    baselinePath.arcToPoint(
      Offset(selLeft + radius, 0.5),
      radius: Radius.circular(radius),
    );
    baselinePath.lineTo(selRight - radius, 0.5);
    baselinePath.arcToPoint(
      Offset(selRight, radius),
      radius: Radius.circular(radius),
    );
    baselinePath.lineTo(selRight, baselineY);

    // Continuous baseline line to the right of the active tab
    if (clampedSelected < count - 1) {
      baselinePath.lineTo(w, baselineY);
    }

    // Draw neon glow under active contour and baseline
    canvas.drawPath(baselinePath, glowPaint);
    // Draw sharp vibrant contour and baseline
    canvas.drawPath(baselinePath, activePaint);
  }

  @override
  bool shouldRepaint(covariant FolderTabsPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.tabColors != tabColors ||
        oldDelegate.gap != gap ||
        oldDelegate.radius != radius;
  }
}

/// A reusable interactive folder tabs bar with glowing contours and hover/splash effects.
class FolderTabsBar extends StatefulWidget {
  final List<FolderTabItem> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback? onActiveTabReselected;
  final double tabHeight;
  final double gap;
  final double radius;
  final bool showTooltips;

  const FolderTabsBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
    this.onActiveTabReselected,
    this.tabHeight = 42.0,
    this.gap = 8.0,
    this.radius = 10.0,
    this.showTooltips = true,
  });

  @override
  State<FolderTabsBar> createState() => _FolderTabsBarState();
}

class _FolderTabsBarState extends State<FolderTabsBar> {
  int? _hoveredTabIndex;

  @override
  Widget build(BuildContext context) {
    final count = widget.tabs.length;
    final selectedIndex = widget.selectedIndex.clamp(0, count - 1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        return SizedBox(
          height: widget.tabHeight,
          width: totalWidth,
          child: Stack(
            children: [
              // 1. Custom painter drawing the folder tab contours and branching baseline
              Positioned.fill(
                child: CustomPaint(
                  painter: FolderTabsPainter(
                    selectedIndex: selectedIndex,
                    hoveredIndex: _hoveredTabIndex,
                    tabColors: widget.tabs.map((t) => t.color).toList(),
                    gap: widget.gap,
                    radius: widget.radius,
                  ),
                ),
              ),

              // 2. Interactive Row of icons and tap handlers
              Row(
                children: [
                  for (int i = 0; i < count; i++) ...[
                    if (i > 0) SizedBox(width: widget.gap),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final item = widget.tabs[i];
                          final isColorlessTab = item.key == 'all' || item.key == 'biz_all' || item.color.alpha < 255;
                          final tabAccentColor = isColorlessTab ? Colors.white : item.color;
                          final isSelected = i == selectedIndex;
                          final isHovered = i == _hoveredTabIndex;
                          final isLit = isSelected || isHovered;

                          final iconColor = isLit
                              ? tabAccentColor
                              : (isColorlessTab
                                  ? Colors.white38
                                  : item.color.withValues(alpha: 0.60));

                          final iconShadows = isLit
                              ? VfdDisplay.createSublineGlow(tabAccentColor)
                              : null;

                          final tabContent = Material(
                            color: Colors.transparent,
                            child: InkWell(
                              key: ValueKey('filter_${item.key}'),
                              borderRadius: BorderRadius.vertical(top: Radius.circular(widget.radius)),
                              hoverColor: Colors.transparent,
                              splashColor: tabAccentColor.withValues(alpha: 0.24),
                              highlightColor: tabAccentColor.withValues(alpha: 0.12),
                              onHover: (hovering) {
                                if ((_hoveredTabIndex == i) != hovering) {
                                  setState(() {
                                    _hoveredTabIndex = hovering ? i : null;
                                  });
                                }
                              },
                              onTap: () {
                                if (selectedIndex != i) {
                                  widget.onTabSelected(i);
                                } else {
                                  widget.onActiveTabReselected?.call();
                                }
                              },
                              child: SizedBox(
                                height: widget.tabHeight,
                                child: Center(
                                  child: item.customIconBuilder != null
                                      ? item.customIconBuilder!(iconColor, iconShadows)
                                      : Icon(
                                          item.icon,
                                          size: 20,
                                          color: iconColor,
                                          shadows: iconShadows,
                                        ),
                                ),
                              ),
                            ),
                          );

                          if (widget.showTooltips && item.tooltip.isNotEmpty) {
                            return Tooltip(
                              message: item.tooltip,
                              child: tabContent,
                            );
                          }
                          return tabContent;
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

