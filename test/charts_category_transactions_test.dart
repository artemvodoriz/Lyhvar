import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/charts_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';

class _FakeBudgetRepository implements IBudgetRepository {
  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(
          name: 'Харчові та побутові продукти',
          icon: 'groceries',
          color: '#EF4444',
          isIncome: false,
        ),
      ];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 1000.0},
      transfers: [],
      transactions: [
        const TransactionItem(
          date: '2026-10-02',
          category: 'Харчові та побутові продукти',
          subcategory: 'Супермаркет',
          note: 'Продукти для дому',
          account: 'DB Euro',
          amount: -45.50,
          currency: 'EUR',
        ),
        const TransactionItem(
          date: '2026-10-05',
          category: 'Харчові та побутові продукти',
          subcategory: '',
          note: 'Кава',
          account: 'DB Euro',
          amount: -4.50,
          currency: 'EUR',
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    await LocalizationService.instance.init();
  });

  testWidgets('Tapping on a category in breakdown list opens transactions bottom sheet', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _FakeBudgetRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: ChartsScreen(
          repository: repo,
          currentMonthId: '2026-10',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify category breakdown is present
    expect(find.text('Харчові та побутові продукти'), findsWidgets);
    expect(find.text('50.00 €'), findsWidgets); // 45.50 + 4.50

    // Tap on the category row in the breakdown list
    final categoryRow = find.text('Харчові та побутові продукти').last;
    await tester.tap(categoryRow);
    await tester.pumpAndSettle();

    // Verify modal bottom sheet opened with transactions
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Супермаркет'), findsOneWidget);
    expect(find.text('Продукти для дому'), findsOneWidget);
    expect(find.text('-45.50 €'), findsOneWidget);

    expect(find.text('Кава'), findsOneWidget);
    expect(find.text('-4.50 €'), findsOneWidget);

    // Verify close button dismisses sheet
    final closeBtn = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byIcon(Icons.close),
    );
    expect(closeBtn, findsOneWidget);
    await tester.tap(closeBtn);
    await tester.pumpAndSettle();

    // Verify bottom sheet is dismissed
    expect(find.byType(BottomSheet), findsNothing);
  });
}
