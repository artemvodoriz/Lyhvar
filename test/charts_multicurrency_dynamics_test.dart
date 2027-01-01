import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/screens/charts_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/currency_rate_service.dart';
import 'package:lyhvar/services/localization_service.dart';

class _MultiCurrencyRepo implements IBudgetRepository {
  @override
  Future<List<String>> listAvailableMonths() async => ['2026-02', '2026-01', '2025-12'];

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(
          name: 'Їжа',
          icon: 'groceries',
          color: '#EF4444',
          isIncome: false,
        ),
        CategoryModel(
          name: 'Зарплата',
          icon: 'briefcase',
          color: '#10B981',
          isIncome: true,
        ),
      ];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'EUR Card', currency: 'EUR'),
        const AccountModel(name: 'USD Card', currency: 'USD'),
      ];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    if (monthId == '2026-01') {
      return MonthlyBudget(
        monthId: '2026-01',
        title: 'Січень 2026',
        openingBalances: {},
        transfers: [],
        transactions: [
          // 100 EUR income
          const TransactionItem(
            date: '2026-01-05',
            category: 'Зарплата',
            account: 'EUR Card',
            amount: 100.0,
            currency: 'EUR',
          ),
          // 50 USD expense (at 1 EUR = 1.05 USD => 50 / 1.05 = 47.62 EUR)
          const TransactionItem(
            date: '2026-01-10',
            category: 'Їжа',
            subcategory: 'Кафе',
            account: 'USD Card',
            amount: -50.0,
            currency: 'USD',
          ),
        ],
      );
    } else if (monthId == '2026-02') {
      return MonthlyBudget(
        monthId: '2026-02',
        title: 'Лютий 2026',
        openingBalances: {},
        transfers: [],
        transactions: [
          // 200 EUR income
          const TransactionItem(
            date: '2026-02-05',
            category: 'Зарплата',
            account: 'EUR Card',
            amount: 200.0,
            currency: 'EUR',
          ),
        ],
      );
    }
    if (monthId == '2025-12') {
      return MonthlyBudget(
        monthId: '2025-12',
        title: 'Грудень 2025',
        exchangeRateUsdEur: 0.5,
        openingBalances: {'EUR Card': 100.0},
        transfers: const [],
        transactions: [
          TransactionItem(
            date: '2025-12-10',
            category: 'Їжа',
            account: 'EUR Card',
            amount: -40.0,
            currency: 'EUR',
          ),
        ],
      );
    }
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'main_currency': 'EUR',
      'currency_rates_cache': '{"EUR":1.0,"USD":2.0,"UAH":40.0}',
      'currency_rates_updated_epoch': DateTime.now().millisecondsSinceEpoch,
    });
    await LocalizationService.instance.init();
    await CurrencyRateService.instance.init();
  });

  testWidgets('ChartsScreen calculates multi-currency annual trends and breakdown', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MultiCurrencyRepo();

    await tester.pumpWidget(
      MaterialApp(
        home: ChartsScreen(
          repository: repo,
          currentMonthId: '2026-01',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // In Jan 2026:
    // Income: 100 EUR
    // Expense: 50 USD. With rate USD: 2.0 (1 EUR = 2 USD), 50 USD = 25 EUR.
    // In Feb 2026:
    // Income: 200 EUR
    // Year total income: 100 + 200 = 300 EUR
    // Year total expense: 25 EUR
    // Year total net: 300 - 25 = +275.00 €
    expect(find.text('+275.00 €'), findsOneWidget);

    // Selected month is 2026-01:
    // Expense structure total for Jan: 25.00 €
    expect(find.text('25.00 €'), findsWidgets);
    expect(find.text('Їжа'), findsWidgets);

    // Tap on category 'Їжа' in breakdown list to open transactions bottom sheet
    final catTile = find.text('Їжа').last;
    await tester.tap(catTile);
    await tester.pumpAndSettle();

    // Bottom sheet shows category total converted in EUR (-25.00 €)
    expect(find.text('-25.00 €'), findsOneWidget);

    // Individual transaction shows original currency (-50.00 $) and converted approximation (≈ 25.00 €)
    expect(find.text('-50.00 \$'), findsOneWidget);
    expect(find.text('≈ 25.00 €'), findsOneWidget);

    // Close bottom sheet
    final closeBtn = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byIcon(Icons.close),
    );
    await tester.tap(closeBtn);
    await tester.pumpAndSettle();

    // Switch main currency to USD (1 EUR = 2 USD)
    // Total income: 300 EUR * 2 = 600 USD
    // Total expense: 25 EUR * 2 = 50 USD
    // Total net: 600 - 50 = +550.00 $
    await CurrencyRateService.instance.setMainCurrency('USD');
    await tester.pumpAndSettle();

    expect(find.text('+550.00 \$'), findsOneWidget);
    expect(find.text('50.00 \$'), findsWidgets);
  });

  testWidgets('ChartsScreen switches year automatically when navigating months across year boundary', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MultiCurrencyRepo();

    await tester.pumpWidget(
      MaterialApp(
        home: ChartsScreen(
          repository: repo,
          currentMonthId: '2026-01',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Initially on Jan 2026: top bar and annual chart banner show Січень 2026, annual chart shows 2026
    expect(find.text('Січень 2026'), findsWidgets);
    expect(find.text('2026'), findsOneWidget);

    // Tap previous month chevron to cross from 2026-01 into 2025-12
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();

    // Top bar, annual chart year badge, and monthly breakdown all update to 2025-12
    expect(find.text('Грудень 2025'), findsWidgets);
    expect(find.text('2025'), findsOneWidget);
    expect(find.text('40.00 €'), findsWidgets);
    expect(find.text('-40.00 €'), findsOneWidget);

    // Tap month title in top bar to open picker with year filter chips and switch back to 2026-02
    await tester.tap(find.text('Грудень 2025').first);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ChoiceChip, '2026'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, '2025'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '2026'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Лютий 2026'));
    await tester.pumpAndSettle();

    expect(find.text('Лютий 2026'), findsWidgets);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('+275.00 €'), findsOneWidget);
  });

  testWidgets('ChartsScreen uses loadYearCurrencyTotals and only calls loadMonth for active month', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _AnnualSummaryMockRepo();

    await tester.pumpWidget(
      MaterialApp(
        home: ChartsScreen(
          repository: repo,
          currentMonthId: '2026-01',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(repo.annualCalls, ['2026']);
    expect(repo.loadedMonths, ['2026-01']);
    // Annual net (+300 - 100 = +200.00) and Jan banner (+200 / -50 / +150) come from SQL totals.
    expect(find.text('+200.00 €'), findsOneWidget);
    expect(find.text('+200 €'), findsOneWidget);
    expect(find.text('-50 €'), findsOneWidget);
    expect(find.text('+150 €'), findsOneWidget);
    // Monthly breakdown uses only the loaded 2026-01 budget (50 USD at rate 2.0 => 25.00 EUR).
    expect(find.text('25.00 €'), findsWidgets);
  });
}

class _AnnualSummaryMockRepo extends _MultiCurrencyRepo implements IAnnualSummaryRepository {
  final List<String> annualCalls = [];
  final List<String> loadedMonths = [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) {
    loadedMonths.add(monthId);
    return super.loadMonth(monthId);
  }

  @override
  Future<List<MonthlyCurrencyTotal>> loadYearCurrencyTotals(String year) async {
    annualCalls.add(year);
    return const [
      MonthlyCurrencyTotal(monthId: '2026-01', currency: 'EUR', isIncome: true, total: 200.0),
      MonthlyCurrencyTotal(monthId: '2026-01', currency: 'EUR', isIncome: false, total: 50.0),
      MonthlyCurrencyTotal(monthId: '2026-02', currency: 'EUR', isIncome: true, total: 100.0),
      MonthlyCurrencyTotal(monthId: '2026-02', currency: 'EUR', isIncome: false, total: 50.0),
    ];
  }
}
