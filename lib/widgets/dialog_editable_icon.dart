import 'package:flutter/material.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';

/// Large tappable icon preview with a small pencil edit badge at the bottom-right.
/// Used in create and edit dialogs for accounts, categories, and subcategories.
class DialogEditableIcon extends StatelessWidget {
  final String? iconId;
  final Color color;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final IconData fallback;

  const DialogEditableIcon({
    super.key,
    required this.iconId,
    required this.color,
    required this.onTap,
    this.size = 72,
    this.iconSize = 38,
    this.fallback = Icons.category,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Tooltip(
        message: 'choose_icon'.tr(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(size / 2),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2),
                  ),
                  child: Center(
                    child: AppIcon(
                      iconId: iconId,
                      color: color,
                      size: iconSize,
                      fallback: fallback,
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 1.5),
                    ),
                    child: Icon(
                      Icons.edit,
                      size: 13,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
