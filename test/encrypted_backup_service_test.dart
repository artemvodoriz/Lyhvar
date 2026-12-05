import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/database/app_database.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/services/encrypted_backup_service.dart';
import 'package:lyhvar/services/encryption_service.dart';
import 'package:lyhvar/services/sqlite_budget_repository.dart';

void main() {
  late AppDatabase dbOriginal;
  late SqliteBudgetRepository repoOriginal;
  late EncryptedBackupService backupService;

  setUp(() {
    dbOriginal = AppDatabase(NativeDatabase.memory());
    repoOriginal = SqliteBudgetRepository(db: dbOriginal);
    backupService = EncryptedBackupService(db: dbOriginal);
  });

  tearDown(() async {
    await dbOriginal.close();
  });

  group('EncryptedBackupService Tests', () {
    test('Creates encrypted .lyhvar backup and inspects summary metadata with valid password', () async {
      await repoOriginal.addAccount(const AccountModel(name: 'Mono Black', currency: 'UAH'));
      await repoOriginal.createEmptyMonth('2026-11');
      await repoOriginal.addTransaction(
        monthId: '2026-11',
        transaction: const TransactionItem(
          id: 'tx_backup_1',
          date: '2026-11-05',
          category: 'Продукти',
          account: 'Mono Black',
          amount: 120.0,
          currency: 'UAH',
        ),
      );

      const password = 'SecretPassword123!';
      final backupBytes = await backupService.createEncryptedBackupBytes(password: password);
      expect(backupBytes, isNotEmpty);

      // Inspect metadata preview
      final summary = await backupService.inspectBackupBytes(
        bytes: backupBytes,
        password: password,
      );

      expect(summary.accountsCount, 1);
      expect(summary.monthsCount, 1);
      expect(summary.transactionsCount, 1);
      expect(summary.earliestMonth, '2026-11');
      expect(summary.latestMonth, '2026-11');
    });

    test('Inspecting or restoring with wrong password throws DecryptionException', () async {
      await repoOriginal.addAccount(const AccountModel(name: 'Cash', currency: 'EUR'));
      final backupBytes = await backupService.createEncryptedBackupBytes(password: 'CorrectPass');

      expect(
        () => backupService.inspectBackupBytes(bytes: backupBytes, password: 'WrongPass'),
        throwsA(isA<DecryptionException>()),
      );
    });

    test('Restores clean database completely from .lyhvar file replacing existing records', () async {
      // 1. Populate original database with specific state
      await repoOriginal.addAccount(const AccountModel(name: 'Revolut USD', currency: 'USD'));
      await repoOriginal.createEmptyMonth('2026-10');
      await repoOriginal.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          id: 'tx_rev_1',
          date: '2026-10-15',
          category: 'Кава',
          account: 'Revolut USD',
          amount: 4.5,
          currency: 'USD',
        ),
      );

      const password = 'StrongMasterPassword';
      final backupBytes = await backupService.createEncryptedBackupBytes(password: password);

      // 2. Setup a target database with different state
      final dbTarget = AppDatabase(NativeDatabase.memory());
      final repoTarget = SqliteBudgetRepository(db: dbTarget);
      final targetService = EncryptedBackupService(db: dbTarget);

      try {
        await repoTarget.addAccount(const AccountModel(name: 'Temporary Old Card', currency: 'UAH'));
        expect((await repoTarget.loadAccounts()).first.name, 'Temporary Old Card');

        // 3. Restore backup into target
        final summary = await targetService.restoreFromBackupBytes(
          bytes: backupBytes,
          password: password,
        );

        expect(summary.accountsCount, 1);
        final accounts = await repoTarget.loadAccounts();
        expect(accounts.length, 1);
        expect(accounts.first.name, 'Revolut USD'); // Replaced completely!
        expect(accounts.any((a) => a.name == 'Temporary Old Card'), isFalse);

        final month = await repoTarget.loadMonth('2026-10');
        expect(month, isNotNull);
        expect(month!.transactions.length, 1);
        expect(month.transactions.first.id, 'tx_rev_1');
      } finally {
        await dbTarget.close();
      }
    });

    test('restoreFromBackupBytes creates encrypted .lyhvar safety backup and no .sqlite in parent directory', () async {
      final tempDir = await Directory.systemTemp.createTemp('pre_restore_test_');
      final tempDbFile = File('${tempDir.path}/test_db.sqlite');

      final dbTarget = AppDatabase(NativeDatabase(tempDbFile));
      final repoTarget = SqliteBudgetRepository(db: dbTarget, databaseFile: tempDbFile);
      final targetService = EncryptedBackupService(db: dbTarget);

      try {
        await repoTarget.addAccount(const AccountModel(name: 'PreExisting Card', currency: 'EUR'));

        // Prepare backup bytes
        const password = 'SafetyMasterPassword123!';
        final backupBytes = await targetService.createEncryptedBackupBytes(password: password);

        // Perform restore
        await targetService.restoreFromBackupBytes(
          bytes: backupBytes,
          password: password,
          databaseFileToBackup: tempDbFile,
        );

        // Check files in tempDir
        final files = tempDir.listSync();
        final lyhvarSafetyFiles = files.where((f) => f.path.endsWith('.lyhvar')).toList();
        final sqliteFiles = files.where((f) => f.path.endsWith('.sqlite')).toList();

        // Must have encrypted .lyhvar safety backup
        expect(lyhvarSafetyFiles.length, 1);
        expect(lyhvarSafetyFiles.first.path, contains('pre_restore'));

        // Only the main database file exists as sqlite; NO unencrypted pre_restore sqlite backups!
        expect(sqliteFiles.length, 1);
        expect(sqliteFiles.first.path, tempDbFile.path);
      } finally {
        await dbTarget.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}

