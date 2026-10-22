import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'budget_repository.dart';

/// Helper for initializing local storage on mobile platforms (Android/iOS).
class MobileBudgetInit {
  static Future<Directory> resolveDirectory({String fallbackPath = 'budget_data'}) async {
    if (kIsWeb) {
      return Directory(fallbackPath);
    }

    Directory targetDir;
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final docDir = await getApplicationDocumentsDirectory();
        targetDir = Directory('${docDir.path}/budget_data');
      } else {
        // macOS / Linux / Windows desktop
        targetDir = await BudgetRepository.resolveInitialBudgetDir(fallbackPath: fallbackPath);
      }
    } catch (_) {
      targetDir = Directory(fallbackPath);
    }

    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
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
