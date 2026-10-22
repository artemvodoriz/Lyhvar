import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'budget_repository.dart';

/// Helper for managing storage and directory selection on mobile platforms (Android/iOS).
class MobileBudgetInit {
  static const String _prefKeyCustomDir = 'custom_budget_data_directory';

  /// Checks if the user has already configured/selected a budget directory.
  static Future<bool> hasConfiguredDirectory() async {
    if (kIsWeb) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKeyCustomDir);
      return saved != null && saved.trim().isNotEmpty && Directory(saved.trim()).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Resolves the default internal app directory for storing budget files.
  static Future<Directory> getDefaultDirectory() async {
    if (kIsWeb) {
      return Directory('budget_data');
    }
    if (Platform.isAndroid || Platform.isIOS) {
      final docDir = await getApplicationDocumentsDirectory();
      return Directory('${docDir.path}/Lyhvar');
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

  /// Clears the saved custom directory.
  static Future<void> resetToDefaultDirectory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKeyCustomDir);
    } catch (_) {}
  }

  /// Opens the native Android / OS directory picker so the user selects a folder visually.
  static Future<String?> pickDirectoryWithNativePicker() async {
    try {
      final selectedPath = await FilePicker.getDirectoryPath(
        dialogTitle: 'Оберіть папку для даних бюджету',
      );
      if (selectedPath != null && selectedPath.trim().isNotEmpty) {
        return selectedPath.trim();
      }
    } catch (_) {}
    return null;
  }

  /// Ensures Android storage permissions if the given path is in external storage.
  static Future<bool> ensureStoragePermission(String path) async {
    if (kIsWeb || !Platform.isAndroid) return true;

    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      if (path.startsWith(appDocDir.path)) {
        return true;
      }
    } catch (_) {}

    try {
      if (await Permission.manageExternalStorage.isGranted) {
        return true;
      }
      final status = await Permission.manageExternalStorage.request();
      if (status.isGranted) return true;

      final legacyStatus = await Permission.storage.request();
      if (legacyStatus.isGranted) return true;
    } catch (_) {}

    return false;
  }

  /// Resolves the working budget directory. Returns null if on mobile and no folder has been configured yet.
  static Future<Directory?> resolveDirectory({String fallbackPath = 'budget_data'}) async {
    if (kIsWeb) {
      return Directory(fallbackPath);
    }

    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final prefs = await SharedPreferences.getInstance();
        final savedPath = prefs.getString(_prefKeyCustomDir);

        if (savedPath != null && savedPath.trim().isNotEmpty) {
          final customDir = Directory(savedPath.trim());
          if (await customDir.exists()) {
            return customDir;
          }
        }
        // No directory configured yet on mobile
        return null;
      } else {
        return await BudgetRepository.resolveInitialBudgetDir(fallbackPath: fallbackPath);
      }
    } catch (_) {
      return Directory(fallbackPath);
    }
  }

  /// Initializes a clean, empty budget repository structure in the given directory.
  /// Does NOT contain any personal user transactions or balances.
  static Future<void> initializeCleanDirectory(Directory dir) async {
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final categoriesFile = File('${dir.path}/categories.json');
    if (!await categoriesFile.exists()) {
      const defaultCategories = [
        {
          "name": "Продукти",
          "icon": "shopping-cart",
          "color": "#3B82F6",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Житло",
          "icon": "home",
          "color": "#10B981",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Транспорт",
          "icon": "car",
          "color": "#F59E0B",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Розваги",
          "icon": "device-gamepad-2",
          "color": "#8B5CF6",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Зарплата",
          "icon": "cash",
          "color": "#10B981",
          "isIncome": true,
          "subcategories": []
        }
      ];
      await categoriesFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(defaultCategories),
      );
    }

    final accountsFile = File('${dir.path}/accounts.json');
    if (!await accountsFile.exists()) {
      const defaultAccounts = [
        {
          "name": "Готівка",
          "currency": "UAH",
          "icon": "wallet",
          "color": "#10B981"
        },
        {
          "name": "Картка",
          "currency": "UAH",
          "icon": "credit-card",
          "color": "#3B82F6"
        }
      ];
      await accountsFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(defaultAccounts),
      );
    }

    final customIconsFile = File('${dir.path}/custom_icons.json');
    if (!await customIconsFile.exists()) {
      await customIconsFile.writeAsString('[]');
    }

    // Create a starter month template if no .md files exist
    try {
      final files = dir.listSync();
      final hasMd = files.any((f) => f is File && f.path.endsWith('.md'));
      if (!hasMd) {
        final now = DateTime.now();
        final mId = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        const ukrMonths = [
          '', 'Січень', 'Лютий', 'Березень', 'Квітень', 'Травень', 'Червень',
          'Липень', 'Серпень', 'Вересень', 'Жовтень', 'Листопад', 'Грудень'
        ];
        final title = '${ukrMonths[now.month]} ${now.year}';
        final initialContent = '''---
month: "$mId"
title: "$title"
exchangeRateUsdEur: 0.89
openingBalances:
  "Готівка": 0.0
  "Картка": 0.0
---

# Залишки на початок місяця
- Готівка: 0.00 UAH
- Картка: 0.00 UAH

# Трансфери між рахунками
| Дата | Звідки | Куди | Сума списання | Сума зарахування | Тип | Коментар |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |

# Транзакції
| Дата | Категорія | Підкатегорія | Опис | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |

# Залишки на кінець місяця
- Готівка: 0.00 UAH
- Картка: 0.00 UAH
''';
        final monthFile = File('${dir.path}/$mId.md');
        await monthFile.writeAsString(initialContent);
      }
    } catch (_) {}
  }
}
