import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lyhvar/database/app_database.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/services/currency_rate_service.dart';
import 'package:lyhvar/services/database_safety_service.dart';
import 'package:lyhvar/services/drift_migration_service.dart';
import 'package:lyhvar/services/sqlite_budget_repository.dart';
import 'package:lyhvar/services/sync_merge_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempRoot = await Directory.systemTemp.createTemp('lyhvar_db_safety_test_');
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('DatabaseSafetyService', () {
    test('Resolves new database strictly inside <supportDir>/Lyhvar/lyhvar.sqlite', () async {
      final supportDir = Directory(p.join(tempRoot.path, 'support'));
      final docsDir = Directory(p.join(tempRoot.path, 'docs'));
      await supportDir.create(recursive: true);
      await docsDir.create(recursive: true);

      final resolved = await DatabaseSafetyService.resolveCanonicalDatabaseFile(
        supportDir: supportDir,
        documentsDir: docsDir,
        homeDir: tempRoot.path,
      );

      expect(
        p.normalize(resolved.path),
        equals(p.normalize(p.join(supportDir.path, 'Lyhvar', 'lyhvar.sqlite'))),
      );
      expect(resolved.path.contains(docsDir.path), isFalse);
    });

    test('Non-destructively migrates legacy Documents/lyhvar.sqlite to canonical path', () async {
      final supportDir = Directory(p.join(tempRoot.path, 'support'));
      final docsDir = Directory(p.join(tempRoot.path, 'docs'));
      await supportDir.create(recursive: true);
      await docsDir.create(recursive: true);

      final legacyFile = File(p.join(docsDir.path, 'lyhvar.sqlite'));
      final legacyDb = AppDatabase(NativeDatabase(legacyFile));
      final legacyRepo = SqliteBudgetRepository(db: legacyDb, databaseFile: legacyFile);
      await legacyRepo.addAccount(const AccountModel(name: 'Legacy Cash', currency: 'EUR'));
      await legacyDb.close();

      final resolved = await DatabaseSafetyService.resolveCanonicalDatabaseFile(
        supportDir: supportDir,
        documentsDir: docsDir,
        homeDir: tempRoot.path,
      );

      expect(
        p.normalize(resolved.path),
        equals(p.normalize(p.join(supportDir.path, 'Lyhvar', 'lyhvar.sqlite'))),
      );
      expect(await resolved.exists(), isTrue);
      // Original legacy file must NOT be deleted.
      expect(await legacyFile.exists(), isTrue);
      expect(await DatabaseSafetyService.verifyIntegrity(resolved), isTrue);

      final migratedCounts = DatabaseSafetyService.inspectDatabaseFileCounts(resolved);
      expect(migratedCounts.accountsCount, equals(1));
    });

    test('Creates consistent VACUUM INTO backup and skips empty databases', () async {
      final dbDir = Directory(p.join(tempRoot.path, 'canonical'));
      final backupDir = Directory(p.join(dbDir.path, 'backups'));
      await dbDir.create(recursive: true);

      final dbFile = File(p.join(dbDir.path, 'lyhvar.sqlite'));
      final db = AppDatabase(NativeDatabase(dbFile));
      final repo = SqliteBudgetRepository(db: db, databaseFile: dbFile);

      // Empty DB should skip safety backup creation.
      final skipped = await DatabaseSafetyService.createConsistentBackup(
        db: db,
        targetDir: backupDir,
        fallbackSourceFile: dbFile,
        skipIfEmpty: true,
      );
      expect(skipped, isNull);

      // Populate DB and confirm backup succeeds and passes integrity check.
      await repo.addAccount(const AccountModel(name: 'Card', currency: 'EUR'));
      final created = await DatabaseSafetyService.createConsistentBackup(
        db: db,
        targetDir: backupDir,
        fallbackSourceFile: dbFile,
        skipIfEmpty: true,
      );
      expect(created, isNotNull);
      expect(await created!.exists(), isTrue);
      expect(await DatabaseSafetyService.verifyIntegrity(created), isTrue);

      final counts = DatabaseSafetyService.inspectDatabaseFileCounts(created);
      expect(counts.accountsCount, equals(1));
      await db.close();
    });

    test('Daily auto-backup skips recent snapshot and rotates to keep latest 7', () async {
      final dbDir = Directory(p.join(tempRoot.path, 'auto_test'));
      final autoDir = Directory(p.join(dbDir.path, 'backups', 'auto'));
      await autoDir.create(recursive: true);

      final dbFile = File(p.join(dbDir.path, 'lyhvar.sqlite'));
      final db = AppDatabase(NativeDatabase(dbFile));
      final repo = SqliteBudgetRepository(db: db, databaseFile: dbFile);
      await repo.addAccount(const AccountModel(name: 'Main', currency: 'EUR'));

      final baseTime = DateTime(2026, 12, 1, 10, 0, 0);
      final first = await DatabaseSafetyService.ensureDailyAutoBackup(
        db: db,
        dbDir: dbDir,
        fallbackSourceFile: dbFile,
        now: baseTime,
      );
      expect(first, isNotNull);

      // Calling again within 24h must skip.
      final skipped = await DatabaseSafetyService.ensureDailyAutoBackup(
        db: db,
        dbDir: dbDir,
        fallbackSourceFile: dbFile,
        now: baseTime.add(const Duration(hours: 2)),
      );
      expect(skipped, isNull);

      // Seed 9 dummy auto-backups to verify rotation keeps only 7.
      for (int i = 0; i < 9; i++) {
        final f = File(p.join(autoDir.path, 'lyhvar_auto_dummy_$i.sqlite'));
        await f.writeAsString('dummy');
        await f.setLastModified(baseTime.subtract(Duration(days: i + 1)));
      }
      final deleted = await DatabaseSafetyService.rotateBackups(autoDir, keepLatest: 7);
      expect(deleted, equals(3));

      final remaining = (await autoDir.list().toList())
          .whereType<File>()
          .where((f) => f.path.endsWith('.sqlite'))
          .toList();
      expect(remaining.length, equals(7));
      await db.close();
    });

    test('createDefaultDirectory disables sync, preserves remote files, backs up data, and clears legacy pref', () async {
      final dbDir = Directory(p.join(tempRoot.path, 'reset_test'));
      final remoteSyncDir = Directory(p.join(tempRoot.path, 'remote_sync'));
      await dbDir.create(recursive: true);
      await remoteSyncDir.create(recursive: true);

      final remoteSnapshot = File(p.join(remoteSyncDir.path, 'snapshot.enc'));
      await remoteSnapshot.writeAsString('encrypted_remote_data');

      final syncConfigFile = File(p.join(dbDir.path, 'sync_config.json'));
      await syncConfigFile.writeAsString('{"provider":"local_folder"}');

      SharedPreferences.setMockInitialValues({
        DatabaseSafetyService.prefKeySyncPassword: 'secret',
        DatabaseSafetyService.prefKeySyncProvider: 'local_folder',
        DatabaseSafetyService.prefKeySyncLocalDir: remoteSyncDir.path,
        DatabaseSafetyService.prefKeyLegacyCustomDir: '/some/old/markdown/dir',
      });

      final dbFile = File(p.join(dbDir.path, 'lyhvar.sqlite'));
      final db = AppDatabase(NativeDatabase(dbFile));
      final repo = SqliteBudgetRepository(db: db, databaseFile: dbFile);

      bool syncDisabledCalled = false;
      repo.setSyncDisabledCallback(() => syncDisabledCalled = true);

      await repo.addAccount(const AccountModel(name: 'Savings', currency: 'EUR'));
      await repo.createEmptyMonth('2026-12');
      await repo.addTransaction(
        monthId: '2026-12',
        transaction: TransactionItem(
          date: '2026-12-10',
          category: 'Продукти',
          note: 'Milk',
          account: 'Savings',
          amount: -5.50,
          currency: 'EUR',
        ),
      );

      final ok = await repo.createDefaultDirectory();
      expect(ok, isTrue);
      expect(syncDisabledCalled, isTrue);

      // Safety backup exists and contains the original data.
      expect(repo.lastSafetyBackupPath, isNotNull);
      final backupFile = File(repo.lastSafetyBackupPath!);
      expect(await backupFile.exists(), isTrue);
      expect(await DatabaseSafetyService.verifyIntegrity(backupFile), isTrue);
      expect(DatabaseSafetyService.inspectDatabaseFileCounts(backupFile).accountsCount, equals(1));

      // Local sync config is disabled, legacy custom dir cleared, remote folder untouched!
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(DatabaseSafetyService.prefKeySyncPassword), isNull);
      expect(prefs.getString(DatabaseSafetyService.prefKeySyncProvider), equals('none'));
      expect(prefs.getString(DatabaseSafetyService.prefKeySyncLocalDir), isNull);
      expect(prefs.getString(DatabaseSafetyService.prefKeyLegacyCustomDir), isNull);
      expect(await syncConfigFile.exists(), isFalse);
      expect(await remoteSnapshot.exists(), isTrue);
      expect(await remoteSnapshot.readAsString(), equals('encrypted_remote_data'));

      // Starter categories include the expanded defaults from Plan 01.
      final cats = await repo.loadCategories();
      expect(cats.any((c) => c.name == 'Комунальні платежі'), isTrue);
      expect(cats.any((c) => c.name == 'Подорожі'), isTrue);
      expect(cats.any((c) => c.name == 'Подарунки'), isTrue);

      // Restore from the safety backup recovers original Savings account.
      final restoreRes = await repo.restoreFromLocalBackup(backupFile.path);
      expect(restoreRes['success'], isTrue);
      final restoredAccounts = await repo.loadAccounts();
      expect(restoredAccounts.any((a) => a.name == 'Savings'), isTrue);

      await db.close();
    });

    test('Offline non-sync user disconnect and reconnect keeps all data intact', () async {
      final dbDir = Directory(p.join(tempRoot.path, 'offline_user'));
      await dbDir.create(recursive: true);

      final dbFile = File(p.join(dbDir.path, 'lyhvar.sqlite'));
      final db = AppDatabase(NativeDatabase(dbFile));
      final repo = SqliteBudgetRepository(db: db, databaseFile: dbFile);

      await repo.addAccount(const AccountModel(name: 'Cash', currency: 'EUR'));
      final migrationService = DriftMigrationService(db: db);
      // Consistent emptiness check: account exists with 0 months => NOT empty.
      expect(await migrationService.isDatabaseEmpty(), isFalse);

      await repo.createEmptyMonth('2026-12');
      await repo.addTransaction(
        monthId: '2026-12',
        transaction: TransactionItem(
          date: '2026-12-15',
          category: 'Кава',
          note: 'Espresso',
          account: 'Cash',
          amount: -3.20,
          currency: 'EUR',
        ),
      );

      final disconnected = await repo.disconnectDatabase();
      expect(disconnected, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(DatabaseSafetyService.prefKeyDisconnected), isTrue);
      expect(prefs.getBool(DatabaseSafetyService.prefKeyOnboardingCompleted), isFalse);

      final prevInfo = await repo.getPreviousDatabaseInfo();
      expect(prevInfo, isNotNull);
      expect(prevInfo!['accountsCount'], equals(1));
      expect(prevInfo['monthsCount'], equals(1));

      final reconnected = await repo.reconnectPreviousDatabase();
      expect(reconnected, isTrue);
      expect(prefs.getBool(DatabaseSafetyService.prefKeyDisconnected), isFalse);
      expect(prefs.getBool(DatabaseSafetyService.prefKeyOnboardingCompleted), isTrue);

      final budget = await repo.loadMonth('2026-12');
      expect(budget, isNotNull);
      expect(budget!.transactions.length, equals(1));
      expect(budget.transactions.first.note, equals('Espresso'));

      await db.close();
    });

    test('createDefaultDirectory saves mainCurrency in DB and creates starter accounts in it', () async {
      final dbDir = Directory(p.join(tempRoot.path, 'currency_new'));
      await dbDir.create(recursive: true);

      final dbFile = File(p.join(dbDir.path, 'lyhvar.sqlite'));
      final db = AppDatabase(NativeDatabase(dbFile));
      final repo = SqliteBudgetRepository(db: db, databaseFile: dbFile);

      final ok = await repo.createDefaultDirectory(mainCurrency: 'UAH');
      expect(ok, isTrue);
      expect(await repo.getDatabaseMainCurrency(), equals('UAH'));
      expect(CurrencyRateService.instance.mainCurrency, equals('UAH'));

      final accounts = await repo.loadAccounts();
      expect(accounts.length, equals(2));
      expect(accounts.every((a) => a.currency == 'UAH'), isTrue);
      expect(accounts.firstWhere((a) => a.name == 'Готівка').isCash, isTrue);
      expect(accounts.firstWhere((a) => a.name == 'Картка').isCash, isFalse);

      await db.close();
    });

    test('Restoring an older backup switches mainCurrency to the backup database currency', () async {
      final dbDir = Directory(p.join(tempRoot.path, 'currency_restore'));
      await dbDir.create(recursive: true);

      final dbFile = File(p.join(dbDir.path, 'lyhvar.sqlite'));
      final db = AppDatabase(NativeDatabase(dbFile));
      final repo = SqliteBudgetRepository(db: db, databaseFile: dbFile);

      // Build original EUR database and create a backup.
      await repo.createDefaultDirectory(mainCurrency: 'EUR');
      final backupFile = await DatabaseSafetyService.createConsistentBackup(
        db: db,
        targetDir: Directory(p.join(dbDir.path, 'backups')),
        fallbackSourceFile: dbFile,
        prefix: 'eur_backup',
      );
      expect(backupFile, isNotNull);

      // Create a new USD database so app main currency becomes USD.
      await repo.createDefaultDirectory(mainCurrency: 'USD');
      expect(CurrencyRateService.instance.mainCurrency, equals('USD'));
      expect(await repo.getDatabaseMainCurrency(), equals('USD'));

      // Restore the EUR backup: mainCurrency must switch back to EUR.
      final restoreRes = await repo.restoreFromLocalBackup(backupFile!.path);
      expect(restoreRes['success'], isTrue);
      expect(await repo.getDatabaseMainCurrency(), equals('EUR'));
      expect(CurrencyRateService.instance.mainCurrency, equals('EUR'));

      await db.close();
    });

    test('Legacy database without mainCurrency infers from most frequent active account currency', () async {
      final dbDir = Directory(p.join(tempRoot.path, 'currency_legacy'));
      await dbDir.create(recursive: true);

      final dbFile = File(p.join(dbDir.path, 'lyhvar.sqlite'));
      final db = AppDatabase(NativeDatabase(dbFile));
      final repo = SqliteBudgetRepository(db: db, databaseFile: dbFile);

      await CurrencyRateService.instance.setMainCurrency('EUR');
      await repo.addAccount(const AccountModel(name: 'Card 1', currency: 'PLN'));
      await repo.addAccount(const AccountModel(name: 'Card 2', currency: 'PLN'));
      await repo.addAccount(const AccountModel(name: 'Euro Cash', currency: 'EUR'));
      await SyncMergeEngine(db: db).clearMainCurrency();

      final resolved = await repo.syncMainCurrencyFromDatabase();
      expect(resolved, equals('PLN'));
      expect(CurrencyRateService.instance.mainCurrency, equals('PLN'));
      expect(await repo.getDatabaseMainCurrency(), equals('PLN'));

      await db.close();
    });
  });
}
