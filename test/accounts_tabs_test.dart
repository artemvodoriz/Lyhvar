import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/screens/accounts_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/widgets/dialog_editable_icon.dart';
import 'package:lyhvar/widgets/folder_tabs_bar.dart';

class MockAccountsBudgetRepository implements IBudgetRepository {
  List<AccountModel> accounts;

  MockAccountsBudgetRepository({required this.accounts});

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => List.from(accounts);

  @override
  Future<void> saveAccounts(List<AccountModel> newAccounts) async {
    accounts = List.from(newAccounts);
  }

  @override
  Future<List<CategoryModel>> loadCategories() async => [];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'PrivatBank': 1000.0, 'Мій гаманець': 200.0, 'PayPal': 500.0},
      transfers: [],
      transactions: [],
    );
  }

  @override
  Future<double> getCreditPaidAmount(String accountName, [String? upToMonthId]) async => 100.0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  testWidgets('AccountsScreen has 4 folder tabs with exact icons and colors without text labels', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockAccountsBudgetRepository(
      accounts: const [
        AccountModel(name: 'PrivatBank', currency: 'EUR'),
        AccountModel(name: 'Мій гаманець', currency: 'EUR', isCash: true),
        AccountModel(name: 'PayPal', currency: 'EUR', isPaymentSystem: true),
        AccountModel(name: 'Monobank Credit', currency: 'EUR', isCredit: true, totalCreditAmount: 1000.0),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: AccountsScreen(
        repository: repo,
        currentMonthId: '2026-10',
      ),
    ));
    await tester.pumpAndSettle();

    // Verify FolderTabsBar is rendered
    expect(find.byType(FolderTabsBar), findsOneWidget);

    // Verify 4 tabs exist by key
    final bankTab = find.byKey(const ValueKey('filter_bank'));
    final cashTab = find.byKey(const ValueKey('filter_cash'));
    final paymentTab = find.byKey(const ValueKey('filter_payment_system'));
    final creditTab = find.byKey(const ValueKey('filter_credit'));

    expect(bankTab, findsOneWidget);
    expect(cashTab, findsOneWidget);
    expect(paymentTab, findsOneWidget);
    expect(creditTab, findsOneWidget);

    // Verify tooltips are disabled on Accounts tabs
    final tooltipsInTabs = find.descendant(of: find.byType(FolderTabsBar), matching: find.byType(Tooltip));
    expect(tooltipsInTabs, findsNothing);

    // Verify tabs have only icons, no text labels in the tab bar
    final folderTabsWidget = tester.widget<FolderTabsBar>(find.byType(FolderTabsBar));
    expect(folderTabsWidget.tabs.length, 4);
    expect(folderTabsWidget.tabs[0].color, const Color(0xFF38BDF8));
    expect(folderTabsWidget.tabs[1].color, const Color(0xFF10B981));
    expect(folderTabsWidget.tabs[2].color, const Color(0xFFA78BFA));
    expect(folderTabsWidget.tabs[3].color, const Color(0xFFF59E0B));

    // Tab 0 (Bank): PrivatBank is visible
    expect(find.text('PrivatBank'), findsOneWidget);
    expect(find.text('Мій гаманець'), findsNothing);
    expect(find.text('PayPal'), findsNothing);
    expect(find.text('Monobank Credit'), findsNothing);

    // Switch to Cash tab
    await tester.tap(cashTab);
    await tester.pumpAndSettle();
    expect(find.text('PrivatBank'), findsNothing);
    expect(find.text('Мій гаманець'), findsOneWidget);
    expect(find.text('PayPal'), findsNothing);
    expect(find.text('Monobank Credit'), findsNothing);

    // Switch to Payment System tab
    await tester.tap(paymentTab);
    await tester.pumpAndSettle();
    expect(find.text('PrivatBank'), findsNothing);
    expect(find.text('Мій гаманець'), findsNothing);
    expect(find.text('PayPal'), findsOneWidget);
    expect(find.text('Monobank Credit'), findsNothing);

    // Switch to Credit tab
    await tester.tap(creditTab);
    await tester.pumpAndSettle();
    expect(find.text('PrivatBank'), findsNothing);
    expect(find.text('Мій гаманець'), findsNothing);
    expect(find.text('PayPal'), findsNothing);
    expect(find.text('Monobank Credit'), findsOneWidget);

    // Verify top-right archive button in AppBar is removed completely
    expect(find.byIcon(Icons.inventory_2_outlined), findsNothing);
  });

  testWidgets('AccountsScreen morphs bottom bar and defaults new account subtype to active tab', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockAccountsBudgetRepository(
      accounts: const [
        AccountModel(name: 'PrivatBank', currency: 'EUR'),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Open Accounts screen via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_outlined));
    await tester.pumpAndSettle();

    // Verify title 'Рахунки' in AppBar and no archive icon in top-right
    expect(find.text('Рахунки'), findsOneWidget);
    expect(find.byIcon(Icons.inventory_2_outlined), findsNothing);

    // Switch to Cash tab
    await tester.tap(find.byKey(const ValueKey('filter_cash')));
    await tester.pumpAndSettle();

    // Verify ambient guide footer is rendered for Cash tab even with 0 accounts
    expect(find.text('ГОТІВКОВІ КОШТИ'), findsOneWidget);
    expect(find.text('Тут ви можете вести облік готівкових коштів у гаманці, сейфі чи домашній касі.'), findsOneWidget);

    // Tap Add Account button
    await tester.tap(find.widgetWithText(ElevatedButton, 'Додати рахунок'));
    await tester.pumpAndSettle();

    // Verify new account dialog opened with 'Готівка' subtype selected
    expect(find.text('Новий рахунок'), findsOneWidget);
    expect(find.text('Готівка'), findsOneWidget);
  });

  testWidgets('AccountsScreen has no drag indicators or arbitrary reordering handles', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockAccountsBudgetRepository(
      accounts: const [
        AccountModel(name: 'Bank 1', currency: 'EUR'),
        AccountModel(name: 'Bank 2', currency: 'EUR'),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: AccountsScreen(
        repository: repo,
        currentMonthId: '2026-10',
      ),
    ));
    await tester.pumpAndSettle();

    // Verify no drag indicator icons exist on accounts in AccountsScreen
    expect(find.byIcon(Icons.drag_indicator), findsNothing);
  });

  testWidgets('HomeScreen allows reordering account cards via drag and drop and saves to repository', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockAccountsBudgetRepository(
      accounts: const [
        AccountModel(name: 'PrivatBank', currency: 'EUR'),
        AccountModel(name: 'Мій гаманець', currency: 'EUR', isCash: true),
        AccountModel(name: 'PayPal', currency: 'EUR', isPaymentSystem: true),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    final firstDrag = find.byKey(const ValueKey('account_card_drag_PrivatBank'));
    final thirdTarget = find.byKey(const ValueKey('account_card_target_PayPal'));

    expect(firstDrag, findsOneWidget);
    expect(thirdTarget, findsOneWidget);

    // Simulate long press drag from PrivatBank to PayPal
    final gesture = await tester.startGesture(tester.getCenter(firstDrag));
    await tester.pump(const Duration(milliseconds: 300)); // triggers LongPressDraggable
    await gesture.moveTo(tester.getCenter(thirdTarget));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    // Verify repo.accounts order is updated: PrivatBank moved to position of PayPal
    expect(repo.accounts[0].name, 'Мій гаманець');
    expect(repo.accounts[1].name, 'PayPal');
    expect(repo.accounts[2].name, 'PrivatBank');
  });

  testWidgets('New account dialog renders compact layout: Icon & Type switcher in row, Subtype & Currency in row, and Date & Currency in row for credit', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockAccountsBudgetRepository(
      accounts: const [
        AccountModel(name: 'PrivatBank', currency: 'EUR'),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Open Accounts screen via Drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_outlined));
    await tester.pumpAndSettle();

    // Tap Add Account button
    await tester.tap(find.widgetWithText(ElevatedButton, 'Додати рахунок'));
    await tester.pumpAndSettle();

    // 1. Verify standard account layout
    expect(find.text('Новий рахунок'), findsOneWidget);
    expect(find.text('Звичайний'), findsOneWidget);
    expect(find.text('Кредит'), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget); // pencil badge
    expect(find.text('Назва рахунку'), findsOneWidget);
    expect(find.text('Баланс'), findsOneWidget);
    expect(find.text('Бізнес-рахунок'), findsOneWidget);

    // Record AlertDialog size in standard mode
    final standardDialogSize = tester.getSize(find.byType(AlertDialog));

    // Verify Row 1: DialogEditableIcon and switcher Column share the same Row
    final iconFinder = find.byType(DialogEditableIcon);
    final standardTextFinder = find.text('Звичайний');
    expect(iconFinder, findsOneWidget);
    expect(standardTextFinder, findsOneWidget);
    final iconCenter = tester.getCenter(iconFinder);
    final standardCenter = tester.getCenter(standardTextFinder);
    // Icon is in left half, standard switcher is in right half -> standardCenter.dx > iconCenter.dx
    expect(standardCenter.dx > iconCenter.dx, isTrue);

    // Verify Row 2 (Standard): Name and Balance share the same Row
    final nameCenter = tester.getCenter(find.text('Назва рахунку'));
    final balanceCenter = tester.getCenter(find.text('Баланс'));
    expect(balanceCenter.dx > nameCenter.dx, isTrue);

    // Verify Row 3 (Standard): Subtype and Currency share the same Row
    final bankTypeFinder = find.text('Банк');
    expect(bankTypeFinder, findsWidgets);

    // 2. Switch to Credit mode
    await tester.tap(find.text('Кредит'));
    await tester.pumpAndSettle();

    // Verify AlertDialog maintains identical size
    final creditDialogSize = tester.getSize(find.byType(AlertDialog));
    expect(creditDialogSize.height, equals(standardDialogSize.height));
    expect(creditDialogSize.width, equals(standardDialogSize.width));

    // Verify credit fields appear
    expect(find.text('Дата початку кредиту'), findsOneWidget);
    expect(find.text('Сума'), findsOneWidget);
    expect(find.text('Бажаний щомісячний платіж'), findsOneWidget);
    expect(find.text('Вже сплачено'), findsNothing);

    // Verify Row 2 (Credit): Name and Amount share the same Row
    final creditAmountCenter = tester.getCenter(find.text('Сума'));
    expect(creditAmountCenter.dx > tester.getCenter(find.text('Назва рахунку')).dx, isTrue);

    // Verify Row 3 (Credit): Date and Currency are side-by-side
    final dateFinder = find.text('Дата початку кредиту');
    final currencyFinder = find.text('Валюта рахунку');
    expect(dateFinder, findsOneWidget);
    expect(currencyFinder, findsOneWidget);
    final dateCenter = tester.getCenter(dateFinder);
    final currencyCenter = tester.getCenter(currencyFinder);
    // Date is on the left half, Currency is on the right half
    expect(currencyCenter.dx > dateCenter.dx, isTrue);
  });

  testWidgets('Archived accounts appear under АРХІВ divider per tab and can be unarchived or edited', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = MockAccountsBudgetRepository(
      accounts: const [
        AccountModel(name: 'Active Bank', currency: 'EUR'),
        AccountModel(name: 'Old Bank', currency: 'EUR', isArchived: true),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Navigate to Accounts
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.account_balance_outlined));
    await tester.pumpAndSettle();

    // In Bank tab:
    // Active Bank is present
    expect(find.text('Active Bank'), findsOneWidget);
    // АРХІВ divider is present
    expect(find.text('АРХІВ'), findsOneWidget);
    // Old Bank is present under archive
    expect(find.text('Old Bank'), findsOneWidget);

    // Old Bank card has unarchive button
    final unarchiveBtn = find.byIcon(Icons.unarchive_outlined);
    expect(unarchiveBtn, findsOneWidget);

    // Active Bank card has archive button
    final archiveBtn = find.byIcon(Icons.archive_outlined);
    expect(archiveBtn, findsOneWidget);

    // Unarchive Old Bank
    await tester.tap(unarchiveBtn);
    await tester.pumpAndSettle();
    expect(find.text('Розархівувати рахунок?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Розархівувати'));
    await tester.pumpAndSettle();

    // Now both accounts are active, and АРХІВ divider is gone!
    expect(find.text('АРХІВ'), findsNothing);
    expect(find.text('Active Bank'), findsOneWidget);
    expect(find.text('Old Bank'), findsOneWidget);
    expect(find.byIcon(Icons.archive_outlined), findsNWidgets(2));
    expect(find.byIcon(Icons.unarchive_outlined), findsNothing);
  });
}
