import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/widgets/transfer_icon.dart';
import 'package:lyhvar/widgets/transfer_input_panel.dart';
import 'package:lyhvar/screens/categories_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';

class MockTransferCategoriesRepository implements IBudgetRepository {
  List<CategoryModel> categories = [
    CategoryModel(name: 'Харчування', isIncome: false, isTransfer: false),
    CategoryModel(name: 'Зарплата', isIncome: true, isTransfer: false),
    CategoryModel(name: 'Трансфер коштів', isIncome: false, isTransfer: true),
    CategoryModel(name: 'Продаж валюти', isIncome: false, isTransfer: true),
  ];

  CategoryModel? lastRegisteredCategory;

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'Гаманець', currency: 'EUR'),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => List.from(categories);

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 1.0,
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 200.0},
      transfers: [
        TransferItem(
          date: '2026-10-15',
          description: 'Трансфер коштів: Заощадження',
          fromAccount: 'Гаманець',
          toAccount: 'DB Euro',
          amount: 50.0,
          currency: 'EUR',
        ),
      ],
      transactions: [],
    );
  }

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
    final newCat = CategoryModel(
      name: category,
      icon: icon,
      color: color,
      isIncome: isIncome,
      isTransfer: isTransfer,
    );
    categories.add(newCat);
    lastRegisteredCategory = newCat;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('CategoriesScreen displays 3 tabs and switches between Expenses, Incomes, and Transfers',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockTransferCategoriesRepository();
    await tester.pumpWidget(MaterialApp(home: CategoriesScreen(repository: repo)));
    await tester.pumpAndSettle();

    // Verify 3 tabs exist
    expect(find.byKey(const ValueKey('filter_expense')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter_income')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter_transfer')), findsOneWidget);

    // Initial tab is Expenses
    expect(find.text('Харчування'), findsOneWidget);
    expect(find.text('Зарплата'), findsNothing);
    expect(find.text('Трансфер коштів'), findsNothing);

    // Switch to Incomes
    await tester.tap(find.byKey(const ValueKey('filter_income')));
    await tester.pumpAndSettle();
    expect(find.text('Харчування'), findsNothing);
    expect(find.text('Зарплата'), findsOneWidget);
    expect(find.text('Трансфер коштів'), findsNothing);

    // Switch to Transfers
    await tester.tap(find.byKey(const ValueKey('filter_transfer')));
    await tester.pumpAndSettle();
    expect(find.text('Харчування'), findsNothing);
    expect(find.text('Зарплата'), findsNothing);
    expect(find.text('Трансфер коштів'), findsOneWidget);
    expect(find.text('Продаж валюти'), findsOneWidget);
  });

  testWidgets('Transfer card in Home feed shows category title, note, and account pills with arrow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockTransferCategoriesRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Verify transfer category title
    expect(find.text('Трансфер коштів'), findsOneWidget);

    // Verify amount (always shows both sent and received amounts)
    expect(find.text('50.00 € ➔ 50.00 €'), findsOneWidget);

    // Verify note is extracted and displayed
    expect(find.textContaining('Заощадження'), findsOneWidget);

    // Verify both account badges are present
    expect(find.text('Гаманець'), findsWidgets);
    expect(find.text('DB Euro'), findsWidgets);

    // Verify arrow between accounts
    expect(find.byIcon(Icons.arrow_forward), findsOneWidget);
  });

  testWidgets('Transfer categories are strictly excluded from Add Expense category picker',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockTransferCategoriesRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Tap Add Expense
    await tester.tap(find.widgetWithIcon(ElevatedButton, Icons.south_east));
    await tester.pumpAndSettle();

    // Open category picker
    await tester.tap(find.text('Оберіть категорію'));
    await tester.pumpAndSettle();

    // Verify Expense category is shown
    expect(find.text('Харчування'), findsOneWidget);

    // Verify Transfer categories are strictly NOT shown
    expect(find.text('Трансфер коштів'), findsNothing);
    expect(find.text('Продаж валюти'), findsNothing);
  });

  testWidgets('Transfer category picker in Add Transfer shows 4-column GridView with Add Category tile and excludes expense categories',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockTransferCategoriesRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Enter Add Transfer Step 1
    final homeTransferBtn = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));
    await tester.tap(homeTransferBtn);
    await tester.pumpAndSettle();

    // Select source account
    final fromBtn = find.descendant(
      of: find.byType(TransferInputPanel),
      matching: find.text('Оберіть рахунок'),
    ).first;
    await tester.tap(fromBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // Type amount '5'
    await tester.tap(find.widgetWithText(InkWell, '5'));
    await tester.pumpAndSettle();

    // Tap transfer type picker button directly on the screen (middle button)
    await tester.tap(find.text('Трансфер коштів').first);
    await tester.pumpAndSettle();

    // Verify title
    expect(find.text('Оберіть тип переказу'), findsOneWidget);

    // Verify transfer categories exist in grid
    expect(find.descendant(of: find.byType(GridView), matching: find.text('Трансфер коштів')), findsOneWidget);
    expect(find.descendant(of: find.byType(GridView), matching: find.text('Продаж валюти')), findsOneWidget);

    // Verify Expense categories are NOT present in transfer picker
    expect(find.text('Харчування'), findsNothing);

    // Verify Add Category tile exists
    expect(find.byKey(const ValueKey('add_category_grid_tile')), findsOneWidget);
  });

  testWidgets('Switching categories from Transfers to Expenses changes bottom button color to red, not green',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockTransferCategoriesRepository();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Open Categories screen via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pumpAndSettle();

    // Initial tab is Expenses -> button is Red (0xFFEF4444)
    var btnFinder = find.widgetWithText(ElevatedButton, 'Створити витрату');
    expect(btnFinder, findsOneWidget);
    var btn = tester.widget<ElevatedButton>(btnFinder);
    expect((btn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, const Color(0xFFEF4444));

    // Switch to Transfers tab -> button is Blue (0xFF3B82F6)
    await tester.tap(find.byKey(const ValueKey('filter_transfer')));
    await tester.pumpAndSettle();

    btnFinder = find.widgetWithText(ElevatedButton, 'Створити переказ');
    expect(btnFinder, findsOneWidget);
    btn = tester.widget<ElevatedButton>(btnFinder);
    expect((btn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, const Color(0xFF3B82F6));

    // Switch from Transfers directly to Expenses tab -> button MUST be Red (0xFFEF4444), NOT Green!
    await tester.tap(find.byKey(const ValueKey('filter_expense')));
    await tester.pumpAndSettle();

    btnFinder = find.widgetWithText(ElevatedButton, 'Створити витрату');
    expect(btnFinder, findsOneWidget);
    btn = tester.widget<ElevatedButton>(btnFinder);
    expect((btn.style?.shape?.resolve({}) as RoundedRectangleBorder).side.color, const Color(0xFFEF4444));
  });
}

