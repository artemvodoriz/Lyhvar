import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/services/budget_repository.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('lyhvar_test_');
  });

  tearDown(() async {
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  group('BudgetRepository directory creation & selection tests', () {
    test('createDefaultDirectory prompts user to pick location and creates Lyhvar subfolder', () async {
      String? persistedPath;
      String? recordedTitle;

      final repo = BudgetRepository(
        budgetDir: Directory(''),
        onPickDirectory: ({String? dialogTitle}) async {
          recordedTitle = dialogTitle;
          return tempDir.path;
        },
        onPersistDirectory: (path) async {
          persistedPath = path;
        },
      );

      final success = await repo.createDefaultDirectory();

      expect(success, isTrue);
      expect(recordedTitle, contains('Оберіть папку або диск'));
      // Should create Lyhvar folder inside the chosen location
      final expectedPath = '${tempDir.path}/Lyhvar';
      expect(persistedPath, equals(expectedPath));
      expect(repo.budgetDir.path, equals(expectedPath));
      expect(await Directory(expectedPath).exists(), isTrue);
      expect(await File('$expectedPath/categories.json').exists(), isTrue);
    });

    test('createDefaultDirectory uses picked path directly if already named Lyhvar', () async {
      final lyhvarFolder = Directory('${tempDir.path}/Lyhvar');
      await lyhvarFolder.create(recursive: true);
      String? persistedPath;

      final repo = BudgetRepository(
        budgetDir: Directory(''),
        onPickDirectory: ({String? dialogTitle}) async => lyhvarFolder.path,
        onPersistDirectory: (path) async {
          persistedPath = path;
        },
      );

      final success = await repo.createDefaultDirectory();

      expect(success, isTrue);
      expect(persistedPath, equals(lyhvarFolder.path));
      expect(repo.budgetDir.path, equals(lyhvarFolder.path));
    });

    test('createDefaultDirectory returns false gracefully when user cancels picker dialog', () async {
      final repo = BudgetRepository(
        budgetDir: Directory(''),
        onPickDirectory: ({String? dialogTitle}) async => null,
      );

      final success = await repo.createDefaultDirectory();

      expect(success, isFalse);
    });

    test('pickDirectoryOnDevice opens existing folder directly without creating extra subfolder', () async {
      final existingFolder = Directory('${tempDir.path}/MyExistingBudget');
      await existingFolder.create(recursive: true);
      String? persistedPath;
      String? recordedTitle;

      final repo = BudgetRepository(
        budgetDir: Directory(''),
        onPickDirectory: ({String? dialogTitle}) async {
          recordedTitle = dialogTitle;
          return existingFolder.path;
        },
        onPersistDirectory: (path) async {
          persistedPath = path;
        },
      );

      final success = await repo.pickDirectoryOnDevice();

      expect(success, isTrue);
      expect(recordedTitle, contains('Оберіть наявну папку з даними'));
      expect(persistedPath, equals(existingFolder.path));
      expect(repo.budgetDir.path, equals(existingFolder.path));
      expect(await File('${existingFolder.path}/categories.json').exists(), isTrue);
    });
  });
}

