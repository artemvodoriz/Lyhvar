import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/business_asset.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';

class _FakeFeedRepo implements IBudgetRepository {
  MonthlyBudget? budget;
  List<AccountModel> accounts = [
    const AccountModel(name: 'DB Euro', currency: 'EUR'),
    const AccountModel(name: 'Гаманець', currency: 'EUR', isCash: true),
  ];
  List<CategoryModel> categories = [
    CategoryModel(name: 'Продукти', icon: 'shopping_cart', color: '#EF4444'),
  ];

  _FakeFeedRepo(this.budget);

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => budget;
  @override
  Future<void> saveMonth(MonthlyBudget budget) async => this.budget = budget;
  @override
  Future<List<String>> listAvailableMonths() async => [budget?.monthId ?? '2026-11'];
  @override
  Future<List<AccountModel>> loadAccounts() async => accounts;
  @override
  Future<void> saveAccounts(List<AccountModel> accounts) async => this.accounts = accounts;
  @override
  Future<List<CategoryModel>> loadCategories() async => categories;
  @override
  Future<void> saveCategories(List<CategoryModel> categories) async => this.categories = categories;
  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];
  @override
  Future<List<BusinessAsset>> loadAssets() async => [];
  @override
  Future<MonthlyBudget> createEmptyMonth(String monthId) async => budget ?? MonthlyBudget(monthId: monthId, title: monthId, openingBalances: const {}, transfers: const [], transactions: const []);
  @override
  Future<double> getCreditPaidAmount(String accountName, [String? monthId]) async => 0.0;
  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};
  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async => {};
  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async => {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Transfers appear in sequential order with transactions in HomeScreen feed', (tester) async {
    // Deterministic chronological IDs with timestamp suffix: tx1 < tr < tx2
    const tx1Id = 'tx_100000000001';
    const trId = 'tr_100000000002';
    const tx2Id = 'tx_100000000003';

    final budget = MonthlyBudget(
      monthId: '2026-11',
      title: 'Листопад 2026',
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 100.0},
      transactions: [
        TransactionItem(
          id: tx1Id,
          date: '2026-11-03',
          category: 'Продукти',
          note: 'Ранкова кава',
          account: 'DB Euro',
          amount: -3.50,
        ),
        TransactionItem(
          id: tx2Id,
          date: '2026-11-03',
          category: 'Продукти',
          note: 'Вечірня вечеря',
          account: 'DB Euro',
          amount: -25.00,
        ),
      ],
      transfers: [
        TransferItem(
          id: trId,
          date: '2026-11-03',
          description: 'Трансфер коштів: Денне зняття',
          fromAccount: 'DB Euro',
          toAccount: 'Гаманець',
          amount: 50.0,
        ),
      ],
    );

    final repo = _FakeFeedRepo(budget);

    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-11',
        ),
      ),
    );

    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Verify all 3 cards exist
    expect(find.textContaining('Вечірня вечеря'), findsOneWidget);
    expect(find.textContaining('Денне зняття'), findsOneWidget);
    expect(find.textContaining('Ранкова кава'), findsOneWidget);

    // Verify vertical order on screen:
    // Top: Вечірня вечеря (tx2Id, latest)
    // Middle: Денне зняття (trId, middle)
    // Bottom: Ранкова кава (tx1Id, earliest)
    final tx2Pos = tester.getTopLeft(find.textContaining('Вечірня вечеря')).dy;
    final trPos = tester.getTopLeft(find.textContaining('Денне зняття')).dy;
    final tx1Pos = tester.getTopLeft(find.textContaining('Ранкова кава')).dy;

    expect(tx2Pos, lessThan(trPos), reason: 'Latest transaction should be above transfer');
    expect(trPos, lessThan(tx1Pos), reason: 'Transfer should be above earlier transaction');
  });
}
