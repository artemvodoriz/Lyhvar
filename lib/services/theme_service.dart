import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Describes a visual theme preset (header wallpaper + base surface colors).
/// Structured to support additional color token overrides in future updates.
class AppThemePreset {
  final String id;
  final String nameKey;
  final String shortCode;
  final String wallpaperAsset;
  final Color deepMetalColor;

  const AppThemePreset({
    required this.id,
    required this.nameKey,
    required this.shortCode,
    required this.wallpaperAsset,
    this.deepMetalColor = const Color(0xFF171A24),
  });
}

/// Manages the active visual theme / backdrop preset and persists user selection.
class ThemeService {
  static const String _prefKey = 'app_theme_id';

  static const List<AppThemePreset> presets = [
    AppThemePreset(
      id: 'wallpaper1',
      nameKey: 'theme_wallpaper_1',
      shortCode: '1',
      wallpaperAsset: 'assets/textures/wallpaper1.webp',
      deepMetalColor: Color(0xFF171A24),
    ),
    AppThemePreset(
      id: 'wallpaper2',
      nameKey: 'theme_wallpaper_2',
      shortCode: '2',
      wallpaperAsset: 'assets/textures/wallpaper2.webp',
      deepMetalColor: Color(0xFF171A24),
    ),
  ];

  static final ValueNotifier<AppThemePreset> currentTheme =
      ValueNotifier<AppThemePreset>(presets.first);

  /// Initializes the active theme from persistent storage.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getString(_prefKey);
      if (savedId != null) {
        currentTheme.value = _findById(savedId);
      }
    } catch (_) {
      currentTheme.value = presets.first;
    }
  }

  /// Switches the active theme immediately and persists the selection.
  static Future<void> setTheme(String themeId) async {
    currentTheme.value = _findById(themeId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, currentTheme.value.id);
    } catch (_) {}
  }

  static AppThemePreset _findById(String id) {
    for (final preset in presets) {
      if (preset.id == id) return preset;
    }
    return presets.first;
  }
}
