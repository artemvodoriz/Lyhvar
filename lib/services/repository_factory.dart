import 'dart:io';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../database/app_database.dart';
import 'budget_repository_interface.dart';
import 'drift_migration_service.dart';
import 'mobile_budget_init.dart';
import 'sqlite_budget_repository.dart';

/// Factory function to initialize SQLite budget repository for native platforms (Android & macOS).
Future<IBudgetRepository> createBudgetRepository() async {
  File? dbFile;
  try {
    final supportFolder = await getApplicationSupportDirectory();
    final appSupportDb = File(p.join(supportFolder.path, 'Lyhvar', 'lyhvar.sqlite'));
    if (await appSupportDb.exists()) {
      dbFile = appSupportDb;
    } else {
      final directDb = File(p.join(supportFolder.path, 'lyhvar.sqlite'));
      if (await directDb.exists()) {
        dbFile = directDb;
      }
    }
  } catch (_) {}

  final home = Platform.environment['HOME'];
  if (dbFile == null && home != null) {
    final macSupportDb = File('$home/Library/Application Support/Lyhvar/lyhvar.sqlite');
    if (await macSupportDb.exists()) {
      dbFile = macSupportDb;
    }
  }

  if (dbFile == null) {
    final dbFolder = await getApplicationDocumentsDirectory();
    dbFile = File(p.join(dbFolder.path, 'lyhvar.sqlite'));
  }

  final database = AppDatabase(NativeDatabase.createInBackground(dbFile));
  final migrationService = DriftMigrationService(db: database);

  if (await migrationService.isDatabaseEmpty()) {
    final legacyDir = await MobileBudgetInit.resolveDirectory();
    if (legacyDir != null && await legacyDir.exists()) {
      await migrationService.migrateFromDirectory(legacyDir);
    } else {
      final fallbackDir = Directory('budget_data');
      if (await fallbackDir.exists()) {
        await migrationService.migrateFromDirectory(fallbackDir);
      }
    }
  }

  final budgetDir = await MobileBudgetInit.resolveDirectory();
  return SqliteBudgetRepository(
    db: database,
    customDataDir: budgetDir,
    databaseFile: dbFile,
    onPickDirectory: MobileBudgetInit.pickDirectoryWithNativePicker,
    onPickFile: MobileBudgetInit.pickFileWithNativePicker,
    onGetDefaultDirectory: MobileBudgetInit.getDefaultDirectory,
    onPersistDirectory: MobileBudgetInit.persistCustomDirectory,
    onEnsurePermission: MobileBudgetInit.ensureStoragePermission,
  );
}
