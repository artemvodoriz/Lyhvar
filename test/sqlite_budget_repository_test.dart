import 'dart:io';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/database/app_database.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/drift_migration_service.dart';
import 'package:lyhvar/services/markdown_export_service.dart';
import 'package:lyhvar/services/sqlite_budget_repository.dart';

void main() {
  late AppDatabase db;
  late SqliteBudgetRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = SqliteBudgetRepository(db: db);
  });

  tearDown(() async {
    await db.close();
  });

  group('SqliteBudgetRepository basic operations', () {
    test('creates empty month and loads it', () async {
      final budget = await repo.createEmptyMonth('2026-11');
      expect(budget.monthId, '2026-11');
      expect(budget.transactions, isEmpty);
      expect(budget.transfers, isEmpty);

      final months = await repo.listAvailableMonths();
      expect(months, contains('2026-11'));
    });

    test('adds and persists transactions and transfers', () async {
      await repo.createEmptyMonth('2026-11');

      // Add account
      await repo.addAccount(const AccountModel(name: 'Main Card', currency: 'EUR'));

      // Add transaction
      const tx = TransactionItem(
        id: 'tx_test_1',
        date: '2026-11-05',
        category: 'Food',
        subcategory: 'Groceries',
        note: 'Supermarket',
        account: 'Main Card',
        amount: -55.20,
        currency: 'EUR',
      );
      await repo.addTransaction(monthId: '2026-11', transaction: tx);

      // Add transfer
      const tr = TransferItem(
        id: 'tr_test_1',
        date: '2026-11-06',
        description: 'Savings',
        fromAccount: 'Main Card',
        toAccount: 'Vault',
        amount: -100.0,
        currency: 'EUR',
      );
      await repo.addTransfer(monthId: '2026-11', transfer: tr);

      final loaded = await repo.loadMonth('2026-11');
      expect(loaded, isNotNull);
      expect(loaded!.transactions.length, 1);
      expect(loaded.transactions.first.id, 'tx_test_1');
      expect(loaded.transactions.first.amount, -55.20);

      expect(loaded.transfers.length, 1);
      expect(loaded.transfers.first.id, 'tr_test_1');
      expect(loaded.transfers.first.amount, -100.0);
    });

    test('refactors category across transactions', () async {
      await repo.createEmptyMonth('2026-11');
      await repo.addTransaction(
        monthId: '2026-11',
        transaction: const TransactionItem(
          id: 'tx_cat_1',
          date: '2026-11-01',
          category: 'OldCat',
          subcategory: 'Sub1',
          account: 'Card',
          amount: -20.0,
        ),
      );

      final result = await repo.refactorCategory(
        oldCategory: 'OldCat',
        newCategory: 'NewCat',
        oldSubcategory: 'Sub1',
        newSubcategory: 'SubNew',
      );

      expect(result.totalRecordsUpdated, 1);

      final loaded = await repo.loadMonth('2026-11');
      expect(loaded!.transactions.first.category, 'NewCat');
      expect(loaded.transactions.first.subcategory, 'SubNew');
    });

    test('refactors account across opening balances, transfers, and transactions', () async {
      await repo.createEmptyMonth('2026-11');
      await repo.updateAccountOpeningBalance(
        monthId: '2026-11',
        accountName: 'OldAcc',
        openingBalance: 500.0,
      );
      await repo.addTransaction(
        monthId: '2026-11',
        transaction: const TransactionItem(
          id: 'tx_acc_1',
          date: '2026-11-02',
          category: 'General',
          account: 'OldAcc',
          amount: -30.0,
        ),
      );

      await repo.refactorAccount(oldAccount: 'OldAcc', newAccount: 'NewAcc', updateHistory: true);

      final loaded = await repo.loadMonth('2026-11');
      expect(loaded!.openingBalances['NewAcc'], 500.0);
      expect(loaded.openingBalances.containsKey('OldAcc'), isFalse);
      expect(loaded.transactions.first.account, 'NewAcc');
    });
  });

  group('MarkdownExportService', () {
    test('exports selected range of months to separate .md files', () async {
      await repo.createEmptyMonth('2026-09');
      await repo.createEmptyMonth('2026-10');
      await repo.createEmptyMonth('2026-11');

      await repo.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          id: 'tx_export_1',
          date: '2026-10-15',
          category: 'Food',
          account: 'Cash',
          amount: -42.0,
        ),
      );

      final exportService = MarkdownExportService(repository: repo);
      final tempDir = await Directory.systemTemp.createTemp('lyhvar_export_test_');

      try {
        final count = await exportService.exportMonthsToDirectory(
          monthIds: ['2026-10', '2026-11'],
          targetDirectoryPath: tempDir.path,
        );

        expect(count, 2);

        final octFile = File('${tempDir.path}/2026-10.md');
        final novFile = File('${tempDir.path}/2026-11.md');
        final sepFile = File('${tempDir.path}/2026-09.md');

        expect(await octFile.exists(), isTrue);
        expect(await novFile.exists(), isTrue);
        expect(await sepFile.exists(), isFalse);

        final octContent = await octFile.readAsString();
        expect(octContent, contains('tx_export_1'));
        expect(octContent, contains('-42.00'));
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('createDefaultDirectory creates safety backup and wipes database', () async {
      final tempDir = await Directory.systemTemp.createTemp('sqlite_repo_test_');
      final tempDbFile = File('${tempDir.path}/test_db.sqlite');

      final fileDb = AppDatabase(NativeDatabase(tempDbFile));
      final customRepo = SqliteBudgetRepository(
        db: fileDb,
        databaseFile: tempDbFile,
        customDataDir: tempDir,
      );

      try {
        await customRepo.addAccount(const AccountModel(name: 'Backup Card', currency: 'UAH'));
        var accounts = await customRepo.loadAccounts();
        expect(accounts.length, 1);

        final result = await customRepo.createDefaultDirectory();
        expect(result, isTrue);

        expect(customRepo.lastSafetyBackupPath, isNotNull);
        final backupFile = File(customRepo.lastSafetyBackupPath!);
        expect(await backupFile.exists(), isTrue);

        accounts = await customRepo.loadAccounts();
        expect(accounts.length, 2);
        expect(accounts.map((a) => a.name), contains('Картка'));

        final months = await customRepo.listAvailableMonths();
        expect(months, isNotEmpty);

        final categories = await customRepo.loadCategories();
        expect(categories, isNotEmpty);

        final isActive = await customRepo.isDatabaseActive();
        expect(isActive, isTrue);
      } finally {
        await fileDb.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });

  group('DriftMigrationService', () {
    test('migrates existing budget directory into Drift database', () async {
      final migrationService = DriftMigrationService(db: db);
      final tempDir = await Directory.systemTemp.createTemp('drift_migration_test_');

      try {
        final sampleMd = File('${tempDir.path}/2026-10.md');
        await sampleMd.writeAsString('''---
month: 2026-10
title: Жовтень 2026
currency_rate_usd_eur: 0.89
opening_balances:
  DB Euro: 1000.00
---

# Бюджет: Жовтень 2026

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Продукти |  | Магазин | DB Euro | -50.00 | EUR |
''');

        final categoriesFile = File('${tempDir.path}/categories.json');
        await categoriesFile.writeAsString('[{"name":"Продукти","icon":"cart","color":"#EF4444","isIncome":false}]');

        final accountsFile = File('${tempDir.path}/accounts.json');
        await accountsFile.writeAsString('[{"name":"DB Euro","currency":"EUR","color":"#38BDF8"}]');

        final migratedCount = await migrationService.migrateFromDirectory(tempDir);
        expect(migratedCount, greaterThan(0));

        final months = await repo.listAvailableMonths();
        expect(months, isNotEmpty);
        expect(months, contains('2026-10'));

        final oct = await repo.loadMonth('2026-10');
        expect(oct, isNotNull);
        expect(oct!.transactions, isNotEmpty);
        expect(oct.openingBalances, isNotEmpty);

        final accounts = await repo.loadAccounts();
        expect(accounts, isNotEmpty);

        final categories = await repo.loadCategories();
        expect(categories, isNotEmpty);
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });

  group('Opening balance carry-over & reconciliation', () {
    test('propagates closing balance changes from earlier month to pre-created future months', () async {
      await repo.addAccount(const AccountModel(name: 'Card', currency: 'EUR'));
      await repo.addAccount(const AccountModel(name: 'Vault', currency: 'EUR'));

      await repo.createEmptyMonth('2026-11');
      await repo.updateAccountOpeningBalance(
        monthId: '2026-11',
        accountName: 'Card',
        openingBalance: 1000.0,
      );

      // Pre-create December and January before November is finished
      await repo.createEmptyMonth('2026-12');
      await repo.createEmptyMonth('2027-01');

      // Now add a transaction and a transfer in November
      const novTx = TransactionItem(
        id: 'tx_nov_1',
        date: '2026-11-20',
        category: 'Food',
        account: 'Card',
        amount: -250.0,
        currency: 'EUR',
      );
      await repo.addTransaction(monthId: '2026-11', transaction: novTx);

      const novTr = TransferItem(
        id: 'tr_nov_1',
        date: '2026-11-25',
        description: 'Save',
        fromAccount: 'Card',
        toAccount: 'Vault',
        amount: -100.0,
        currency: 'EUR',
      );
      await repo.addTransfer(monthId: '2026-11', transfer: novTr);

      final dec = await repo.loadMonth('2026-12');
      expect(dec!.openingBalances['Card'], 650.0);
      expect(dec.openingBalances['Vault'], 100.0);
      expect(dec.closingBalances['Card'], 650.0);

      final jan = await repo.loadMonth('2027-01');
      expect(jan!.openingBalances['Card'], 650.0);
      expect(jan.openingBalances['Vault'], 100.0);

      // Deleting the November transaction must also cascade forward
      await repo.deleteTransaction(
        monthId: '2026-11',
        transactionIndex: 0,
        transaction: novTx,
      );

      final decAfterDelete = await repo.loadMonth('2026-12');
      expect(decAfterDelete!.openingBalances['Card'], 900.0);
      expect(decAfterDelete.closingBalances['Card'], 900.0);
    });

    test('reconciles stale future month opening balances on startup when prior month was modified later', () async {
      // Simulate legacy/stale DB state directly via Drift:
      // December was created at t=1000 with Card=1000.0, then November received a tx at t=2000.
      await db.into(db.months).insert(
            MonthsCompanion.insert(
              id: '2026-11',
              title: 'Листопад 2026',
              updatedAt: const Value(1000),
            ),
          );
      await db.into(db.monthOpeningBalances).insert(
            MonthOpeningBalancesCompanion.insert(
              monthId: '2026-11',
              accountName: 'Card',
              balance: 1000.0,
              updatedAt: const Value(1000),
            ),
          );
      await db.into(db.months).insert(
            MonthsCompanion.insert(
              id: '2026-12',
              title: 'Грудень 2026',
              updatedAt: const Value(1000),
            ),
          );
      await db.into(db.monthOpeningBalances).insert(
            MonthOpeningBalancesCompanion.insert(
              monthId: '2026-12',
              accountName: 'Card',
              balance: 1000.0, // Stale snapshot!
              updatedAt: const Value(1000),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: 'tx_stale_nov',
              monthId: '2026-11',
              date: '2026-11-28',
              category: 'Food',
              account: 'Card',
              amount: -320.0,
              updatedAt: const Value(2000), // Newer than Dec opening balance!
            ),
          );

      // Fresh repository instance simulates app restart
      final freshRepo = SqliteBudgetRepository(db: db);
      final dec = await freshRepo.loadMonth('2026-12');
      expect(dec!.openingBalances['Card'], 680.0);
      expect(dec.closingBalances['Card'], 680.0);
    });
  });

  group('SqliteBudgetRepository cross-month moves and auto-creation', () {
    test('addTransaction and addTransfer auto-create missing target month with inherited opening balances', () async {
      await repo.addAccount(const AccountModel(name: 'Card', currency: 'EUR'));
      await repo.addAccount(const AccountModel(name: 'Cash', currency: 'EUR', isCash: true));
      await repo.createEmptyMonth('2026-12');
      await repo.updateAccountOpeningBalance(
        monthId: '2026-12',
        accountName: 'Card',
        openingBalance: 1000.0,
      );
      await repo.updateAccountOpeningBalance(
        monthId: '2026-12',
        accountName: 'Cash',
        openingBalance: 200.0,
      );

      await repo.addTransaction(
        monthId: '2027-01',
        transaction: const TransactionItem(
          id: 'tx_auto_jan',
          date: '2027-01-01',
          category: 'Salary',
          account: 'Card',
          amount: 500.0,
          currency: 'EUR',
        ),
      );
      await repo.addTransfer(
        monthId: '2027-02',
        transfer: const TransferItem(
          id: 'tr_auto_feb',
          date: '2027-02-05',
          description: 'ATM',
          fromAccount: 'Card',
          toAccount: 'Cash',
          amount: 100.0,
          currency: 'EUR',
        ),
      );

      final months = await repo.listAvailableMonths();
      expect(months, containsAll(['2026-12', '2027-01', '2027-02']));

      final jan = await repo.loadMonth('2027-01');
      expect(jan!.openingBalances['Card'], 1000.0);
      expect(jan.closingBalances['Card'], 1500.0);
      expect(jan.transactions.map((t) => t.id), ['tx_auto_jan']);

      final feb = await repo.loadMonth('2027-02');
      expect(feb!.openingBalances['Card'], 1500.0);
      expect(feb.openingBalances['Cash'], 200.0);
      expect(feb.transfers.map((t) => t.id), ['tr_auto_feb']);
      expect(feb.closingBalances['Card'], 1400.0);
      expect(feb.closingBalances['Cash'], 300.0);
    });

    test('updateTransaction moves income from 2026-12 to non-existent 2027-01 and updates balances', () async {
      await repo.addAccount(const AccountModel(name: 'Card', currency: 'EUR'));
      await repo.createEmptyMonth('2026-12');
      await repo.updateAccountOpeningBalance(
        monthId: '2026-12',
        accountName: 'Card',
        openingBalance: 1000.0,
      );

      const originalTx = TransactionItem(
        id: 'tx_move_year',
        date: '2026-12-30',
        category: 'Salary',
        account: 'Card',
        amount: 300.0,
        currency: 'EUR',
      );
      await repo.addTransaction(monthId: '2026-12', transaction: originalTx);

      // Even if a caller passes target monthId instead of oldMonthId, repo resolves actual oldMonthId by id.
      await repo.updateTransaction(
        monthId: '2027-01',
        transactionIndex: 0,
        oldTransaction: originalTx,
        newTransaction: originalTx.copyWith(date: '2027-01-01'),
      );

      final months = await repo.listAvailableMonths();
      expect(months, containsAll(['2026-12', '2027-01']));

      final dec = await repo.loadMonth('2026-12');
      expect(dec!.transactions, isEmpty);
      expect(dec.closingBalances['Card'], 1000.0);

      final jan = await repo.loadMonth('2027-01');
      expect(jan!.transactions.length, 1);
      expect(jan.transactions.first.id, 'tx_move_year');
      expect(jan.transactions.first.date, '2027-01-01');
      expect(jan.openingBalances['Card'], 1000.0);
      expect(jan.closingBalances['Card'], 1300.0);
    });

    test('updateTransaction moves expense backward from 2027-01 to 2026-12 and propagates balances', () async {
      await repo.addAccount(const AccountModel(name: 'Card', currency: 'EUR'));
      await repo.createEmptyMonth('2026-12');
      await repo.updateAccountOpeningBalance(
        monthId: '2026-12',
        accountName: 'Card',
        openingBalance: 1000.0,
      );
      await repo.createEmptyMonth('2027-01');

      const tx = TransactionItem(
        id: 'tx_move_back',
        date: '2027-01-05',
        category: 'Food',
        account: 'Card',
        amount: -150.0,
        currency: 'EUR',
      );
      await repo.addTransaction(monthId: '2027-01', transaction: tx);

      await repo.updateTransaction(
        monthId: '2027-01',
        transactionIndex: 0,
        oldTransaction: tx,
        newTransaction: tx.copyWith(date: '2026-12-28'),
      );

      final dec = await repo.loadMonth('2026-12');
      expect(dec!.transactions.map((t) => t.id), ['tx_move_back']);
      expect(dec.closingBalances['Card'], 850.0);

      final jan = await repo.loadMonth('2027-01');
      expect(jan!.transactions, isEmpty);
      expect(jan.openingBalances['Card'], 850.0);
      expect(jan.closingBalances['Card'], 850.0);
    });

    test('updateTransfer moves transfer from 2026-12 to non-existent 2027-01 and updates balances', () async {
      await repo.addAccount(const AccountModel(name: 'Card', currency: 'EUR'));
      await repo.addAccount(const AccountModel(name: 'Cash', currency: 'EUR', isCash: true));
      await repo.createEmptyMonth('2026-12');
      await repo.updateAccountOpeningBalance(
        monthId: '2026-12',
        accountName: 'Card',
        openingBalance: 1000.0,
      );
      await repo.updateAccountOpeningBalance(
        monthId: '2026-12',
        accountName: 'Cash',
        openingBalance: 50.0,
      );

      const originalTr = TransferItem(
        id: 'tr_move_year',
        date: '2026-12-30',
        description: 'ATM',
        fromAccount: 'Card',
        toAccount: 'Cash',
        amount: 200.0,
        currency: 'EUR',
      );
      await repo.addTransfer(monthId: '2026-12', transfer: originalTr);

      await repo.updateTransfer(
        monthId: '2026-12',
        transferIndex: 0,
        oldTransfer: originalTr,
        newTransfer: originalTr.copyWith(date: '2027-01-02'),
      );

      final dec = await repo.loadMonth('2026-12');
      expect(dec!.transfers, isEmpty);
      expect(dec.closingBalances['Card'], 1000.0);
      expect(dec.closingBalances['Cash'], 50.0);

      final jan = await repo.loadMonth('2027-01');
      expect(jan!.transfers.length, 1);
      expect(jan.transfers.first.id, 'tr_move_year');
      expect(jan.transfers.first.date, '2027-01-02');
      expect(jan.openingBalances['Card'], 1000.0);
      expect(jan.openingBalances['Cash'], 50.0);
      expect(jan.closingBalances['Card'], 800.0);
      expect(jan.closingBalances['Cash'], 250.0);
    });

    test('loadYearCurrencyTotals aggregates via SQL, ignores soft-deletes and resolves empty currency', () async {
      await repo.addAccount(const AccountModel(name: 'USD Card', currency: 'USD'));
      await repo.addAccount(const AccountModel(name: 'EUR Card', currency: 'EUR'));
      await repo.createEmptyMonth('2026-01');
      await repo.createEmptyMonth('2026-02');
      await repo.createEmptyMonth('2025-12');

      await repo.addTransaction(
        monthId: '2026-01',
        transaction: const TransactionItem(
          id: 'tx_jan_eur_inc',
          date: '2026-01-05',
          category: 'Salary',
          account: 'EUR Card',
          amount: 1000.0,
          currency: 'EUR',
        ),
      );
      await repo.addTransaction(
        monthId: '2026-01',
        transaction: const TransactionItem(
          id: 'tx_jan_eur_exp_1',
          date: '2026-01-06',
          category: 'Food',
          account: 'EUR Card',
          amount: -120.5,
          currency: 'EUR',
        ),
      );
      await repo.addTransaction(
        monthId: '2026-01',
        transaction: const TransactionItem(
          id: 'tx_jan_usd_fallback',
          date: '2026-01-07',
          category: 'Coffee',
          account: 'USD Card',
          amount: -25.0,
          currency: '',
        ),
      );
      // Soft-deleted transaction must be excluded.
      const deletedTx = TransactionItem(
        id: 'tx_jan_deleted',
        date: '2026-01-08',
        category: 'Food',
        account: 'EUR Card',
        amount: -999.0,
        currency: 'EUR',
      );
      await repo.addTransaction(monthId: '2026-01', transaction: deletedTx);
      await repo.deleteTransaction(monthId: '2026-01', transactionIndex: 0, transaction: deletedTx);

      // Zero-amount transaction must be ignored.
      await repo.addTransaction(
        monthId: '2026-02',
        transaction: const TransactionItem(
          id: 'tx_feb_zero',
          date: '2026-02-01',
          category: 'Note',
          account: 'EUR Card',
          amount: 0.0,
          currency: 'EUR',
        ),
      );
      await repo.addTransaction(
        monthId: '2026-02',
        transaction: const TransactionItem(
          id: 'tx_feb_usd_inc',
          date: '2026-02-10',
          category: 'Bonus',
          account: 'USD Card',
          amount: 200.0,
          currency: 'USD',
        ),
      );
      // Different year must not appear in 2026 totals.
      await repo.addTransaction(
        monthId: '2025-12',
        transaction: const TransactionItem(
          id: 'tx_2025_exp',
          date: '2025-12-20',
          category: 'Gift',
          account: 'EUR Card',
          amount: -50.0,
          currency: 'EUR',
        ),
      );

      final totals = await repo.loadYearCurrencyTotals('2026');
      expect(totals.length, 4);

      double findTotal(String monthId, String currency, bool isIncome) {
        return totals
            .firstWhere((t) =>
                t.monthId == monthId && t.currency == currency && t.isIncome == isIncome)
            .total;
      }

      expect(findTotal('2026-01', 'EUR', true), 1000.0);
      expect(findTotal('2026-01', 'EUR', false), 120.5);
      expect(findTotal('2026-01', 'USD', false), 25.0);
      expect(findTotal('2026-02', 'USD', true), 200.0);
    });
  });
}

