import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import '../services/icon_catalog.dart';

/// Unified widget for rendering either pre-loaded font glyphs (Tabler) or user-imported SVGs.
class AppIcon extends StatelessWidget {
  final String? iconId;
  final Color? color;
  final double size;
  final IconData fallback;

  const AppIcon({
    super.key,
    required this.iconId,
    this.color,
    this.size = 20,
    this.fallback = TablerIcons.category,
  });

  @override
  Widget build(BuildContext context) {
    if (IconCatalog.isCustomSvg(iconId)) {
      final custom = IconCatalog.getCustomSvg(iconId);
      if (custom != null && custom.svgString.isNotEmpty) {
        return SvgPicture.string(
          custom.svgString,
          width: size,
          height: size,
          fit: BoxFit.contain,
          colorFilter: color != null ? ColorFilter.mode(color!, BlendMode.srcIn) : null,
          placeholderBuilder: (_) => Icon(
            fallback,
            color: color,
            size: size,
          ),
        );
      }
    }

    return Icon(
      IconCatalog.getIcon(iconId, fallback: fallback),
      color: color,
      size: size,
    );
  }
}
