import 'dart:async';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import '../database/app_database.dart';
import 'budget_repository_interface.dart';
import 'database_safety_service.dart';
import 'mobile_budget_init.dart';
import 'sqlite_budget_repository.dart';

/// Factory function to initialize SQLite budget repository for native platforms (Android & macOS).
Future<IBudgetRepository> createBudgetRepository() async {
  Directory supportFolder;
  try {
    supportFolder = await getApplicationSupportDirectory();
  } catch (_) {
    supportFolder = await getApplicationDocumentsDirectory();
  }

  Directory? documentsFolder;
  try {
    documentsFolder = await getApplicationDocumentsDirectory();
  } catch (_) {}

  final dbFile = await DatabaseSafetyService.resolveCanonicalDatabaseFile(
    supportDir: supportFolder,
    documentsDir: documentsFolder,
    homeDir: Platform.environment['HOME'],
  );

  final database = AppDatabase(NativeDatabase.createInBackground(dbFile));

  // Schedule a non-blocking rolling local backup for all users (including offline/non-sync).
  unawaited(DatabaseSafetyService.ensureDailyAutoBackup(
    db: database,
    dbDir: dbFile.parent,
    fallbackSourceFile: dbFile,
  ));

  return SqliteBudgetRepository(
    db: database,
    customDataDir: null,
    databaseFile: dbFile,
    onPickDirectory: MobileBudgetInit.pickDirectoryWithNativePicker,
    onPickFile: MobileBudgetInit.pickFileWithNativePicker,
    onGetDefaultDirectory: () => DatabaseSafetyService.ensureCanonicalDirectory(supportFolder),
    onPersistDirectory: MobileBudgetInit.persistCustomDirectory,
    onEnsurePermission: MobileBudgetInit.ensureStoragePermission,
  );
}
