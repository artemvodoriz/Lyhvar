import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/widgets/transaction_input_panel.dart';
import 'package:lyhvar/widgets/transfer_input_panel.dart';

class _MockAccountTapRepository implements IBudgetRepository {
  final MonthlyBudget budget;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;

  _MockAccountTapRepository({
    required this.budget,
    required this.accounts,
    required this.categories,
  });

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => accounts;

  @override
  Future<List<CategoryModel>> loadCategories() async => categories;

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async => budget;

  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async => 0.0;

  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async {
    final Map<String, String> res = {};
    for (final a in accounts.where((a) => a.isCredit)) {
      if (a.creditStartDate != null) {
        res[a.name] = a.creditStartDate!;
      }
    }
    return res;
  }

  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async => {};

  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Tapping account card on HomeScreen preselects that account for Add, Subtract, and Transfer', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mainBank = const AccountModel(name: 'Main Bank', currency: 'EUR');
    final secondaryCash = const AccountModel(name: 'Secondary Cash', currency: 'EUR');
    final foodCat = CategoryModel(name: 'Food', color: '#EF4444');

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'Main Bank': 1000.0, 'Secondary Cash': 250.0},
      transfers: [],
      transactions: [
        const TransactionItem(
          date: '2026-10-01',
          category: 'Food',
          subcategory: '',
          note: '',
          account: 'Secondary Cash',
          amount: -25.0,
          currency: 'EUR',
        ),
      ],
      taxAllowances: [],
    );

    final repo = _MockAccountTapRepository(
      budget: budget,
      accounts: [mainBank, secondaryCash],
      categories: [foodCat],
    );

    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        repository: repo,
        initialShellMode: AppShellMode.home,
      ),
    ));
    await tester.pumpAndSettle();

    // 1. Initial Home: tap Expense without opening account -> should default to Main Bank
    final expenseBtn = find.byTooltip('Додати витрату');
    expect(expenseBtn, findsOneWidget);
    await tester.tap(expenseBtn);
    await tester.pumpAndSettle();

    final inputPanelInitial = tester.widget<TransactionInputPanel>(find.byType(TransactionInputPanel));
    expect(inputPanelInitial.selectedAccount, 'Main Bank');

    // Cancel back to Home
    final backBtn = find.byIcon(Icons.arrow_back);
    expect(backBtn, findsOneWidget);
    await tester.tap(backBtn);
    await tester.pumpAndSettle();

    // 2. Tap on 'Secondary Cash' card on Home screen
    final secondaryCardFinder = find.text('Secondary Cash');
    expect(secondaryCardFinder, findsWidgets);
    await tester.tap(secondaryCardFinder.first);
    await tester.pumpAndSettle();

    // Verify we are now in fullTransactions view for 'Secondary Cash'
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);

    // 3. Test "відняти" (Expense) with account opened
    await tester.tap(find.byTooltip('Додати витрату'));
    await tester.pumpAndSettle();

    final expenseInputPanel = tester.widget<TransactionInputPanel>(find.byType(TransactionInputPanel));
    expect(expenseInputPanel.selectedAccount, 'Secondary Cash',
        reason: 'Opened account must be preselected instead of main account for Expense');

    // Return back to fullTransactions
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);

    // 4. Test "додати" (Income) with account opened
    final incomeBtn = find.byTooltip('Додати прибуток');
    expect(incomeBtn, findsOneWidget);
    await tester.tap(incomeBtn);
    await tester.pumpAndSettle();

    final incomeInputPanel = tester.widget<TransactionInputPanel>(find.byType(TransactionInputPanel));
    expect(incomeInputPanel.selectedAccount, 'Secondary Cash',
        reason: 'Opened account must be preselected instead of main account for Income');

    // Return back to fullTransactions
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);

    // 5. Test "перекинути" (Transfer) with account opened
    final transferBtn = find.byTooltip('Додати трансфер');
    expect(transferBtn, findsOneWidget);
    await tester.tap(transferBtn);
    await tester.pumpAndSettle();

    final transferInputPanel = tester.widget<TransferInputPanel>(find.byType(TransferInputPanel));
    expect(transferInputPanel.fromAccount, 'Secondary Cash',
        reason: 'Opened account must be preselected as fromAccount instead of empty for Transfer');

    // Return back to fullTransactions
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);

    // 6. Return back to Home screen and verify filter resets
    final fullFeedBackBtn = find.byKey(const ValueKey('full_transactions_back_button'));
    expect(fullFeedBackBtn, findsOneWidget);
    await tester.tap(fullFeedBackBtn);
    await tester.pumpAndSettle();

    // We are back on main dashboard
    expect(find.byKey(const ValueKey('accounts_summary_section')), findsOneWidget);
  });

  testWidgets('Tapping credit account card on HomeScreen sets credit repayment defaults for Expense', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mainBank = const AccountModel(name: 'Main Bank', currency: 'EUR');
    final creditAcc = AccountModel(
      name: 'Credit Card',
      currency: 'EUR',
      isCredit: true,
      creditStartDate: '2026-10',
      totalCreditAmount: 1000.0,
      monthlyPayment: 75.0,
    );
    final foodCat = CategoryModel(name: 'Food', color: '#EF4444');

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'Main Bank': 1000.0},
      transfers: [],
      transactions: [],
      taxAllowances: [],
    );

    final repo = _MockAccountTapRepository(
      budget: budget,
      accounts: [mainBank, creditAcc],
      categories: [foodCat],
    );

    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        repository: repo,
        initialShellMode: AppShellMode.home,
      ),
    ));
    await tester.pumpAndSettle();

    // Tap on 'Credit Card' card on Home screen
    final creditCardFinder = find.text('Credit Card');
    expect(creditCardFinder, findsWidgets);
    await tester.tap(creditCardFinder.first);
    await tester.pumpAndSettle();

    // Verify we are now in fullTransactions view for 'Credit Card'
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);

    // Test "відняти" (Expense) with credit account opened
    await tester.tap(find.byTooltip('Додати витрату'));
    await tester.pumpAndSettle();

    final expenseInputPanel = tester.widget<TransactionInputPanel>(find.byType(TransactionInputPanel));
    expect(expenseInputPanel.selectedAccount, 'Credit Card');
    expect(expenseInputPanel.selectedCategory, 'Виплата за');
    expect(expenseInputPanel.selectedSubcategory, 'Credit Card');
    expect(expenseInputPanel.paymentSourceAccount, 'Main Bank');
    expect(expenseInputPanel.amountString, '75.00');

    // Return back to fullTransactions
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);

    // Test "перекинути" (Transfer) with credit account opened -> fromAccount should be empty because credit accounts cannot transfer
    await tester.tap(find.byTooltip('Додати трансфер'));
    await tester.pumpAndSettle();

    final transferInputPanel = tester.widget<TransferInputPanel>(find.byType(TransferInputPanel));
    expect(transferInputPanel.fromAccount, '',
        reason: 'Credit accounts cannot be source for transfer, so fromAccount remains empty');
  });
}
