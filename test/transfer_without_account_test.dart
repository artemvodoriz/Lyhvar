import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';
import 'package:lyhvar/widgets/transfer_icon.dart';

class MockBudgetRepository implements IBudgetRepository {
  MonthlyBudget budget;
  TransferItem? lastAddedTransfer;
  TransferItem? lastUpdatedTransfer;

  MockBudgetRepository({required this.budget});

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'Cash', currency: 'EUR'),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => [];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => budget;

  @override
  Future<void> addTransfer({required String monthId, required TransferItem transfer}) async {
    lastAddedTransfer = transfer;
    budget.transfers.add(transfer);
  }

  @override
  Future<void> updateTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem oldTransfer,
    required TransferItem newTransfer,
  }) async {
    lastUpdatedTransfer = newTransfer;
    budget.transfers[transferIndex] = newTransfer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Allows adding transfer without account (-) and without entering toAmount', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final initialBudget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'DB Euro': 1000.0, 'Cash': 500.0},
      transfers: [],
      transactions: [],
    );
    final repo = MockBudgetRepository(budget: initialBudget);

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // 1. Find Transfer button on bottom bar via TransferIcon ancestor
    final homeTransferBtnFinder = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));
    expect(homeTransferBtnFinder, findsOneWidget);
    await tester.tap(homeTransferBtnFinder);
    await tester.pumpAndSettle();

    // 2. In Step 1, enter amount: 1 5 0 using numpad
    await tester.tap(find.widgetWithText(InkWell, '1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, '5').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, '0').last);
    await tester.pumpAndSettle();

    // 3. Pick source account
    await tester.tap(find.text('Оберіть рахунок').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro'));
    await tester.pumpAndSettle();

    // 4. Tap Next in bottom bar
    final nextBtn = find.ancestor(of: find.byIcon(Icons.arrow_forward), matching: find.byType(ElevatedButton));
    expect(nextBtn, findsOneWidget);
    await tester.tap(nextBtn);
    await tester.pumpAndSettle();

    // 5. In Step 2, tap destination account picker
    await tester.tap(find.text('Оберіть рахунок').first);
    await tester.pumpAndSettle();

    // Select "Без рахунку (-)"
    await tester.tap(find.text('Без рахунку (-)'));
    await tester.pumpAndSettle();

    // Verify subline displays "Без зарахування (-)"
    expect(find.text('without_crediting'.tr()), findsOneWidget);

    // 6. Notice we do NOT type any digits into Step 2!
    // The bottom bar button should be ENABLED!
    final saveTransferBtnFinder = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));
    expect(saveTransferBtnFinder, findsOneWidget);
    final saveBtnWidget = tester.widget<ElevatedButton>(saveTransferBtnFinder);
    expect(saveBtnWidget.onPressed, isNotNull);

    // Tap Save
    await tester.tap(saveTransferBtnFinder);
    await tester.pumpAndSettle();

    // Verify transfer was saved with toAccount = '-' and amount = -150.0
    expect(repo.lastAddedTransfer, isNotNull);
    expect(repo.lastAddedTransfer!.fromAccount, 'DB Euro');
    expect(repo.lastAddedTransfer!.toAccount, '-');
    expect(repo.lastAddedTransfer!.amount, -150.0);
  });

  testWidgets('Allows editing existing transfer without account (-) and saving directly without entering toAmount', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final existingTransfer = TransferItem(
      date: '2026-10-05',
      description: 'Трансфер коштів',
      fromAccount: 'DB Euro',
      toAccount: '-',
      amount: -200.0,
      currency: 'EUR',
    );

    final initialBudget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'DB Euro': 1000.0, 'Cash': 500.0},
      transfers: [existingTransfer],
      transactions: [],
    );
    final repo = MockBudgetRepository(budget: initialBudget);

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Tap on the existing transfer item in the feed to edit it
    final transferTile = find.text('Трансфер коштів');
    expect(transferTile, findsOneWidget);
    await tester.tap(transferTile);
    await tester.pumpAndSettle();

    // In Step 1, tap Next
    final nextBtn = find.ancestor(of: find.byIcon(Icons.arrow_forward), matching: find.byType(ElevatedButton));
    expect(nextBtn, findsOneWidget);
    await tester.tap(nextBtn);
    await tester.pumpAndSettle();

    // In Step 2, toAccount is already '-', toAmount is '0'
    expect(find.text('without_crediting'.tr()), findsOneWidget);

    // Save button 'save_changes'.tr() should be ENABLED directly!
    final saveBtnFinder = find.ancestor(of: find.byType(TransferIcon), matching: find.byType(ElevatedButton));
    expect(saveBtnFinder, findsOneWidget);
    final saveBtnWidget = tester.widget<ElevatedButton>(saveBtnFinder);
    expect(saveBtnWidget.onPressed, isNotNull);

    // Tap Save Changes
    await tester.tap(saveBtnFinder);
    await tester.pumpAndSettle();

    // Verify transfer was updated cleanly
    expect(repo.lastUpdatedTransfer, isNotNull);
    expect(repo.lastUpdatedTransfer!.toAccount, '-');
    expect(repo.lastUpdatedTransfer!.amount, -200.0);
  });
}
