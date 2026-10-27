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

class MockCreditBudgetRepository implements IBudgetRepository {
  MonthlyBudget budget;
  List<AccountModel> accounts;
  List<CategoryModel> categories;
  TransactionItem? lastAddedTransaction;
  List<AccountModel>? lastSavedAccounts;

  MockCreditBudgetRepository({
    required this.budget,
    required this.accounts,
    List<CategoryModel>? categories,
  }) : categories = categories ?? [];

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => List.from(accounts);

  @override
  Future<List<CategoryModel>> loadCategories() async => List.from(categories);

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => budget;

  @override
  Future<double> getCreditPaidAmount(String creditAccountName) async {
    double total = 0.0;
    for (final tx in budget.transactions) {
      final sub = tx.subcategory.trim().toLowerCase();
      final cat = tx.category.trim().toLowerCase();
      final target = creditAccountName.trim().toLowerCase();
      if (sub == target || cat == 'виплата за $target' || cat == 'payment for $target') {
        total += tx.amount.abs();
      }
    }
    return total;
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
        initialPaidAmount: 400.0,
        isArchived: false,
      );

      final json = account.toJson();
      expect(json['name'], 'MacBook Pro M3');
      expect(json['isCredit'], true);
      expect(json['totalCreditAmount'], 2400.0);
      expect(json['monthlyPayment'], 100.0);
      expect(json['initialPaidAmount'], 400.0);
      expect(json.containsKey('isArchived'), isFalse);

      final deserialized = AccountModel.fromJson(json);
      expect(deserialized.name, account.name);
      expect(deserialized.isCredit, true);
      expect(deserialized.totalCreditAmount, 2400.0);
      expect(deserialized.monthlyPayment, 100.0);
      expect(deserialized.initialPaidAmount, 400.0);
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
        totalCreditAmount: 1200.0,
        monthlyPayment: 100.0,
        initialPaidAmount: 200.0,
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
      // totalCredit (1200) - initialPaid (200) - monthPaid (100) = 900.00 EUR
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
        totalCreditAmount: 300.0,
        monthlyPayment: 100.0,
        initialPaidAmount: 200.0, // Remaining: 100.0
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

      // Check that category is set to 'Виплата за MacBook Air'
      expect(find.text('Виплата за MacBook Air'), findsOneWidget);

      // Check that source account is displayed and defaults to 'DB Euro'
      expect(find.text('Списати з рахунку'), findsOneWidget);

      // Submit transaction
      final saveBtn = find.widgetWithText(ElevatedButton, 'Записати витрату');
      expect(saveBtn, findsOneWidget);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Verify that transaction was added to DB Euro
      expect(repo.lastAddedTransaction, isNotNull);
      expect(repo.lastAddedTransaction!.account, 'DB Euro');
      expect(repo.lastAddedTransaction!.category, 'Виплата за MacBook Air');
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

      // Both active accounts should be displayed
      expect(find.text('DB Euro'), findsOneWidget);
      expect(find.text('MacBook M3'), findsOneWidget);

      // Tap top-right archive icon
      expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();

      // Verify empty archive state
      expect(find.text('Архівні рахунки'), findsOneWidget);
      expect(find.text('Немає архівних рахунків'), findsOneWidget);

      // Close archive dialog
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Archive 'MacBook M3' (second card)
      final archiveButtons = find.byIcon(Icons.archive_outlined);
      expect(archiveButtons, findsNWidgets(2));
      await tester.tap(archiveButtons.at(1));
      await tester.pumpAndSettle();

      // Confirm dialog appears
      expect(find.text('Архівувати рахунок?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Архівувати'));
      await tester.pumpAndSettle();

      // MacBook M3 is now removed from active accounts list
      expect(find.text('DB Euro'), findsOneWidget);
      expect(find.text('MacBook M3'), findsNothing);

      // Open archive dialog again
      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();

      // MacBook M3 is in the archive dialog
      expect(find.text('Архівні рахунки'), findsOneWidget);
      expect(find.text('MacBook M3'), findsOneWidget);

      // Unarchive 'MacBook M3'
      final unarchiveButton = find.byIcon(Icons.unarchive_outlined);
      expect(unarchiveButton, findsOneWidget);
      await tester.tap(unarchiveButton);
      await tester.pumpAndSettle();

      // Confirm unarchive dialog
      expect(find.text('Розархівувати рахунок?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Розархівувати'));
      await tester.pumpAndSettle();

      // Archive is now empty again
      expect(find.text('Немає архівних рахунків'), findsOneWidget);

      // Close dialog
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // MacBook M3 is restored to active accounts
      expect(find.text('DB Euro'), findsOneWidget);
      expect(find.text('MacBook M3'), findsOneWidget);
    });
  });
}


