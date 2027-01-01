import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/business_asset.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';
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
  Future<List<BusinessAsset>> loadAssets() async => [];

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
  Future<void> updateTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem oldTransaction,
    required TransactionItem newTransaction,
  }) async {}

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
    expect(find.byKey(const ValueKey('dual_pane_feed_pane')), findsOneWidget);
    expect(find.byKey(const ValueKey('dual_pane_control_accounts')), findsOneWidget);
    expect(find.byKey(const ValueKey('home_core_flow')), findsNothing);
    expect(find.textContaining('Groceries'), findsOneWidget);
    final feedRect = tester.getRect(find.byKey(const ValueKey('dual_pane_feed_pane')));
    final controlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_control_pane')));
    expect(feedRect.width, closeTo(440.0, 0.1));
    expect(controlRect.width, closeTo(440.0, 0.1));
    expect(feedRect.right, lessThanOrEqualTo(controlRect.left));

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

  testWidgets('Dual-pane mode filters left feed pane in place when tapping an account card on right pane', (tester) async {
    tester.view.physicalSize = const Size(920, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    final accountCardText = find.descendant(
      of: find.byKey(const ValueKey('dual_pane_control_accounts')),
      matching: find.text('Secondary Cash'),
    );
    await tester.tap(accountCardText.first);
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

    final leftFeedBox = tester.getRect(find.byKey(const ValueKey('dual_pane_feed_pane')));
    final rightControlBox = tester.getRect(find.byKey(const ValueKey('dual_pane_control_pane')));
    expect(leftFeedBox.width, closeTo(460.0, 0.1));
    expect(rightControlBox.left, closeTo(480.0, 0.1));
  });

  testWidgets('Dual-pane AccountsScreen shows feed on left and accounts + add button on right, filtering on tap', (tester) async {
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.accounts),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('accounts_dual_pane_flow')), findsOneWidget);
    final feedRect = tester.getRect(find.byKey(const ValueKey('dual_pane_accounts_feed_pane')));
    final controlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_accounts_control_pane')));
    expect(feedRect.width, closeTo(440.0, 0.1));
    expect(controlRect.width, closeTo(440.0, 0.1));
    expect(feedRect.right, lessThanOrEqualTo(controlRect.left));

    final secondaryCashInRight = find.descendant(
      of: find.byKey(const ValueKey('dual_pane_accounts_control_pane')),
      matching: find.text('Secondary Cash'),
    );
    expect(secondaryCashInRight, findsOneWidget);

    await tester.tap(secondaryCashInRight);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dual_pane_account_filter_Secondary Cash')), findsOneWidget);
    expect(find.byKey(const ValueKey('accounts_dual_pane_flow')), findsOneWidget);
    expect(find.textContaining('Coffee'), findsOneWidget);
  });

  testWidgets('Dual-pane CategoriesScreen shows feed on left and categories + add button on right, filtering on tap', (tester) async {
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.categories),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('categories_dual_pane_flow')), findsOneWidget);
    final feedRect = tester.getRect(find.byKey(const ValueKey('dual_pane_categories_feed_pane')));
    final controlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_categories_control_pane')));
    expect(feedRect.width, closeTo(440.0, 0.1));
    expect(controlRect.width, closeTo(440.0, 0.1));
    expect(feedRect.right, lessThanOrEqualTo(controlRect.left));

    final foodCatInRight = find.descendant(
      of: find.byKey(const ValueKey('dual_pane_categories_control_pane')),
      matching: find.text('Food'),
    );
    expect(foodCatInRight, findsOneWidget);

    await tester.tap(foodCatInRight);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dual_pane_category_filter_Food')), findsOneWidget);
    expect(find.byKey(const ValueKey('categories_dual_pane_flow')), findsOneWidget);
    expect(find.textContaining('Groceries'), findsOneWidget);
  });

  testWidgets('Dual-pane ChartsScreen shows feed on left and charts on right, filtering on category tap', (tester) async {
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.charts),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('charts_dual_pane_flow')), findsOneWidget);
    final feedRect = tester.getRect(find.byKey(const ValueKey('dual_pane_charts_feed_pane')));
    final controlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_charts_control_pane')));
    expect(feedRect.width, closeTo(440.0, 0.1));
    expect(controlRect.width, closeTo(440.0, 0.1));
    expect(feedRect.right, lessThanOrEqualTo(controlRect.left));

    final foodInCharts = find.descendant(
      of: find.byKey(const ValueKey('dual_pane_charts_control_pane')),
      matching: find.text('Food'),
    );
    expect(foodInCharts, findsOneWidget);

    await tester.ensureVisible(foodInCharts);
    await tester.tap(foodInCharts);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dual_pane_charts_category_filter_Food')), findsOneWidget);
    expect(find.textContaining('Groceries'), findsOneWidget);
  });

  testWidgets('Dual-pane ExportScreen shows live report preview on left and export controls on right', (tester) async {
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.export),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('export_dual_pane_flow')), findsOneWidget);
    final previewRect = tester.getRect(find.byKey(const ValueKey('dual_pane_export_preview_pane')));
    final controlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_export_control_pane')));
    expect(previewRect.width, closeTo(440.0, 0.1));
    expect(controlRect.width, closeTo(440.0, 0.1));
    expect(previewRect.right, lessThanOrEqualTo(controlRect.left));

    expect(find.text('Lyhvar_2026-10.xlsx'), findsOneWidget);
    expect(find.text('Summary'), findsOneWidget);
    expect(find.text('2026-10'), findsWidgets);
  });

  testWidgets('Dual-pane BusinessHub renders BusinessHubView on left with transparent ShaderMask and controls on right', (tester) async {
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.businessHub),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home_dual_pane_flow')), findsOneWidget);
    final feedRect = tester.getRect(find.byKey(const ValueKey('dual_pane_feed_pane')));
    final controlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_control_pane')));
    expect(feedRect.width, closeTo(440.0, 0.1));
    expect(controlRect.width, closeTo(440.0, 0.1));
    expect(find.byKey(const ValueKey('business_hub_view')), findsOneWidget);
  });

  testWidgets('macOS places control pane on left and feed pane on right, while iOS/Android keeps feed on left', (tester) async {
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark().copyWith(platform: TargetPlatform.macOS),
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    final macControlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_control_pane')));
    final macFeedRect = tester.getRect(find.byKey(const ValueKey('dual_pane_feed_pane')));
    expect(macControlRect.left, closeTo(0.0, 0.1));
    expect(macControlRect.right, lessThanOrEqualTo(macFeedRect.left));

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark().copyWith(platform: TargetPlatform.iOS),
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    final iosControlRect = tester.getRect(find.byKey(const ValueKey('dual_pane_control_pane')));
    final iosFeedRect = tester.getRect(find.byKey(const ValueKey('dual_pane_feed_pane')));
    expect(iosFeedRect.left, closeTo(0.0, 0.1));
    expect(iosFeedRect.right, lessThanOrEqualTo(iosControlRect.left));
  });

  testWidgets('Dual-pane tapping two entries sequentially returns to home on back and save', (tester) async {
    tester.view.physicalSize = const Size(880, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _createSampleRepo();
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark().copyWith(platform: TargetPlatform.macOS),
      home: HomeScreen(repository: repo, initialShellMode: AppShellMode.home),
    ));
    await tester.pumpAndSettle();

    // Tap first entry, then immediately tap second entry while still in edit mode
    await tester.tap(find.textContaining('Groceries'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionInputPanel), findsOneWidget);

    await tester.tap(find.textContaining('Coffee'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionInputPanel), findsOneWidget);

    // Pressing Back must return to Home instead of opening a blank new-entry form
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionInputPanel), findsNothing);

    // Repeat and Save the last selected entry: must also return to Home
    await tester.tap(find.textContaining('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Coffee'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionInputPanel), findsOneWidget);

    final saveButton = find.text('save_changes'.tr());
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.byType(TransactionInputPanel), findsNothing);
  });
}
