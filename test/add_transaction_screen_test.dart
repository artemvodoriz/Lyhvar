import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/screens/add_transaction_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';

import 'package:lyhvar/models/monthly_budget.dart';

class MockBudgetRepository implements IBudgetRepository {
  final MonthlyBudget? mockBudget;

  MockBudgetRepository({this.mockBudget});

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(name: 'Харчові та побутові продукти'),
        CategoryModel(name: 'Квартплата'),
      ];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        AccountModel(name: 'DB Euro', currency: 'EUR'),
      ];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => mockBudget;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('AddTransactionScreen displays 3 summary lines and blocks save without category/account', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: AddTransactionScreen(
          repository: repo,
          currentMonthId: '2026-10',
          initialIsExpense: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // Verify 3-line summary: Prompt for account and category are displayed
    expect(find.text('Оберіть рахунок'), findsOneWidget);
    expect(find.text('Оберіть категорію'), findsOneWidget);

    // Verify top date selector is present
    expect(find.byTooltip('Попередній день'), findsOneWidget);
    expect(find.byTooltip('Наступний день'), findsOneWidget);

    // Verify 'Рахунок не обрано' is displayed inside the amount card
    expect(find.text('Рахунок не обрано'), findsOneWidget);

    // Comment line should not be visible because no comment is entered
    expect(find.text('Коментар'), findsNothing);

    // Three icon-only action buttons are present
    expect(find.byType(InkWell), findsWidgets);

    // When no amount is entered, submit button is disabled (grey) and does not show any error message
    final submitButton = find.text('Записати витрату');
    expect(submitButton, findsOneWidget);

    final elevatedButton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(elevatedButton.enabled, isFalse);

    // Enter an amount via numpad: tap '5', '0'
    await tester.tap(find.widgetWithText(InkWell, '5'));
    await tester.pump();
    await tester.tap(find.widgetWithText(InkWell, '0'));
    await tester.pump();

    // Now button is enabled
    final enabledButton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(enabledButton.enabled, isTrue);

    // Now press submit: should block because account and category are missing,
    // with no bottom snackbar text (gentle blink animation instead)
    await tester.tap(submitButton);
    await tester.pump();
    expect(find.text('Додайте рахунок та категорію'), findsNothing);
    expect(find.text('Записати витрату'), findsOneWidget);

    // Verify back arrow exits immediately without any confirmation question
    final backArrow = find.byIcon(Icons.arrow_back);
    expect(backArrow, findsOneWidget);
    await tester.tap(backArrow);
    await tester.pumpAndSettle();
    expect(find.byType(AddTransactionScreen), findsNothing);
  });

  testWidgets('AddTransactionScreen projected balance updates dynamically for Expense', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'DB Euro': 500.0},
      transfers: [],
      transactions: [],
    );
    final repo = MockBudgetRepository(mockBudget: budget);

    await tester.pumpWidget(
      MaterialApp(
        home: AddTransactionScreen(
          repository: repo,
          currentMonthId: '2026-10',
          initialIsExpense: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open account picker and select 'DB Euro'
    await tester.tap(find.text('Оберіть рахунок'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // Now projected balance should be 500.00 € with south_east arrow
    expect(find.byIcon(Icons.south_east), findsOneWidget);
    expect(find.text('500.00 €'), findsOneWidget);

    // Enter 50 via numpad
    await tester.tap(find.widgetWithText(InkWell, '5'));
    await tester.pump();
    await tester.tap(find.widgetWithText(InkWell, '0'));
    await tester.pump();

    // Projected balance should now be 450.00 € (500 - 50)
    expect(find.text('450.00 €'), findsOneWidget);
  });

  testWidgets('AddTransactionScreen projected balance updates dynamically for Income', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'DB Euro': 500.0},
      transfers: [],
      transactions: [],
    );
    final repo = MockBudgetRepository(mockBudget: budget);

    await tester.pumpWidget(
      MaterialApp(
        home: AddTransactionScreen(
          repository: repo,
          currentMonthId: '2026-10',
          initialIsExpense: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Select account
    await tester.tap(find.text('Оберіть рахунок'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // Income should display north_east arrow
    expect(find.byIcon(Icons.north_east), findsOneWidget);
    expect(find.text('500.00 €'), findsOneWidget);

    // Enter 100 via numpad
    await tester.tap(find.widgetWithText(InkWell, '1'));
    await tester.pump();
    await tester.tap(find.widgetWithText(InkWell, '0'));
    await tester.pump();
    await tester.tap(find.widgetWithText(InkWell, '0'));
    await tester.pump();

    // Projected balance should now be 600.00 € (500 + 100)
    expect(find.text('600.00 €'), findsOneWidget);
  });
}
