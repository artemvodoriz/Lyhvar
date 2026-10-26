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
import 'package:lyhvar/services/localization_service.dart';

class _ScrollTestBudgetRepo implements IBudgetRepository {
  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        AccountModel(name: 'DB Euro', currency: 'EUR'),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(name: 'Харчування', icon: 'groceries', color: '#EF4444', isIncome: false),
      ];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    // Generate 30 transactions so the list is tall and scrollable
    final transactions = List.generate(
      30,
      (i) => TransactionItem(
        date: '2026-10-${(i + 1).toString().padLeft(2, '0')}',
        category: 'Харчування',
        subcategory: '',
        note: 'Запис #$i',
        account: 'DB Euro',
        amount: -(10.0 + i),
        currency: 'EUR',
      ),
    );

    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 5000.0},
      transfers: [],
      transactions: transactions,
    );
  }

  @override
  Future<void> updateTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem oldTransaction,
    required TransactionItem newTransaction,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    await LocalizationService.instance.init();
  });

  testWidgets('Scroll position is preserved when opening a transaction and returning without editing', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _ScrollTestBudgetRepo();

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(repository: repo),
      ),
    );
    await tester.pumpAndSettle();

    final feedFinder = find.byKey(const PageStorageKey('home_feed_list_key'));
    expect(feedFinder, findsOneWidget);

    // Scroll down by 400 pixels
    await tester.drag(feedFinder, const Offset(0, -400));
    await tester.pumpAndSettle();

    final scrollable = tester.widget<Scrollable>(
      find.descendant(of: feedFinder, matching: find.byType(Scrollable)),
    );
    final initialOffset = scrollable.controller!.offset;
    expect(initialOffset, greaterThan(200.0));

    // Tap on a visible transaction card in the feed to enter editTransaction mode
    final visibleCard = find.descendant(of: feedFinder, matching: find.byType(ListTile)).at(2);
    await tester.tap(visibleCard);
    await tester.pumpAndSettle();

    // Verify we are in edit mode (Back button in AppBar)
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);

    // Tap the back button without editing
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // Wait for frame and delayed restoration callback
    await tester.pump(const Duration(milliseconds: 300));

    // Verify the list returned to the exact same position (not rewound to 0.0)
    final restoredScrollable = tester.widget<Scrollable>(
      find.descendant(of: feedFinder, matching: find.byType(Scrollable)),
    );
    expect(restoredScrollable.controller!.offset, closeTo(initialOffset, 1.0));
  });

  testWidgets('Scroll position is preserved in full transactions view when opening a transaction and returning', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _ScrollTestBudgetRepo();

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(repository: repo),
      ),
    );
    await tester.pumpAndSettle();

    // Tap active "All" filter tab to enter full transactions view
    final allTabFinder = find.byKey(const ValueKey('filter_all'));
    expect(allTabFinder, findsOneWidget);
    await tester.tap(allTabFinder);
    await tester.pumpAndSettle();

    final fullFeedFinder = find.byKey(const PageStorageKey('full_feed_list_key'));
    expect(fullFeedFinder, findsOneWidget);

    // Scroll down by 500 pixels in full transactions view
    await tester.drag(fullFeedFinder, const Offset(0, -500));
    await tester.pumpAndSettle();

    final scrollable = tester.widget<Scrollable>(
      find.descendant(of: fullFeedFinder, matching: find.byType(Scrollable)),
    );
    final initialOffset = scrollable.controller!.offset;
    expect(initialOffset, greaterThan(300.0));

    // Tap visible transaction card in full view
    final visibleCard = find.descendant(of: fullFeedFinder, matching: find.byType(ListTile)).at(3);
    await tester.tap(visibleCard);
    await tester.pumpAndSettle();

    // Verify edit mode (Back button in AppBar)
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);

    // Tap back button
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(milliseconds: 300));

    // Verify restored scroll offset in full view
    final restoredScrollable = tester.widget<Scrollable>(
      find.descendant(of: fullFeedFinder, matching: find.byType(Scrollable)),
    );
    expect(restoredScrollable.controller!.offset, closeTo(initialOffset, 1.0));
  });
}

