import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'budget_repository.dart';

/// Helper for initializing and managing local storage on mobile platforms (Android/iOS).
class MobileBudgetInit {
  static const String _prefKeyCustomDir = 'custom_budget_data_directory';

  /// Resolves the default internal app directory for storing budget files.
  static Future<Directory> getDefaultDirectory() async {
    if (kIsWeb) {
      return Directory('budget_data');
    }
    if (Platform.isAndroid || Platform.isIOS) {
      final docDir = await getApplicationDocumentsDirectory();
      return Directory('${docDir.path}/budget_data');
    }
    return Directory('budget_data');
  }

  /// Saves the user's custom budget data directory to SharedPreferences.
  static Future<void> persistCustomDirectory(String path) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKeyCustomDir, path.trim());
    } catch (_) {}
  }

  /// Clears the saved custom directory, resetting back to the internal default.
  static Future<void> resetToDefaultDirectory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKeyCustomDir);
    } catch (_) {}
  }

  /// Ensures Android storage permissions if the given path is in external storage.
  static Future<bool> ensureStoragePermission(String path) async {
    if (kIsWeb || !Platform.isAndroid) return true;

    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      // Internal sandbox directory never requires extra OS permissions
      if (path.startsWith(appDocDir.path)) {
        return true;
      }
    } catch (_) {}

    try {
      // For external storage paths on Android 11+ (API 30+), check MANAGE_EXTERNAL_STORAGE
      if (await Permission.manageExternalStorage.isGranted) {
        return true;
      }
      final status = await Permission.manageExternalStorage.request();
      if (status.isGranted) return true;

      // Fallback for older Android versions (<= API 29)
      final legacyStatus = await Permission.storage.request();
      if (legacyStatus.isGranted) return true;
    } catch (_) {}

    return false;
  }

  /// Resolves the working budget directory, prioritizing user's saved preference.
  static Future<Directory> resolveDirectory({String fallbackPath = 'budget_data'}) async {
    if (kIsWeb) {
      return Directory(fallbackPath);
    }

    Directory targetDir;
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        // Check if user previously saved a custom directory
        final prefs = await SharedPreferences.getInstance();
        final savedPath = prefs.getString(_prefKeyCustomDir);

        if (savedPath != null && savedPath.trim().isNotEmpty) {
          final customDir = Directory(savedPath.trim());
          if (await customDir.exists()) {
            targetDir = customDir;
          } else {
            final defaultDir = await getDefaultDirectory();
            targetDir = defaultDir;
          }
        } else {
          final defaultDir = await getDefaultDirectory();
          targetDir = defaultDir;
        }
      } else {
        // macOS / Linux / Windows desktop
        targetDir = await BudgetRepository.resolveInitialBudgetDir(fallbackPath: fallbackPath);
      }
    } catch (_) {
      targetDir = Directory(fallbackPath);
    }

    if (!await targetDir.exists()) {
      try {
        await targetDir.create(recursive: true);
      } catch (_) {}
    }

    // Seed initial bundled data on first launch if directory is empty
    await _seedInitialDataIfNeeded(targetDir);

    return targetDir;
  }

  static Future<void> _seedInitialDataIfNeeded(Directory dir) async {
    try {
      final categoriesFile = File('${dir.path}/categories.json');
      if (!await categoriesFile.exists()) {
        final bundledCategories = await rootBundle.loadString('assets/default_data/categories.json');
        await categoriesFile.writeAsString(bundledCategories);
      }

      final accountsFile = File('${dir.path}/accounts.json');
      if (!await accountsFile.exists()) {
        final bundledAccounts = await rootBundle.loadString('assets/default_data/accounts.json');
        await accountsFile.writeAsString(bundledAccounts);
      }

      final customIconsFile = File('${dir.path}/custom_icons.json');
      if (!await customIconsFile.exists()) {
        try {
          final bundledIcons = await rootBundle.loadString('assets/default_data/custom_icons.json');
          await customIconsFile.writeAsString(bundledIcons);
        } catch (_) {}
      }

      final initialMonthFile = File('${dir.path}/2026-10.md');
      if (!await initialMonthFile.exists()) {
        try {
          final bundledMonth = await rootBundle.loadString('assets/default_data/2026-10.md');
          await initialMonthFile.writeAsString(bundledMonth);
        } catch (_) {}
      }
    } catch (_) {
      // Gracefully ignore in testing environments without rootBundle
    }
  }
}
