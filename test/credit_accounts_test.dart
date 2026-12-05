import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/services/budget_repository.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';
import 'package:lyhvar/widgets/app_icon.dart';
import 'package:lyhvar/widgets/vfd_display.dart';
import 'package:lyhvar/screens/accounts_screen.dart';
import 'package:lyhvar/screens/home_screen.dart';

class MockCreditBudgetRepository implements IBudgetRepository {
  MonthlyBudget budget;
  Map<String, MonthlyBudget>? monthsData;
  List<AccountModel> accounts;
  List<CategoryModel> categories;
  TransactionItem? lastAddedTransaction;
  List<AccountModel>? lastSavedAccounts;

  MockCreditBudgetRepository({
    required this.budget,
    required this.accounts,
    this.monthsData,
    List<CategoryModel>? categories,
  }) : categories = categories ?? [];

  @override
  Future<List<String>> listAvailableMonths() async =>
      monthsData != null ? monthsData!.keys.toList() : ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => List.from(accounts);

  @override
  Future<List<CategoryModel>> loadCategories() async => List.from(categories);

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async =>
      monthsData != null ? monthsData![monthId] : budget;

  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async {
    final budgets = monthsData != null ? monthsData!.values.toList() : [budget];
    double total = 0.0;
    for (final b in budgets) {
      if (upToMonthId != null && b.monthId.compareTo(upToMonthId) > 0) {
        continue;
      }
      for (final tx in b.transactions) {
        final sub = tx.subcategory.trim().toLowerCase();
        final cat = tx.category.trim().toLowerCase();
        final target = creditAccountName.trim().toLowerCase();
        if (sub == target || cat == 'виплата за $target' || cat == 'payment for $target') {
          total += tx.amount.abs();
        }
      }
      for (final tr in b.transfers) {
        if (tr.toAccount == creditAccountName) {
          total += tr.amount.abs();
        }
      }
    }
    return total;
  }

  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async {
    final budgets = monthsData ?? {budget.monthId: budget};
    final sortedMonths = budgets.keys.toList()..sort();
    final Map<String, String> firstMonths = {};
    for (final acc in accounts.where((a) => a.isCredit)) {
      if (acc.creditStartMonth != null && acc.creditStartMonth!.isNotEmpty) {
        firstMonths[acc.name] = acc.creditStartMonth!;
      }
    }
    for (final monthId in sortedMonths) {
      final b = budgets[monthId]!;
      for (final acc in accounts.where((a) => a.isCredit)) {
        if (firstMonths.containsKey(acc.name)) continue;
        bool found = false;
        for (final tx in b.transactions) {
          final sub = tx.subcategory.trim().toLowerCase();
          final cat = tx.category.trim().toLowerCase();
          final target = acc.name.trim().toLowerCase();
          if (sub == target ||
              cat == 'виплата за $target' ||
              cat == 'payment for $target' ||
              ((cat == 'виплата за' || cat == 'payment for') && sub == target)) {
            found = true;
            break;
          }
        }
        if (!found) {
          for (final tr in b.transfers) {
            if (tr.toAccount == acc.name || tr.fromAccount == acc.name) {
              found = true;
              break;
            }
          }
        }
        if (found) {
          firstMonths[acc.name] = monthId;
        }
      }
    }
    return firstMonths;
  }

  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async {
    final budgets = monthsData ?? {budget.monthId: budget};
    final sortedMonths = budgets.keys.toList()..sort();
    final Map<String, String> lastMonths = {};
    for (final monthId in sortedMonths) {
      final b = budgets[monthId]!;
      for (final acc in accounts.where((a) => a.isCredit)) {
        bool found = false;
        for (final tx in b.transactions) {
          final sub = tx.subcategory.trim().toLowerCase();
          final cat = tx.category.trim().toLowerCase();
          final target = acc.name.trim().toLowerCase();
          if (sub == target ||
              cat == 'виплата за $target' ||
              cat == 'payment for $target' ||
              ((cat == 'виплата за' || cat == 'payment for') && sub == target)) {
            found = true;
            break;
          }
        }
        if (!found) {
          for (final tr in b.transfers) {
            if (tr.toAccount == acc.name || tr.fromAccount == acc.name) {
              found = true;
              break;
            }
          }
        }
        if (found) {
          lastMonths[acc.name] = monthId;
        }
      }
    }
    for (final acc in accounts.where((a) => a.isCredit)) {
      if (acc.creditStartMonth != null && acc.creditStartMonth!.isNotEmpty && !lastMonths.containsKey(acc.name)) {
        lastMonths[acc.name] = acc.creditStartMonth!;
      }
    }
    return lastMonths;
  }

  @override
  Future<void> addTransaction({
    required String monthId,
    required TransactionItem transaction,
    bool autoRegisterCategory = true,
  }) async {
    lastAddedTransaction = transaction;
    budget.transactions.add(transaction);
  }

  @override
  Future<void> saveAccounts(List<AccountModel> updatedAccounts) async {
    lastSavedAccounts = updatedAccounts;
    accounts = List.from(updatedAccounts);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    LocalizationService.instance;
  });

  group('Credit Accounts - Unit Tests', () {
    test('AccountModel serialization and deserialization with credit fields', () {
      final account = AccountModel(
        name: 'MacBook Pro M3',
        currency: 'EUR',
        icon: 'laptop',
        color: '#F59E0B',
        isCredit: true,
        totalCreditAmount: 2400.0,
        monthlyPayment: 100.0,
        isArchived: false,
      );

      final json = account.toJson();
      expect(json['name'], 'MacBook Pro M3');
      expect(json['isCredit'], true);
      expect(json['totalCreditAmount'], 2400.0);
      expect(json['monthlyPayment'], 100.0);
      expect(json.containsKey('isArchived'), isFalse);

      final deserialized = AccountModel.fromJson(json);
      expect(deserialized.name, account.name);
      expect(deserialized.isCredit, true);
      expect(deserialized.totalCreditAmount, 2400.0);
      expect(deserialized.monthlyPayment, 100.0);
      expect(deserialized.isArchived, isFalse);

      final archivedAccount = account.copyWith(isArchived: true);
      expect(archivedAccount.toJson()['isArchived'], true);
      expect(AccountModel.fromJson(archivedAccount.toJson()).isArchived, true);
    });

    test('AccountModel differentiates card and cash accounts and auto-detects cash keywords', () {
      final cardAccount = AccountModel(
        name: 'DB Euro',
        currency: 'EUR',
        color: '#38BDF8',
        isCredit: false,
        isCash: false,
      );
      expect(cardAccount.isCard, isTrue);
      expect(cardAccount.isCash, isFalse);
      expect(cardAccount.isCredit, isFalse);

      final cashAccount = AccountModel(
        name: 'Гаманець',
        currency: 'EUR',
        color: '#10B981',
        isCredit: false,
        isCash: true,
      );
      expect(cashAccount.isCard, isFalse);
      expect(cashAccount.isCash, isTrue);
      expect(cashAccount.toJson()['isCash'], isTrue);

      final legacyCash = AccountModel.fromJson({
        'name': 'Готівка USD',
        'currency': 'USD',
      });
      expect(legacyCash.isCash, isTrue);
      expect(legacyCash.isCard, isFalse);

      final paymentSystemAccount = AccountModel(
        name: 'PayPal',
        currency: 'EUR',
        color: '#A78BFA',
        isCredit: false,
        isPaymentSystem: true,
      );
      expect(paymentSystemAccount.isPaymentSystem, isTrue);
      expect(paymentSystemAccount.isCard, isFalse);
      expect(paymentSystemAccount.isCash, isFalse);
      expect(paymentSystemAccount.toJson()['isPaymentSystem'], isTrue);

      final legacyPayPal = AccountModel.fromJson({
        'name': 'Klarna EUR',
        'currency': 'EUR',
      });
      expect(legacyPayPal.isPaymentSystem, isTrue);
      expect(legacyPayPal.isCard, isFalse);
    });

    test('BudgetRepository getCreditPaidAmount calculates paid sum across transactions', () async {
      final tempDir = await Directory.systemTemp.createTemp('lyhvar_credit_test_');
      try {
        final repo = BudgetRepository(budgetDir: tempDir);

        final budget1 = MonthlyBudget(
          monthId: '2026-09',
          title: 'Вересень 2026',
          openingBalances: {'DB Euro': 1000.0},
          transfers: [],
          transactions: [
            TransactionItem(
              date: '2026-09-10',
              category: 'Виплата за MacBook Pro',
              subcategory: 'MacBook Pro',
              account: 'DB Euro',
              amount: -100.0,
            ),
          ],
        );
        await repo.saveMonth(budget1);

        final budget2 = MonthlyBudget(
          monthId: '2026-10',
          title: 'Жовтень 2026',
          openingBalances: {'DB Euro': 900.0},
          transfers: [],
          transactions: [
            TransactionItem(
              date: '2026-10-10',
              category: 'Виплата за MacBook Pro',
              subcategory: 'MacBook Pro',
              account: 'DB Euro',
              amount: -100.0,
            ),
            TransactionItem(
              date: '2026-10-15',
              category: 'Харчові продукти',
              subcategory: 'Супермаркет',
              account: 'DB Euro',
              amount: -50.0,
            ),
          ],
        );
        await repo.saveMonth(budget2);

        final paid = await repo.getCreditPaidAmount('MacBook Pro');
        expect(paid, 200.0);

        // Ensure credit auto-categories are not registered in categories.json
        await repo.addTransaction(
          monthId: '2026-10',
          transaction: TransactionItem(
            date: '2026-10-20',
            category: 'Виплата за MacBook Pro',
            subcategory: 'MacBook Pro',
            account: 'DB Euro',
            amount: -100.0,
          ),
          autoRegisterCategory: true,
        );

        final categories = await repo.loadCategories();
        expect(categories.any((c) => c.name.contains('Виплата за MacBook Pro')), isFalse);

        // Ensure createEmptyMonth excludes credit accounts and archived accounts from openingBalances
        final emptyMonth = await repo.createEmptyMonth('2026-11');
        expect(emptyMonth.openingBalances.containsKey('MacBook Pro'), isFalse);
        expect(emptyMonth.openingBalances.containsKey('DB Euro'), isTrue);
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('BudgetRepository.getCreditFirstPaymentMonths identifies earliest month for each credit', () async {
      final tempDir = await Directory.systemTemp.createTemp('credit_first_test_');
      try {
        final accounts = [
          AccountModel(name: 'Main Bank', currency: 'EUR'),
          AccountModel(name: 'RTX 3060', currency: 'EUR', isCredit: true, totalCreditAmount: 345.57),
          AccountModel(name: 'Huion 24', currency: 'EUR', isCredit: true, totalCreditAmount: 506.66),
        ];
        final repo = BudgetRepository(budgetDir: tempDir);
        await repo.saveAccounts(accounts);

        // Month 2026-04 with Huion 24 payment
        final month202604 = MonthlyBudget(
          monthId: '2026-04',
          title: 'Квітень 2026',
          openingBalances: {'Main Bank': 2000.0},
          transfers: [],
          transactions: [
            TransactionItem(
              date: '2026-04-02',
              category: 'Виплата за',
              subcategory: 'Huion 24',
              account: 'Main Bank',
              amount: -84.51,
            ),
          ],
        );
        await repo.saveMonth(month202604);

        // Month 2026-08 with RTX 3060 payment
        final month202608 = MonthlyBudget(
          monthId: '2026-08',
          title: 'Серпень 2026',
          openingBalances: {'Main Bank': 1500.0},
          transfers: [],
          transactions: [
            TransactionItem(
              date: '2026-08-07',
              category: 'Виплата за RTX 3060',
              subcategory: 'RTX 3060',
              account: 'Main Bank',
              amount: -29.73,
            ),
          ],
        );
        await repo.saveMonth(month202608);

        final firstMonths = await repo.getCreditFirstPaymentMonths();
        final lastMonths = await repo.getCreditLastPaymentMonths();

        expect(firstMonths['Huion 24'], equals('2026-04'));
        expect(firstMonths['RTX 3060'], equals('2026-08'));
        expect(lastMonths['Huion 24'], equals('2026-04'));
        expect(lastMonths['RTX 3060'], equals('2026-08'));
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });

  group('Credit Accounts - Widget Tests', () {
    testWidgets('Credit account is excluded from VFD total and shows remaining debt on card', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final debitAcc = const AccountModel(name: 'DB Euro', currency: 'EUR');
      final creditAcc = const AccountModel(
        name: 'iPhone 16',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 1000.0,
        monthlyPayment: 100.0,
      );

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Euro': 5000.0},
        transfers: [],
        transactions: [
          TransactionItem(
            date: '2026-10-05',
            category: 'Виплата за iPhone 16',
            subcategory: 'iPhone 16',
            account: 'DB Euro',
            amount: -100.0,
          ),
        ],
      );

      final repo = MockCreditBudgetRepository(
        budget: budget,
        accounts: [debitAcc, creditAcc],
      );

      await tester.pumpWidget(LyhvarApp(repository: repo));
      await tester.pumpAndSettle();

      // Tap VFD display to toggle to total EUR money across accounts
      await tester.tap(find.byKey(const ValueKey('persistent_vfd_card_touch_area')));
      await tester.pumpAndSettle();

      // Debit balance is 5000 - 100 = 4900.00 EUR
      // Total liquid balance on VFD must be 4900.00 EUR and NOT include or subtract credit account
      final vfd = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
      expect(vfd.value, equals(4900.0));

      // Verify Credit Account Card shows remaining debt:
      // totalCredit (1000) - monthPaid (100) = 900.00 EUR
      expect(find.text('900.00 €'), findsOneWidget);
      expect(find.text('iPhone 16'), findsOneWidget);
    });

    testWidgets('Selecting credit account sets category, monthly payment, source account and auto-archives on payoff', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final debitAcc = const AccountModel(name: 'DB Euro', currency: 'EUR');
      final creditAcc = const AccountModel(
        name: 'MacBook Air',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 100.0,
        monthlyPayment: 100.0,
      );

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Euro': 3000.0},
        transfers: [],
        transactions: [],
      );

      final repo = MockCreditBudgetRepository(
        budget: budget,
        accounts: [debitAcc, creditAcc],
      );

      await tester.pumpWidget(LyhvarApp(repository: repo));
      await tester.pumpAndSettle();

      // Click "Додати витрату" button by tooltip
      final addExpenseBtn = find.byTooltip('Додати витрату');
      expect(addExpenseBtn, findsOneWidget);
      await tester.tap(addExpenseBtn);
      await tester.pumpAndSettle();

      // Open Account picker
      await tester.tap(find.text('DB Euro'));
      await tester.pumpAndSettle();

      // Select 'MacBook Air'
      final creditTile = find.widgetWithText(InkWell, 'MacBook Air');
      expect(creditTile, findsWidgets);
      await tester.tap(creditTile.last);
      await tester.pumpAndSettle();

      // Check that monthlyPayment (100.00) is pre-filled on VFD
      final vfdAfterSelect = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
      expect(vfdAfterSelect.value, equals('100.00'));

      // Check that source account is displayed and defaults to 'DB Euro'
      expect(find.text('DB Euro'), findsWidgets);

      // Submit transaction
      final saveBtn = find.widgetWithText(ElevatedButton, 'Записати витрату');
      expect(saveBtn, findsOneWidget);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Verify that transaction was added to DB Euro
      expect(repo.lastAddedTransaction, isNotNull);
      expect(repo.lastAddedTransaction!.account, 'DB Euro');
      expect(repo.lastAddedTransaction!.category, 'Виплата за');
      expect(repo.lastAddedTransaction!.subcategory, 'MacBook Air');
      expect(repo.lastAddedTransaction!.amount, -100.0);

      // Verify that credit account was auto-archived (paid 200 initial + 100 tx = 300 >= totalCredit)
      expect(repo.lastSavedAccounts, isNotNull);
      final savedCreditAcc = repo.lastSavedAccounts!.firstWhere((a) => a.name == 'MacBook Air');
      expect(savedCreditAcc.isArchived, isTrue);

      // Verify congratulatory SnackBar
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('Tapping help icon in Add Account dialog opens account types explanation modal', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = MockCreditBudgetRepository(
        budget: MonthlyBudget(
          monthId: '2026-10',
          title: 'Жовтень 2026',
          openingBalances: {},
          transactions: [],
          transfers: [],
        ),
        accounts: [
          AccountModel(name: 'Main Bank', currency: 'EUR', color: '#38BDF8'),
        ],
      );

      await tester.pumpWidget(LyhvarApp(repository: repo));
      await tester.pump();
      await tester.pump();

      // Open drawer -> Accounts
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.account_balance_outlined));
      await tester.pumpAndSettle();

      // Tap "Додати рахунок"
      await tester.tap(find.text('Додати рахунок'));
      await tester.pumpAndSettle();

      // Verify help icon is present in the dialog title
      final helpIconBtn = find.widgetWithIcon(IconButton, Icons.help_outline);
      expect(helpIconBtn, findsOneWidget);

      // Tap help icon
      await tester.tap(helpIconBtn);
      await tester.pumpAndSettle();

      // Verify explanation modal is displayed
      expect(find.text('Типи рахунків'), findsOneWidget);
      expect(find.textContaining('Звичайні рахунки'), findsOneWidget);
      expect(find.textContaining('Кредитні рахунки'), findsOneWidget);
      expect(find.text('Банк'), findsWidgets);
      expect(find.text('Готівка'), findsWidgets);
      expect(find.text('Платіжна система'), findsWidgets);

      // Tap "Зрозуміло" button
      final gotItBtn = find.widgetWithText(ElevatedButton, 'Зрозуміло');
      expect(gotItBtn, findsOneWidget);
      await tester.tap(gotItBtn);
      await tester.pumpAndSettle();

      // Verify explanation modal closed, add account dialog remains open
      expect(find.text('Типи рахунків'), findsNothing);
      expect(find.text('Новий рахунок'), findsOneWidget);
    });

    testWidgets('Credit payment transaction in feed shows credit account icon and amber color for icon and amount', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final debitAcc = const AccountModel(name: 'DB Euro', currency: 'EUR');
      final creditAcc = const AccountModel(
        name: 'MacBook Air',
        currency: 'EUR',
        icon: 'device-laptop',
        isCredit: true,
        totalCreditAmount: 1000.0,
      );

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Euro': 3000.0},
        transfers: [],
        transactions: [
          TransactionItem(
            date: '2026-10-27',
            category: 'Виплата за MacBook Air',
            subcategory: 'MacBook Air',
            account: 'DB Euro',
            amount: -150.0,
          ),
        ],
      );

      final repo = MockCreditBudgetRepository(
        budget: budget,
        accounts: [debitAcc, creditAcc],
      );

      await tester.pumpWidget(LyhvarApp(repository: repo));
      await tester.pumpAndSettle();

      // Verify the transaction card displays with credit account icon 'device-laptop'
      final appIconFinder = find.descendant(
        of: find.byType(ListTile),
        matching: find.byWidgetPredicate((w) => w is AppIcon && w.iconId == 'device-laptop'),
      );
      expect(appIconFinder, findsOneWidget);
      final appIcon = tester.widget<AppIcon>(appIconFinder);
      expect(appIcon.color, equals(const Color(0xFFF59E0B)));

      // Verify the amount text is colored amber
      final amountTextFinder = find.text('-150.00 €');
      expect(amountTextFinder, findsOneWidget);
      final amountText = tester.widget<Text>(amountTextFinder);
      expect(amountText.style?.color, equals(const Color(0xFFF59E0B)));
    });

    testWidgets('Archiving and unarchiving accounts via top-right archive window', (WidgetTester tester) async {
      final debitAcc = AccountModel(name: 'DB Euro', currency: 'EUR', isCredit: false);
      final creditAcc = AccountModel(
        name: 'MacBook M3',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 1800.0,
        monthlyPayment: 150.0,
      );

      final repo = MockCreditBudgetRepository(
        budget: MonthlyBudget(
          monthId: '2026-10',
          title: 'Жовтень 2026',
          openingBalances: {'DB Euro': 3000.0},
          transfers: [],
          transactions: [],
        ),
        accounts: [debitAcc, creditAcc],
      );

      await tester.pumpWidget(LyhvarApp(repository: repo));
      await tester.pumpAndSettle();

      // Open Accounts screen via Drawer
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.account_balance_outlined));
      await tester.pumpAndSettle();

      // Bank account is displayed on the bank tab
      expect(find.text('DB Euro'), findsOneWidget);

      // Switch to Credit tab to verify credit account
      await tester.tap(find.byKey(const ValueKey('filter_credit')));
      await tester.pumpAndSettle();
      expect(find.text('MacBook M3'), findsOneWidget);

      // Verify no top-right archive icon in AppBar
      expect(find.byIcon(Icons.inventory_2_outlined), findsNothing);

      // Initially no 'АРХІВ' divider
      expect(find.text('АРХІВ'), findsNothing);

      // Archive 'MacBook M3' on Credit tab
      final archiveButtons = find.byIcon(Icons.archive_outlined);
      expect(archiveButtons, findsOneWidget);
      await tester.tap(archiveButtons.first);
      await tester.pumpAndSettle();

      // Confirm dialog appears
      expect(find.text('Архівувати рахунок?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Архівувати'));
      await tester.pumpAndSettle();

      // 'АРХІВ' divider is now visible!
      expect(find.text('АРХІВ'), findsOneWidget);

      // MacBook M3 is displayed under 'АРХІВ' with unarchive button
      expect(find.text('MacBook M3'), findsOneWidget);
      final unarchiveButton = find.byIcon(Icons.unarchive_outlined);
      expect(unarchiveButton, findsOneWidget);

      // Unarchive 'MacBook M3'
      await tester.tap(unarchiveButton);
      await tester.pumpAndSettle();

      // Confirm unarchive dialog
      expect(find.text('Розархівувати рахунок?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Розархівувати'));
      await tester.pumpAndSettle();

      // 'АРХІВ' divider disappears!
      expect(find.text('АРХІВ'), findsNothing);

      // MacBook M3 is restored to active credit accounts
      expect(find.text('MacBook M3'), findsOneWidget);
      expect(find.byIcon(Icons.archive_outlined), findsOneWidget);

      // Switch back to Bank tab to verify DB Euro
      await tester.tap(find.byKey(const ValueKey('filter_bank')));
      await tester.pumpAndSettle();
      expect(find.text('DB Euro'), findsOneWidget);
    });

    testWidgets('Editing credit account total credit amount updates it correctly', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final creditAcc = const AccountModel(
        name: 'Huion Tablet',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 506.66,
        monthlyPayment: 84.44,
      );

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {},
        transfers: [],
        transactions: [],
        taxAllowances: [],
      );

      final repo = MockCreditBudgetRepository(
        budget: budget,
        accounts: [creditAcc],
      );

      await tester.pumpWidget(MaterialApp(
        home: AccountsScreen(
          repository: repo,
          currentMonthId: '2026-10',
        ),
      ));
      await tester.pumpAndSettle();

      // Open edit dialog for Huion Tablet
      final editButton = find.byIcon(Icons.edit_outlined);
      expect(editButton, findsOneWidget);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      // Find the totalCreditFormField which is initialized with '506.66'
      final totalCreditField = find.widgetWithText(TextFormField, '506.66');
      expect(totalCreditField, findsOneWidget);

      // Update the text
      await tester.enterText(totalCreditField, '600.00');
      await tester.pumpAndSettle();

      // Save changes
      final saveButton = find.widgetWithText(ElevatedButton, 'Зберегти');
      expect(saveButton, findsOneWidget);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      // Verify that the saved account now has totalCreditAmount == 600.0
      expect(repo.lastSavedAccounts, isNotNull);
      final savedCreditAcc = repo.lastSavedAccounts!.firstWhere((a) => a.name == 'Huion Tablet');
      expect(savedCreditAcc.totalCreditAmount, 600.0);
    });

    testWidgets('Tapping credit account card on Home screen displays all-time operations across months and top credit summary banner', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final creditAcc = AccountModel(
        name: 'Huion Tablet',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 600.0,
        monthlyPayment: 50.0,
      );
      final bankAcc = const AccountModel(
        name: 'DB Euro',
        currency: 'EUR',
      );

      final budgetOct = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Euro': 1000.0},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-10-15',
            category: 'Виплата за',
            subcategory: 'Huion Tablet',
            account: 'DB Euro',
            amount: -150.0,
            currency: 'EUR',
          ),
        ],
        taxAllowances: [],
      );

      final budgetSep = MonthlyBudget(
        monthId: '2026-09',
        title: 'Вересень 2026',
        openingBalances: {'DB Euro': 1150.0},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-09-10',
            category: 'Виплата за',
            subcategory: 'Huion Tablet',
            account: 'DB Euro',
            amount: -200.0,
            currency: 'EUR',
          ),
        ],
        taxAllowances: [],
      );

      final repo = MockCreditBudgetRepository(
        budget: budgetOct,
        monthsData: {
          '2026-10': budgetOct,
          '2026-09': budgetSep,
        },
        accounts: [bankAcc, creditAcc],
      );

      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Find the credit account card for 'Huion Tablet' and tap it
      final huionCardFinder = find.text('Huion Tablet');
      expect(huionCardFinder, findsWidgets);
      await tester.tap(huionCardFinder.first);
      await tester.pumpAndSettle();

      // Verify that the screen transitioned to fullTransactions
      expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);

      // Verify AppBar displays 'За весь період'
      expect(find.textContaining('За весь період'), findsOneWidget);

      // Verify top credit summary banner is displayed with the exact amounts:
      // Total credit: 600.00 €
      // Total paid: 200 (Sep) + 150 (Oct) = 350.00 €
      // Remaining debt: 600 - 350 = 250.00 €
      expect(find.text('600.00 €'), findsOneWidget);
      expect(find.text('350.00 €'), findsOneWidget);
      expect(find.text('250.00 €'), findsOneWidget);

      // Verify both transactions from different months are listed!
      expect(find.text('-150.00 €'), findsOneWidget);
      expect(find.text('-200.00 €'), findsOneWidget);
    });

    testWidgets('Tapping credit card on earlier month and returning to Home keeps earlier month debt on card', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final creditAcc = AccountModel(
        name: 'Huion Tablet',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 600.0,
        monthlyPayment: 100.0,
      );
      final bankAcc = const AccountModel(
        name: 'DB Euro',
        currency: 'EUR',
      );

      final budgetSep = MonthlyBudget(
        monthId: '2026-09',
        title: 'Вересень 2026',
        openingBalances: {'DB Euro': 2000.0},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-09-10',
            category: 'Виплата за',
            subcategory: 'Huion Tablet',
            account: 'DB Euro',
            amount: -100.0,
            currency: 'EUR',
          ),
        ],
        taxAllowances: [],
      );

      final budgetOct = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Euro': 1900.0},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-10-15',
            category: 'Виплата за',
            subcategory: 'Huion Tablet',
            account: 'DB Euro',
            amount: -100.0,
            currency: 'EUR',
          ),
        ],
        taxAllowances: [],
      );

      final repo = MockCreditBudgetRepository(
        budget: budgetSep,
        monthsData: {
          '2026-09': budgetSep,
          '2026-10': budgetOct,
        },
        accounts: [bankAcc, creditAcc],
      );

      // Start on earlier month 2026-09
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2026-09',
        ),
      ));
      await tester.pumpAndSettle();

      // In 2026-09, only 100 EUR was paid, so remaining debt is 600 - 100 = 500.00 €
      expect(find.text('500.00 €'), findsOneWidget);

      // Tap card to open full feed
      final huionCardFinder = find.text('Huion Tablet');
      expect(huionCardFinder, findsWidgets);
      await tester.tap(huionCardFinder.first);
      await tester.pumpAndSettle();

      // In full feed, summary banner shows all-time paid: 200 EUR, remaining: 400.00 €
      expect(find.text('400.00 €'), findsOneWidget);

      // Press back button to return to Home
      final backBtn = find.byKey(const ValueKey('full_transactions_back_button'));
      expect(backBtn, findsOneWidget);
      await tester.tap(backBtn);
      await tester.pumpAndSettle();

      // On Home screen (still in 2026-09), debt on card MUST STILL BE 500.00 €, NOT 400.00 €!
      expect(find.text('500.00 €'), findsOneWidget);
      expect(find.text('400.00 €'), findsNothing);
    });

    testWidgets('Archived credit account is never displayed on Home dashboard even if in closing balances', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final budgetNov = MonthlyBudget(
        monthId: '2026-11',
        title: 'Листопад 2026',
        openingBalances: {
          'DB Euro': 1000.0,
          'Huion 24': 0.0, // Errant entry in opening_balances
        },
        transactions: [],
        transfers: [],
      );

      final repo = MockCreditBudgetRepository(
        budget: budgetNov,
        monthsData: {
          '2026-11': budgetNov,
        },
        accounts: [
          const AccountModel(name: 'DB Euro', currency: 'EUR'),
          const AccountModel(
            name: 'Huion 24',
            currency: 'EUR',
            isCredit: true,
            isArchived: true,
            totalCreditAmount: 506.66,
            monthlyPayment: 84.51,
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2026-11',
        ),
      ));
      await tester.pumpAndSettle();

      // DB Euro must be visible on Home dashboard
      expect(find.text('DB Euro'), findsWidgets);

      // Huion 24 is archived and MUST NEVER appear as a card on the Home dashboard
      expect(find.text('Huion 24'), findsNothing);
    });

    testWidgets('Credit account is hidden on Home screen in months prior to first payment', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bankAcc = const AccountModel(name: 'DB Euro', currency: 'EUR');
      final creditAcc = const AccountModel(
        name: 'RTX 3060',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 345.57,
        monthlyPayment: 29.73,
      );

      final budgetJul = MonthlyBudget(
        monthId: '2026-07',
        title: 'Липень 2026',
        openingBalances: {'DB Euro': 2000.0},
        transactions: [],
        transfers: [],
      );

      final budgetAug = MonthlyBudget(
        monthId: '2026-08',
        title: 'Серпень 2026',
        openingBalances: {'DB Euro': 1970.27},
        transactions: [
          TransactionItem(
            date: '2026-08-07',
            category: 'Виплата за',
            subcategory: 'RTX 3060',
            account: 'DB Euro',
            amount: -29.73,
          ),
        ],
        transfers: [],
      );

      final repo = MockCreditBudgetRepository(
        budget: budgetJul,
        monthsData: {
          '2026-07': budgetJul,
          '2026-08': budgetAug,
        },
        accounts: [bankAcc, creditAcc],
      );

      // 1. In 2026-07 (prior to first payment month 2026-08), RTX 3060 must NOT appear on Home
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2026-07',
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('DB Euro'), findsWidgets);
      expect(find.text('RTX 3060'), findsNothing);

      // 2. Navigate forward to 2026-08 (month of first payment), RTX 3060 MUST become visible
      await tester.tap(find.byTooltip('Наступний місяць'));
      await tester.pumpAndSettle();

      expect(find.text('DB Euro'), findsWidgets);
      expect(find.text('RTX 3060'), findsWidgets);

      // 3. Navigate back to 2026-07, RTX 3060 MUST disappear again
      await tester.tap(find.byTooltip('Попередній місяць'));
      await tester.pumpAndSettle();

      expect(find.text('DB Euro'), findsWidgets);
      expect(find.text('RTX 3060'), findsNothing);
    });

    testWidgets('Archived credit account Huion 24 displays in active payment months (2026-04 to 2026-09) and is hidden before and after', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bankAcc = const AccountModel(name: 'DB Euro', currency: 'EUR');
      final huionAcc = const AccountModel(
        name: 'Huion 24',
        currency: 'EUR',
        isCredit: true,
        isArchived: true, // It is archived because it was paid off in 2026-09
        totalCreditAmount: 506.66,
        monthlyPayment: 84.51,
      );

      final budgetMar = MonthlyBudget(
        monthId: '2026-03',
        title: 'Березень 2026',
        openingBalances: {'DB Euro': 3000.0},
        transactions: [],
        transfers: [],
      );

      final budgetApr = MonthlyBudget(
        monthId: '2026-04',
        title: 'Квітень 2026',
        openingBalances: {'DB Euro': 2915.49},
        transactions: [
          TransactionItem(
            date: '2026-04-02',
            category: 'Виплата за',
            subcategory: 'Huion 24',
            account: 'DB Euro',
            amount: -84.51,
          ),
        ],
        transfers: [],
      );

      final budgetSep = MonthlyBudget(
        monthId: '2026-09',
        title: 'Вересень 2026',
        openingBalances: {'DB Euro': 2500.0},
        transactions: [
          TransactionItem(
            date: '2026-09-01',
            category: 'Виплата за',
            subcategory: 'Huion 24',
            account: 'DB Euro',
            amount: -84.51,
          ),
        ],
        transfers: [],
      );

      final budgetOct = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Euro': 2400.0},
        transactions: [],
        transfers: [],
      );

      final repo = MockCreditBudgetRepository(
        budget: budgetMar,
        monthsData: {
          '2026-03': budgetMar,
          '2026-04': budgetApr,
          '2026-09': budgetSep,
          '2026-10': budgetOct,
        },
        accounts: [bankAcc, huionAcc],
      );

      // 1. In 2026-03 (before first payment in 2026-04): Huion 24 must NOT appear on Home
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          key: const ValueKey('home_2026_03'),
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2026-03',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('DB Euro'), findsWidgets);
      expect(find.text('Huion 24'), findsNothing);

      // 2. In 2026-04 (first month of payment): Huion 24 MUST appear on Home!
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          key: const ValueKey('home_2026_04'),
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2026-04',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('DB Euro'), findsWidgets);
      expect(find.text('Huion 24'), findsWidgets);

      // 3. In 2026-09 (last month of payment): Huion 24 MUST appear on Home!
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          key: const ValueKey('home_2026_09'),
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2026-09',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('DB Euro'), findsWidgets);
      expect(find.text('Huion 24'), findsWidgets);

      // 4. In 2026-10 (after payoff, archived): Huion 24 must NOT appear on Home!
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          key: const ValueKey('home_2026_10'),
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2026-10',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('DB Euro'), findsWidgets);
      expect(find.text('Huion 24'), findsNothing);
    });

    test('AccountModel creditStartDate serialization and creditStartMonth getter', () {
      final acc = AccountModel(
        name: 'Mac Mini M4Pro',
        currency: 'EUR',
        isCredit: true,
        totalCreditAmount: 3000.0,
        creditStartDate: '2025-08-15',
      );
      expect(acc.creditStartDate, '2025-08-15');
      expect(acc.creditStartMonth, '2025-08');

      final json = acc.toJson();
      expect(json['creditStartDate'], '2025-08-15');

      final parsed = AccountModel.fromJson(json);
      expect(parsed.creditStartDate, '2025-08-15');
      expect(parsed.creditStartMonth, '2025-08');

      final copied = acc.copyWith(creditStartDate: '2025-09-01');
      expect(copied.creditStartDate, '2025-09-01');
      expect(copied.creditStartMonth, '2025-09');
    });

    testWidgets('Credit account with creditStartDate appears in start month before first payment', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final creditAccount = AccountModel(
        name: 'Mac Mini M4Pro',
        currency: 'EUR',
        color: '#F59E0B',
        isCredit: true,
        totalCreditAmount: 3000.0,
        monthlyPayment: 250.0,
        creditStartDate: '2025-08-10',
      );

      final accounts = [
        AccountModel(name: 'Main Card', currency: 'EUR', isCredit: false),
        creditAccount,
      ];

      // 2025-07: Prior to credit start date (no transactions)
      final b2025_07 = MonthlyBudget(
        monthId: '2025-07',
        title: 'Липень 2025',
        transactions: [],
        transfers: [],
        openingBalances: {'Main Card': 5000.0},
      );

      // 2025-08: Inception month (no payments yet!)
      final b2025_08 = MonthlyBudget(
        monthId: '2025-08',
        title: 'Серпень 2025',
        transactions: [],
        transfers: [],
        openingBalances: {'Main Card': 5000.0},
      );

      // 2025-09: First repayment month
      final b2025_09 = MonthlyBudget(
        monthId: '2025-09',
        title: 'Вересень 2025',
        transactions: [
          TransactionItem(
            id: 'tx_pay_1',
            date: '2025-09-05',
            category: 'Виплата за',
            subcategory: 'Mac Mini M4Pro',
            amount: -250.0,
            account: 'Main Card',
          ),
        ],
        transfers: [],
        openingBalances: {'Main Card': 4750.0},
      );

      final repo = MockCreditBudgetRepository(
        budget: b2025_08,
        accounts: accounts,
        monthsData: {
          '2025-07': b2025_07,
          '2025-08': b2025_08,
          '2025-09': b2025_09,
        },
      );

      // 1. In 2025-07: Credit account MUST NOT appear
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          key: const ValueKey('home_2025_07'),
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2025-07',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Main Card'), findsWidgets);
      expect(find.text('Mac Mini M4Pro'), findsNothing);

      // 2. In 2025-08 (start date month, 0 payments made): MUST appear with full debt 3000.00
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          key: const ValueKey('home_2025_08'),
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2025-08',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Main Card'), findsWidgets);
      expect(find.text('Mac Mini M4Pro'), findsWidgets);
      expect(find.text('3000.00 €'), findsWidgets);

      // 3. In 2025-09 (after first payment of 250): remaining debt is 2750.00
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          key: const ValueKey('home_2025_09'),
          repository: repo,
          initialShellMode: AppShellMode.home,
          initialMonthId: '2025-09',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Main Card'), findsWidgets);
      expect(find.text('Mac Mini M4Pro'), findsWidgets);
      expect(find.text('2750.00 €'), findsWidgets);
    });
  });
}


