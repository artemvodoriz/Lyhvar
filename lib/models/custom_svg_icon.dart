import 'dart:convert';

/// Represents a user-imported custom SVG icon.
class CustomSvgIcon {
  static const String defaultCategory = 'Мої SVG';

  final String id;
  final String name;
  final String category;
  final String svgString;
  final List<String> tags;

  const CustomSvgIcon({
    required this.id,
    required this.name,
    this.category = defaultCategory,
    required this.svgString,
    this.tags = const [],
  });

  CustomSvgIcon copyWith({
    String? id,
    String? name,
    String? category,
    String? svgString,
    List<String>? tags,
  }) {
    return CustomSvgIcon(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      svgString: svgString ?? this.svgString,
      tags: tags ?? this.tags,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'svgString': svgString,
        'tags': tags,
      };

  factory CustomSvgIcon.fromJson(Map<String, dynamic> json) => CustomSvgIcon(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'SVG Іконка',
        category: 'Мої SVG',
        svgString: json['svgString'] as String? ?? '',
        tags: (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      );

  /// Checks whether input text looks like a URL or file address to an SVG file.
  static bool isUrlOrAddress(String input) {
    final text = input.trim();
    if (text.isEmpty) return false;
    if (text.startsWith('http://') || text.startsWith('https://')) return true;
    if (text.startsWith('file://')) return true;
    if (text.toLowerCase().endsWith('.svg') && !text.contains('<') && !text.contains('\n')) return true;
    return false;
  }

  /// Extracts external SVG URL from an `<image href="...">` or `<use xlink:href="...">` tag if present.
  static String? extractHrefUrl(String input) {
    final match = RegExp(
      r'''(?:href|xlink:href)\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(input);
    if (match != null) {
      final href = match.group(1)?.trim();
      if (href != null && (href.startsWith('http://') || href.startsWith('https://') || href.startsWith('file://') || href.toLowerCase().endsWith('.svg'))) {
        return href;
      }
    }
    return null;
  }

  /// Extracts a human-friendly name from a URL or local file path.
  static String extractNameFromUrlOrPath(String urlOrPath) {
    var clean = urlOrPath.split('?').first.split('#').first.trim();
    final lastSlash = clean.lastIndexOf(RegExp(r'[/\\]'));
    if (lastSlash != -1) {
      clean = clean.substring(lastSlash + 1);
    }
    if (clean.toLowerCase().endsWith('.svg')) {
      clean = clean.substring(0, clean.length - 4);
    }
    clean = clean.replaceAll(RegExp(r'[-_]'), ' ').trim();
    if (clean.isEmpty) return 'SVG Іконка';
    return clean[0].toUpperCase() + clean.substring(1);
  }

  /// Heuristically calculates a square viewBox (e.g. 24x24 or 512x512) from coordinates in a path.
  static String estimateViewBox(String pathOrSnippet) {
    final matches = RegExp(r'[-+]?[0-9]*\.?[0-9]+').allMatches(pathOrSnippet);
    double? maxCoord;

    for (final m in matches) {
      final val = double.tryParse(m.group(0)!);
      if (val != null) {
        final absVal = val.abs();
        if (maxCoord == null || absVal > maxCoord) maxCoord = absVal;
      }
    }

    if (maxCoord == null || maxCoord <= 0) {
      return '0 0 24 24';
    }

    if (maxCoord <= 24) return '0 0 24 24';
    if (maxCoord <= 32) return '0 0 32 32';
    if (maxCoord <= 48) return '0 0 48 48';
    if (maxCoord <= 64) return '0 0 64 64';
    if (maxCoord <= 100) return '0 0 100 100';
    if (maxCoord <= 128) return '0 0 128 128';
    if (maxCoord <= 256) return '0 0 256 256';
    if (maxCoord <= 512) return '0 0 512 512';
    if (maxCoord <= 1024) return '0 0 1024 1024';

    final ceilVal = maxCoord.ceil();
    return '0 0 $ceilVal $ceilVal';
  }

  /// Sanitizes, extracts, or auto-wraps SVG text from clipboard, URLs or file contents.
  /// Seamlessly handles:
  /// - Full `<svg>...</svg>` documents
  /// - Inner SVG tags: `<path ...>`, `<g>...`, `<circle ...>`, etc.
  /// - Attribute strings: `d="..."` or `d='...'`
  /// - Raw vector path coordinate strings (starts with `M` or `m`)
  /// Returns null only if no valid vector content can be identified.
  static String? sanitizeSvg(String rawInput) {
    var text = rawInput.trim();
    if (text.isEmpty) return null;

    // Handle data URI prefix if present: data:image/svg+xml;utf8,<svg...
    if (text.startsWith('data:image/svg+xml')) {
      final commaIndex = text.indexOf(',');
      if (commaIndex != -1) {
        final data = text.substring(commaIndex + 1);
        if (text.contains(';base64,')) {
          try {
            text = utf8.decode(base64.decode(data));
          } catch (_) {
            return null;
          }
        } else {
          text = Uri.decodeComponent(data);
        }
      }
    }

    // Check if input is a raw d="..." or d='...' attribute
    final dAttrMatch = RegExp(r'''^d\s*=\s*["']([^"']+)["']''', caseSensitive: false).firstMatch(text);
    if (dAttrMatch != null) {
      final dValue = dAttrMatch.group(1) ?? '';
      final vb = estimateViewBox(dValue);
      text = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$vb"><path d="$dValue" fill="currentColor"/></svg>';
    }

    // Check if input is raw path coordinates (e.g. starts with M or m and contains SVG command tokens)
    if (!text.contains('<') && RegExp(r'^[Mm]\s*[-+]?[0-9]').hasMatch(text)) {
      final vb = estimateViewBox(text);
      text = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$vb"><path d="$text" fill="currentColor"/></svg>';
    }

    // Locate opening <svg and closing </svg>
    final startIndex = text.indexOf('<svg');
    final endIndex = text.lastIndexOf('</svg>');

    if (startIndex == -1 || endIndex == -1 || endIndex <= startIndex) {
      // Check if text contains inner vector elements without outer <svg>
      final hasVectorElement = text.contains('<path') ||
          text.contains('<g') ||
          text.contains('<circle') ||
          text.contains('<rect') ||
          text.contains('<polygon') ||
          text.contains('<ellipse') ||
          text.contains('<polyline') ||
          text.contains('<line');

      if (hasVectorElement) {
        final vb = estimateViewBox(text);
        text = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$vb" fill="currentColor">$text</svg>';
      } else {
        return null;
      }
    }

    // Re-locate bounds of <svg ... </svg>
    final finalStart = text.indexOf('<svg');
    final finalEnd = text.lastIndexOf('</svg>');
    if (finalStart == -1 || finalEnd == -1 || finalEnd <= finalStart) {
      return null;
    }

    var svg = text.substring(finalStart, finalEnd + 6).trim();

    // Strip out any <script> tags for safety
    svg = svg.replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '');

    // Ensure proper viewBox for responsive scaling in flutter_svg
    final openTagMatch = RegExp(r'<svg([^>]*)>', caseSensitive: false).firstMatch(svg);
    if (openTagMatch != null) {
      var attrs = openTagMatch.group(1) ?? '';
      bool attrsChanged = false;

      // Ensure xmlns
      if (!attrs.contains('xmlns')) {
        attrs = '$attrs xmlns="http://www.w3.org/2000/svg"';
        attrsChanged = true;
      }

      // Ensure viewBox
      if (!attrs.contains('viewBox') && !attrs.contains('viewbox')) {
        final widthMatch = RegExp(r'width\s*=\s*["\x27]([\d.]+)(?:px)?["\x27]', caseSensitive: false).firstMatch(attrs);
        final heightMatch = RegExp(r'height\s*=\s*["\x27]([\d.]+)(?:px)?["\x27]', caseSensitive: false).firstMatch(attrs);
        if (widthMatch != null && heightMatch != null) {
          final w = widthMatch.group(1);
          final h = heightMatch.group(1);
          attrs = '$attrs viewBox="0 0 $w $h"';
          attrsChanged = true;
        } else {
          final vb = estimateViewBox(svg);
          attrs = '$attrs viewBox="$vb"';
          attrsChanged = true;
        }
      }

      if (attrsChanged) {
        svg = svg.replaceRange(openTagMatch.start, openTagMatch.end, '<svg$attrs>');
      }
    }

    return svg;
  }

  /// Toggles or updates the primary rendering mode (Fill vs Stroke) on an SVG string.
  static String applyStyleMode(String svg, {required bool isStroke}) {
    var result = svg;
    if (isStroke) {
      // Ensure stroke attributes and remove or disable solid fill
      if (result.contains('fill="currentColor"')) {
        result = result.replaceAll('fill="currentColor"', 'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"');
      } else if (!result.contains('stroke=')) {
        result = result.replaceFirst('<svg', '<svg fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"');
      }
    } else {
      // Ensure fill attribute and clear stroke overrides
      if (result.contains('fill="none"')) {
        result = result.replaceAll('fill="none"', 'fill="currentColor"');
      }
      result = result.replaceAll(RegExp(r'stroke\s*=\s*["\x27][^"\x27]+["\x27]'), 'stroke="none"');
    }
    return result;
  }

  /// Extracts suggested title from SVG <title> tag if available.
  static String? extractTitle(String svgContent) {
    final titleMatch = RegExp(r'<title>(.*?)</title>', caseSensitive: false).firstMatch(svgContent);
    if (titleMatch != null) {
      final title = titleMatch.group(1)?.trim();
      if (title != null && title.isNotEmpty) {
        return title;
      }
    }
    return null;
  }

  /// Generates a unique icon ID from name or timestamp.
  static String generateId(String name) {
    final clean = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9а-яіїєґ_]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .trim();
    final ts = DateTime.now().millisecondsSinceEpoch % 100000;
    if (clean.isEmpty) {
      return 'svg_icon_$ts';
    }
    return 'svg_${clean}_$ts';
  }
}
