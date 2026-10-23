import 'package:flutter/material.dart';

/// App color palette and theme configurations.
class AppTheme {
  static const primaryColor = Color(0xFF6366F1); // Indigo
  static const primaryDark = Color(0xFF4F46E5);
  static const accentColor = Color(0xFF10B981); // Emerald
  static const expenseColor = Color(0xFFEF4444); // Crimson
  static const incomeColor = Color(0xFF10B981); // Emerald

  static const darkBackground = Color(0xFF171A24);
  static const darkSurface = Color(0xFF1E293B); // Slate 800
  static const darkCard = Color(0xFF334155); // Slate 700

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: primaryColor,
        secondary: accentColor,
        surface: darkSurface,
        error: expenseColor,
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF334155), width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        // Transparent so the shared MetalBackground texture continues under the header.
        backgroundColor: Colors.transparent,
        elevation: 0,
        // Keep the header color static: disable Material 3 scroll-under elevation and tint overlay.
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      fontFamily: null, // Use system font
    );
  }
}
