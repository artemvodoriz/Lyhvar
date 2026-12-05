import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/business_asset.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/tax_allowance_item.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/category_refactor_engine.dart';
import 'package:lyhvar/widgets/business_dialogs.dart';
import 'package:lyhvar/widgets/dialog_editable_icon.dart';

class _MockRepo implements IBudgetRepository {
  MonthlyBudget? budget;
  List<BusinessAsset> assets = [];

  _MockRepo() {
    budget = MonthlyBudget(
      monthId: '2026-11',
      title: 'Листопад 2026',
      openingBalances: {},
      transfers: [],
      transactions: [],
      taxAllowances: [],
    );
  }

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => budget;

  @override
  Future<void> saveMonth(MonthlyBudget b) async {
    budget = b;
  }

  @override
  Future<List<BusinessAsset>> loadAssets() async => List.from(assets);

  @override
  Future<void> saveAssets(List<BusinessAsset> a) async {
    assets = List.from(a);
  }

  @override
  Future<void> addAsset(BusinessAsset asset) async {
    final idx = assets.indexWhere((a) => a.id == asset.id);
    if (idx >= 0) {
      assets[idx] = asset;
    } else {
      assets.add(asset);
    }
  }

  @override
  Future<void> deleteAsset(String assetId) async {
    assets.removeWhere((a) => a.id == assetId);
  }

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-11'];
  @override
  Future<MonthlyBudget> createEmptyMonth(String monthId) async => budget!;
  @override
  Future<void> addTransaction({required String monthId, required TransactionItem transaction}) async {}
  @override
  Future<void> updateTransaction({required String monthId, required int transactionIndex, required TransactionItem oldTransaction, required TransactionItem newTransaction}) async {}
  @override
  Future<void> deleteTransaction({required String monthId, required int transactionIndex, required TransactionItem transaction}) async {}
  @override
  Future<void> addTransfer({required String monthId, required TransferItem transfer}) async {}
  @override
  Future<void> updateTransfer({required String monthId, required int transferIndex, required TransferItem oldTransfer, required TransferItem newTransfer}) async {}
  @override
  Future<void> deleteTransfer({required String monthId, required int transferIndex, required TransferItem transfer}) async {}
  @override
  Future<List<CategoryModel>> loadCategories() async => [];
  @override
  Future<void> saveCategories(List<CategoryModel> categories) async {}
  @override
  Future<void> registerCategory({required String category, String? subcategory, String? icon, String? color, String? subcategoryIcon, String? subcategoryColor, bool isIncome = false, bool isTransfer = false}) async {}
  @override
  Future<void> deleteCategory({required String category, String? subcategory, bool deleteFromHistory = false, bool? isIncome, bool? isTransfer}) async {}
  @override
  Future<void> reorderCategories(List<CategoryModel> reordered) async {}
  @override
  Future<RefactoringResult> refactorCategory({required String oldCategory, required String newCategory, String? oldSubcategory, String? newSubcategory, bool clearSubcategories = false, bool? isIncome, bool? isTransfer}) async => const RefactoringResult(oldName: '', newName: '', totalFilesUpdated: 0, totalRecordsUpdated: 0, updatedFileNames: []);
  @override
  Future<List<AccountModel>> loadAccounts() async => [];
  @override
  Future<void> saveAccounts(List<AccountModel> accounts) async {}
  @override
  Future<void> addAccount(AccountModel account) async {}
  @override
  Future<AccountUsageAudit> auditAccountUsage(String accountName) async => AccountUsageAudit(
    accountName: accountName,
    transactionCount: 0,
    transferCount: 0,
    monthsCount: 0,
    affectedMonths: [],
  );
  @override
  Future<RefactoringResult> deleteAccount(
    String accountName, {
    AccountDeleteMode mode = AccountDeleteMode.cleanOnly,
    String? targetAccount,
  }) async => const RefactoringResult(oldName: '', newName: '', totalFilesUpdated: 0, totalRecordsUpdated: 0, updatedFileNames: []);
  @override
  Future<RefactoringResult> refactorAccount({required String oldAccount, required String newAccount, bool updateHistory = true}) async => const RefactoringResult(oldName: '', newName: '', totalFilesUpdated: 0, totalRecordsUpdated: 0, updatedFileNames: []);
  @override
  Future<void> updateAccountOpeningBalance({required String monthId, required String accountName, required double openingBalance}) async {}
  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async => 0.0;
  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async => {};
  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async => {};
  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};
  @override
  Future<void> syncBusinessReport(String monthId) async {}
  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];
  @override
  Future<void> saveCustomIcons(List<CustomSvgIcon> icons) async {}
  @override
  Future<String?> fetchSvgFromAddress(String address) async => null;
  @override
  Future<String> getDataDirectory() async => '';
  @override
  Future<Map<String, dynamic>> setDataDirectory(String path) async => {};
  @override
  Future<bool> pickDirectoryOnDevice() async => true;
  @override
  Future<bool> createDefaultDirectory() async => true;
  @override
  Future<Map<String, dynamic>> exportSqliteBackup({String? targetDirectoryPath}) async => {'success': true};
  @override
  Future<Map<String, dynamic>> exportMarkdownBackup({String? targetDirectoryPath, List<String>? monthIds}) async => {'success': true};
  @override
  Future<Map<String, dynamic>> saveExportedFile({required List<int> bytes, required String fileName, String? targetDirectoryPath}) async => {'success': true, 'fileName': fileName};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockRepo repository;

  setUp(() {
    repository = _MockRepo();
  });

  testWidgets('showTaxAllowanceDialog renders exact layout and creates new allowance', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showTaxAllowanceDialog(
              context: context,
              repository: repository,
              monthId: '2026-11',
            ),
            child: const Text('Open Allowance Dialog'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open Allowance Dialog'));
    await tester.pumpAndSettle();

    // Verify dialog geometry & title
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Нова норма'), findsOneWidget);

    // Verify Row 1: DialogEditableIcon and Unit dropdown
    expect(find.byType(DialogEditableIcon), findsOneWidget);
    expect(find.text('Дні'), findsOneWidget);

    // Verify Row 2: Name field
    expect(find.text('Назва норми'), findsOneWidget);

    // Verify Row 3: Quantity, Rate, Currency
    expect(find.text('Кількість'), findsOneWidget);
    expect(find.text('Ставка'), findsOneWidget);
    expect(find.text('Валюта'), findsOneWidget);

    // Verify Row 4: Notes
    expect(find.text('Примітки'), findsOneWidget);

    // Enter data
    final titleFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Назва норми');
    expect(titleFinder, findsOneWidget);
    await tester.enterText(titleFinder, 'Домашній офіс');

    final qtyFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Кількість');
    expect(qtyFinder, findsOneWidget);
    await tester.enterText(qtyFinder, '22');
    await tester.pumpAndSettle();

    // Save
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();

    // Dialog closed
    expect(find.byType(AlertDialog), findsNothing);

    // Verify saved in repository
    final loaded = await repository.loadMonth('2026-11');
    expect(loaded, isNotNull);
    expect(loaded!.taxAllowances.length, equals(1));
    final item = loaded.taxAllowances.first;
    expect(item.title, equals('Домашній офіс'));
    expect(item.quantity, equals(22.0));
    expect(item.ratePerUnit, equals(6.0));
    expect(item.amount, equals(-132.0));
  });

  testWidgets('showBusinessAssetDialog renders exact layout and creates new asset', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showBusinessAssetDialog(
              context: context,
              repository: repository,
            ),
            child: const Text('Open Asset Dialog'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open Asset Dialog'));
    await tester.pumpAndSettle();

    // Verify dialog geometry & title
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Новий актив'), findsOneWidget);

    // Verify Row 1: DialogEditableIcon and Date/Currency
    expect(find.byType(DialogEditableIcon), findsOneWidget);
    expect(find.byIcon(Icons.calendar_today), findsOneWidget);

    // Verify Row 2: Name and Cost
    expect(find.text('Назва активу'), findsOneWidget);
    expect(find.text('Вартість'), findsOneWidget);

    // Verify Row 3: Useful life (міс) and Percentage (%)
    expect(find.text('Строк (міс)'), findsOneWidget);
    expect(find.text('Частка бізнесу (%)'), findsOneWidget);

    // Verify Row 4: Notes
    expect(find.text('Примітки'), findsOneWidget);

    // Enter data
    final nameFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Назва активу');
    expect(nameFinder, findsOneWidget);
    await tester.enterText(nameFinder, 'Mac Studio M3');

    final costFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Вартість');
    expect(costFinder, findsOneWidget);
    await tester.enterText(costFinder, '2400');

    final monthsFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Строк (міс)');
    expect(monthsFinder, findsOneWidget);
    await tester.enterText(monthsFinder, '36');

    final pctFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Частка бізнесу (%)');
    expect(pctFinder, findsOneWidget);
    await tester.enterText(pctFinder, '100');
    await tester.pumpAndSettle();

    // Save
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();

    // Dialog closed
    expect(find.byType(AlertDialog), findsNothing);

    // Verify saved in repository
    final assets = await repository.loadAssets();
    expect(assets.length, equals(1));
    final asset = assets.first;
    expect(asset.name, equals('Mac Studio M3'));
    expect(asset.initialCost, equals(2400.0));
    expect(asset.usefulLifeMonths, equals(36));
    expect(asset.businessPercent, equals(100));
  });

  testWidgets('showTaxAllowanceDialog with flat unit type locks quantity and saves correctly', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showTaxAllowanceDialog(
              context: context,
              repository: repository,
              monthId: '2026-11',
            ),
            child: const Text('Open Allowance Dialog'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open Allowance Dialog'));
    await tester.pumpAndSettle();

    // Select "Фіксовано" from unit dropdown
    await tester.tap(find.text('Дні'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Фіксовано').last);
    await tester.pumpAndSettle();

    // Quantity field should be disabled and show '—'
    final qtyTextField = tester.widget<TextField>(
      find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == '—'),
    );
    expect(qtyTextField.enabled, isFalse);
    expect(qtyTextField.controller?.text, isEmpty);

    // Rate field hint should be 'Сума'
    final rateFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Сума');
    expect(rateFinder, findsOneWidget);

    // Enter title and sum
    final titleFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Назва норми');
    await tester.enterText(titleFinder, 'Фіксований інтернет');
    await tester.enterText(rateFinder, '45');
    await tester.pumpAndSettle();

    // Save
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();

    final loaded = await repository.loadMonth('2026-11');
    expect(loaded, isNotNull);
    final item = loaded!.taxAllowances.last;
    expect(item.title, equals('Фіксований інтернет'));
    expect(item.unitType, equals('flat'));
    expect(item.quantity, equals(1.0));
    expect(item.ratePerUnit, equals(45.0));
    expect(item.amount, equals(-45.0));
  });

  testWidgets('showBusinessAssetDialog defaults date to monthId if provided and different from current month', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showBusinessAssetDialog(
              context: context,
              repository: repository,
              monthId: '2026-08',
            ),
            child: const Text('Open Asset Dialog'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open Asset Dialog'));
    await tester.pumpAndSettle();

    // Verify date field has 2026-08-01
    final dateFinder = find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == '2026-08-01',
    );
    expect(dateFinder, findsOneWidget);

    final nameFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Назва активу');
    await tester.enterText(nameFinder, 'Camera Sony');
    final costFinder = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Вартість');
    await tester.enterText(costFinder, '1200');

    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();

    final assets = await repository.loadAssets();
    final asset = assets.firstWhere((a) => a.name == 'Camera Sony');
    expect(asset.purchaseDate, equals('2026-08-01'));
    // In August 2026, it is active and depreciable, not written off!
    expect(asset.isDepreciableInMonth('2026-08'), isTrue);
    expect(asset.monthsElapsedTo('2026-08'), equals(0));
  });
}
