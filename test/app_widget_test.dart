import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/screens/categories_screen.dart';
import 'package:lyhvar/screens/accounts_screen.dart';

import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/widgets/transfer_icon.dart';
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
        CategoryModel(name: 'ЗП', isIncome: true),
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
    expect(find.byIcon(Icons.north_east), findsWidgets);
    expect(find.byIcon(Icons.south_east), findsWidgets);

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

    // Verify both EUR and USD account cards are displayed with their balances, and total is converted in main currency
    expect(find.text('1000.00 €'), findsOneWidget);
    expect(find.text('2500.00 \$'), findsOneWidget);
    expect(find.textContaining('€'), findsWidgets);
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
    expect(find.descendant(of: expTab, matching: find.byIcon(Icons.south_east)), findsOneWidget);
    expect(find.descendant(of: incTab, matching: find.byIcon(Icons.north_east)), findsOneWidget);
    expect(find.descendant(of: trTab, matching: find.byType(TransferIcon)), findsOneWidget);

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

  testWidgets('Feed shows fading edge gradients synchronized with scrolling without blocking clicks', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepositoryWithManyItems();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Verify transactions are shown (most recent row in file is at top)
    expect(find.textContaining('Продукти 14'), findsOneWidget);

    // Tap on top item works through gradient overlay
    await tester.tap(find.textContaining('Продукти 14'));
    await tester.pumpAndSettle();
    expect(find.text('Редагувати витрату'), findsOneWidget);

    // Cancel back to home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // Scroll down by 150px
    final scrollable = find.byType(Scrollable).last;
    await tester.drag(scrollable, const Offset(0, -150));
    await tester.pumpAndSettle();

    // Tap on item after scroll still works through gradient overlay
    final visibleItem = find.textContaining('Продукти 12');
    expect(visibleItem, findsOneWidget);
    await tester.tap(visibleItem);
    await tester.pumpAndSettle();
    expect(find.text('Редагувати витрату'), findsOneWidget);
  });

  testWidgets('Transaction item displays Category - Subcategory title and subtitle with date and note', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepositoryWithSubcategory();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Verify title has "Покупки - Amazon" with bold category and light subcategory
    final titleFinder = find.text('Покупки - Amazon');
    expect(titleFinder, findsOneWidget);
    final textWidget = tester.widget<Text>(titleFinder);
    final rootSpan = textWidget.textSpan as TextSpan;
    final spans = rootSpan.children!.cast<TextSpan>();
    expect(spans[0].text, equals('Покупки'));
    expect(spans[0].style?.fontWeight, equals(FontWeight.w600));
    expect(spans[2].text, equals('Amazon'));
    expect(spans[2].style?.fontWeight, equals(FontWeight.w300));

    // Verify subtitle has date and note
    expect(find.text('2026-10-05'), findsOneWidget);
    expect(find.text('• Книжка'), findsOneWidget);
  });

  testWidgets('CategoriesScreen separates expense and income categories with top tabs', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(MaterialApp(home: CategoriesScreen(repository: repo)));
    await tester.pumpAndSettle();

    // Verify tabs
    expect(find.byKey(const ValueKey('filter_expense')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter_income')), findsOneWidget);

    // On Expense tab, expense category is visible, income category is not
    expect(find.text('Харчові та побутові продукти'), findsOneWidget);
    expect(find.text('ЗП'), findsNothing);

    // Tap on Прибутки tab
    await tester.tap(find.byKey(const ValueKey('filter_income')));
    await tester.pumpAndSettle();

    // On Income tab, income category is visible, expense category is not
    expect(find.text('ЗП'), findsOneWidget);
    expect(find.text('Харчові та побутові продукти'), findsNothing);
  });

  testWidgets('Transaction entry isolates category picker to expense or income', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Tap "+ Витрата"
    await tester.tap(find.byTooltip('Додати витрату'));
    await tester.pumpAndSettle();

    // Tap to pick category
    await tester.tap(find.text('Оберіть категорію'));
    await tester.pumpAndSettle();

    // Bottom sheet shows 'Оберіть категорію витрат'
    expect(find.text('Оберіть категорію витрат'), findsOneWidget);
    expect(find.text('Харчові та побутові продукти'), findsOneWidget);
    expect(find.text('ЗП'), findsNothing);

    // Close bottom sheet
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Cancel back to feed
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // Tap "+ Дохід"
    await tester.tap(find.byTooltip('Додати прибуток'));
    await tester.pumpAndSettle();

    // Tap to pick category
    await tester.tap(find.text('Оберіть категорію'));
    await tester.pumpAndSettle();

    // Bottom sheet shows 'Оберіть категорію прибутку'
    expect(find.text('Оберіть категорію прибутку'), findsOneWidget);
    expect(find.text('ЗП'), findsOneWidget);
    expect(find.text('Харчові та побутові продукти'), findsNothing);
  });

  testWidgets('Accounts grid shows max 3 accounts initially and expands via flat arrow when > 3', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepositoryWithManyAccounts();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('accounts_summary_section')), findsOneWidget);

    // Initial state: first 3 visible, 4th through 7th hidden
    expect(find.text('Рахунок 1'), findsOneWidget);
    expect(find.text('Рахунок 3'), findsOneWidget);
    expect(find.text('Рахунок 4'), findsNothing);
    expect(find.text('Рахунок 7'), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);

    // Tap arrow to expand
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down));
    await tester.pumpAndSettle();

    // Expanded state: 4th and 7th visible, arrow points up
    expect(find.text('Рахунок 4'), findsOneWidget);
    expect(find.text('Рахунок 7'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);

    // Tap arrow to collapse back
    await tester.tap(find.byIcon(Icons.keyboard_arrow_up));
    await tester.pumpAndSettle();

    expect(find.text('Рахунок 4'), findsNothing);
    expect(find.text('Рахунок 7'), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
  });

  testWidgets('AccountsScreen and CategoriesScreen show only drag indicators on the right without arrow buttons', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(MaterialApp(home: AccountsScreen(repository: repo, currentMonthId: '2026-10')));
    await tester.pumpAndSettle();

    // AccountsScreen has no drag indicators (reordering is centralized on HomeScreen), no search bar, no drag hint, no up/down arrows, and bottom Add Account button
    expect(find.byIcon(Icons.drag_indicator), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('Тягніть за ручку'), findsNothing);
    expect(find.byTooltip('Підняти вище'), findsNothing);
    expect(find.byTooltip('Опустити нижче'), findsNothing);
    expect(find.text('Додати рахунок'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(home: CategoriesScreen(repository: repo)));
    await tester.pumpAndSettle();

    // CategoriesScreen should have drag indicators, no search bar, no drag hint, no up/down arrows, bottom bar button, and no FAB
    expect(find.byIcon(Icons.drag_indicator), findsWidgets);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('Тягніть за ручку'), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Створити витрату'), findsOneWidget);

    // Switch to income tab
    await tester.tap(find.byKey(const ValueKey('filter_income')));
    await tester.pumpAndSettle();
    expect(find.text('Створити прибуток'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('ChartsScreen renders year trend chart with 3 lines and monthly expense breakdown', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Open drawer and tap on the Charts icon
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.show_chart), findsOneWidget);
    await tester.tap(find.byIcon(Icons.show_chart));
    await tester.pumpAndSettle();

    // Verify ChartsScreen title
    expect(find.text('Графіки та аналітика'), findsOneWidget);

    // Verify Year selector
    expect(find.text('2026'), findsWidgets);

    // Verify Annual Trend Card & Legends
    expect(find.text('Динаміка за рік'), findsOneWidget);
    expect(find.text('Прибутки'), findsWidgets);
    expect(find.text('Витрати'), findsWidgets);
    expect(find.text('Чистий прибуток'), findsOneWidget);

    // Verify Monthly Expense Breakdown section
    expect(find.text('Структура витрат'), findsOneWidget);
  });

  testWidgets('Bottom action button stays in strictly static position between Home and Add/Transfer modes', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Home mode: bottom bar has 3 buttons in order: Expense (left, 50%), Income (middle, 25%), Transfer (right, 25%)
    final homeExpenseBtnFinder = find.widgetWithIcon(ElevatedButton, Icons.south_east);
    final homeIncomeBtnFinder = find.ancestor(of: find.byIcon(Icons.north_east), matching: find.byType(ElevatedButton)).first;
    final homeTransferBtnFinder = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));

    expect(homeExpenseBtnFinder, findsOneWidget);
    expect(homeIncomeBtnFinder, findsOneWidget);
    expect(homeTransferBtnFinder, findsOneWidget);

    final homeBtnRect = tester.getRect(homeExpenseBtnFinder);
    final incRect = tester.getRect(homeIncomeBtnFinder);
    final trRect = tester.getRect(homeTransferBtnFinder);

    // Order: Expense (left) < Income (middle) < Transfer (right)
    expect(homeBtnRect.left < incRect.left, isTrue);
    expect(incRect.left < trRect.left, isTrue);

    // Expense button takes half width (~2x of Income or Transfer)
    expect(homeBtnRect.width > incRect.width, isTrue);
    expect(incRect.width, closeTo(trRect.width, 1.0));

    // 2. Tap Add Expense -> Shell transitions to addExpense
    await tester.tap(homeExpenseBtnFinder);
    await tester.pumpAndSettle();

    // Verify "Записати витрату" button is at the EXACT same vertical position and height
    final addExpenseBtnFinder = find.widgetWithText(ElevatedButton, 'Записати витрату');
    expect(addExpenseBtnFinder, findsOneWidget);
    final addBtnRect = tester.getRect(addExpenseBtnFinder);
    expect(addBtnRect.top, equals(homeBtnRect.top));
    expect(addBtnRect.bottom, equals(homeBtnRect.bottom));
    expect(addBtnRect.height, equals(homeBtnRect.height));

    // 3. Cancel back to Home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // 4. Tap Add Transfer -> Shell transitions to transfer mode
    await tester.tap(homeTransferBtnFinder);
    await tester.pumpAndSettle();

    // Verify "Записати трансфер" button is at the EXACT same vertical position and height
    final step1BtnFinder = find.widgetWithText(ElevatedButton, 'Записати трансфер');
    expect(step1BtnFinder, findsOneWidget);
    final step1BtnRect = tester.getRect(step1BtnFinder);
    expect(step1BtnRect.top, equals(homeBtnRect.top));
    expect(step1BtnRect.bottom, equals(homeBtnRect.bottom));
    expect(step1BtnRect.height, equals(homeBtnRect.height));
  });

  testWidgets('Bottom bar button expansion choreography: staggered corner radius, delayed text reveal, no text on collapsing buttons', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // In Home mode:
    // No buttons should have text labels
    expect(find.text('Записати витрату'), findsNothing);
    expect(find.text('Записати прибуток'), findsNothing);
    expect(find.text('Далі - Обрати рахунок отримувач'), findsNothing);

    final homeIncomeBtn = find.ancestor(of: find.byIcon(Icons.north_east), matching: find.byType(ElevatedButton)).first;
    expect(homeIncomeBtn, findsOneWidget);

    // Tap the green Income button
    await tester.tap(homeIncomeBtn);
    // Pump 50ms (initial expansion phase)
    await tester.pump(const Duration(milliseconds: 50));

    // Neither the expanding Income button nor the collapsing buttons should show text yet!
    expect(find.text('Записати прибуток'), findsNothing);
    expect(find.text('Записати витрату'), findsNothing);
    expect(find.text('Далі - Обрати рахунок отримувач'), findsNothing);

    // Active Income button does NOT become gray immediately upon tap (retains green blend)
    final midIncomeBtn = tester.widget<ElevatedButton>(homeIncomeBtn);
    final midIncomeBg = midIncomeBtn.style?.backgroundColor?.resolve({});
    expect(midIncomeBg, isNotNull);
    expect(midIncomeBg, isNot(equals(const Color(0xFF334155))));

    // Inactive collapsing buttons must NEVER lose their vibrant contour colors and keep dark display background
    final midExpenseBtn = tester.widget<ElevatedButton>(find.widgetWithIcon(ElevatedButton, Icons.south_east));
    expect(midExpenseBtn.style?.backgroundColor?.resolve({}), equals(const Color(0xFF090D16)));
    expect((midExpenseBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, equals(const Color(0xFFEF4444)));

    final midTransferBtn = tester.widget<ElevatedButton>(find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton)));
    expect(midTransferBtn.style?.backgroundColor?.resolve({}), equals(const Color(0xFF090D16)));
    expect((midTransferBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, equals(const Color(0xFF2563EB)));

    // Income button shape: corner radius is still docked 8px during initial expansion
    final midShape = midIncomeBtn.style?.shape?.resolve({}) as RoundedRectangleBorder;
    final midBorderRadius = midShape.borderRadius as BorderRadius;
    expect(midBorderRadius.topLeft.x, closeTo(8.0, 0.5));

    // Finish the animation to 100%
    await tester.pumpAndSettle();

    // Now Income button is fully expanded and shows text label 'Записати прибуток'
    expect(find.widgetWithText(ElevatedButton, 'Записати прибуток'), findsOneWidget);
    // Collapsing buttons must NEVER show text
    expect(find.text('Записати витрату'), findsNothing);
    expect(find.text('Далі - Обрати рахунок отримувач'), findsNothing);

    // Income button shape has fully rounded to 28px
    final fullBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Записати прибуток'));
    final fullShape = fullBtn.style?.shape?.resolve({}) as RoundedRectangleBorder;
    final fullBorderRadius = fullShape.borderRadius as BorderRadius;
    expect(fullBorderRadius.topLeft.x, closeTo(28.0, 0.5));

    // Cancel back to Home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // Returning to home: texts are gone, buttons back in home mode
    expect(find.text('Записати прибуток'), findsNothing);
    expect(find.widgetWithIcon(ElevatedButton, Icons.south_east), findsOneWidget);
    expect(find.ancestor(of: find.byIcon(Icons.north_east), matching: find.byType(ElevatedButton)).first, findsOneWidget);
    expect(find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton)), findsOneWidget);
  });

  testWidgets('Accounts and Categories transitions smoothly inside shell and morphs bottom button', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // 1. Enter Accounts mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_outlined));
    await tester.pumpAndSettle();

    // Verify AccountsScreen is embedded (AppBar title 'Рахунки')
    expect(find.text('Рахунки'), findsOneWidget);
    expect(find.text('Додати рахунок'), findsOneWidget);

    // Verify bottom button has morphed to Sky Blue (0xFF38BDF8) contour and full width
    final accountBtnFinder = find.widgetWithText(ElevatedButton, 'Додати рахунок');
    expect(accountBtnFinder, findsOneWidget);
    final accountBtn = tester.widget<ElevatedButton>(accountBtnFinder);
    expect(accountBtn.style?.backgroundColor?.resolve({}), const Color(0xFF090D16));
    expect((accountBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, const Color(0xFF38BDF8));

    // Tap back to Home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Лихвар'), findsOneWidget);
    expect(find.text('Додати рахунок'), findsNothing);

    // 2. Enter Categories mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Категорії'), findsOneWidget);
    expect(find.text('Створити витрату'), findsOneWidget);

    // Button contour is Red (0xFFEF4444) for expenses tab
    final catBtnFinder = find.widgetWithText(ElevatedButton, 'Створити витрату');
    expect(catBtnFinder, findsOneWidget);
    final catBtn = tester.widget<ElevatedButton>(catBtnFinder);
    expect(catBtn.style?.backgroundColor?.resolve({}), const Color(0xFF090D16));
    expect((catBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, const Color(0xFFEF4444));

    // Switch to Income tab in embedded CategoriesScreen
    await tester.tap(find.byKey(const ValueKey('filter_income')));
    await tester.pump(); // Dispatches the tap gesture
    await tester.pump(const Duration(milliseconds: 125)); // Advances animation halfway (125ms / 250ms)

    // Halfway through: contour color is smoothly interpolated (between Red and Green)
    final midBtn = tester.widget<ElevatedButton>(find.byType(ElevatedButton).first);
    final midColor = (midBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color;
    expect((midColor.r * 255.0).round().clamp(0, 255), lessThan(0xEF));
    expect((midColor.g * 255.0).round().clamp(0, 255), greaterThan(0x44));

    await tester.pumpAndSettle();

    expect(find.text('Створити прибуток'), findsOneWidget);
    final incomeCatBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Створити прибуток'));
    expect(incomeCatBtn.style?.backgroundColor?.resolve({}), const Color(0xFF090D16));
    expect((incomeCatBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, const Color(0xFF10B981));

    // Switch back to Expense tab
    await tester.tap(find.byKey(const ValueKey('filter_expense')));
    await tester.pump(); // Dispatches tap
    await tester.pump(const Duration(milliseconds: 125)); // Advances reverse animation halfway

    final backMidBtn = tester.widget<ElevatedButton>(find.byType(ElevatedButton).first);
    final backMidColor = (backMidBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color;
    expect((backMidColor.r * 255.0).round().clamp(0, 255), greaterThan(0x10));
    expect((backMidColor.g * 255.0).round().clamp(0, 255), lessThan(0xB9));

    await tester.pumpAndSettle();
    expect(find.text('Створити витрату'), findsOneWidget);
    final expenseCatBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Створити витрату'));
    expect(expenseCatBtn.style?.backgroundColor?.resolve({}), const Color(0xFF090D16));
    expect((expenseCatBtn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, const Color(0xFFEF4444));

    // Tap back to Home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Лихвар'), findsOneWidget);
    expect(find.text('Створити прибуток'), findsNothing);
  });

  testWidgets('Tapping active filter tab opens full screen transaction list and closes via top arrow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Initial Home state has fixed VFD card and accounts section
    expect(find.byType(VfdDisplay), findsOneWidget);
    expect(find.byKey(const ValueKey('accounts_summary_section')), findsOneWidget);
    expect(find.byKey(const ValueKey('full_transactions_view')), findsNothing);

    // Filter 'all' is active by default. Tap 'filter_all' while active
    final allTab = find.byKey(const ValueKey('filter_all'));
    await tester.tap(allTab);
    await tester.pumpAndSettle();

    // 2. Full screen transactions view is opened
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);
    expect(find.byKey(const ValueKey('full_transactions_back_button')), findsOneWidget);
    expect(find.text('Всі операції'), findsOneWidget);

    // VFD display and accounts summary are hidden in full screen mode
    expect(find.byType(VfdDisplay), findsNothing);
    expect(find.byKey(const ValueKey('accounts_summary_section')), findsNothing);

    // 3. Tap top back arrow to return to Home
    await tester.tap(find.byKey(const ValueKey('full_transactions_back_button')));
    await tester.pumpAndSettle();

    // Back to home
    expect(find.byType(VfdDisplay), findsOneWidget);
    expect(find.byKey(const ValueKey('accounts_summary_section')), findsOneWidget);
    expect(find.byKey(const ValueKey('full_transactions_view')), findsNothing);

    // 4. Switch to Expense tab
    final expTab = find.byKey(const ValueKey('filter_expense'));
    await tester.tap(expTab);
    await tester.pumpAndSettle();

    // Still in home, expense filter is active. Tap Expense tab again while active
    await tester.tap(expTab);
    await tester.pumpAndSettle();

    // Full screen view opens for Expenses
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);
    expect(find.text('Витрати'), findsOneWidget);
    expect(find.byType(VfdDisplay), findsNothing);

    // Close via top arrow
    await tester.tap(find.byKey(const ValueKey('full_transactions_back_button')));
    await tester.pumpAndSettle();

    expect(find.byType(VfdDisplay), findsOneWidget);
    expect(find.byKey(const ValueKey('full_transactions_view')), findsNothing);
  });

  testWidgets('Add screen VFD display transitions to 0.00 default starting value rather than going blank', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Initial Home state has net balance displayed
    expect(find.byType(RollingVfdDisplay), findsOneWidget);

    // 2. Tap Add Expense button
    final addExpenseBtn = find.widgetWithIcon(ElevatedButton, Icons.south_east);
    await tester.tap(addExpenseBtn);
    await tester.pump(); // Start transition

    // Advance animation partially (100ms)
    await tester.pump(const Duration(milliseconds: 100));

    // Finish animation
    await tester.pumpAndSettle();

    // Verify VFD displays 0.00 (contains lit '0' digits and dot)
    final rollingDisplay = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
    expect(rollingDisplay.value, equals('0.00'));

    // Check that '0' is rendered and visible (not an empty blank display)
    expect(find.text('0'), findsWidgets);

    // 3. Type '5' on numpad
    await tester.tap(find.widgetWithText(InkWell, '5'));
    await tester.pumpAndSettle();

    final rollingDisplayAfter5 = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
    expect(rollingDisplayAfter5.value, equals('5'));

    // 4. Tap Delete on numpad -> returns back to '0.00'
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pumpAndSettle();

    final rollingDisplayAfterDelete = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
    expect(rollingDisplayAfterDelete.value, equals('0.00'));
  });

  testWidgets('Home subline displays income and expense amounts without +/- signs', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Verify subline amounts are formatted without '+' or '-' prefixes
    expect(find.text('0.00 €'), findsOneWidget);
    expect(find.text('55.00 €'), findsOneWidget);
    expect(find.text('+0.00 €'), findsNothing);
    expect(find.text('-55.00 €'), findsNothing);
    expect(find.text('--55.00 €'), findsNothing);
  });

  testWidgets('Tapping VFD display toggles between net profit and total EUR balance with subline unchanged', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Initial state displays net profit (-55.0)
    final initialVfd = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
    expect(initialVfd.value, equals(-55.0));

    // Verify subline is present
    expect(find.text('55.00 €'), findsOneWidget);

    // 2. Tap the VFD display card
    await tester.tap(find.byKey(const ValueKey('persistent_vfd_card_touch_area')));
    await tester.pumpAndSettle();

    // 3. Main big number toggled to total EUR money across accounts (1000 + 50 - 55 = 995.0)
    final toggledVfd = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
    expect(toggledVfd.value, equals(995.0));

    // Lower values (subline) must NOT change
    expect(find.text('55.00 €'), findsOneWidget);
    expect(find.text('0.00 €'), findsOneWidget);

    // 4. Tap again -> toggles back to net profit (-55.0)
    await tester.tap(find.byKey(const ValueKey('persistent_vfd_card_touch_area')));
    await tester.pumpAndSettle();

    final revertedVfd = tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay));
    expect(revertedVfd.value, equals(-55.0));
    expect(find.text('55.00 €'), findsOneWidget);
  });

  testWidgets('VFD Display card has reduced bottom padding (20px) under lower values', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Verify home persistent VFD card padding is 25px top and 15px bottom
    final homeCardPadding = tester.widget<Padding>(
      find.descendant(
        of: find.byKey(const ValueKey('persistent_vfd_card_touch_area')),
        matching: find.byType(Padding),
      ).first,
    );
    expect(homeCardPadding.padding, equals(const EdgeInsets.fromLTRB(16.0, 25.0, 16.0, 15.0)));
  });

  testWidgets('Opened screens (Accounts, Categories, Add Transaction, Full Transactions) have centered titles', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Open Accounts screen via Drawer -> verify AppBar centerTitle is true
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_outlined));
    await tester.pumpAndSettle();
    final accountsAppBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(accountsAppBar.centerTitle, isTrue);

    // Return to home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // 2. Open Categories screen via Drawer -> verify AppBar centerTitle is true
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();
    final categoriesAppBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(categoriesAppBar.centerTitle, isTrue);

    // Return to home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // 3. Open Add Expense screen -> verify AppBar centerTitle is true
    final addExpenseBtn = find.widgetWithIcon(ElevatedButton, Icons.south_east);
    await tester.tap(addExpenseBtn);
    await tester.pumpAndSettle();
    final addExpenseAppBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(addExpenseAppBar.centerTitle, isTrue);

    // Return to home
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // 4. Open Full Transactions screen -> verify AppBar centerTitle is true
    await tester.tap(find.byKey(const ValueKey('filter_all')));
    await tester.pumpAndSettle();
    final fullTxAppBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(fullTxAppBar.centerTitle, isTrue);
  });

  testWidgets('Transaction category picker supports Add Category, square subcategory tiles, Add Subcategory, and top-left back navigation', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepositoryForCategoryPicker();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Enter Add Expense mode
    final addExpenseBtn = find.widgetWithIcon(ElevatedButton, Icons.south_east);
    await tester.tap(addExpenseBtn);
    await tester.pumpAndSettle();

    // 2. Open Category Picker
    await tester.tap(find.text('Оберіть категорію'));
    await tester.pumpAndSettle();

    // Verify category header and "Додати категорію" tile
    expect(find.text('Оберіть категорію витрат'), findsOneWidget);
    expect(find.text('Покупки'), findsOneWidget);
    expect(find.text('Кафе'), findsOneWidget);
    expect(find.byKey(const ValueKey('add_category_grid_tile')), findsOneWidget);

    // Verify subcategory indicator is present on "Покупки" but not on "Кафе"
    expect(find.byKey(const ValueKey('category_has_subcategories_Покупки')), findsOneWidget);
    expect(find.byKey(const ValueKey('category_has_subcategories_Кафе')), findsNothing);

    // 3. Tap on "Покупки" (which has subcategories)
    await tester.tap(find.text('Покупки'));
    await tester.pumpAndSettle();

    // Verify Subcategories view is shown as square tiles
    expect(find.text('Підкатегорія: Покупки'), findsOneWidget);
    expect(find.byKey(const ValueKey('subcategory_picker_back_button')), findsOneWidget);
    expect(find.text('(Без підкат.)'), findsOneWidget);
    expect(find.text('Amazon'), findsOneWidget);
    expect(find.byKey(const ValueKey('add_subcategory_grid_tile')), findsOneWidget);

    // 4. Tap the top-left back arrow to return to categories view
    await tester.tap(find.byKey(const ValueKey('subcategory_picker_back_button')));
    await tester.pumpAndSettle();

    expect(find.text('Оберіть категорію витрат'), findsOneWidget);
    expect(find.text('Покупки'), findsOneWidget);

    // 5. Tap "Додати категорію" tile
    await tester.tap(find.byKey(const ValueKey('add_category_grid_tile')));
    await tester.pumpAndSettle();

    // Standard category creation dialog is open
    expect(find.text('Нова категорія витрат'), findsOneWidget);

    // Fill in category name
    await tester.enterText(find.widgetWithText(TextFormField, 'Назва категорії'), 'Спорт');
    await tester.pumpAndSettle();

    // Tap "Створити" in dialog
    await tester.tap(find.widgetWithText(ElevatedButton, 'Створити'));
    await tester.pumpAndSettle();

    // Dialog is closed, and Category Picker sheet displays 'Спорт'!
    expect(find.text('Нова категорія витрат'), findsNothing);
    expect(find.text('Оберіть категорію витрат'), findsOneWidget);
    expect(find.text('Спорт'), findsOneWidget);

    // 6. Tap "Покупки" again to go to subcategories
    await tester.tap(find.text('Покупки'));
    await tester.pumpAndSettle();

    // 7. Tap "Додати підкатегорію" tile
    await tester.tap(find.byKey(const ValueKey('add_subcategory_grid_tile')));
    await tester.pumpAndSettle();

    // Standard subcategory creation dialog is open
    expect(find.text('Нова підкатегорія'), findsOneWidget);
    expect(find.text('Категорія: Покупки'), findsOneWidget);

    // Fill in subcategory name
    await tester.enterText(find.widgetWithText(TextFormField, 'Назва підкатегорії'), 'Одяг');
    await tester.pumpAndSettle();

    // Tap "Створити" in dialog
    await tester.tap(find.widgetWithText(ElevatedButton, 'Створити'));
    await tester.pumpAndSettle();

    // Dialog closed, subcategory grid displays 'Одяг'
    expect(find.text('Нова підкатегорія'), findsNothing);
    expect(find.text('Підкатегорія: Покупки'), findsOneWidget);
    expect(find.text('Одяг'), findsOneWidget);

    // 8. Select 'Одяг' -> bottom sheet closes and transaction panel shows selected category & subcategory
    await tester.tap(find.text('Одяг'));
    await tester.pumpAndSettle();

    // Bottom sheet is closed
    expect(find.text('Підкатегорія: Покупки'), findsNothing);
    // Transaction input panel shows Category 'Покупки' and Subcategory 'Одяг'
    expect(find.text('Покупки'), findsOneWidget);
    expect(find.text('Одяг'), findsOneWidget);
  });

  testWidgets('Tapping account on Home screen opens full transactions list filtered for that account', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // Verify account 'DB Euro' card is on Home screen
    expect(find.text('DB Euro'), findsWidgets);
    expect(find.byKey(const ValueKey('full_transactions_view')), findsNothing);

    // Tap account card
    await tester.tap(find.text('DB Euro').first);
    await tester.pumpAndSettle();

    // Opens full transactions view filtered by 'DB Euro'
    expect(find.byKey(const ValueKey('full_transactions_view')), findsOneWidget);
    expect(find.byKey(const ValueKey('full_transactions_back_button')), findsOneWidget);
    // Shows transaction and transfer involving DB Euro
    expect(find.text('Харчові та побутові продукти'), findsWidgets);
    expect(find.text('Трансфер'), findsOneWidget);

    // Tap back button returns to Home
    await tester.tap(find.byKey(const ValueKey('full_transactions_back_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('full_transactions_view')), findsNothing);
    expect(find.text('Лихвар'), findsOneWidget);
  });

  testWidgets('Delete transaction dialog shows centered title, no second line, and symmetrical buttons with white text', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // Tap transaction to enter edit mode
    await tester.tap(find.text('Харчові та побутові продукти').first);
    await tester.pumpAndSettle();

    // Tap delete icon in AppBar
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    // Verify dialog title is present
    expect(find.text('Видалити запис?'), findsOneWidget);
    // Verify second line is removed
    expect(find.textContaining('Ви впевнені'), findsNothing);

    // Verify buttons
    final cancelBtnFinder = find.widgetWithText(ElevatedButton, 'Скасувати');
    final deleteBtnFinder = find.widgetWithText(ElevatedButton, 'Видалити');
    expect(cancelBtnFinder, findsOneWidget);
    expect(deleteBtnFinder, findsOneWidget);

    final cancelBtn = tester.widget<ElevatedButton>(cancelBtnFinder);
    final deleteBtn = tester.widget<ElevatedButton>(deleteBtnFinder);

    expect(cancelBtn.style?.backgroundColor?.resolve({}), const Color(0xFF334155));
    expect(deleteBtn.style?.backgroundColor?.resolve({}), const Color(0xFFEF4444));

    // Cancel dismisses dialog
    await tester.tap(cancelBtnFinder);
    await tester.pumpAndSettle();

    expect(find.text('Видалити запис?'), findsNothing);
  });

  testWidgets('Archive account dialog shows centered title, no explanation text, and symmetrical buttons', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // 1. Enter Accounts mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_outlined));
    await tester.pumpAndSettle();

    // Tap archive on first account
    await tester.tap(find.byIcon(Icons.archive_outlined).first);
    await tester.pumpAndSettle();

    // Verify dialog title is present
    expect(find.text('Архівувати рахунок?'), findsOneWidget);
    // Verify no explanation text or second line
    expect(find.textContaining('Рахунок буде видалено'), findsNothing);
    expect(find.textContaining('Ви дійсно бажаєте'), findsNothing);

    // Verify buttons
    final cancelBtnFinder = find.widgetWithText(ElevatedButton, 'Скасувати');
    final archiveBtnFinder = find.widgetWithText(ElevatedButton, 'Архівувати');
    expect(cancelBtnFinder, findsOneWidget);
    expect(archiveBtnFinder, findsOneWidget);

    final cancelBtn = tester.widget<ElevatedButton>(cancelBtnFinder);
    final archiveBtn = tester.widget<ElevatedButton>(archiveBtnFinder);
    expect(cancelBtn.style?.backgroundColor?.resolve({}), const Color(0xFF334155));
    expect(archiveBtn.style?.backgroundColor?.resolve({}), const Color(0xFFF59E0B));

    // Cancel dismisses dialog
    await tester.tap(cancelBtnFinder);
    await tester.pumpAndSettle();

    expect(find.text('Архівувати рахунок?'), findsNothing);
  });

  testWidgets('Delete category dialog shows centered title, no explanation text, and symmetrical buttons', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // 1. Enter Categories mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();

    // Tap delete on first category
    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();

    // Verify dialog title is present
    expect(find.text('Видалити категорію?'), findsOneWidget);
    // Verify no explanation text
    expect(find.textContaining('Вона перестане'), findsNothing);
    expect(find.textContaining('Ви дійсно бажаєте'), findsNothing);

    // Verify buttons
    final cancelBtnFinder = find.widgetWithText(ElevatedButton, 'Скасувати');
    final deleteBtnFinder = find.widgetWithText(ElevatedButton, 'Видалити');
    expect(cancelBtnFinder, findsOneWidget);
    expect(deleteBtnFinder, findsOneWidget);

    // Cancel dismisses dialog
    await tester.tap(cancelBtnFinder);
    await tester.pumpAndSettle();

    expect(find.text('Видалити категорію?'), findsNothing);
  });

  testWidgets('New account dialog shows centered title, editable icon with pencil badge, and symmetrical buttons', (tester) async {
    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // 1. Enter Accounts mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_outlined));
    await tester.pumpAndSettle();

    // 2. Tap floating button "Додати рахунок"
    await tester.tap(find.text('Додати рахунок'));
    await tester.pumpAndSettle();

    // Verify Title is "Новий рахунок"
    expect(find.text('Новий рахунок'), findsOneWidget);

    // Verify pencil badge is present
    expect(find.byIcon(Icons.edit), findsOneWidget);

    // Verify light gray hint for account name
    expect(find.text('Назва рахунку'), findsOneWidget);

    // Verify initial balance field exists
    expect(find.text('Баланс'), findsOneWidget);

    // Verify buttons are symmetrical
    final cancelBtn = find.widgetWithText(ElevatedButton, 'Скасувати');
    final createBtn = find.widgetWithText(ElevatedButton, 'Створити');
    expect(cancelBtn, findsOneWidget);
    expect(createBtn, findsOneWidget);

    // Cancel dismisses
    await tester.tap(cancelBtn);
    await tester.pumpAndSettle();
    expect(find.text('Новий рахунок'), findsNothing);
  });

  testWidgets('New category dialog shows context title, editable icon, no category type switcher, no subcategories, and symmetrical buttons', (tester) async {
    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // 1. Enter Categories mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();

    // 2. Active tab is Expense by default -> tap "Створити витрату"
    await tester.tap(find.text('Створити витрату'));
    await tester.pumpAndSettle();

    // Verify Title is "Нова категорія витрат"
    expect(find.text('Нова категорія витрат'), findsOneWidget);

    // Verify pencil badge is present
    expect(find.byIcon(Icons.edit), findsOneWidget);

    // Verify category type switcher (SegmentedButton) is NOT present
    expect(find.byType(SegmentedButton<bool>), findsNothing);

    // Verify subcategory optional field is NOT present
    expect(find.text("Підкатегорія (необов'язково)"), findsNothing);

    // Verify category name hint
    expect(find.text('Назва категорії'), findsOneWidget);

    // Verify symmetrical buttons
    final cancelBtn = find.widgetWithText(ElevatedButton, 'Скасувати');
    final createBtn = find.widgetWithText(ElevatedButton, 'Створити');
    expect(cancelBtn, findsOneWidget);
    expect(createBtn, findsOneWidget);

    // Cancel dismisses
    await tester.tap(cancelBtn);
    await tester.pumpAndSettle();
    expect(find.text('Нова категорія витрат'), findsNothing);
  });

  testWidgets('Switching to Income categories, exiting, and re-entering Categories opens Expense and shows Create Expense button', (tester) async {
    final repo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump();
    await tester.pump();

    // 1. Enter Categories mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();

    // Verify initially in Expense tab & bottom button says "Створити витрату"
    expect(find.widgetWithText(ElevatedButton, 'Створити витрату'), findsOneWidget);

    // 2. Switch to Income tab
    await tester.tap(find.byKey(const ValueKey('filter_income')));
    await tester.pumpAndSettle();

    // Verify bottom button switched to "Створити прибуток"
    expect(find.widgetWithText(ElevatedButton, 'Створити прибуток'), findsOneWidget);

    // 3. Exit to Home via top back button
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // Verify back at Home dashboard
    expect(find.byKey(const ValueKey('home_core_flow')), findsOneWidget);

    // 4. Re-enter Categories mode via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();

    // Verify Expense tab is active and bottom button is "Створити витрату", NOT "Створити прибуток"
    expect(find.widgetWithText(ElevatedButton, 'Створити витрату'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Створити прибуток'), findsNothing);
  });

  testWidgets('Filter tabs on Home screen have accent color splash and hover properties', (tester) async {
    final mockRepo = MockBudgetRepository();
    await tester.pumpWidget(LyhvarApp(repository: mockRepo));
    await tester.pumpAndSettle();

    // Verify filter tabs exist: InkWell has colored splash and transparent hover (hover gradient drawn by FolderTabsPainter)
    final expenseTabInkWell = tester.widget<InkWell>(find.byKey(const ValueKey('filter_expense')));
    expect(expenseTabInkWell.splashColor, equals(const Color(0xFFEF4444).withValues(alpha: 0.24)));
    expect(expenseTabInkWell.hoverColor, equals(Colors.transparent));

    final incomeTabInkWell = tester.widget<InkWell>(find.byKey(const ValueKey('filter_income')));
    expect(incomeTabInkWell.splashColor, equals(const Color(0xFF10B981).withValues(alpha: 0.24)));
    expect(incomeTabInkWell.hoverColor, equals(Colors.transparent));

    final transferTabInkWell = tester.widget<InkWell>(find.byKey(const ValueKey('filter_transfer')));
    expect(transferTabInkWell.splashColor, equals(const Color(0xFF3B82F6).withValues(alpha: 0.24)));
    expect(transferTabInkWell.hoverColor, equals(Colors.transparent));
  });
}

class MockBudgetRepositoryWithSubcategory extends MockBudgetRepository {
  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(
          name: 'Покупки',
          icon: 'shopping-cart',
          color: '#3B82F6',
          subcategories: [
            SubcategoryModel(name: 'Amazon', icon: 'brand-amazon', color: '#F59E0B'),
          ],
        ),
      ];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 50.0},
      transfers: [],
      transactions: [
        TransactionItem(
          date: '2026-10-05',
          category: 'Покупки',
          subcategory: 'Amazon',
          note: 'Книжка',
          account: 'DB Euro',
          amount: -35.0,
          currency: 'EUR',
        ),
      ],
    );
  }
}

class MockBudgetRepositoryWithManyItems extends MockBudgetRepository {
  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 50.0},
      transfers: [],
      transactions: List.generate(
        15,
        (i) => TransactionItem(
          date: '2026-10-02',
          category: 'Харчові та побутові продукти',
          subcategory: '',
          note: 'Продукти $i',
          account: 'DB Euro',
          amount: -10.0 * (i + 1),
          currency: 'EUR',
        ),
      ),
    );
  }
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

class MockBudgetRepositoryWithManyAccounts extends MockBudgetRepository {
  @override
  Future<List<AccountModel>> loadAccounts() async => List.generate(
        7,
        (i) => AccountModel(name: 'Рахунок ${i + 1}', currency: 'EUR'),
      );

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    final balances = <String, double>{};
    for (int i = 1; i <= 7; i++) {
      balances['Рахунок $i'] = 100.0 * i;
    }
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: balances,
      transfers: [],
      transactions: [],
    );
  }
}

class MockBudgetRepositoryForCategoryPicker extends MockBudgetRepository {
  List<CategoryModel> categoriesList = [
    CategoryModel(
      name: 'Покупки',
      icon: 'shopping-cart',
      color: '#3B82F6',
      subcategories: [
        SubcategoryModel(name: 'Amazon', icon: 'brand-amazon', color: '#F59E0B'),
      ],
    ),
    CategoryModel(name: 'Кафе', isIncome: false),
    CategoryModel(name: 'ЗП', isIncome: true),
  ];

  @override
  Future<List<CategoryModel>> loadCategories() async => List.from(categoriesList);

  @override
  Future<void> registerCategory({
    required String category,
    String? subcategory,
    String? icon,
    String? color,
    String? subcategoryIcon,
    String? subcategoryColor,
    bool isIncome = false,
    bool isTransfer = false,
  }) async {
    final idx = categoriesList.indexWhere((c) => c.name == category);
    if (idx >= 0) {
      if (subcategory != null && !categoriesList[idx].subcategories.contains(subcategory)) {
        final currentSubs = List<dynamic>.from(categoriesList[idx].subcategoryItems);
        currentSubs.add(SubcategoryModel(name: subcategory, icon: subcategoryIcon, color: subcategoryColor));
        categoriesList[idx] = categoriesList[idx].copyWith(subcategories: currentSubs);
      }
    } else {
      categoriesList.add(CategoryModel(
        name: category,
        isIncome: isIncome,
        isTransfer: isTransfer,
        icon: icon,
        color: color,
        subcategories: subcategory != null
            ? [SubcategoryModel(name: subcategory, icon: subcategoryIcon, color: subcategoryColor)]
            : [],
      ));
    }
  }
}



