import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/accounts_screen.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/currency_catalog.dart';

class _MockMultiCurrencyRepository implements IBudgetRepository {
  MonthlyBudget budget;
  List<AccountModel> accounts;
  List<CategoryModel> categories;

  _MockMultiCurrencyRepository({
    required this.budget,
    required this.accounts,
    required this.categories,
  });

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => accounts;

  @override
  Future<void> saveAccounts(List<AccountModel> newAccounts) async {
    accounts = newAccounts;
  }

  @override
  Future<List<CategoryModel>> loadCategories() async => categories;

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async => budget;

  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async => 0.0;

  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async => {};

  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async => {};

  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};

  @override
  Future<void> updateAccountOpeningBalance({
    required String monthId,
    required String accountName,
    required double openingBalance,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Multi-currency and currency locking tests', () {
    testWidgets('PLN account card displays with zł on HomeScreen, not €', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final plnAccount = const AccountModel(
        name: 'PKO PLN',
        currency: 'PLN',
      );

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'PKO PLN': 100.0},
        transfers: [],
        transactions: [],
      );

      final repo = _MockMultiCurrencyRepository(
        budget: budget,
        accounts: [plnAccount],
        categories: [CategoryModel(name: 'Food', color: '#EF4444')],
      );

      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(repository: repo),
      ));
      await tester.pumpAndSettle();

      // Verify that PLN account card on HomeScreen shows "100.00 zł", and NOT "100.00 €"
      expect(find.text('100.00 zł'), findsWidgets);
      expect(find.text('100.00 €'), findsNothing);
    });

    testWidgets('15 PLN expense displays exactly -15.00 zł in feed and VFD without pseudo-rate conversion', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final plnAccount = const AccountModel(
        name: 'PKO PLN',
        currency: 'PLN',
      );

      final tx = const TransactionItem(
        id: 'tx_1',
        date: '2026-10-15',
        category: 'Food',
        subcategory: '',
        note: 'Lunch in Warsaw',
        account: 'PKO PLN',
        amount: -15.0,
        currency: 'PLN',
      );

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        exchangeRateUsdEur: 0.89,
        openingBalances: {'PKO PLN': 100.0},
        transfers: [],
        transactions: [tx],
      );

      final repo = _MockMultiCurrencyRepository(
        budget: budget,
        accounts: [plnAccount],
        categories: [CategoryModel(name: 'Food', color: '#EF4444')],
      );

      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(repository: repo),
      ));
      await tester.pumpAndSettle();

      // Transaction in feed must display strictly -15.00 zł (not -15.00 € and not converted 13.35 or 13.55)
      expect(find.text('-15.00 zł'), findsOneWidget);
      expect(find.text('-15.00 €'), findsNothing);
      expect(find.textContaining('13.55'), findsNothing);
      expect(find.textContaining('13.35'), findsNothing);

      // Select the PLN account filter
      await tester.tap(find.text('PKO PLN').first);
      await tester.pumpAndSettle();

      // Tapping the Expense tab (icon Icons.south_east) on the PLN account should show 15.00 on VFD, not 13.55
      await tester.tap(find.byIcon(Icons.south_east).first);
      await tester.pumpAndSettle();

      expect(find.textContaining('13.55'), findsNothing);
      expect(find.textContaining('13.35'), findsNothing);
    });

    testWidgets('AccountsScreen blocks changing account currency when editing an existing account', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final existingAcc = const AccountModel(
        name: 'PKO PLN',
        currency: 'PLN',
      );

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'PKO PLN': 100.0},
        transfers: [],
        transactions: [],
      );

      final repo = _MockMultiCurrencyRepository(
        budget: budget,
        accounts: [existingAcc],
        categories: [],
      );

      await tester.pumpWidget(MaterialApp(
        home: AccountsScreen(repository: repo),
      ));
      await tester.pumpAndSettle();

      // Click to edit the account (icon is Icons.edit_outlined)
      final editIcon = find.byIcon(Icons.edit_outlined);
      expect(editIcon, findsOneWidget);
      await tester.tap(editIcon);
      await tester.pumpAndSettle();

      // Verify the modal is open
      expect(find.text('Редагувати рахунок'), findsOneWidget);

      // The currency field must be wrapped in the lock tooltip and be a disabled read-only field
      final currencyFieldFinder = find.descendant(
        of: find.byWidgetPredicate((w) => w is Tooltip && (w.message?.contains('не можна') ?? false)),
        matching: find.byType(TextFormField),
      );
      expect(currencyFieldFinder, findsOneWidget);

      final textFieldWidget = tester.widget<TextFormField>(currencyFieldFinder);
      expect(textFieldWidget.initialValue, equals('PLN (zł)'));
      expect(textFieldWidget.enabled, isFalse);

      // Verify lock icon is rendered
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
    });
  });
}
