import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/business_asset.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/accounts_screen.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/category_refactor_engine.dart';
import 'package:lyhvar/services/localization_service.dart';
import 'package:lyhvar/services/markdown_parser.dart';

class _MockAccountsRepo implements IBudgetRepository {
  List<AccountModel> accounts;
  AccountUsageAudit auditResult;
  bool deleteAccountCalled = false;
  AccountDeleteMode? lastDeleteMode;
  Map<String, MonthlyBudget> budgets;

  _MockAccountsRepo({
    required this.accounts,
    required this.auditResult,
    Map<String, MonthlyBudget>? budgets,
  }) : budgets = budgets ?? {};

  @override
  Future<List<String>> listAvailableMonths() async {
    if (budgets.isNotEmpty) {
      return budgets.keys.toList()..sort();
    }
    return ['2026-11'];
  }

  @override
  Future<List<AccountModel>> loadAccounts() async => List.from(accounts);

  @override
  Future<void> saveAccounts(List<AccountModel> newAccounts) async {
    accounts = List.from(newAccounts);
  }

  @override
  Future<List<CategoryModel>> loadCategories() async => [
    CategoryModel(name: 'Старе', icon: 'history', color: '#818CF8'),
  ];

  @override
  Future<void> saveCategories(List<CategoryModel> categories) async {}

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<List<BusinessAsset>> loadAssets() async => [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    if (budgets.containsKey(monthId)) {
      return budgets[monthId];
    }
    return MonthlyBudget(
      monthId: monthId,
      title: monthId,
      openingBalances: {'Архівний Рахунок': 100.0, 'Основна Картка': 500.0},
      transfers: [],
      transactions: [],
    );
  }

  @override
  Future<MonthlyBudget> createEmptyMonth(String monthId) async =>
      budgets[monthId] ??
      MonthlyBudget(
        monthId: monthId,
        title: monthId,
        openingBalances: const {},
        transfers: const [],
        transactions: const [],
      );

  @override
  Future<double> getCreditPaidAmount(String accountName, [String? upToMonthId]) async => 0.0;

  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};
  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async => {};
  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async => {};

  @override
  Future<AccountUsageAudit> auditAccountUsage(String accountName) async => auditResult;

  @override
  Future<RefactoringResult> deleteAccount(
    String accountName, {
    AccountDeleteMode mode = AccountDeleteMode.cleanOnly,
    String? targetAccount,
  }) async {
    deleteAccountCalled = true;
    lastDeleteMode = mode;
    accounts.removeWhere((a) => a.name == accountName);
    return RefactoringResult(
      oldName: accountName,
      newName: targetAccount ?? '',
      totalFilesUpdated: 1,
      totalRecordsUpdated: 1,
      updatedFileNames: ['2026-11.md'],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('CategoryRefactorEngine - Account Delete Protection Tests', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('account_del_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('auditAccountUsage accurately counts transactions, transfers, and months', () async {
      final b1 = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'Стара Картка': 500.0, 'Гаманець': 100.0},
        transactions: [
          TransactionItem(
            id: 'tx_1',
            date: '2026-10-02',
            category: 'Продукти',
            account: 'Стара Картка',
            amount: -50.0,
          ),
          TransactionItem(
            id: 'tx_2',
            date: '2026-10-03',
            category: 'Кафе',
            account: 'Гаманець',
            amount: -10.0,
          ),
        ],
        transfers: [
          TransferItem(
            id: 'tr_1',
            date: '2026-10-05',
            description: 'Зняття готівки',
            fromAccount: 'Стара Картка',
            toAccount: 'Гаманець',
            amount: 100.0,
          ),
        ],
      );

      final b2 = MonthlyBudget(
        monthId: '2026-11',
        title: 'Листопад 2026',
        openingBalances: {'Стара Картка': 350.0, 'Гаманець': 190.0},
        transactions: [
          TransactionItem(
            id: 'tx_3',
            date: '2026-11-01',
            category: 'ЗП',
            account: 'Стара Картка',
            amount: 1000.0,
          ),
        ],
        transfers: [],
      );

      await MarkdownParser.saveFile(File('${tempDir.path}/2026-10.md'), b1);
      await MarkdownParser.saveFile(File('${tempDir.path}/2026-11.md'), b2);

      final audit = await CategoryRefactorEngine.auditAccountUsage(
        directory: tempDir,
        accountName: 'Стара Картка',
      );

      expect(audit.transactionCount, equals(2)); // tx_1 and tx_3
      expect(audit.transferCount, equals(1)); // tr_1
      expect(audit.monthsCount, equals(2));
      expect(audit.affectedMonths, equals(['2026-10', '2026-11']));
      expect(audit.isEmpty, isFalse);
    });

    test('deleteAccount (safeDecouple mode) decouples transfers into standard incomes and expenses', () async {
      final b1 = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'Стара Картка': 500.0, 'Гаманець': 100.0},
        transactions: [
          TransactionItem(
            id: 'tx_1',
            date: '2026-10-02',
            category: 'Продукти',
            account: 'Стара Картка',
            amount: -50.0,
          ),
        ],
        transfers: [
          TransferItem(
            id: 'tr_1',
            date: '2026-10-05',
            description: 'Зняття в банкоматі',
            fromAccount: 'Стара Картка',
            toAccount: 'Гаманець',
            amount: 100.0,
          ),
          TransferItem(
            id: 'tr_2',
            date: '2026-10-08',
            description: 'Поповнення термінал',
            fromAccount: 'Гаманець',
            toAccount: 'Стара Картка',
            amount: 40.0,
          ),
        ],
      );

      await MarkdownParser.saveFile(File('${tempDir.path}/2026-10.md'), b1);

      final accFile = File('${tempDir.path}/accounts.json');
      await accFile.writeAsString('''[
        {"name": "Стара Картка", "currency": "EUR"},
        {"name": "Гаманець", "currency": "EUR", "isCash": true}
      ]''');

      final res = await CategoryRefactorEngine.deleteAccount(
        directory: tempDir,
        accountName: 'Стара Картка',
        mode: AccountDeleteMode.safeDecouple,
      );

      expect(res.totalFilesUpdated, equals(1));

      // Reload updated month
      final updatedBudget = await MarkdownParser.loadFile(File('${tempDir.path}/2026-10.md'));

      // 1. Opening balance of deleted account removed
      expect(updatedBudget.openingBalances.containsKey('Стара Картка'), isFalse);
      expect(updatedBudget.openingBalances['Гаманець'], equals(100.0));

      // 2. Transfers list is now empty (both decoupled)
      expect(updatedBudget.transfers, isEmpty);

      // 3. Transactions on deleted account removed, decoupled transfers added to Гаманець
      expect(updatedBudget.transactions.length, equals(2));

      // tr_1 (Стара Картка -> Гаманець) became Income on Гаманець
      final incomeTx = updatedBudget.transactions.firstWhere((t) => t.amount > 0);
      expect(incomeTx.account, equals('Гаманець'));
      expect(incomeTx.amount, equals(100.0));
      expect(incomeTx.category, equals('Трансфер з видаленого рахунку'));
      expect(incomeTx.note, equals('Зняття в банкоматі'));

      // tr_2 (Гаманець -> Стара Картка) became Expense on Гаманець
      final expenseTx = updatedBudget.transactions.firstWhere((t) => t.amount < 0);
      expect(expenseTx.account, equals('Гаманець'));
      expect(expenseTx.amount, equals(-40.0));
      expect(expenseTx.category, equals('Трансфер на видалений рахунок'));
      expect(expenseTx.note, equals('Поповнення термінал'));

      // 4. Closing balance of Гаманець stays mathematically intact!
      // Initial was: 100 + 100 (in transfer) - 40 (out transfer) = 160.0
      // Now is: 100 + 100 (income) - 40 (expense) = 160.0
      expect(updatedBudget.closingBalances['Гаманець'], equals(160.0));
    });

    test('deleteAccount (migrate mode) merges accounts and handles asymmetric transfer fee', () async {
      final b1 = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'Стара Картка': 300.0, 'Нова Картка': 200.0},
        transactions: [
          TransactionItem(
            id: 'tx_1',
            date: '2026-10-02',
            category: 'Книги',
            account: 'Стара Картка',
            amount: -30.0,
          ),
        ],
        transfers: [
          // Asymmetric transfer: 320 left old card, only 300 reached new card (20 fee)
          TransferItem(
            id: 'tr_diff',
            date: '2026-10-05',
            description: 'Комісійне зняття',
            fromAccount: 'Стара Картка',
            toAccount: 'Нова Картка',
            amount: 320.0,
            toAmount: 300.0,
          ),
        ],
      );

      await MarkdownParser.saveFile(File('${tempDir.path}/2026-10.md'), b1);

      await CategoryRefactorEngine.deleteAccount(
        directory: tempDir,
        accountName: 'Стара Картка',
        mode: AccountDeleteMode.migrate,
        targetAccount: 'Нова Картка',
      );

      final updatedBudget = await MarkdownParser.loadFile(File('${tempDir.path}/2026-10.md'));

      // 1. Opening balance combined
      expect(updatedBudget.openingBalances.containsKey('Стара Картка'), isFalse);
      expect(updatedBudget.openingBalances['Нова Картка'], equals(500.0)); // 300 + 200

      // 2. Transfers list empty (mutual transfer cancelled)
      expect(updatedBudget.transfers, isEmpty);

      // 3. Transactions:
      // - tx_1 migrated to 'Нова Картка'
      // - Asymmetric fee of 20.0 converted to an Expense on 'Нова Картка'
      expect(updatedBudget.transactions.length, equals(2));
      final feeTx = updatedBudget.transactions.firstWhere((t) => t.category == 'Різниця / комісія переказу');
      expect(feeTx.account, equals('Нова Картка'));
      expect(feeTx.amount, equals(-20.0));

      final bookTx = updatedBudget.transactions.firstWhere((t) => t.category == 'Книги');
      expect(bookTx.account, equals('Нова Картка'));
      expect(bookTx.amount, equals(-30.0));

      // Final balance on Нова Картка: 500 - 30 - 20 = 450.0
      expect(updatedBudget.closingBalances['Нова Картка'], equals(450.0));
    });
  });

  group('AccountsScreen - Delete Modal Widget Tests', () {
    testWidgets('Clicking delete on archived account opens 480px audit modal and deletes account', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = _MockAccountsRepo(
        accounts: [
          const AccountModel(name: 'Архівний Рахунок', currency: 'EUR', isArchived: true),
          const AccountModel(name: 'Основна Картка', currency: 'EUR', isArchived: false),
        ],
        auditResult: const AccountUsageAudit(
          accountName: 'Архівний Рахунок',
          transactionCount: 3,
          transferCount: 1,
          monthsCount: 2,
          affectedMonths: ['2026-10', '2026-11'],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountsScreen(
              repository: repo,
              currentMonthId: '2026-11',
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify archived account is visible
      expect(find.text('Архівний Рахунок'), findsOneWidget);

      // Find delete button
      final deleteBtnFinder = find.byIcon(Icons.delete_outline);
      expect(deleteBtnFinder, findsOneWidget);

      // Tap delete button
      await tester.tap(deleteBtnFinder);
      await tester.pumpAndSettle();

      // Verify dialog is shown with title and audit results
      expect(find.textContaining('Видалення рахунку: Архівний Рахунок'), findsOneWidget);
      expect(find.textContaining('3 транзакцій'), findsOneWidget);

      // Verify the 3 action mode titles exist in the dialog
      expect(find.textContaining('Перенести записи на інший рахунок'), findsOneWidget);
      expect(find.textContaining('Видалити з захистом балансів'), findsOneWidget);
      expect(find.textContaining('Стерти всі згадки повністю'), findsOneWidget);

      // Verify buttons
      expect(find.text('Залишити в архіві'), findsOneWidget);
      expect(find.text('Видалити рахунок'), findsOneWidget);

      // Tap "Видалити рахунок"
      await tester.tap(find.text('Видалити рахунок'));
      await tester.pumpAndSettle();

      // Verify dialog closed and account removed
      expect(find.textContaining('Видалення рахунку: Архівний Рахунок'), findsNothing);
      expect(find.text('Архівний Рахунок'), findsNothing);

      // Verify deleteAccount was called on repository
      expect(repo.deleteAccountCalled, isTrue);
      expect(repo.lastDeleteMode, equals(AccountDeleteMode.safeDecouple));
      expect(repo.accounts.any((a) => a.name == 'Архівний Рахунок'), isFalse);
    });

    testWidgets('Clicking view records in feed invokes onViewAccountFeed callback and closes dialog', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = _MockAccountsRepo(
        accounts: [
          const AccountModel(name: 'Архівний Рахунок', currency: 'EUR', isArchived: true),
        ],
        auditResult: const AccountUsageAudit(
          accountName: 'Архівний Рахунок',
          transactionCount: 5,
          transferCount: 0,
          monthsCount: 3,
          affectedMonths: ['2026-09', '2026-10', '2026-11'],
        ),
      );

      String? viewedAccount;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountsScreen(
              repository: repo,
              currentMonthId: '2026-11',
              onViewAccountFeed: (name) => viewedAccount = name,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap delete icon to open modal
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();

      // Verify "Переглянути записи у стрічці" button is present
      final viewFeedBtn = find.text('delete_account_view_records'.tr());
      expect(viewFeedBtn, findsOneWidget);

      // Tap view records
      await tester.tap(viewFeedBtn);
      await tester.pumpAndSettle();

      // Verify callback was invoked with account name
      expect(viewedAccount, equals('Архівний Рахунок'));
      // And dialog was closed
      expect(find.textContaining('Видалення рахунку:'), findsNothing);
    });

    testWidgets('onViewAccountFeed in HomeScreen opens fullTransactions with all periods, showing records across all months', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final budgetOct = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'Архівний Рахунок': 500.0, 'Основна Картка': 200.0},
        transactions: [
          TransactionItem(
            id: 'tx_old_1',
            date: '2026-10-15',
            category: 'Старе',
            note: 'Історична операція',
            account: 'Архівний Рахунок',
            amount: -25.0,
          ),
        ],
        transfers: [],
      );

      final budgetNov = MonthlyBudget(
        monthId: '2026-11',
        title: 'Листопад 2026',
        openingBalances: {'Архівний Рахунок': 475.0, 'Основна Картка': 200.0},
        transactions: [],
        transfers: [
          TransferItem(
            id: 'tr_new_1',
            date: '2026-11-02',
            description: 'Переказ коштів',
            fromAccount: 'Архівний Рахунок',
            toAccount: 'Основна Картка',
            amount: 50.0,
          ),
        ],
      );

      final repo = _MockAccountsRepo(
        accounts: [
          const AccountModel(name: 'Основна Картка', currency: 'EUR', isArchived: false),
          const AccountModel(name: 'Архівний Рахунок', currency: 'EUR', isArchived: true),
        ],
        auditResult: const AccountUsageAudit(
          accountName: 'Архівний Рахунок',
          transactionCount: 1,
          transferCount: 1,
          monthsCount: 2,
          affectedMonths: ['2026-10', '2026-11'],
        ),
        budgets: {
          '2026-10': budgetOct,
          '2026-11': budgetNov,
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            repository: repo,
            initialMonthId: '2026-11',
          ),
        ),
      );

      // Settle HomeScreen
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Open Drawer
      await tester.tap(find.byIcon(Icons.menu));
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Tap "Рахунки" in Drawer
      await tester.tap(find.byIcon(Icons.account_balance_outlined));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // We should be on AccountsScreen. Verify archived account is visible
      expect(find.text('Архівний Рахунок'), findsOneWidget);

      // Tap delete icon on archived account
      await tester.tap(find.byIcon(Icons.delete_outline));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Verify audit modal opened
      expect(find.textContaining('Видалення рахунку: Архівний Рахунок'), findsOneWidget);

      // Tap "Переглянути записи у стрічці"
      final viewFeedBtn = find.byIcon(Icons.search);
      expect(viewFeedBtn, findsOneWidget);
      await tester.tap(viewFeedBtn);

      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Modal is closed, we are in fullTransactions
      expect(find.textContaining('Видалення рахунку: Архівний Рахунок'), findsNothing);

      // Verify Title in AppBar has account name and "• За весь період"
      expect(find.textContaining('За весь період'), findsOneWidget);

      // Verify records from BOTH months are visible!
      expect(find.textContaining('Історична операція'), findsOneWidget); // from 2026-10
      expect(find.textContaining('Переказ коштів'), findsOneWidget); // from 2026-11

      // Verify counter in AppBar actions shows total 2 records
      expect(find.text('2'), findsWidgets);

      // Verify bottom add buttons are NOT present in this audit transactions view (clean feed)
      expect(find.byKey(const ValueKey('button_add_expense')), findsNothing);
      expect(find.byKey(const ValueKey('button_add_income')), findsNothing);

      // Tap back button
      final backButton = find.byKey(const ValueKey('full_transactions_back_button'));
      expect(backButton, findsOneWidget);
      await tester.tap(backButton);

      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Verify returned back to AccountsScreen AND reopened the delete confirmation modal!
      expect(find.textContaining('Видалення рахунку: Архівний Рахунок'), findsOneWidget);

      // Verify user can now dismiss the modal and remain in AccountsScreen
      await tester.tap(find.text('Залишити в архіві'));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.textContaining('Видалення рахунку: Архівний Рахунок'), findsNothing);
      expect(find.text('Архівний Рахунок'), findsOneWidget);
    });
  });
}
