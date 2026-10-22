import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';

import 'package:lyhvar/models/custom_svg_icon.dart';

class MockBudgetRepository implements IBudgetRepository {
  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'Гаманець', currency: 'EUR'),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(name: 'Харчові та побутові продукти'),
      ];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 50.0},
      transfers: [
        TransferItem(
          date: '2026-10-01',
          description: 'Трансфер',
          fromAccount: 'Гаманець',
          toAccount: 'DB Euro',
          amount: 20.0,
          currency: 'EUR',
        ),
      ],
      transactions: [
        TransactionItem(
          date: '2026-10-02',
          category: 'Харчові та побутові продукти',
          subcategory: '',
          note: 'Продукти',
          account: 'DB Euro',
          amount: -50.0,
          currency: 'EUR',
        ),
        TransactionItem(
          date: '2026-10-03',
          category: 'Харчові та побутові продукти',
          subcategory: '',
          note: 'Кава',
          account: 'DB Euro',
          amount: -5.0,
          currency: 'EUR',
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('LyhvarApp renders dashboard title', (WidgetTester tester) async {
    final repo = MockBudgetRepository();

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    expect(find.text('Лихвар'), findsOneWidget);
  });

  testWidgets('HomeScreen has fixed top controls and only transaction list scrolls', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // Verify fixed top widgets exist
    expect(find.text('Чистий підсумок'), findsOneWidget);
    expect(find.text('Залишки на рахунках:'), findsOneWidget);

    // Verify filter chips exist
    expect(find.textContaining('Всі ('), findsOneWidget);
    expect(find.textContaining('Витрати ('), findsOneWidget);
    expect(find.textContaining('Прибутки ('), findsOneWidget);
    expect(find.textContaining('Трансфери ('), findsOneWidget);

    // Get position of the filter chip before scroll
    final chipPosBefore = tester.getTopLeft(find.textContaining('Всі ('));
    final netCardPosBefore = tester.getTopLeft(find.text('Чистий підсумок'));

    // Find the scrollable transaction list
    final scrollableFinder = find.byType(Scrollable);
    expect(scrollableFinder, findsWidgets);

    // Drag the scrollable transaction list upwards by 100px
    // The last scrollable is the vertical transaction feed (preceded by horizontal filter chips)
    final verticalListScrollable = scrollableFinder.last;
    await tester.drag(verticalListScrollable, const Offset(0, -100), warnIfMissed: false);
    await tester.pump();

    // Verify that the top cards and filter chips have NOT moved (strictly stationary)
    final chipPosAfter = tester.getTopLeft(find.textContaining('Всі ('));
    final netCardPosAfter = tester.getTopLeft(find.text('Чистий підсумок'));

    expect(chipPosAfter.dy, equals(chipPosBefore.dy));
    expect(netCardPosAfter.dy, equals(netCardPosBefore.dy));

    // Verify total accounts balance is shown under Net Result
    expect(find.text('Всього: '), findsOneWidget);
    // In MockBudgetRepository, EUR accounts total is 965.00 € + 30.00 € = 995.00 €
    expect(find.text('995.00 €'), findsOneWidget);
    // No USD accounts in MockBudgetRepository -> USD amount not shown
    expect(find.textContaining('\$'), findsNothing);
  });

  testWidgets('Monthly Net Card shows USD account balance when USD > 0', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepositoryWithUsd();

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // Verify both EUR and USD balances are displayed
    expect(find.text('Всього: '), findsOneWidget);
    expect(find.text('1000.00 €'), findsNWidgets(2)); // Once in "Всього: " summary, once in accounts grid
    expect(find.text('2500.00 \$'), findsNWidgets(2)); // Once in "Всього: " summary, once in accounts grid
  });
}

class MockBudgetRepositoryWithUsd extends MockBudgetRepository {
  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'Bar USD', currency: 'USD'),
      ];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 1000.0, 'Bar USD': 2500.0},
      transfers: [],
      transactions: [],
    );
  }
}


