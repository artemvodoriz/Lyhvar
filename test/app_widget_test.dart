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
import 'package:lyhvar/widgets/vfd_display.dart';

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
    expect(find.byType(VfdDisplay), findsOneWidget);
    expect(find.byKey(const ValueKey('accounts_summary_section')), findsOneWidget);

    // Verify filter tabs exist (All, Expense, Income, Transfer)
    expect(find.byKey(const ValueKey('filter_all')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter_expense')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter_income')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter_transfer')), findsOneWidget);

    // Get position of the filter tab before scroll
    final chipPosBefore = tester.getTopLeft(find.byKey(const ValueKey('filter_all')));
    final netCardPosBefore = tester.getTopLeft(find.byType(VfdDisplay));

    // Find the scrollable transaction list
    final scrollableFinder = find.byType(Scrollable);
    expect(scrollableFinder, findsWidgets);

    // Drag the scrollable transaction list upwards by 100px
    final verticalListScrollable = scrollableFinder.last;
    await tester.drag(verticalListScrollable, const Offset(0, -100), warnIfMissed: false);
    await tester.pump();

    // Verify that the top cards and filter tabs have NOT moved (strictly stationary)
    final chipPosAfter = tester.getTopLeft(find.byKey(const ValueKey('filter_all')));
    final netCardPosAfter = tester.getTopLeft(find.byType(VfdDisplay));

    expect(chipPosAfter.dy, equals(chipPosBefore.dy));
    expect(netCardPosAfter.dy, equals(netCardPosBefore.dy));

    // Verify diagonal income/expense icons exist
    expect(find.byIcon(Icons.north_east), findsOneWidget);
    expect(find.byIcon(Icons.south_east), findsOneWidget);

    // Verify account balances in accounts grid and total
    expect(find.text('965.00 €'), findsOneWidget);
    expect(find.text('30.00 €'), findsOneWidget);
    expect(find.text('995.00 €'), findsOneWidget);
    // No USD accounts in MockBudgetRepository -> USD amount not shown
    expect(find.textContaining('\$'), findsNothing);
  });

  testWidgets('Accounts grid shows both EUR and USD account balances when USD > 0', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepositoryWithUsd();

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // Verify both EUR and USD balances are displayed in accounts grid and totals
    expect(find.text('1000.00 €'), findsNWidgets(2));
    expect(find.text('2500.00 \$'), findsNWidgets(2));
  });

  testWidgets('Universal 4 filter icon tabs filter feed without text labels', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // Verify all 4 tabs exist by their keys
    final allTab = find.byKey(const ValueKey('filter_all'));
    final expTab = find.byKey(const ValueKey('filter_expense'));
    final incTab = find.byKey(const ValueKey('filter_income'));
    final trTab = find.byKey(const ValueKey('filter_transfer'));

    expect(allTab, findsOneWidget);
    expect(expTab, findsOneWidget);
    expect(incTab, findsOneWidget);
    expect(trTab, findsOneWidget);

    // Verify correct icons inside tabs
    expect(find.descendant(of: allTab, matching: find.byIcon(Icons.format_list_bulleted_rounded)), findsOneWidget);
    expect(find.descendant(of: expTab, matching: find.byIcon(Icons.remove_circle_outline)), findsOneWidget);
    expect(find.descendant(of: incTab, matching: find.byIcon(Icons.add_circle_outline)), findsOneWidget);
    expect(find.descendant(of: trTab, matching: find.byIcon(Icons.sync_alt)), findsOneWidget);

    // Tap Expense tab
    await tester.tap(expTab);
    await tester.pumpAndSettle();

    // Tap Income tab
    await tester.tap(incTab);
    await tester.pumpAndSettle();

    // Tap Transfer tab
    await tester.tap(trTab);
    await tester.pumpAndSettle();

    // Tap All tab
    await tester.tap(allTab);
    await tester.pumpAndSettle();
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


