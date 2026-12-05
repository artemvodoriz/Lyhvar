import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/database/app_database.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/services/encryption_service.dart';
import 'package:lyhvar/services/local_folder_sync_provider.dart';
import 'package:lyhvar/services/sqlite_budget_repository.dart';
import 'package:lyhvar/services/sync_coordinator.dart';
import 'package:lyhvar/services/sync_merge_engine.dart';

void main() {
  group('SyncCoordinator Multi-Device E2EE Incremental Sync Integration Tests', () {
    late Directory tempCloudDir;
    late EncryptionService encryptionService;

    // Device 1 (e.g. Phone)
    late AppDatabase dbPhone;
    late SqliteBudgetRepository repoPhone;
    late SyncMergeEngine enginePhone;
    late SyncCoordinator syncPhone;

    // Device 2 (e.g. Mac)
    late AppDatabase dbMac;
    late SqliteBudgetRepository repoMac;
    late SyncMergeEngine engineMac;
    late SyncCoordinator syncMac;

    const syncPassword = 'SuperSecretSyncPassword2026!';

    setUp(() async {
      tempCloudDir = await Directory.systemTemp.createTemp('lyhvar_cloud_sync_test_');
      encryptionService = EncryptionService();

      // Setup Phone
      dbPhone = AppDatabase(NativeDatabase.memory());
      repoPhone = SqliteBudgetRepository(db: dbPhone);
      enginePhone = SyncMergeEngine(db: dbPhone);
      syncPhone = SyncCoordinator(
        mergeEngine: enginePhone,
        encryptionService: encryptionService,
        provider: LocalFolderSyncProvider(syncDir: tempCloudDir),
      );

      // Setup Mac
      dbMac = AppDatabase(NativeDatabase.memory());
      repoMac = SqliteBudgetRepository(db: dbMac);
      engineMac = SyncMergeEngine(db: dbMac);
      syncMac = SyncCoordinator(
        mergeEngine: engineMac,
        encryptionService: encryptionService,
        provider: LocalFolderSyncProvider(syncDir: tempCloudDir),
      );
    });

    tearDown(() async {
      await dbPhone.close();
      await dbMac.close();
      if (await tempCloudDir.exists()) {
        await tempCloudDir.delete(recursive: true);
      }
    });

    test('Two devices sync bidirectionally without conflicts and converge', () async {
      // 1. Phone creates account and month with transaction
      await repoPhone.addAccount(
        const AccountModel(
          name: 'Monobank',
          currency: 'UAH',
        ),
      );
      await repoPhone.createEmptyMonth('2026-10');
      await repoPhone.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          id: 'tx-phone-1',
          date: '2026-10-05',
          category: 'Кафе',
          account: 'Monobank',
          amount: 150.0,
          currency: 'UAH',
        ),
      );

      // Phone syncs to cloud
      final phoneRes1 = await syncPhone.performSync(password: syncPassword);
      expect(phoneRes1.status, SyncStateStatus.success);
      expect(phoneRes1.changesUploaded, greaterThan(0));

      // Verify files in cloud directory are encrypted
      final cloudFiles = await tempCloudDir.list().toList();
      expect(cloudFiles.length, 2); // 1 delta + 1 consolidated snapshot.enc
      for (final file in cloudFiles) {
        final content = await (file as File).readAsString();
        expect(content.contains('Monobank'), isFalse); // Zero-knowledge: plaintext not exposed!
        expect(content.contains('ciphertext'), isTrue);
      }

      // 2. Mac performs sync -> downloads and decrypts Phone changes
      final macRes1 = await syncMac.performSync(password: syncPassword);
      expect(macRes1.status, SyncStateStatus.success);
      expect(macRes1.changesApplied, greaterThan(0));

      final macAccounts = await repoMac.loadAccounts();
      expect(macAccounts.any((a) => a.name == 'Monobank'), isTrue);

      final macMonth = await repoMac.loadMonth('2026-10');
      expect(macMonth, isNotNull);
      expect(macMonth!.transactions.length, 1);
      expect(macMonth.transactions.first.category, 'Кафе');

      // 3. Mac adds another transaction in same month
      await repoMac.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          id: 'tx-mac-1',
          date: '2026-10-06',
          category: 'Книги',
          account: 'Monobank',
          amount: 400.0,
          currency: 'UAH',
        ),
      );

      // Mac syncs back to cloud
      final macRes2 = await syncMac.performSync(password: syncPassword);
      expect(macRes2.status, SyncStateStatus.success);

      // Phone syncs again
      final phoneRes2 = await syncPhone.performSync(password: syncPassword);
      expect(phoneRes2.status, SyncStateStatus.success);

      // 4. Verify both devices have merged transactions without duplicates or conflicts
      final phoneMonthFinal = await repoPhone.loadMonth('2026-10');
      final macMonthFinal = await repoMac.loadMonth('2026-10');

      expect(phoneMonthFinal!.transactions.length, 2);
      expect(macMonthFinal!.transactions.length, 2);

      final phoneTxIds = phoneMonthFinal.transactions.map((t) => t.id).toSet();
      final macTxIds = macMonthFinal.transactions.map((t) => t.id).toSet();
      expect(phoneTxIds, equals(macTxIds));

      // 5. Verify all transient deltas are consumed while persistent snapshot.enc remains
      final remainingDeltas = await tempCloudDir.list().where((e) => e.path.contains('delta_')).toList();
      expect(remainingDeltas.isEmpty, isTrue);

      final snapshotFile = File('${tempCloudDir.path}/snapshot.enc');
      expect(await snapshotFile.exists(), isTrue);
    });

    test('Third clean device (e.g. Android) activates from scratch using snapshot.enc and instantly restores full state', () async {
      // 1. Existing device (Mac) creates accounts and transactions, then syncs
      await repoMac.addAccount(const AccountModel(name: 'Revolut', currency: 'EUR'));
      await repoMac.createEmptyMonth('2026-11');
      await repoMac.addTransaction(
        monthId: '2026-11',
        transaction: const TransactionItem(
          id: 'tx-revolut-1',
          date: '2026-11-01',
          category: 'Продукти',
          account: 'Revolut',
          amount: 55.0,
          currency: 'EUR',
        ),
      );
      final macSyncRes = await syncMac.performSync(password: syncPassword);
      expect(macSyncRes.status, SyncStateStatus.success);

      // Verify snapshot.enc exists in cloud
      final snapshotFile = File('${tempCloudDir.path}/snapshot.enc');
      expect(await snapshotFile.exists(), isTrue);

      // 2. Brand new clean device (Android) initializes with empty database
      final dbAndroid = AppDatabase(NativeDatabase.memory());
      final repoAndroid = SqliteBudgetRepository(db: dbAndroid);
      final engineAndroid = SyncMergeEngine(db: dbAndroid);
      final syncAndroid = SyncCoordinator(
        mergeEngine: engineAndroid,
        encryptionService: encryptionService,
        provider: LocalFolderSyncProvider(syncDir: tempCloudDir),
      );

      // Verify Android is empty before sync
      expect(await repoAndroid.loadAccounts(), isEmpty);

      // 3. Android runs first sync -> seamlessly restores entire baseline from snapshot.enc
      final androidSyncRes = await syncAndroid.performSync(password: syncPassword);
      expect(androidSyncRes.status, SyncStateStatus.success);
      expect(androidSyncRes.changesApplied, greaterThan(0));

      // 4. Verify Android has all accounts, months, and transactions restored
      final androidAccounts = await repoAndroid.loadAccounts();
      expect(androidAccounts.any((a) => a.name == 'Revolut'), isTrue);

      final androidMonth = await repoAndroid.loadMonth('2026-11');
      expect(androidMonth, isNotNull);
      expect(androidMonth!.transactions.length, 1);
      expect(androidMonth.transactions.first.category, 'Продукти');
      expect(androidMonth.transactions.first.amount, 55.0);

      await dbAndroid.close();
    });

    test('Device creates clean database via createDefaultDirectory(), then syncs from snapshot.enc successfully', () async {
      // 1. Existing device (Mac) creates accounts and transactions, then syncs
      await repoMac.addAccount(const AccountModel(name: 'Wise USD', currency: 'USD'));
      await repoMac.createEmptyMonth('2026-11');
      await repoMac.addTransaction(
        monthId: '2026-11',
        transaction: const TransactionItem(
          id: 'tx-wise-1',
          date: '2026-11-03',
          category: 'Зарплата',
          account: 'Wise USD',
          amount: 2500.0,
          currency: 'USD',
        ),
      );
      final macSyncRes = await syncMac.performSync(password: syncPassword);
      expect(macSyncRes.status, SyncStateStatus.success);

      // 2. New device creates clean database via createDefaultDirectory()
      final dbNew = AppDatabase(NativeDatabase.memory());
      final repoNew = SqliteBudgetRepository(db: dbNew);
      await repoNew.createDefaultDirectory();

      final engineNew = SyncMergeEngine(db: dbNew);
      final syncNew = SyncCoordinator(
        mergeEngine: engineNew,
        encryptionService: encryptionService,
        provider: LocalFolderSyncProvider(syncDir: tempCloudDir),
      );

      // 3. New device syncs -> seamlessly restores snapshot without closed-database error
      final newSyncRes = await syncNew.performSync(password: syncPassword);
      expect(newSyncRes.status, SyncStateStatus.success);
      expect(newSyncRes.changesApplied, greaterThan(0));

      final accounts = await repoNew.loadAccounts();
      expect(accounts.any((a) => a.name == 'Wise USD'), isTrue);

      final month = await repoNew.loadMonth('2026-11');
      expect(month, isNotNull);
      expect(month!.transactions.any((t) => t.id == 'tx-wise-1'), isTrue);

      await dbNew.close();
    });

    test('Sync with incorrect password fails with DecryptionException without corrupting database', () async {
      // Phone syncs data
      await repoPhone.addAccount(const AccountModel(name: 'Cash', currency: 'EUR'));
      await syncPhone.performSync(password: syncPassword);

      // Mac tries to sync with wrong password
      final macRes = await syncMac.performSync(password: 'WrongPassword!');
      expect(macRes.status, SyncStateStatus.error);
      expect(macRes.errorMessage, contains('Невірний пароль'));

      // Mac database remains intact and empty
      final macAccounts = await repoMac.loadAccounts();
      expect(macAccounts.isEmpty, isTrue);
    });

    test('Initial sync against existing snapshot replaces local demo/old records without mixing databases', () async {
      // 1. Phone uploads its real database to snapshot.enc
      await repoPhone.addAccount(const AccountModel(name: 'Real Account', currency: 'EUR'));
      await repoPhone.saveMonth(
        MonthlyBudget(
          monthId: '2026-12',
          title: 'December 2026',
          openingBalances: const {'Real Account': 1000.0},
          transfers: const [],
          transactions: const [],
        ),
      );
      await repoPhone.addTransaction(
        monthId: '2026-12',
        transaction: const TransactionItem(
          id: 'tx-real-1',
          date: '2026-12-01',
          category: 'Salary',
          account: 'Real Account',
          amount: 500.0,
        ),
      );
      final phoneRes = await syncPhone.performSync(password: syncPassword);
      expect(phoneRes.status, SyncStateStatus.success);

      // 2. Mac has completely different local/demo data and lastSyncTime == 0
      await repoMac.addAccount(const AccountModel(name: 'Demo Account', currency: 'USD'));
      await repoMac.saveMonth(
        MonthlyBudget(
          monthId: '2026-01',
          title: 'January 2026',
          openingBalances: const {'Demo Account': 9999.0},
          transfers: const [],
          transactions: const [],
        ),
      );
      await repoMac.addTransaction(
        monthId: '2026-01',
        transaction: const TransactionItem(
          id: 'tx-demo-1',
          date: '2026-01-01',
          category: 'Demo Cat',
          account: 'Demo Account',
          amount: -50.0,
        ),
      );

      // 3. Wrong password must NOT clear Mac's local database
      final badRes = await syncMac.performSync(password: 'WrongPassword!');
      expect(badRes.status, SyncStateStatus.error);
      expect((await repoMac.loadAccounts()).any((a) => a.name == 'Demo Account'), isTrue);

      // 4. Correct password cleanly replaces local DB with remote snapshot (zero mixing)
      final macRes = await syncMac.performSync(password: syncPassword);
      expect(macRes.status, SyncStateStatus.success);

      final macAccounts = await repoMac.loadAccounts();
      expect(macAccounts.map((a) => a.name).toList(), ['Real Account']);
      expect(macAccounts.any((a) => a.name == 'Demo Account'), isFalse);

      final demoMonth = await repoMac.loadMonth('2026-01');
      expect(demoMonth, isNull);

      final realMonth = await repoMac.loadMonth('2026-12');
      expect(realMonth, isNotNull);
      expect(realMonth!.transactions.map((t) => t.id).toList(), ['tx-real-1']);
    });
  });
}

