import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/database/app_database.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/database_safety_service.dart';
import 'package:lyhvar/services/localization_service.dart';
import 'package:lyhvar/services/month_helper.dart';
import 'package:lyhvar/services/sqlite_budget_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockMonthNavRepo implements IBudgetRepository {
  List<String> months = ['2026-10', '2026-09'];
  Map<String, MonthlyBudget> budgets = {};

  _MockMonthNavRepo() {
    budgets['2026-10'] = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'DB Euro': 1000.0},
      transfers: [],
      transactions: [],
      taxAllowances: [],
    );
    budgets['2026-09'] = MonthlyBudget(
      monthId: '2026-09',
      title: 'Вересень 2026',
      openingBalances: {'DB Euro': 800.0},
      transfers: [],
      transactions: [],
      taxAllowances: [],
    );
  }

  @override
  Future<List<String>> listAvailableMonths() async => List.from(months);

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => budgets[monthId];

  @override
  Future<MonthlyBudget> createEmptyMonth(String monthId) async {
    final b = MonthlyBudget(
      monthId: monthId,
      title: MonthHelper.getMonthTitle(monthId),
      openingBalances: {'DB Euro': 1000.0},
      transfers: [],
      transactions: [],
      taxAllowances: [],
    );
    budgets[monthId] = b;
    if (!months.contains(monthId)) {
      months.insert(0, monthId);
      months.sort((a, b) => b.compareTo(a));
    }
    return b;
  }

  @override
  Future<void> saveMonth(MonthlyBudget budget) async {
    budgets[budget.monthId] = budget;
  }

  List<AccountModel> accountsList = [
    const AccountModel(name: 'DB Euro', currency: 'EUR'),
  ];
  List<CategoryModel> categoriesList = [];

  @override
  Future<List<AccountModel>> loadAccounts() async => accountsList;

  @override
  Future<List<CategoryModel>> loadCategories() async => categoriesList;

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async => 0.0;

  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};

  @override
  Future<void> addTransaction({
    required String monthId,
    required TransactionItem transaction,
    bool autoRegisterCategory = false,
  }) async {
    if (!budgets.containsKey(monthId)) {
      await createEmptyMonth(monthId);
    }
    final b = budgets[monthId]!;
    budgets[monthId] = b.copyWith(transactions: [...b.transactions, transaction]);
  }

  @override
  Future<void> addTransfer({
    required String monthId,
    required TransferItem transfer,
  }) async {
    if (!budgets.containsKey(monthId)) {
      await createEmptyMonth(monthId);
    }
    final b = budgets[monthId]!;
    budgets[monthId] = b.copyWith(transfers: [...b.transfers, transfer]);
  }

  @override
  Future<void> updateTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem oldTransaction,
    required TransactionItem newTransaction,
  }) async {
    final targetMonthId = newTransaction.date.length >= 7 ? newTransaction.date.substring(0, 7) : monthId;
    if (targetMonthId != monthId) {
      if (budgets.containsKey(monthId)) {
        final b = budgets[monthId]!;
        budgets[monthId] = b.copyWith(transactions: b.transactions.where((t) => t != oldTransaction).toList());
      }
      await addTransaction(monthId: targetMonthId, transaction: newTransaction);
    } else {
      if (!budgets.containsKey(monthId)) await createEmptyMonth(monthId);
      final b = budgets[monthId]!;
      final list = List<TransactionItem>.from(b.transactions);
      if (transactionIndex < list.length) {
        list[transactionIndex] = newTransaction;
      } else {
        list.add(newTransaction);
      }
      budgets[monthId] = b.copyWith(transactions: list);
    }
  }

  @override
  Future<void> updateTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem oldTransfer,
    required TransferItem newTransfer,
  }) async {
    final targetMonthId = newTransfer.date.length >= 7 ? newTransfer.date.substring(0, 7) : monthId;
    if (targetMonthId != monthId) {
      if (budgets.containsKey(monthId)) {
        final b = budgets[monthId]!;
        budgets[monthId] = b.copyWith(transfers: b.transfers.where((t) => t != oldTransfer).toList());
      }
      await addTransfer(monthId: targetMonthId, transfer: newTransfer);
    } else {
      if (!budgets.containsKey(monthId)) await createEmptyMonth(monthId);
      final b = budgets[monthId]!;
      final list = List<TransferItem>.from(b.transfers);
      if (transferIndex < list.length) {
        list[transferIndex] = newTransfer;
      } else {
        list.add(newTransfer);
      }
      budgets[monthId] = b.copyWith(transfers: list);
    }
  }

  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async => {};

  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async => {};

  @override
  Future<void> syncBusinessReport(String monthId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    LocalizationService.instance;
  });

  group('MonthHelper Unit Tests', () {
    test('getPreviousMonthId correctly rolls month and year boundaries', () {
      expect(MonthHelper.getPreviousMonthId('2026-10'), '2026-09');
      expect(MonthHelper.getPreviousMonthId('2026-01'), '2025-12');
      expect(MonthHelper.getPreviousMonthId('2025-12'), '2025-11');
    });

    test('getNextMonthId correctly rolls month and year boundaries', () {
      expect(MonthHelper.getNextMonthId('2026-10'), '2026-11');
      expect(MonthHelper.getNextMonthId('2026-12'), '2027-01');
      expect(MonthHelper.getNextMonthId('2025-11'), '2025-12');
    });

    test('getMonthTitle formats Ukrainian month and year', () {
      expect(MonthHelper.getMonthTitle('2026-10'), 'Жовтень 2026');
      expect(MonthHelper.getMonthTitle('2026-01'), 'Січень 2026');
      expect(MonthHelper.getMonthTitle('2026-12'), 'Грудень 2026');
    });
  });

  group('HomeScreen Top Date Bar Month Navigation Widget Tests', () {
    testWidgets('Shows plus button when adjacent month does not exist, and clicking plus creates it', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockMonthNavRepo();
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-10',
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Initially in 2026-10:
      // Previous month is 2026-09 (exists) -> shows chevron_left
      // Next month is 2026-11 (does NOT exist) -> shows add icon (+)
      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.text('Жовтень 2026'), findsOneWidget);

      // Verify the plus icon is white
      final addIcon = tester.widget<Icon>(find.byIcon(Icons.add));
      expect(addIcon.color, equals(Colors.white));

      // 1. Test Cancel on confirmation dialog
      final plusButton = find.byIcon(Icons.add);
      await tester.tap(plusButton);
      await tester.pumpAndSettle();

      // Dialog is shown with question and symmetrical buttons
      expect(find.text('Створити наступний місяць?'), findsOneWidget);
      expect(find.text('Скасувати'), findsOneWidget);
      expect(find.text('Створити'), findsOneWidget);

      // Tap Cancel -> month is NOT created
      await tester.tap(find.text('Скасувати'));
      await tester.pumpAndSettle();

      expect(find.text('Створити наступний місяць?'), findsNothing);
      expect(find.text('Жовтень 2026'), findsOneWidget);
      expect(repo.months.contains('2026-11'), isFalse);

      // 2. Test Confirm on confirmation dialog
      await tester.tap(plusButton);
      await tester.pumpAndSettle();

      expect(find.text('Створити наступний місяць?'), findsOneWidget);
      await tester.tap(find.text('Створити'));
      await tester.pumpAndSettle();

      // Now in 2026-11:
      expect(find.text('Листопад 2026'), findsOneWidget);
      expect(repo.months.contains('2026-11'), isTrue);

      // Now 2026-10 is the previous month (exists) -> chevron_left
      // 2026-12 does NOT exist -> add icon (+) on the right
      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
    });

    testWidgets('Tapping left plus button asks to create previous month and creates it on confirm', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockMonthNavRepo();
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-09',
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // In 2026-09:
      // Previous month is 2026-08 (does NOT exist) -> shows add icon (+) on the left
      // Next month is 2026-10 (exists) -> shows chevron_right
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);

      final leftPlusBtn = find.byIcon(Icons.add);
      await tester.tap(leftPlusBtn);
      await tester.pumpAndSettle();

      // Dialog asks to create previous month
      expect(find.text('Створити попередній місяць?'), findsOneWidget);
      expect(find.text('Скасувати'), findsOneWidget);
      expect(find.text('Створити'), findsOneWidget);

      // Confirm creation
      await tester.tap(find.text('Створити'));
      await tester.pumpAndSettle();

      // Now navigated to 2026-08
      expect(find.text('Серпень 2026'), findsOneWidget);
      expect(repo.months.contains('2026-08'), isTrue);
    });

    testWidgets('Non-current month defaults to 1st of month and clamps day navigation within that month', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockMonthNavRepo();
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-10',
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Navigate to previous month 2026-09
      final prevMonthBtn = find.byTooltip('Попередній місяць');
      expect(prevMonthBtn, findsOneWidget);
      await tester.tap(prevMonthBtn);
      await tester.pumpAndSettle();

      expect(find.text('Вересень 2026'), findsOneWidget);

      // Now tap Add Expense button
      final addExpenseBtn = find.widgetWithIcon(ElevatedButton, Icons.south_east);
      expect(addExpenseBtn, findsOneWidget);
      await tester.tap(addExpenseBtn);
      await tester.pumpAndSettle();

      // Verify date defaulted to the 1st of September 2026
      expect(find.textContaining('1 вересня 2026'), findsOneWidget);

      // Day 1: left chevron must be disabled
      final prevDayBtn = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left));
      expect(prevDayBtn.onPressed, isNull);

      // Right chevron must be enabled
      final nextDayFinder = find.widgetWithIcon(IconButton, Icons.chevron_right);
      final nextDayBtn = tester.widget<IconButton>(nextDayFinder);
      expect(nextDayBtn.onPressed, isNotNull);

      // Tap next day -> moves to 2nd of September 2026
      await tester.tap(nextDayFinder);
      await tester.pumpAndSettle();

      expect(find.textContaining('2 вересня 2026'), findsOneWidget);

      // Day 2: left chevron is now enabled
      final prevDayBtn2 = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left));
      expect(prevDayBtn2.onPressed, isNotNull);

      // Tap prev day -> returns to 1st of September 2026
      await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
      await tester.pumpAndSettle();

      expect(find.textContaining('1 вересня 2026'), findsOneWidget);
      final prevDayBtnAgain = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left));
      expect(prevDayBtnAgain.onPressed, isNull);
    });

    testWidgets('HomeScreen allows selecting neighboring dates when editing an older record from 2025-11-04', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockMonthNavRepo();
      repo.months.add('2025-11');
      repo.budgets['2025-11'] = MonthlyBudget(
        monthId: '2025-11',
        title: 'Листопад 2025',
        openingBalances: {'DB Euro': 1000.0},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2025-11-04',
            category: 'Продукти',
            account: 'DB Euro',
            amount: -25.0,
            currency: 'EUR',
            note: 'Старий запис',
          ),
        ],
        taxAllowances: [],
      );

      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-10',
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Open month picker from 'Жовтень 2026'
      final monthPickerFinder = find.text('Жовтень 2026');
      expect(monthPickerFinder, findsOneWidget);
      await tester.tap(monthPickerFinder);
      await tester.pumpAndSettle();

      // Select 'Листопад 2025'
      final nov2025Tile = find.text('Листопад 2025');
      expect(nov2025Tile, findsOneWidget);
      await tester.tap(nov2025Tile);
      await tester.pumpAndSettle();

      // Tap on the transaction card
      final txFinder = find.textContaining('Старий запис');
      expect(txFinder, findsOneWidget);
      await tester.tap(txFinder);
      await tester.pumpAndSettle();

      // Date bar displays 4 листопада 2025
      expect(find.textContaining('4 листопада 2025'), findsOneWidget);

      final prevDayFinder = find.widgetWithIcon(IconButton, Icons.chevron_left);
      final nextDayFinder = find.widgetWithIcon(IconButton, Icons.chevron_right);

      final prevDayBtn = tester.widget<IconButton>(prevDayFinder);
      final nextDayBtn = tester.widget<IconButton>(nextDayFinder);

      expect(prevDayBtn.onPressed, isNotNull);
      expect(nextDayBtn.onPressed, isNotNull);

      // Tap previous day -> moves to 3 листопада 2025
      await tester.tap(prevDayFinder);
      await tester.pumpAndSettle();
      expect(find.textContaining('3 листопада 2025'), findsOneWidget);

      // Tap next day -> moves to 4 листопада 2025
      await tester.tap(nextDayFinder);
      await tester.pumpAndSettle();
      expect(find.textContaining('4 листопада 2025'), findsOneWidget);

      // Tap next day again -> moves to 5 листопада 2025
      await tester.tap(nextDayFinder);
      await tester.pumpAndSettle();
      expect(find.textContaining('5 листопада 2025'), findsOneWidget);
    });

    testWidgets('HomeScreen defaults to current calendar month on launch even if not yet created', (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockMonthNavRepo();
      final now = DateTime.now();
      final expectedMonthId = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      repo.months.remove(expectedMonthId);

      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Current calendar month must be created and opened automatically
      expect(repo.months.contains(expectedMonthId), isTrue);
      expect(find.text(MonthHelper.getMonthTitle(expectedMonthId)), findsOneWidget);
    });

    testWidgets('Tapping date during transaction creation opens date picker with enabled month switching', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockMonthNavRepo();
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-10',
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Tap add expense button to enter transaction mode
      final addExpenseBtn = find.widgetWithIcon(ElevatedButton, Icons.south_east);
      expect(addExpenseBtn, findsOneWidget);
      await tester.tap(addExpenseBtn);
      await tester.pumpAndSettle();

      // Find date text button in the top bar (e.g. contains 'жовтня 2026')
      final dateFinder = find.byWidgetPredicate((w) => w is Text && (w.data?.contains('жовтня 2026') ?? false));
      expect(dateFinder, findsOneWidget);
      await tester.tap(dateFinder);
      await tester.pumpAndSettle();

      // DatePicker dialog is displayed
      expect(find.byType(DatePickerDialog), findsOneWidget);

      // Verify next month and previous month icons exist inside DatePickerDialog
      final datePickerFinder = find.byType(DatePickerDialog);
      final nextMonthBtn = find.descendant(of: datePickerFinder, matching: find.widgetWithIcon(IconButton, Icons.chevron_right));
      final prevMonthBtn = find.descendant(of: datePickerFinder, matching: find.widgetWithIcon(IconButton, Icons.chevron_left));

      expect(nextMonthBtn, findsOneWidget);
      expect(prevMonthBtn, findsOneWidget);

      // Both buttons must be enabled (onPressed is not null)
      expect(tester.widget<IconButton>(nextMonthBtn).onPressed, isNotNull);
      expect(tester.widget<IconButton>(prevMonthBtn).onPressed, isNotNull);

      // Tap next month in calendar dialog -> moves to November 2026
      await tester.tap(nextMonthBtn);
      await tester.pumpAndSettle();

      expect(find.byWidgetPredicate((w) => w is Text && (w.data?.contains('2026') ?? false)), findsWidgets);
    });

    testWidgets('Tapping checkmark icon in QuickCommentBar on HomeScreen preserves comment', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockMonthNavRepo();
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-10',
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      final addExpenseBtn = find.widgetWithIcon(ElevatedButton, Icons.south_east);
      await tester.tap(addExpenseBtn);
      await tester.pumpAndSettle();

      final commentIconFinder = find.byIcon(Icons.chat_bubble_outline);
      await tester.tap(commentIconFinder);
      await tester.pumpAndSettle();

      final textFieldFinder = find.byType(TextField);
      await tester.enterText(textFieldFinder, 'Тест коментаря');
      await tester.pump();

      final checkFinder = find.byIcon(Icons.check);
      await tester.tap(checkFinder);
      await tester.pumpAndSettle();

      expect(find.text('Тест коментаря'), findsOneWidget);
    });

    testWidgets('Editing income date from 2026-12-30 to 2027-01-01 with SQLite moves record and auto-creates month', (tester) async {
      SharedPreferences.setMockInitialValues({
        DatabaseSafetyService.prefKeyOnboardingCompleted: true,
      });
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      final repo = SqliteBudgetRepository(db: db);
      addTearDown(() async => await db.close());

      await repo.addAccount(const AccountModel(name: 'DB Euro', currency: 'EUR'));
      await repo.saveCategories([
        CategoryModel(name: 'Зарплата', isIncome: true),
      ]);
      await repo.createEmptyMonth('2026-12');
      await repo.updateAccountOpeningBalance(
        monthId: '2026-12',
        accountName: 'DB Euro',
        openingBalance: 1000.0,
      );
      await repo.addTransaction(
        monthId: '2026-12',
        transaction: const TransactionItem(
          id: 'tx_dec_income',
          date: '2026-12-30',
          category: 'Зарплата',
          account: 'DB Euro',
          amount: 500.0,
          currency: 'EUR',
          note: 'Переносимий прибуток',
        ),
      );

      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialMonthId: '2026-12',
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Грудень 2026'), findsOneWidget);
      await tester.tap(find.textContaining('Переносимий прибуток'));
      await tester.pumpAndSettle();

      // Open calendar picker (day chevrons stay clamped within December)
      final dateFinder = find.byWidgetPredicate((w) => w is Text && (w.data?.contains('грудня 2026') ?? false));
      expect(dateFinder, findsOneWidget);
      await tester.tap(dateFinder);
      await tester.pumpAndSettle();

      final datePickerFinder = find.byType(DatePickerDialog);
      final nextMonthBtn = find.descendant(
        of: datePickerFinder,
        matching: find.widgetWithIcon(IconButton, Icons.chevron_right),
      );
      await tester.tap(nextMonthBtn);
      await tester.pumpAndSettle();

      // Pick day 1 of January 2027 and confirm
      await tester.tap(find.descendant(of: datePickerFinder, matching: find.text('1')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: datePickerFinder, matching: find.text('OK')));
      await tester.pumpAndSettle();

      expect(find.textContaining('1 січня 2027'), findsOneWidget);

      // Save changes via persistent bottom bar submit button
      final saveBtn = find.widgetWithText(ElevatedButton, 'save_changes'.tr());
      expect(saveBtn, findsOneWidget);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // UI switches to newly created January 2027 and shows creation SnackBar
      expect(find.text('Січень 2027'), findsOneWidget);
      expect(find.text('Створено новий місяць: Січень 2027'), findsOneWidget);
      expect(find.textContaining('Переносимий прибуток'), findsOneWidget);

      // Verify SQLite state directly: removed from 2026-12, moved to 2027-01, balances updated
      final dec = await repo.loadMonth('2026-12');
      final jan = await repo.loadMonth('2027-01');
      expect(dec!.transactions, isEmpty);
      expect(dec.closingBalances['DB Euro'], 1000.0);
      expect(jan!.transactions.length, 1);
      expect(jan.transactions.first.id, 'tx_dec_income');
      expect(jan.transactions.first.date, '2027-01-01');
      expect(jan.openingBalances['DB Euro'], 1000.0);
      expect(jan.closingBalances['DB Euro'], 1500.0);
    });
  });
}

