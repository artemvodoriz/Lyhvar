import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/widgets/transaction_input_panel.dart';

class _MockDualPaneRepository implements IBudgetRepository {
  final MonthlyBudget budget;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;

  _MockDualPaneRepository({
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
  Future<Map<String, String>> getCreditFirstPaymentMonths() async => {};

  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async => {};

  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

_MockDualPaneRepository _createSampleRepo() {
  const mainBank = AccountModel(name: 'Main Bank', currency: 'EUR');
  const secondaryCash = AccountModel(name: 'Secondary Cash', currency: 'EUR');
  final foodCat = CategoryModel(name: 'Food', color: '#EF4444');

  final budget = MonthlyBudget(
    monthId: '2026-10',
    title: 'Жовтень 2026',
    openingBalances: {'Main Bank': 1200.0, 'Secondary Cash': 300.0},
    transactions: [
      const TransactionItem(
        date: '2026-10-05',
        category: 'Food',
        subcategory: 'Groceries',
        note: 'Supermarket',
        account: 'Main Bank',
        amount: -50.0,
        currency: 'EUR',
      ),
      const TransactionItem(
        date: '2026-10-06',
        category: 'Food',
        subcategory: 'Coffee',
        note: 'Cafe',
        account: 'Secondary Cash',
        amount: -20.0,
        currency: 'EUR',
      ),
    ],
    transfers: [],
    taxAllowances: [],
  );

  return _MockDualPaneRepository(
    budget: budget,
    accounts: [mainBank, secondaryCash],
    categories: [foodCat],
  );
}

void main() {
  testWidgets('HomeScreen switches between single-pane (<860dp) and dual-pane (>=860dp)', (tester) async {
    final repo = _createSampleRepo();

    // Wide desktop / unfolded dual-screen size (880x860 -> two 439x860 Duo panes)
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home_dual_pane_flow')), findsOneWidget);
    expect(find.byKey(const ValueKey('dual_pane_left_accounts')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_core_flow')), findsNothing);
    expect(find.textContaining('Groceries'), findsOneWidget);
    expect(tester.getRect(find.byKey(const ValueKey('dual_pane_left_accounts'))).width, closeTo(440.0, 0.1));

    // Narrow mobile size
    tester.view.physicalSize = const Size(430, 860);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home_core_flow')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_dual_pane_flow')), findsNothing);
  });

  testWidgets('Dual-pane mode keeps right feed visible while opening expense input on left pane', (tester) async {
    tester.view.physicalSize = const Size(920, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    // Tap Expense button in Left Pane bottom bar
    await tester.tap(find.byTooltip('Додати витрату'));
    await tester.pumpAndSettle();

    expect(find.byType(TransactionInputPanel), findsOneWidget);
    // Right Pane feed remains visible simultaneously
    expect(find.textContaining('Groceries'), findsOneWidget);
  });

  testWidgets('Dual-pane mode filters right pane in place when tapping an account card', (tester) async {
    tester.view.physicalSize = const Size(920, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Secondary Cash').first);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dual_pane_account_filter_Secondary Cash')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_dual_pane_flow')), findsOneWidget);
    expect(find.textContaining('Coffee'), findsOneWidget);

    // Clear filter back to standard feed tabs
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dual_pane_account_filter_Secondary Cash')), findsNothing);
    expect(find.textContaining('Groceries'), findsOneWidget);
  });

  testWidgets('Dual-pane mode respects vertical foldable hinge DisplayFeature bounds', (tester) async {
    tester.view.physicalSize = const Size(1000, 860);
    tester.view.devicePixelRatio = 1.0;
    tester.view.displayFeatures = const [
      ui.DisplayFeature(
        bounds: Rect.fromLTWH(460, 0, 20, 860),
        type: ui.DisplayFeatureType.hinge,
        state: ui.DisplayFeatureState.postureHalfOpened,
      ),
    ];
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetDisplayFeatures);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    final leftPaneBox = tester.getRect(find.byKey(const ValueKey('dual_pane_left_accounts')));
    expect(leftPaneBox.width, closeTo(460.0, 0.1));
  });

  testWidgets('AppBar layout toggle switches between dual-pane (with ShaderMask) and single-pane preview', (tester) async {
    tester.view.physicalSize = const Size(920, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home_dual_pane_flow')), findsOneWidget);
    expect(find.byType(ShaderMask), findsWidgets);

    final toggleBtn = find.byKey(const ValueKey('toggle_layout_mode_button'));
    expect(toggleBtn, findsOneWidget);

    await tester.tap(toggleBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home_core_flow')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_dual_pane_flow')), findsNothing);
    expect(find.byType(ShaderMask), findsWidgets);

    await tester.tap(toggleBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home_dual_pane_flow')), findsOneWidget);
  });
}
