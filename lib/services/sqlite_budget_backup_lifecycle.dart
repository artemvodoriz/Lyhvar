part of 'sqlite_budget_repository.dart';

/// Directory lifecycle, backups, import/export, disconnect/reconnect, and main currency.
mixin _SqliteBackupLifecycleMixin on _SqliteBudgetRepositoryBase {
  @override
  Future<String> getDataDirectory() async {
    return _customDataDir?.path ?? '';
  }

  @override
  Future<Map<String, dynamic>> setDataDirectory(String path) async {
    _customDataDir = Directory(path);
    return {'success': true, 'dataDirectory': path};
  }

  @override
  Future<bool> pickDirectoryOnDevice() async {
    try {
      if (onPickDirectory == null) return false;
      final picked = await onPickDirectory!(
        dialogTitle: 'Оберіть наявну папку з даними Lyhvar',
      );
      if (picked != null && picked.trim().isNotEmpty) {
        final cleanPicked = picked.trim();
        if (onEnsurePermission != null) {
          final hasPerm = await onEnsurePermission!(cleanPicked);
          if (!hasPerm) return false;
        }
        final dir = Directory(cleanPicked);
        if (await dir.exists()) {
          final migrationService = DriftMigrationService(db: db);
          await migrationService.migrateFromDirectory(dir);
        }
        _customDataDir = dir;
        if (onPersistDirectory != null) {
          await onPersistDirectory!(dir.path);
        }
        return true;
      }
    } catch (_) {}
    return false;
  }

  String? _lastSafetyBackupPath;
  void Function()? _onSyncDisabled;

  @override
  void setSyncDisabledCallback(void Function()? callback) {
    _onSyncDisabled = callback;
  }

  @override
  String? get lastSafetyBackupPath => _lastSafetyBackupPath;

  @override
  Future<bool> createDefaultDirectory({String? mainCurrency}) async {
    try {
      _lastSafetyBackupPath = null;

      final dbDir = databaseFile?.parent;
      final resolvedCurrency =
          (mainCurrency ?? CurrencyRateService.instance.mainCurrency).trim().toUpperCase();

      // 1. Pause/disable local sync configuration BEFORE modifying tables so a fresh
      // database can never overwrite or merge with an existing remote sync folder.
      _onSyncDisabled?.call();
      await DatabaseSafetyService.disableSyncConfig(dbDir: dbDir);

      // 2. Create a consistent VACUUM INTO safety backup of existing data (skip if empty).
      if (dbDir != null) {
        final backupDir = Directory(p.join(dbDir.path, DatabaseSafetyService.backupsFolderName));
        final backupFile = await DatabaseSafetyService.createConsistentBackup(
          db: db,
          targetDir: backupDir,
          fallbackSourceFile: databaseFile,
          prefix: 'lyhvar_backup',
          skipIfEmpty: true,
        );
        _lastSafetyBackupPath = backupFile?.path;
      }

      // 3. Wipe all tables in SQLite
      await db.transaction(() async {
        await db.delete(db.transactions).go();
        await db.delete(db.transfers).go();
        await db.delete(db.monthOpeningBalances).go();
        await db.delete(db.months).go();
        await db.delete(db.subcategories).go();
        await db.delete(db.categories).go();
        await db.delete(db.accounts).go();
        await db.delete(db.taxAllowances).go();
        await db.delete(db.businessAssets).go();
        await db.delete(db.customSvgIcons).go();
        await db.delete(db.syncMetadata).go();
      });

      // 4. Persist the database-scoped main currency right after clearing metadata.
      final mergeEngine = SyncMergeEngine(db: db);
      await mergeEngine.setMainCurrency(resolvedCurrency);
      await CurrencyRateService.instance.setMainCurrency(resolvedCurrency);

      // 5. Clear legacy external directory references; non-sync users do not need one.
      _customDataDir = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
        await prefs.remove(DatabaseSafetyService.prefKeyLegacyCustomDir);
      } catch (_) {}

      // 6. Initialize clean starter accounts strictly in the chosen main currency.
      await saveAccounts(SqliteBudgetRepository.defaultCleanAccountsForCurrency(resolvedCurrency));

      // 7. Initialize clean current calendar month
      final now = DateTime.now();
      final currentMonthId = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      await createEmptyMonth(currentMonthId);

      // 8. Initialize clean starter categories
      await saveCategories(SqliteBudgetRepository.defaultCleanCategories);

      notifyDataMutation();
      return true;
    } catch (_) {
      return false;
    }
  }


  @override
  Future<Map<String, dynamic>> exportSqliteBackup({String? targetDirectoryPath}) async {
    try {
      String? dirPath = targetDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку для резервної копії SQLite');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      final targetDir = Directory(dirPath.trim());
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final now = DateTime.now();
      final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
      final fileName = 'lyhvar_backup_$dateStr.sqlite';
      final targetFile = File('${targetDir.path}/$fileName');

      final escapedTarget = targetFile.path.replaceAll("'", "''");
      try {
        if (await targetFile.exists()) {
          await targetFile.delete();
        }
        await db.customStatement("VACUUM INTO '$escapedTarget'");
      } catch (_) {
        final sourceFile = databaseFile ?? File('${_customDataDir?.path ?? 'budget_data'}/lyhvar.sqlite');
        if (await sourceFile.exists()) {
          await sourceFile.copy(targetFile.path);
        } else {
          return {'success': false, 'error': 'Вихідний файл бази lyhvar.sqlite не знайдено'};
        }
      }

      return {
        'success': true,
        'path': targetFile.path,
        'directory': targetDir.path,
        'fileName': fileName,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> exportMarkdownBackup({
    String? targetDirectoryPath,
    List<String>? monthIds,
  }) async {
    try {
      String? dirPath = targetDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку для експорту Markdown');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      final targetDir = Directory(dirPath.trim());
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final monthsToExport = monthIds ?? await listAvailableMonths();
      int exportedCount = 0;

      // Accounts
      final accounts = await loadAccounts();
      final accountsFile = File('${targetDir.path}/accounts.json');
      await accountsFile.writeAsString(const JsonEncoder.withIndent('  ').convert(accounts.map((a) => a.toJson()).toList()));

      // Categories
      final categories = await loadCategories();
      final categoriesFile = File('${targetDir.path}/categories.json');
      await categoriesFile.writeAsString(const JsonEncoder.withIndent('  ').convert(categories.map((c) => c.toJson()).toList()));

      // Assets
      final assets = await loadAssets();
      if (assets.isNotEmpty) {
        final assetsFile = File('${targetDir.path}/assets.json');
        await assetsFile.writeAsString(const JsonEncoder.withIndent('  ').convert(assets.map((a) => a.toJson()).toList()));

        // Also write business/assets.md
        final businessDir = Directory('${targetDir.path}/business');
        if (!await businessDir.exists()) await businessDir.create(recursive: true);
        final assetsMdFile = File('${businessDir.path}/assets.md');
        await assetsMdFile.writeAsString(BusinessAsset.serializeList(assets));
      }

      // Custom Icons
      final icons = await loadCustomIcons();
      if (icons.isNotEmpty) {
        final iconsFile = File('${targetDir.path}/custom_icons.json');
        await iconsFile.writeAsString(const JsonEncoder.withIndent('  ').convert(icons.map((i) => i.toJson()).toList()));
      }

      // Export months and companion business reports
      final creditFirstMonths = await getCreditFirstBusinessMonths();
      for (final mId in monthsToExport) {
        final budget = await loadMonth(mId);
        if (budget == null) continue;
        final md = MarkdownParser.serialize(budget);
        final f = File('${targetDir.path}/$mId.md');
        await f.writeAsString(md);
        exportedCount++;

        // Export corresponding business/YYYY-MM.md companion file
        await BusinessReportService.syncBusinessReport(
          budgetDir: targetDir,
          budget: budget,
          assets: assets,
          accounts: accounts,
          creditFirstMonths: creditFirstMonths,
        );
      }

      // If source directory has any extra files in business/, copy them over as well
      if (_customDataDir != null) {
        final srcBusiness = Directory('${_customDataDir!.path}/business');
        if (await srcBusiness.exists()) {
          final targetBusiness = Directory('${targetDir.path}/business');
          if (!await targetBusiness.exists()) await targetBusiness.create(recursive: true);
          await for (final entity in srcBusiness.list()) {
            if (entity is File && entity.path.endsWith('.md')) {
              final fileName = entity.uri.pathSegments.last;
              final targetFile = File('${targetBusiness.path}/$fileName');
              if (!await targetFile.exists()) {
                await entity.copy(targetFile.path);
              }
            }
          }
        }
      }

      return {
        'success': true,
        'exportedCount': exportedCount,
        'directory': targetDir.path,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> saveExportedFile({
    required List<int> bytes,
    required String fileName,
    String? targetDirectoryPath,
  }) async {
    try {
      String? dirPath = targetDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку для збереження Excel-звіту');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      final targetDir = Directory(dirPath.trim());
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final file = File('${targetDir.path}/$fileName');
      await file.writeAsBytes(bytes);

      return {
        'success': true,
        'path': file.path,
        'directory': targetDir.path,
        'fileName': fileName,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> importSqliteBackup({String? sourceFilePath}) async {
    try {
      String? filePath = sourceFilePath;
      if (filePath == null || filePath.trim().isEmpty) {
        if (onPickFile != null) {
          filePath = await onPickFile!(
            dialogTitle: 'Оберіть файл резервної копії SQLite (*.sqlite)',
            allowedExtensions: ['sqlite', 'db'],
          );
        }
      }

      if (filePath == null || filePath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      if (onEnsurePermission != null) {
        await onEnsurePermission!(filePath.trim());
      }

      final src = File(filePath.trim());
      if (!await src.exists()) {
        return {'success': false, 'error': 'Файл не знайдено: $filePath'};
      }

      if (databaseFile != null) {
        if (await databaseFile!.exists()) {
          final now = DateTime.now();
          final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
          final backupFile = File('${databaseFile!.parent.path}/lyhvar_pre_restore_$dateStr.sqlite');
          await databaseFile!.copy(backupFile.path);
        }
        await src.copy(databaseFile!.path);
      }

      notifyDataMutation();
      return {
        'success': true,
        'fileName': p.basename(filePath.trim()),
        'path': databaseFile?.path ?? filePath.trim(),
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> importMarkdownBackup({String? sourceDirectoryPath}) async {
    try {
      String? dirPath = sourceDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку з Markdown для імпорту в базу даних');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      if (onEnsurePermission != null) {
        await onEnsurePermission!(dirPath.trim());
      }

      final dir = Directory(dirPath.trim());
      if (!await dir.exists()) {
        return {'success': false, 'error': 'Папка не існує: $dirPath'};
      }

      final migrationService = DriftMigrationService(db: db);
      final count = await migrationService.migrateFromDirectory(dir);
      final accounts = await loadAccounts();
      final months = await listAvailableMonths();

      if (accounts.isEmpty && months.isEmpty && count == 0) {
        return {
          'success': false,
          'error': 'У вказаній папці не знайдено даних бюджету (accounts.json або *.md), або доступ заблоковано дозволами Android.',
        };
      }

      notifyDataMutation();
      return {
        'success': true,
        'directory': dir.path,
        'count': count,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> exportEncryptedBackup({
    required String password,
    String? targetDirectoryPath,
  }) async {
    try {
      final service = EncryptedBackupService(db: db);
      final bytes = await service.createEncryptedBackupBytes(password: password);
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final fileName = 'lyhvar_backup_$dateStr.lyhvar';

      final saved = await saveExportedFile(
        bytes: bytes,
        fileName: fileName,
        targetDirectoryPath: targetDirectoryPath,
      );

      return {
        'success': true,
        'bytes': bytes,
        'fileName': fileName,
        'path': saved['path'] ?? fileName,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> inspectEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async {
    try {
      final service = EncryptedBackupService(db: db);
      final summary = await service.inspectBackupBytes(bytes: bytes, password: password);
      return {'success': true, 'summary': summary.toJson()};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> restoreEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async {
    try {
      final service = EncryptedBackupService(db: db);
      final summary = await service.restoreFromBackupBytes(
        bytes: bytes,
        password: password,
        databaseFileToBackup: databaseFile,
      );
      await syncMainCurrencyFromDatabase();
      notifyDataMutation();
      return {'success': true, 'summary': summary.toJson()};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<bool> isDatabaseActive() async {
    try {
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      return state.hasData;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> disconnectDatabase() async {
    try {
      _onSyncDisabled?.call();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, true);
      await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, false);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> reconnectPreviousDatabase() async {
    try {
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      final prefs = await SharedPreferences.getInstance();
      if (state.hasData) {
        await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
        await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, true);
        await syncMainCurrencyFromDatabase();
        return true;
      }

      // Fallback: if current DB was wiped/empty, try restoring from the newest local backup.
      final backups = await listLocalBackups();
      if (backups.isNotEmpty) {
        final res = await restoreFromLocalBackup(backups.first['path'] as String);
        if (res['success'] == true) {
          await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
          await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, true);
          await syncMainCurrencyFromDatabase();
          return true;
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Map<String, dynamic>?> getPreviousDatabaseInfo() async {
    try {
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      if (state.hasData) {
        DateTime? modifiedAt;
        if (databaseFile != null && await databaseFile!.exists()) {
          final stat = await databaseFile!.stat();
          modifiedAt = stat.modified;
        }
        return {
          'source': 'active_disconnected',
          'accountsCount': state.accountsCount,
          'monthsCount': state.monthsCount,
          'modifiedAt': (modifiedAt ?? DateTime.now()).toIso8601String(),
        };
      }

      final backups = await listLocalBackups();
      if (backups.isNotEmpty) {
        final latest = backups.first;
        return {
          'source': 'local_backup',
          'path': latest['path'],
          'accountsCount': latest['accountsCount'],
          'monthsCount': latest['monthsCount'],
          'modifiedAt': latest['modifiedAt'],
        };
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listLocalBackups() async {
    final dbDir = databaseFile?.parent;
    if (dbDir == null) return const [];
    final list = await DatabaseSafetyService.listLocalBackups(dbDir);
    return list.map((b) => b.toJson()).toList();
  }

  @override
  Future<Map<String, dynamic>> restoreFromLocalBackup(String backupPath) async {
    try {
      final dbDir = databaseFile?.parent;
      final safetyDir = dbDir != null
          ? Directory(p.join(dbDir.path, DatabaseSafetyService.backupsFolderName))
          : Directory.systemTemp;

      final res = await DatabaseSafetyService.restoreFromLocalBackupFile(
        targetDb: db,
        backupFile: File(backupPath),
        safetyBackupDir: safetyDir,
        fallbackSourceFile: databaseFile,
      );
      _lastSafetyBackupPath = res.safetyBackupPath;
      await syncMainCurrencyFromDatabase();
      notifyDataMutation();
      return {
        'success': true,
        'accountsCount': res.accountsCount,
        'monthsCount': res.monthsCount,
        'safetyBackupPath': res.safetyBackupPath,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<String?> getDatabaseMainCurrency() async {
    return SyncMergeEngine(db: db).getMainCurrency();
  }

  @override
  Future<void> setDatabaseMainCurrency(String code) async {
    final normalized = code.trim().toUpperCase();
    await SyncMergeEngine(db: db).setMainCurrency(normalized);
    await CurrencyRateService.instance.setMainCurrency(normalized);
    notifyDataMutation();
  }

  @override
  Future<String> syncMainCurrencyFromDatabase() async {
    final mergeEngine = SyncMergeEngine(db: db);
    var resolved = await mergeEngine.getMainCurrency();

    if (resolved == null) {
      // Legacy database without stored main_currency: infer from active accounts,
      // falling back to the app's current currency, and persist with timestamp 0
      // so an explicit remote setting wins on future syncs.
      resolved = await mergeEngine.inferMainCurrencyFromAccounts() ??
          CurrencyRateService.instance.mainCurrency;
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      if (state.hasData) {
        await mergeEngine.setMainCurrency(resolved, updatedAt: 0);
      }
    }

    await CurrencyRateService.instance.setMainCurrency(resolved);
    return resolved;
  }

}
