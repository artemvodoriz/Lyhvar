import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Catalog of curated harmonious colors and utility methods for tint/shade generation.
class ColorCatalog {
  /// Standard 3 primary colors for the entire application:
  /// Red for Expenses, Green for Income, Blue for Transfers and Accounts.
  static const Color expenseColor = Color(0xFFEF4444);
  static const Color incomeColor = Color(0xFF10B981);
  static const Color transferColor = Color(0xFF3B82F6);
  static const Color accountColor = Color(0xFF38BDF8);
  static const Color accountAccentColor = Color(0xFF38BDF8);

  static const String expenseHex = AppColors.expenseHex;
  static const String incomeHex = AppColors.incomeHex;
  static const String transferHex = AppColors.transferHex;
  static const String accountHex = AppColors.accountHex;

  /// Returns the standardized color for a category based on whether it is income, expense, or transfer.
  static Color colorForCategory({required bool isIncome, bool isTransfer = false}) {
    if (isTransfer) return transferColor;
    return isIncome ? incomeColor : expenseColor;
  }

  /// Returns the standardized hex string for a category based on whether it is income, expense, or transfer.
  static String hexForCategory({required bool isIncome, bool isTransfer = false}) =>
      AppColors.hexForCategory(isIncome: isIncome, isTransfer: isTransfer);

  /// Returns the standardized color for transfers.
  static Color colorForTransfer() => transferColor;

  /// Returns the standardized hex string for transfers.
  static String hexForTransfer() => AppColors.hexForTransfer();

  /// Returns the standardized color for accounts.
  static Color colorForAccount() => accountColor;

  /// Returns the standardized hex string for accounts.
  static String hexForAccount() => AppColors.hexForAccount();

  /// Base curated color palette (hex strings) for accounts and main categories.
  static const List<String> baseColors = [
    '#6366F1', // Indigo
    '#3B82F6', // Blue
    '#0EA5E9', // Sky
    '#06B6D4', // Cyan
    '#14B8A6', // Teal
    '#10B981', // Emerald
    '#84CC16', // Lime
    '#EAB308', // Yellow
    '#F59E0B', // Amber
    '#F97316', // Orange
    '#EF4444', // Red
    '#F43F5E', // Rose
    '#EC4899', // Pink
    '#D946EF', // Fuchsia
    '#A855F7', // Purple
    '#8B5CF6', // Violet
    '#64748B', // Slate
    '#71717A', // Zinc
    '#B45309', // Warm Bronze
    '#78350F', // Dark Brown
  ];

  /// Parses a hex color string like '#6366F1' into a Flutter [Color].
  static Color fromHex(String? hexString, {Color fallback = const Color(0xFF6366F1)}) {
    if (hexString == null || hexString.isEmpty) return fallback;
    final clean = hexString.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      if (val != null) return Color(val);
    } else if (clean.length == 8) {
      final val = int.tryParse(clean, radix: 16);
      if (val != null) return Color(val);
    }
    return fallback;
  }

  /// Converts a Flutter [Color] to a standard hex string like '#6366F1'.
  static String toHex(Color color) {
    return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
  }

  /// Generates a curated palette of tints and shades from a parent category's color.
  /// Subcategories select from these harmonious shades.
  static List<Color> generateSubcategoryShades(Color parentColor) {
    final hsl = HSLColor.fromColor(parentColor);

    return [
      // 1. Very light pastel tint
      hsl.withLightness((hsl.lightness + 0.35).clamp(0.1, 0.88)).toColor(),
      // 2. Light tint
      hsl.withLightness((hsl.lightness + 0.20).clamp(0.1, 0.80)).toColor(),
      // 3. Soft tint
      hsl.withLightness((hsl.lightness + 0.10).clamp(0.1, 0.72)).toColor(),
      // 4. Base parent color
      parentColor,
      // 5. Deeper shade
      hsl.withLightness((hsl.lightness - 0.12).clamp(0.15, 0.9)).toColor(),
      // 6. Deep rich shade
      hsl.withLightness((hsl.lightness - 0.22).clamp(0.12, 0.9)).toColor(),
      // 7. Slightly warmer hue shift
      hsl.withHue((hsl.hue + 18) % 360).withLightness((hsl.lightness + 0.05).clamp(0.2, 0.8)).toColor(),
      // 8. Slightly cooler hue shift
      hsl.withHue((hsl.hue - 18 + 360) % 360).withLightness((hsl.lightness + 0.05).clamp(0.2, 0.8)).toColor(),
    ];
  }

  /// Suggests a vibrant, specific color for a category or subcategory name.
  static Color suggestColorForName(String name) {
    final n = name.toLowerCase().trim();

    if (n.contains('продукт') || n.contains('харч') || n.contains('kaufland') || n.contains('сільпо') || n.contains('атб')) {
      return const Color(0xFFF59E0B); // Amber
    }
    if (n.contains('обід') || n.contains('кафе') || n.contains('ресторан') || n.contains('їжа')) {
      return const Color(0xFFF97316); // Orange
    }
    if (n.contains('кава') || n.contains('coffee')) {
      return const Color(0xFFB45309); // Warm Bronze
    }
    if (n.contains('комунал') || n.contains('електр') || n.contains('опален') || n.contains('газ') || n.contains('інтернет')) {
      return const Color(0xFF0EA5E9); // Sky Blue
    }
    if (n.contains('квартплат') || n.contains('дім') || n.contains('оренд') || n.contains('житло')) {
      return const Color(0xFF8B5CF6); // Violet
    }
    if (n.contains('прибуток') || n.contains('зарплат') || n.contains('зп') || n.contains('patreon') || n.contains('дохід')) {
      return const Color(0xFF10B981); // Emerald Green
    }
    if (n.contains('покупк') || n.contains('шопінг') || n.contains('amazon')) {
      return const Color(0xFFEC4899); // Pink
    }
    if (n.contains('підписк') || n.contains('youtube') || n.contains('netflix')) {
      return const Color(0xFFF43F5E); // Rose
    }
    if (n.contains('авто') || n.contains('машин') || n.contains('пальн') || n.contains('бензин') || n.contains('транспорт')) {
      return const Color(0xFF06B6D4); // Cyan
    }
    if (n.contains('аптек') || n.contains('ліки') || n.contains('здоров') || n.contains('лікар')) {
      return const Color(0xFF14B8A6); // Teal
    }
    if (n.contains('подарунк') || n.contains('свято')) {
      return const Color(0xFFEAB308); // Yellow
    }
    if (n.contains('ігр') || n.contains('game') || n.contains('розваг')) {
      return const Color(0xFFA855F7); // Purple
    }
    if (n.contains('сім\'я') || n.contains('сімейн') || n.contains('діти')) {
      return const Color(0xFFD946EF); // Fuchsia
    }
    if (n.contains('jobcenter') || n.contains('робот')) {
      return const Color(0xFF3B82F6); // Blue
    }

    final hash = n.codeUnits.fold<int>(0, (prev, elem) => prev + elem);
    final hex = baseColors[hash % baseColors.length];
    return fromHex(hex);
  }

  /// Suggests a vibrant, distinct color for an account.
  static Color suggestColorForAccount(String name) {
    final n = name.toLowerCase().trim();
    if (n.contains('готівка') || n.contains('гаманець') || n.contains('cash')) {
      return const Color(0xFF10B981); // Emerald
    }
    if (n.contains('paypal')) {
      return const Color(0xFF0EA5E9); // Sky blue
    }
    if (n.contains('скарбничка') || n.contains('piggy')) {
      return const Color(0xFFF59E0B); // Amber
    }
    if (n.contains('business')) {
      return const Color(0xFF6366F1); // Indigo
    }
    if (n.contains('usd') || n.contains('bar') || n.contains('btb')) {
      return const Color(0xFF06B6D4); // Cyan
    }
    if (n.contains('vanda')) {
      return const Color(0xFF8B5CF6); // Violet
    }
    if (n.contains('db ') || n.contains('bank') || n.contains('банк')) {
      return const Color(0xFF3B82F6); // Blue
    }

    final hash = n.codeUnits.fold<int>(0, (prev, elem) => prev + elem);
    final hex = baseColors[hash % baseColors.length];
    return fromHex(hex);
  }
}

