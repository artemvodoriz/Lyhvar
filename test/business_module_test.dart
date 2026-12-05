import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/business_asset.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/tax_allowance_item.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/business_report_service.dart';
import 'package:lyhvar/services/business_feature_service.dart';
import 'package:lyhvar/services/markdown_parser.dart';
import 'package:lyhvar/widgets/vfd_display.dart';
import 'package:lyhvar/widgets/custom_business_switch.dart';
import 'package:lyhvar/widgets/fading_edges_wrapper.dart';
import 'package:lyhvar/widgets/folder_tabs_bar.dart';

void main() {
  group('Business & Tax Module Tests', () {
    test('TransactionItem 8-column markdown parsing and backwards compatibility', () {
      // 7-column backward compatibility
      const oldRow = '| 2026-10-02 | Продукти |  | Kaufland | DB Euro | -98.35 | EUR |';
      final parts7 = oldRow.split('|').map((p) => p.trim()).toList();
      if (parts7.isNotEmpty && parts7.first.isEmpty) parts7.removeAt(0);
      if (parts7.isNotEmpty && parts7.last.isEmpty) parts7.removeLast();

      final tx7 = TransactionItem.fromMarkdownParts(parts7);

      expect(tx7, isNotNull);
      expect(tx7!.isBusiness, isFalse);
      expect(tx7.businessPercent, isNull);
      expect(tx7.amount, -98.35);

      // 8-column business row
      const bizRow = '| 2026-10-15 | Зв\'язок | Інтернет | Vodafone | DB Euro | -40.00 | EUR | 50% |';
      final parts8 = bizRow.split('|').map((p) => p.trim()).toList();
      if (parts8.isNotEmpty && parts8.first.isEmpty) parts8.removeAt(0);
      if (parts8.isNotEmpty && parts8.last.isEmpty) parts8.removeLast();

      final tx8 = TransactionItem.fromMarkdownParts(parts8);

      expect(tx8, isNotNull);
      expect(tx8!.isBusiness, isTrue);
      expect(tx8.businessPercent, 50);
      expect(tx8.businessAmount, -20.00);
      expect(tx8.toMarkdownRow(), contains('50%'));

      // 8-column explicitly non-business row on business account (0%)
      const nonBizRow = '| 2026-10-15 | Особисте | Кава | Starbucks | BizCard | -5.00 | EUR | 0% |';
      final partsNonBiz = nonBizRow.split('|').map((p) => p.trim()).toList();
      if (partsNonBiz.isNotEmpty && partsNonBiz.first.isEmpty) partsNonBiz.removeAt(0);
      if (partsNonBiz.isNotEmpty && partsNonBiz.last.isEmpty) partsNonBiz.removeLast();

      final txNonBiz = TransactionItem.fromMarkdownParts(partsNonBiz);

      expect(txNonBiz, isNotNull);
      expect(txNonBiz!.isBusiness, isFalse);
      expect(txNonBiz.businessPercent, 0);
      expect(txNonBiz.businessAmount, 0.0);
      expect(txNonBiz.toMarkdownRow(), contains('0%'));

      final bizAccountMap = {
        'BizCard': const AccountModel(name: 'BizCard', isBusiness: true),
        'DB Business': const AccountModel(name: 'DB Business', isBusiness: true),
        'Mac Mini M4Pro': const AccountModel(name: 'Mac Mini M4Pro', isCredit: true),
      };
      expect(BusinessReportService.isTransactionBusiness(txNonBiz, bizAccountMap), isFalse);
      expect(BusinessReportService.getEffectiveBusinessPercent(txNonBiz, bizAccountMap), 0);

      // Credit payment from business account with 0% allocation
      const creditNonBizRow = '| 2026-10-29 | Виплата за Mac Mini M4Pro | Mac Mini M4Pro |  | DB Business | -126.06 | EUR | 0% |';
      final partsCredit = creditNonBizRow.split('|').map((p) => p.trim()).toList();
      if (partsCredit.isNotEmpty && partsCredit.first.isEmpty) partsCredit.removeAt(0);
      if (partsCredit.isNotEmpty && partsCredit.last.isEmpty) partsCredit.removeLast();

      final txCredit = TransactionItem.fromMarkdownParts(partsCredit);
      expect(txCredit, isNotNull);
      expect(txCredit!.isBusiness, isFalse);
      expect(txCredit.businessPercent, 0);
      expect(BusinessReportService.isTransactionBusiness(txCredit, bizAccountMap), isFalse);
    });

    test('BusinessAsset depreciation math', () {
      final asset = BusinessAsset(
        id: 'asset_1',
        name: 'MacBook Pro M3',
        purchaseDate: '2026-01-15',
        initialCost: 3600.0,
        usefulLifeMonths: 36,
        businessPercent: 100,
      );

      // 3600 / 36 = 100.0 per month
      expect(asset.monthlyDepreciation, 100.0);
      expect(asset.isDepreciableInMonth('2026-01'), isTrue);
      expect(asset.isDepreciableInMonth('2026-10'), isTrue);
      expect(asset.isDepreciableInMonth('2025-12'), isFalse); // before purchase
      expect(asset.isDepreciableInMonth('2029-02'), isFalse); // after 36 months

      expect(asset.depreciationForMonth('2026-10'), 100.0);
      // 10 months elapsed (Jan to Oct = 10 months) -> remaining: 3600 - 1000 = 2600
      expect(asset.remainingValueAt('2026-10'), 2600.0);
    });

    test('TaxAllowanceItem calculations', () {
      final allowance = TaxAllowanceItem.calculate(
        id: 'home_office_1',
        monthId: '2026-10',
        title: 'Home-Office',
        unitType: 'days',
        unitLabel: 'дні',
        quantity: 20,
        ratePerUnit: 6.0,
      );

      expect(allowance.amount, -120.0);
      expect(allowance.toMarkdownRow(), contains('20 | 6.00 | -120.00 | EUR'));
    });

    test('BusinessReportService generates clear markdown report', () {
      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Business': 1000.0, 'DB Euro': 500.0},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-10-06',
            category: 'Заробітна плата',
            account: 'DB Business',
            amount: 4000.0,
            businessPercent: 100,
          ),
          const TransactionItem(
            date: '2026-10-07',
            category: 'Підписка',
            note: 'Adobe',
            account: 'DB Business',
            amount: -30.0,
            businessPercent: 100,
          ),
          const TransactionItem(
            date: '2026-10-15',
            category: 'Зв\'язок',
            note: 'Інтернет',
            account: 'DB Euro',
            amount: -40.0,
            businessPercent: 50,
          ),
          const TransactionItem(
            date: '2026-10-15',
            category: 'Страхування',
            account: 'DB Euro',
            amount: -800.0,
            isTaxDeduction: true,
            taxRole: 'health_insurance',
          ),
        ],
        taxAllowances: [
          TaxAllowanceItem.calculate(
            id: 'ho_1',
            monthId: '2026-10',
            title: 'Home-Office',
            quantity: 10,
            ratePerUnit: 6.0,
          ),
        ],
      );

      final assets = [
        const BusinessAsset(
          id: 'laptop',
          name: 'Laptop',
          purchaseDate: '2026-01-01',
          initialCost: 1200.0,
          usefulLifeMonths: 12,
        ),
      ];

      final accounts = [
        const AccountModel(name: 'DB Business', isBusiness: true),
        const AccountModel(name: 'DB Euro', isBusiness: false),
      ];

      final report = BusinessReportService.generateReport(
        monthId: '2026-10',
        budget: budget,
        assets: assets,
        accounts: accounts,
      );

      // Verify report contains essential business figures
      expect(report, contains('type: business_report'));
      expect(report, contains('4000.00')); // Revenue
      expect(report, contains('-30.00')); // Adobe
      expect(report, contains('-20.00')); // Internet (50% of 40)
      expect(report, contains('-100.00')); // AfA (1200 / 12)
      expect(report, contains('-60.00')); // Home office (10 * 6)
      expect(report, contains('**Медичне страхування (Krankenversicherung):** -800.00 €'));
    });

    test('Credit account one-time full write-off in earliest month and exclusion in subsequent months', () {
      final accounts = [
        const AccountModel(name: 'DB Business', currency: 'EUR', isBusiness: true),
        const AccountModel(
          name: 'Huion',
          currency: 'EUR',
          isCredit: true,
          totalCreditAmount: 506.66,
          monthlyPayment: 84.44,
        ),
      ];

      final firstMonthsMap = {'Huion': '2026-04'};

      // Month 1 (2026-04): User makes first installment payment of 84.44
      final budgetMonth1 = MonthlyBudget(
        monthId: '2026-04',
        title: 'Квітень 2026',
        openingBalances: {},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-04-10',
            category: 'Виплата за',
            subcategory: 'Huion',
            account: 'DB Business',
            amount: -84.44,
            currency: 'EUR',
            businessPercent: 100,
          ),
          // Additional payment in the same month should NOT cause double full write-off
          const TransactionItem(
            date: '2026-04-20',
            category: 'Виплата за',
            subcategory: 'Huion',
            account: 'DB Business',
            amount: -84.44,
            currency: 'EUR',
            businessPercent: 100,
          ),
        ],
        taxAllowances: [],
      );

      // Verify that Month 1 records the full 506.66 EUR once
      final month1Expenses = BusinessReportService.getBusinessExpenses(
        monthId: '2026-04',
        budget: budgetMonth1,
        accounts: accounts,
        creditFirstMonths: firstMonthsMap,
      );

      expect(month1Expenses.length, 1);
      expect(month1Expenses.first.amount, -506.66);
      expect(month1Expenses.first.subcategory, 'Huion');
      expect(month1Expenses.first.businessPercent, 100);

      final reportMonth1 = BusinessReportService.generateReport(
        monthId: '2026-04',
        budget: budgetMonth1,
        assets: [],
        accounts: accounts,
        creditFirstMonths: firstMonthsMap,
      );

      expect(reportMonth1, contains('operating_expenses: -506.66'));
      expect(reportMonth1, contains('-506.66'));
      expect(reportMonth1, contains('Huion'));

      // Month 2 (2026-05): User makes regular monthly installment payment
      final budgetMonth2 = MonthlyBudget(
        monthId: '2026-05',
        title: 'Травень 2026',
        openingBalances: {},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-05-10',
            category: 'Виплата за',
            subcategory: 'Huion',
            account: 'DB Business',
            amount: -84.44,
            currency: 'EUR',
            businessPercent: 100,
          ),
        ],
        taxAllowances: [],
      );

      // Verify that Month 2 excludes installment repayments to avoid double deduction
      final month2Expenses = BusinessReportService.getBusinessExpenses(
        monthId: '2026-05',
        budget: budgetMonth2,
        accounts: accounts,
        creditFirstMonths: firstMonthsMap,
      );

      expect(month2Expenses.isEmpty, isTrue);

      final reportMonth2 = BusinessReportService.generateReport(
        monthId: '2026-05',
        budget: budgetMonth2,
        assets: [],
        accounts: accounts,
        creditFirstMonths: firstMonthsMap,
      );

      expect(reportMonth2, contains('operating_expenses: -0.00'));
      expect(reportMonth2, contains('*Немає операційних витрат за цей місяць.*'));
    });

    test('BudgetRepository.getCreditFirstBusinessMonths determines earliest month chronologically', () async {
      final tempDir = await Directory.systemTemp.createTemp('lyhvar_credit_first_month_test_');
      addTearDown(() async {
        try {
          await tempDir.delete(recursive: true);
        } catch (_) {}
      });

      final repo = BudgetRepository(budgetDir: tempDir);
      final accounts = [
        const AccountModel(name: 'DB Business', currency: 'EUR', isBusiness: true),
        const AccountModel(
          name: 'Huion',
          currency: 'EUR',
          isCredit: true,
          totalCreditAmount: 506.66,
          monthlyPayment: 84.44,
        ),
      ];
      await repo.saveAccounts(accounts);

      // Create month 2026-05 first
      final budgetMay = MonthlyBudget(
        monthId: '2026-05',
        title: 'Травень 2026',
        openingBalances: {},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-05-10',
            category: 'Виплата за',
            subcategory: 'Huion',
            account: 'DB Business',
            amount: -84.44,
            currency: 'EUR',
            businessPercent: 100,
          ),
        ],
        taxAllowances: [],
      );
      await repo.saveMonth(budgetMay);

      // Create earlier month 2026-04
      final budgetApril = MonthlyBudget(
        monthId: '2026-04',
        title: 'Квітень 2026',
        openingBalances: {},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-04-10',
            category: 'Виплата за',
            subcategory: 'Huion',
            account: 'DB Business',
            amount: -84.44,
            currency: 'EUR',
            businessPercent: 100,
          ),
        ],
        taxAllowances: [],
      );
      await repo.saveMonth(budgetApril);

      // Verify earliest month is correctly identified as 2026-04 despite save order
      final firstMonths = await repo.getCreditFirstBusinessMonths();
      expect(firstMonths['Huion'], '2026-04');
    });

    testWidgets('Business Hub in HomeScreen shares persistent VFD display and Date Bar without slide route', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockBusinessTestRepository();
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Verify initial home screen has Persistent Date Bar and VFD Display
      expect(find.text('Лихвар'), findsOneWidget);
      expect(find.byType(RollingVfdDisplay), findsOneWidget);
      final initialVfdFinder = find.byType(RollingVfdDisplay);
      final initialVfdRect = tester.getRect(initialVfdFinder);
      final initialAccountsRect = tester.getRect(find.byKey(const ValueKey('accounts_summary_section')));
      final homeSpacing = initialAccountsRect.top - initialVfdRect.bottom;

      // Open drawer and tap "Бізнес та Податки"
      final menuButton = find.byIcon(Icons.menu);
      await tester.tap(menuButton);
      await tester.pumpAndSettle();

      final bizMenuItem = find.text('Бізнес та Податки');
      expect(bizMenuItem, findsOneWidget);
      await tester.tap(bizMenuItem);
      await tester.pumpAndSettle();

      // Verify that Business Hub is now open in-place without PRO badge
      expect(find.text('Бізнес та Податки'), findsOneWidget);
      expect(find.text('PRO'), findsNothing);

      // Verify VFD display is at the exact same location as on Home screen
      expect(find.byType(RollingVfdDisplay), findsOneWidget);
      final bizVfdRect = tester.getRect(find.byType(RollingVfdDisplay));
      expect(bizVfdRect.top, equals(initialVfdRect.top));
      expect(bizVfdRect.height, equals(initialVfdRect.height));

      // Verify spacing between VFD display and tabs matches Home screen spacing between VFD and account cards
      final folderTabsRect = tester.getRect(find.byType(FolderTabsBar));
      final bizSpacing = folderTabsRect.top - bizVfdRect.bottom;
      expect(bizSpacing, equals(homeSpacing));

      // Verify Business Hub 4 icon-based folder tabs and bottom action buttons (icon only) are present
      expect(find.byKey(const ValueKey('filter_biz_all')), findsOneWidget);
      expect(find.byKey(const ValueKey('filter_biz_allowances')), findsOneWidget);
      final allowanceTabIcon = tester.widget<Icon>(find.descendant(
        of: find.byKey(const ValueKey('filter_biz_allowances')),
        matching: find.byType(Icon),
      ));
      expect(allowanceTabIcon.color, equals(const Color(0xFF38BDF8).withValues(alpha: 0.60)));
      expect(find.byKey(const ValueKey('filter_biz_assets')), findsOneWidget);
      expect(find.byKey(const ValueKey('filter_biz_annual')), findsOneWidget);
      expect(find.byIcon(Icons.medical_services_outlined), findsOneWidget);
      expect(find.byKey(const ValueKey('business_bottom_bar_row')), findsOneWidget);
      expect(find.byIcon(Icons.home_work_outlined), findsNWidgets(2));
      expect(find.byIcon(Icons.precision_manufacturing_outlined), findsNWidgets(2));
      // Verify refresh button is removed from top right of Business Hub
      expect(find.byIcon(Icons.refresh), findsNothing);

      // 1. Test tapping Home-Office bottom button: opens floating Tax Allowance dialog
      final homeOfficeBtn = find.descendant(
        of: find.byKey(const ValueKey('business_bottom_bar_row')),
        matching: find.byIcon(Icons.home_work_outlined),
      );
      await tester.tap(homeOfficeBtn);
      await tester.pumpAndSettle();

      expect(find.text('Нова норма'), findsOneWidget);
      expect(find.text('Назва норми'), findsOneWidget);
      expect(find.text('Кількість'), findsOneWidget);
      expect(find.text('Ставка'), findsOneWidget);
      expect(find.text('Валюта'), findsOneWidget);
      expect(find.text('Дні'), findsOneWidget);
      expect(find.text('Зберегти'), findsOneWidget);
      expect(find.text('Скасувати'), findsOneWidget);

      // Cancel back to Business Hub
      await tester.tap(find.text('Скасувати'));
      await tester.pumpAndSettle();
      expect(find.text('Бізнес та Податки'), findsOneWidget);

      // 2. Test tapping Assets bottom button: opens floating Business Asset dialog
      final assetBtn = find.descendant(
        of: find.byKey(const ValueKey('business_bottom_bar_row')),
        matching: find.byIcon(Icons.precision_manufacturing_outlined),
      );
      await tester.tap(assetBtn);
      await tester.pumpAndSettle();

      expect(find.text('Новий актив'), findsOneWidget);
      expect(find.text('Назва активу'), findsOneWidget);
      expect(find.text('Вартість'), findsOneWidget);
      expect(find.text('Строк (міс)'), findsOneWidget);
      expect(find.text('Частка бізнесу (%)'), findsOneWidget);
      expect(find.text('Зберегти'), findsOneWidget);
      expect(find.text('Скасувати'), findsOneWidget);

      // Cancel back to Business Hub
      await tester.tap(find.text('Скасувати'));
      await tester.pumpAndSettle();
      expect(find.text('Бізнес та Податки'), findsOneWidget);

      // Verify folder tabs switching and fading edge gradients
      expect(find.byType(FadingEdgesWrapper), findsWidgets);

      // Switch to Allowances tab: VFD turns cyan (0xFF38BDF8) with allowances sum
      await tester.tap(find.byKey(const ValueKey('filter_biz_allowances')));
      await tester.pumpAndSettle();
      final activeAllowanceIcon = tester.widget<Icon>(find.descendant(
        of: find.byKey(const ValueKey('filter_biz_allowances')),
        matching: find.byType(Icon),
      ));
      expect(activeAllowanceIcon.color, equals(const Color(0xFF38BDF8)));
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFF38BDF8)));
      expect(find.text('Немає норм за цей місяць.'), findsOneWidget);

      // Switch to Assets tab: VFD turns yellow (0xFFF59E0B) with monthly AfA sum
      await tester.tap(find.byKey(const ValueKey('filter_biz_assets')));
      await tester.pumpAndSettle();
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFFF59E0B)));
      expect(find.text('Немає доданих активів.'), findsOneWidget);

      // Switch to Annual info tab: VFD turns purple (0xFFA78BFA) with tax deductions sum
      await tester.tap(find.byKey(const ValueKey('filter_biz_annual')));
      await tester.pumpAndSettle();
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFFA78BFA)));
      expect(find.byKey(const PageStorageKey('business_annual_feed')), findsOneWidget);

      // Switch back to Transactions tab: VFD turns green (0xFF10B981) with net profit
      await tester.tap(find.byKey(const ValueKey('filter_biz_all')));
      await tester.pumpAndSettle();
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFF10B981)));
      expect(find.byKey(const PageStorageKey('business_transactions_feed')), findsOneWidget);

      // 3. Verify back button smoothly returns to Home without sliding
      final backButton = find.byTooltip('Назад');
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      expect(find.text('Лихвар'), findsOneWidget);
      expect(find.byType(RollingVfdDisplay), findsOneWidget);

      // 4. Test Home screen tabs: VFD updates color and value accordingly
      // Expense tab -> red
      await tester.tap(find.byKey(const ValueKey('filter_expense')));
      await tester.pumpAndSettle();
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFFEF4444)));

      // Income tab -> green
      await tester.tap(find.byKey(const ValueKey('filter_income')));
      await tester.pumpAndSettle();
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFF10B981)));

      // Transfer tab -> blue
      await tester.tap(find.byKey(const ValueKey('filter_transfer')));
      await tester.pumpAndSettle();
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFF3B82F6)));

      // All tab -> net result
      await tester.tap(find.byKey(const ValueKey('filter_all')));
      await tester.pumpAndSettle();
      expect(tester.widget<RollingVfdDisplay>(find.byType(RollingVfdDisplay)).color, equals(const Color(0xFF10B981)));
    });

    test('BudgetRepository preserves taxAllowances across all operations', () async {
      final tempDir = await Directory.systemTemp.createTemp('budget_allowance_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final repo = BudgetRepository(budgetDir: tempDir);
      final initialBudget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {'DB Euro': 1000.0},
        transfers: [
          TransferItem(
            date: '2026-10-01',
            description: 'Початковий трансфер',
            fromAccount: 'Гаманець',
            toAccount: 'DB Euro',
            amount: 50.0,
            currency: 'EUR',
          ),
        ],
        transactions: [
          const TransactionItem(
            date: '2026-10-02',
            category: 'Продукти',
            account: 'DB Euro',
            amount: -25.0,
            currency: 'EUR',
          ),
        ],
        taxAllowances: [
          TaxAllowanceItem.calculate(
            id: 'ho_1',
            monthId: '2026-10',
            title: 'Home-Office',
            quantity: 22,
            ratePerUnit: 6.0,
          ),
        ],
      );

      // Save initial budget with tax allowance
      await repo.saveMonth(initialBudget);

      // 1. Add Transaction -> taxAllowances MUST remain intact!
      await repo.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          date: '2026-10-03',
          category: 'Кава',
          account: 'DB Euro',
          amount: -3.5,
          currency: 'EUR',
        ),
      );

      var loaded = await repo.loadMonth('2026-10');
      expect(loaded, isNotNull);
      expect(loaded!.taxAllowances.length, 1);
      expect(loaded.taxAllowances.first.title, 'Home-Office');
      expect(loaded.taxAllowances.first.amount, -132.0);

      // 2. Update Transaction -> taxAllowances MUST remain intact!
      await repo.updateTransaction(
        monthId: '2026-10',
        transactionIndex: 1,
        oldTransaction: const TransactionItem(
          date: '2026-10-03',
          category: 'Кава',
          account: 'DB Euro',
          amount: -3.5,
          currency: 'EUR',
        ),
        newTransaction: const TransactionItem(
          date: '2026-10-03',
          category: 'Кава з круасаном',
          account: 'DB Euro',
          amount: -5.0,
          currency: 'EUR',
        ),
      );

      loaded = await repo.loadMonth('2026-10');
      expect(loaded!.taxAllowances.length, 1);
      expect(loaded.taxAllowances.first.title, 'Home-Office');

      // 3. Delete Transaction -> taxAllowances MUST remain intact!
      await repo.deleteTransaction(
        monthId: '2026-10',
        transactionIndex: 1,
        transaction: const TransactionItem(
          date: '2026-10-03',
          category: 'Кава з круасаном',
          account: 'DB Euro',
          amount: -5.0,
          currency: 'EUR',
        ),
      );

      loaded = await repo.loadMonth('2026-10');
      expect(loaded!.taxAllowances.length, 1);
      expect(loaded.taxAllowances.first.title, 'Home-Office');

      // 4. Add Transfer -> taxAllowances MUST remain intact!
      await repo.addTransfer(
        monthId: '2026-10',
        transfer: TransferItem(
          date: '2026-10-04',
          description: 'Новий трансфер',
          fromAccount: 'Гаманець',
          toAccount: 'DB Euro',
          amount: 100.0,
          currency: 'EUR',
        ),
      );

      loaded = await repo.loadMonth('2026-10');
      expect(loaded!.taxAllowances.length, 1);
      expect(loaded.taxAllowances.first.title, 'Home-Office');

      // 5. Update Opening Balance -> taxAllowances MUST remain intact!
      await repo.updateAccountOpeningBalance(
        monthId: '2026-10',
        accountName: 'DB Euro',
        openingBalance: 1200.0,
      );

      loaded = await repo.loadMonth('2026-10');
      expect(loaded!.taxAllowances.length, 1);
      expect(loaded.taxAllowances.first.title, 'Home-Office');
      expect(loaded.taxAllowances.first.amount, -132.0);
    });

    test('MarkdownParser correctly parses alternative headers like ## Норми', () {
      const mdContent = '''---
month: 2026-10
title: Жовтень 2026
currency_rate_usd_eur: 0.89
opening_balances:
  DB Euro: 1000.00
---

# Бюджет: Жовтень 2026

## Норми
| Назва статті | Одиниця | Кількість | Ставка | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Home-Office | дні | 15 | 6.00 | -90.00 | EUR |

## Підсумки місяця
- **Доходи EUR:** 0.00 €
- **Витрати EUR:** 0.00 €
- **Чистий результат EUR:** 0.00 €
''';

      final budget = MarkdownParser.parseContent(monthId: '2026-10', content: mdContent);
      expect(budget.taxAllowances.length, 1);
      expect(budget.taxAllowances.first.title, 'Home-Office');
      expect(budget.taxAllowances.first.quantity, 15);
      expect(budget.taxAllowances.first.ratePerUnit, 6.0);
      expect(budget.taxAllowances.first.amount, -90.0);
    });

    test('BusinessAsset Markdown serialization and parsing', () {
      final assets = [
        const BusinessAsset(
          id: 'asset_mac_mini',
          name: 'Mac Mini M4 Pro',
          purchaseDate: '2026-10-15',
          initialCost: 1512.72,
          usefulLifeMonths: 36,
          businessPercent: 100,
          currency: 'EUR',
        ),
        const BusinessAsset(
          id: 'asset_phone',
          name: 'iPhone 15 Pro',
          purchaseDate: '2026-05-10',
          initialCost: 1200.0,
          usefulLifeMonths: 24,
          businessPercent: 50,
          currency: 'EUR',
        ),
      ];

      final markdown = BusinessAsset.serializeList(assets);
      expect(markdown, contains('# Бізнес-активи (AfA / Depreciation)'));
      expect(markdown, contains('| asset_mac_mini | Mac Mini M4 Pro | 2026-10-15 | 1512.72 | EUR | 36 | 100% | Активний |  |'));
      expect(markdown, contains('| asset_phone | iPhone 15 Pro | 2026-05-10 | 1200.00 | EUR | 24 | 50% | Активний |  |'));

      final parsed = BusinessAsset.parseMarkdown(markdown);
      expect(parsed.length, 2);
      expect(parsed[0].id, 'asset_mac_mini');
      expect(parsed[0].name, 'Mac Mini M4 Pro');
      expect(parsed[0].purchaseDate, '2026-10-15');
      expect(parsed[0].initialCost, 1512.72);
      expect(parsed[0].usefulLifeMonths, 36);
      expect(parsed[0].businessPercent, 100);
      expect(parsed[0].currency, 'EUR');

      expect(parsed[1].id, 'asset_phone');
      expect(parsed[1].name, 'iPhone 15 Pro');
      expect(parsed[1].businessPercent, 50);

      // Also parse table without ID column (e.g. edited by user in Obsidian)
      const userEditedMd = '''
# Бізнес-активи

| Назва активу | Дата покупки | Вартість | Валюта | Строк (міс) | Частка % |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Робочий стіл | 2026-02-01 | 450.00 | EUR | 12 | 100% |
''';
      final parsedUserMd = BusinessAsset.parseMarkdown(userEditedMd);
      expect(parsedUserMd.length, 1);
      expect(parsedUserMd[0].name, 'Робочий стіл');
      expect(parsedUserMd[0].initialCost, 450.0);
      expect(parsedUserMd[0].usefulLifeMonths, 12);
      expect(parsedUserMd[0].currency, 'EUR');
      expect(parsedUserMd[0].id, isNotEmpty);
    });

    test('BudgetRepository loads and saves assets to business/assets.md with auto-migration', () async {
      final tempDir = await Directory.systemTemp.createTemp('budget_assets_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final repo = BudgetRepository(budgetDir: tempDir);

      // Case 1: Legacy assets.json exists, business/assets.md does not yet exist
      final legacyJsonFile = File('${tempDir.path}/assets.json');
      await legacyJsonFile.writeAsString('''[
  {
    "id": "asset_legacy",
    "name": "Legacy Monitor",
    "purchaseDate": "2026-03-01",
    "initialCost": 600.0,
    "usefulLifeMonths": 24,
    "businessPercent": 100,
    "currency": "EUR"
  }
]''');

      // loadAssets should auto-migrate from JSON to business/assets.md
      final loadedFromLegacy = await repo.loadAssets();
      expect(loadedFromLegacy.length, 1);
      expect(loadedFromLegacy.first.name, 'Legacy Monitor');

      final createdMdFile = File('${tempDir.path}/business/assets.md');
      expect(await createdMdFile.exists(), isTrue);
      final mdContent = await createdMdFile.readAsString();
      expect(mdContent, contains('Legacy Monitor'));
      expect(mdContent, contains('600.00'));

      // Case 2: Save new asset - writes to both business/assets.md and assets.json
      await repo.addAsset(const BusinessAsset(
        id: 'asset_camera',
        name: 'Webcam 4K',
        purchaseDate: '2026-06-01',
        initialCost: 200.0,
        usefulLifeMonths: 12,
        businessPercent: 100,
        currency: 'EUR',
      ));

      final allAssets = await repo.loadAssets();
      expect(allAssets.length, 2);
      expect(allAssets.any((a) => a.name == 'Webcam 4K'), isTrue);

      final updatedMd = await createdMdFile.readAsString();
      expect(updatedMd, contains('Webcam 4K'));
      expect(updatedMd, contains('200.00'));

      // Case 3: Delete asset
      await repo.deleteAsset('asset_legacy');
      final remainingAssets = await repo.loadAssets();
      expect(remainingAssets.length, 1);
      expect(remainingAssets.first.name, 'Webcam 4K');
    });

    test('Tax deduction transaction serialization, parsing, and exclusion from operational profit', () {
      const taxTx = TransactionItem(
        id: 'tx_deduction1',
        date: '2026-10-15',
        category: 'Сімейні',
        subcategory: 'Страхування',
        note: 'Медична страховка',
        account: 'DB Euro',
        amount: -817.05,
        currency: 'EUR',
        businessPercent: 100,
        isTaxDeduction: true,
      );

      final row = taxTx.toMarkdownRow();
      expect(row, contains('100% [tax]'));

      final parts = row.split('|').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
      final parsedTx = TransactionItem.fromMarkdownParts(parts);
      expect(parsedTx, isNotNull);
      expect(parsedTx!.isTaxDeduction, isTrue);
      expect(parsedTx.businessPercent, 100);
      expect(parsedTx.id, equals('tx_deduction1'));

      final accounts = [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'DB Business', currency: 'EUR', isBusiness: true),
      ];
      final accMap = {for (final a in accounts) a.name: a};

      // Excluded from operational business transactions
      expect(BusinessReportService.isTransactionBusiness(parsedTx, accMap), isFalse);
      expect(BusinessReportService.isTaxDeduction(parsedTx), isTrue);

      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        exchangeRateUsdEur: 0.89,
        openingBalances: {},
        transfers: [],
        transactions: [
          const TransactionItem(
            date: '2026-10-06',
            category: 'Послуги',
            account: 'DB Business',
            amount: 2000.0,
            currency: 'EUR',
            businessPercent: 100,
          ),
          taxTx,
        ],
        taxAllowances: [],
      );

      final report = BusinessReportService.generateReport(
        monthId: '2026-10',
        budget: budget,
        assets: [],
        accounts: accounts,
      );

      // Report includes it in the annual deductions block
      expect(report, contains('Довідка для річної декларації (Податкові відрахування)'));
      expect(report, contains('tx_deduction1'));
      expect(report, contains('-817.05'));
    });

    test('Personal tax deduction without business percentage serializes and parses cleanly', () {
      const personalTaxTx = TransactionItem(
        id: 'tx_pers_deduct',
        date: '2026-10-18',
        category: 'Діти',
        subcategory: 'Кіндергельд',
        note: 'Kindergeld виплата',
        account: 'DB Euro',
        amount: 250.0,
        currency: 'EUR',
        businessPercent: null,
        isTaxDeduction: true,
      );

      final row = personalTaxTx.toMarkdownRow();
      expect(row, contains('[tax]'));
      expect(row, isNot(contains('%')));

      final parts = row.split('|').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
      final parsedTx = TransactionItem.fromMarkdownParts(parts);
      expect(parsedTx, isNotNull);
      expect(parsedTx!.isTaxDeduction, isTrue);
      expect(parsedTx.businessPercent, isNull);
      expect(parsedTx.id, equals('tx_pers_deduct'));

      final accounts = [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
      ];
      final accMap = {for (final a in accounts) a.name: a};

      expect(BusinessReportService.isTransactionBusiness(parsedTx, accMap), isFalse);
      expect(BusinessReportService.isTaxDeduction(parsedTx), isTrue);
    });

    test('Transaction with insurance category is NOT automatically a tax deduction unless explicitly set', () {
      const autoInsuranceTx = TransactionItem(
        id: 'tx_auto_insurance',
        date: '2026-10-15',
        category: 'Авто',
        subcategory: 'Авто-страхування',
        note: 'Страхування авто',
        account: 'DB Euro',
        amount: -350.0,
        currency: 'EUR',
        isTaxDeduction: false,
      );

      final accounts = [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
      ];
      final accMap = {for (final a in accounts) a.name: a};

      expect(BusinessReportService.isTaxDeduction(autoInsuranceTx), isFalse);
      expect(BusinessReportService.isHealthInsurance(autoInsuranceTx), isFalse);
      expect(BusinessReportService.isChildBenefit(autoInsuranceTx), isFalse);
      expect(BusinessReportService.isTransactionBusiness(autoInsuranceTx, accMap), isFalse);
    });

    test('BusinessFeatureService controls enable/disable status', () async {
      SharedPreferences.setMockInitialValues({});
      BusinessFeatureService.isEnabled.value = true;
      expect(BusinessFeatureService.isEnabled.value, isTrue);

      await BusinessFeatureService.setEnabled(false);
      expect(BusinessFeatureService.isEnabled.value, isFalse);

      SharedPreferences.setMockInitialValues({});
      BusinessFeatureService.isEnabled.value = true;
      expect(BusinessFeatureService.isEnabled.value, isTrue);
    });

    testWidgets('HomeScreen drawer displays Business & Tax toggle in Settings section without PRO markers', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      BusinessFeatureService.isEnabled.value = true;
      final repo = _MockBusinessTestRepository();
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // Open drawer
      final menuButton = find.byIcon(Icons.menu);
      await tester.tap(menuButton);
      await tester.pumpAndSettle();

      // Verify Settings section has the toggle, no ДЕБАГ section, and no PRO markers
      expect(find.text('НАЛАШТУВАННЯ'), findsOneWidget);
      expect(find.text('ДЕБАГ'), findsNothing);
      expect(find.text('Бізнес та податки'), findsOneWidget);
      expect(find.text('Бізнес та податки (PRO)'), findsNothing);
      expect(find.text('PRO'), findsNothing);
      expect(find.text('Бізнес та Податки'), findsOneWidget);

      // Verify the toggle is present and disables/enables business features
      final switchFinder = find.byType(CustomBusinessSwitch);
      expect(switchFinder, findsOneWidget);

      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(BusinessFeatureService.isEnabled.value, isFalse);
      expect(find.text('Бізнес та Податки'), findsNothing);

      // Restore enabled state
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(BusinessFeatureService.isEnabled.value, isTrue);
      expect(find.text('Бізнес та Податки'), findsOneWidget);
    });

    testWidgets('Editing Tax Allowance updates existing record in place without duplication', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockBusinessTestRepository();
      repo.currentBudget = repo.currentBudget!.copyWith(
        taxAllowances: [
          const TaxAllowanceItem(
            id: 'allowance_1',
            monthId: '2026-10',
            title: 'Домашній офіс',
            unitType: 'days',
            unitLabel: 'дні',
            quantity: 15,
            ratePerUnit: 6.0,
            amount: -90.0,
            currency: 'EUR',
            notes: 'Робочі дні',
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.businessHub,
        ),
      ));
      await tester.pumpAndSettle();

      // Switch to Allowances tab (index 1)
      final allowancesTab = find.byTooltip('Норми');
      expect(allowancesTab, findsOneWidget);
      await tester.tap(allowancesTab);
      await tester.pumpAndSettle();

      // Verify the existing allowance card is visible
      expect(find.text('Домашній офіс'), findsOneWidget);
      expect(find.text('-90.00 €'), findsOneWidget);

      // Tap on the card to edit
      await tester.tap(find.text('Домашній офіс'));
      await tester.pumpAndSettle();

      // Verify edit view title
      expect(find.text('Редагувати норму'), findsOneWidget);

      // Check pre-filled quantity field and update it
      final qtyFinder = find.widgetWithText(TextField, '15');
      expect(qtyFinder, findsOneWidget);
      await tester.enterText(qtyFinder, '20');
      await tester.pumpAndSettle();

      // Tap Save button in bottom bar
      final saveBtn = find.text('Зберегти');
      expect(saveBtn, findsOneWidget);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Verify returned to Business Hub
      expect(find.text('Бізнес та Податки'), findsOneWidget);

      // Verify the allowance was updated in the repository without duplication
      expect(repo.currentBudget?.taxAllowances.length, equals(1));
      final updatedAllowance = repo.currentBudget!.taxAllowances.first;
      expect(updatedAllowance.id, equals('allowance_1'));
      expect(updatedAllowance.title, equals('Домашній офіс'));
      expect(updatedAllowance.quantity, equals(20.0));
      expect(updatedAllowance.amount, equals(-120.0));
    });

    testWidgets('Editing Business Asset updates existing record in place without duplication', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockBusinessTestRepository();
      repo.assetsList = [
        const BusinessAsset(
          id: 'asset_1',
          name: 'Mac Mini M4',
          purchaseDate: '2026-05-10',
          initialCost: 1200.0,
          currency: 'EUR',
          usefulLifeMonths: 36,
          businessPercent: 100,
          notes: 'Робочий комп',
        ),
      ];
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.businessHub,
        ),
      ));
      await tester.pumpAndSettle();

      // Switch to Assets tab (index 2)
      final assetsTab = find.byTooltip('Активи (AfA)');
      expect(assetsTab, findsOneWidget);
      await tester.tap(assetsTab);
      await tester.pumpAndSettle();

      // Verify existing asset is visible
      expect(find.text('Mac Mini M4'), findsOneWidget);

      // Tap on the card to edit
      await tester.tap(find.text('Mac Mini M4'));
      await tester.pumpAndSettle();

      // Verify edit view title
      expect(find.text('Редагувати актив'), findsOneWidget);

      // Check pre-filled cost field and update it
      final costFinder = find.widgetWithText(TextField, '1200.00');
      expect(costFinder, findsOneWidget);
      await tester.enterText(costFinder, '1500');
      await tester.pumpAndSettle();

      // Tap Save button in bottom bar
      final saveBtn = find.text('Зберегти');
      expect(saveBtn, findsOneWidget);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Verify returned to Business Hub
      expect(find.text('Бізнес та Податки'), findsOneWidget);

      // Verify asset updated without duplication
      expect(repo.assetsList.length, equals(1));
      final updatedAsset = repo.assetsList.first;
      expect(updatedAsset.id, equals('asset_1'));
      expect(updatedAsset.name, equals('Mac Mini M4'));
      expect(updatedAsset.initialCost, equals(1500.0));
    });

    testWidgets('Delete button in AppBar when editing Allowance removes it after confirmation', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockBusinessTestRepository();
      repo.currentBudget = repo.currentBudget!.copyWith(
        taxAllowances: [
          const TaxAllowanceItem(
            id: 'allowance_1',
            monthId: '2026-10',
            title: 'Домашній офіс',
            unitType: 'days',
            unitLabel: 'дні',
            quantity: 15,
            ratePerUnit: 6.0,
            amount: -90.0,
            currency: 'EUR',
            notes: 'Робочі дні',
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.businessHub,
        ),
      ));
      await tester.pumpAndSettle();

      // Switch to Allowances tab
      await tester.tap(find.byTooltip('Норми'));
      await tester.pumpAndSettle();

      // Tap card
      await tester.tap(find.text('Домашній офіс'));
      await tester.pumpAndSettle();

      // Tap delete in dialog
      final deleteBtn = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byTooltip('Видалити'),
      );
      expect(deleteBtn, findsOneWidget);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      // Confirm in dialog
      expect(find.text('Видалити норму?'), findsOneWidget);
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();

      // Verify returned and allowance removed
      expect(repo.currentBudget?.taxAllowances.isEmpty, isTrue);
    });

    testWidgets('Delete button in AppBar when editing Asset removes it after confirmation', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockBusinessTestRepository();
      repo.assetsList = [
        const BusinessAsset(
          id: 'asset_1',
          name: 'Mac Mini M4',
          purchaseDate: '2026-05-10',
          initialCost: 1200.0,
          currency: 'EUR',
          usefulLifeMonths: 36,
          businessPercent: 100,
          notes: 'Робочий комп',
        ),
      ];
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.businessHub,
        ),
      ));
      await tester.pumpAndSettle();

      // Switch to Assets tab
      await tester.tap(find.byTooltip('Активи (AfA)'));
      await tester.pumpAndSettle();

      // Tap card
      await tester.tap(find.text('Mac Mini M4'));
      await tester.pumpAndSettle();

      // Tap delete in dialog
      final deleteBtn = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byTooltip('Видалити'),
      );
      expect(deleteBtn, findsOneWidget);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      // Confirm in dialog
      expect(find.text('Видалити актив?'), findsOneWidget);
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();

      // Verify returned and asset removed
      expect(repo.assetsList.isEmpty, isTrue);
    });

    testWidgets('Transaction with 50% business allocation displays full amount in home feed and 50% amount in Business Hub', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _MockBusinessTestRepository();
      repo.currentBudget = repo.currentBudget!.copyWith(
        transactions: [
          const TransactionItem(
            date: '2026-10-15',
            category: 'Зв\'язок',
            subcategory: 'Інтернет',
            note: 'Vodafone',
            account: 'DB Euro',
            amount: -40.0,
            currency: 'EUR',
            businessPercent: 50,
          ),
        ],
      );

      // 1. Check Home Screen (global transactions feed)
      await tester.pumpWidget(MaterialApp(
        home: HomeScreen(
          repository: repo,
          initialShellMode: AppShellMode.home,
        ),
      ));
      await tester.pumpAndSettle();

      // On Home Screen: prominent amount shows full -40.00 €, badge shows work icon with 50%
      expect(find.text('-40.00 €'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.byIcon(Icons.work_outline), findsWidgets);

      // 2. Open drawer and navigate to Business Hub
      final menuButton = find.byIcon(Icons.menu);
      await tester.tap(menuButton);
      await tester.pumpAndSettle();

      final bizMenuItem = find.text('Бізнес та Податки');
      await tester.tap(bizMenuItem);
      await tester.pumpAndSettle();

      // In Business Hub: prominent amount on card shows 50% of 40.00 € -> -20.00 €!
      expect(find.text('-20.00 €'), findsOneWidget);
      // Badge shows: work icon with 50% (з 40.00 €)
      expect(find.text('50% (з 40.00 €)'), findsOneWidget);
      expect(find.byIcon(Icons.work_outline), findsWidgets);

      // Total business expenses in subline should be 20.00 €
      expect(find.text('20.00 €'), findsOneWidget);
    });

    testWidgets('Tax deduction transactions (insurance and dentist) on personal accounts display full amounts in Business Hub tab 4', (tester) async {
      final mockRepo = _MockBusinessTestRepository();
      mockRepo.currentBudget = mockRepo.currentBudget!.copyWith(
        transactions: [
          ...mockRepo.currentBudget!.transactions,
          const TransactionItem(
            date: '2026-10-06',
            category: 'Сімейні',
            subcategory: 'Страхування',
            note: 'Страховка',
            account: 'DB Euro',
            amount: -817.05,
            currency: 'EUR',
            isTaxDeduction: true,
          ),
          const TransactionItem(
            date: '2026-10-07',
            category: 'Здоров\'я',
            subcategory: 'Стоматолог',
            note: 'Стоматолог',
            account: 'DB Euro',
            amount: -653.00,
            currency: 'EUR',
            isTaxDeduction: true,
          ),
        ],
      );

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(repository: mockRepo),
        ),
      );
      await tester.pumpAndSettle();

      // Open drawer and navigate to Business Hub
      final menuButton = find.byIcon(Icons.menu);
      await tester.tap(menuButton);
      await tester.pumpAndSettle();

      final bizMenuItem = find.text('Бізнес та Податки');
      await tester.tap(bizMenuItem);
      await tester.pumpAndSettle();

      // Tap on Tab 4: biz_annual (Вирахування)
      final annualTab = find.byKey(const ValueKey('filter_biz_annual'));
      await tester.tap(annualTab);
      await tester.pumpAndSettle();

      // Ensure both records show their real non-zero amounts, NOT 0.00 €!
      expect(find.text('-817.05 €'), findsOneWidget);
      expect(find.text('-653.00 €'), findsOneWidget);
      expect(find.text('0.00 €'), findsNothing);

      // Verify badges display medical_services_outlined icon and 'Відрахування'
      expect(find.text('Відрахування'), findsNWidgets(2));
      expect(find.byIcon(Icons.medical_services_outlined), findsWidgets);
    });

    testWidgets('BusinessHubView displays correct status labels for active, future, and written-off assets', (tester) async {
      final mockRepo = _MockBusinessTestRepository();
      mockRepo.assetsList = [
        const BusinessAsset(
          id: 'asset_active',
          name: 'Active Display',
          purchaseDate: '2026-10-01',
          initialCost: 1200.0,
          usefulLifeMonths: 12,
          businessPercent: 100,
        ),
        const BusinessAsset(
          id: 'asset_future',
          name: 'Future Machine',
          purchaseDate: '2026-12-01',
          initialCost: 2400.0,
          usefulLifeMonths: 24,
          businessPercent: 100,
        ),
        const BusinessAsset(
          id: 'asset_written_off',
          name: 'Old Printer',
          purchaseDate: '2020-01-01',
          initialCost: 360.0,
          usefulLifeMonths: 12,
          businessPercent: 100,
        ),
      ];

      mockRepo.currentBudget = mockRepo.currentBudget!.copyWith(
        taxAllowances: [
          TaxAllowanceItem.calculate(
            id: 'allowance_flat',
            monthId: '2026-10',
            title: 'Internet Flat',
            unitType: 'flat',
            quantity: 1,
            ratePerUnit: 50.0,
          ),
        ],
      );

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(repository: mockRepo),
        ),
      );
      await tester.pumpAndSettle();

      // Open drawer and navigate to Business Hub
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Бізнес та Податки'));
      await tester.pumpAndSettle();

      // Check Allowances tab (Tab 2: filter_biz_allowances)
      final allowancesTab = find.byKey(const ValueKey('filter_biz_allowances'));
      await tester.tap(allowancesTab);
      await tester.pumpAndSettle();

      expect(find.text('Internet Flat'), findsOneWidget);
      expect(find.text('Фіксована норма'), findsOneWidget);

      // Check Assets tab (Tab 3: filter_biz_assets)
      final assetsTab = find.byKey(const ValueKey('filter_biz_assets'));
      await tester.tap(assetsTab);
      await tester.pumpAndSettle();

      // Active asset should display monthly depreciation
      expect(find.text('Active Display'), findsOneWidget);
      expect(find.text('-100.00 €'), findsOneWidget);

      // Future asset should display "З 2026-12", NOT "Списано"!
      expect(find.text('Future Machine'), findsOneWidget);
      expect(find.text('З 2026-12'), findsOneWidget);

      // Truly expired asset should display "Списано"
      expect(find.text('Old Printer'), findsOneWidget);
      expect(find.text('Списано'), findsOneWidget);
    });
  });
}

class _MockBusinessTestRepository implements IBudgetRepository {
  List<BusinessAsset> assetsList = [];
  MonthlyBudget? currentBudget;

  _MockBusinessTestRepository() {
    currentBudget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Business': 2000.0, 'DB Euro': 500.0},
      transfers: [],
      transactions: [
        const TransactionItem(
          date: '2026-10-05',
          category: 'Послуги',
          account: 'DB Business',
          amount: 1500.0,
          currency: 'EUR',
          businessPercent: 100,
        ),
      ],
      taxAllowances: [],
    );

    assetsList = [];
  }

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Business', currency: 'EUR', isBusiness: true),
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(name: 'Послуги', isIncome: true),
        CategoryModel(name: 'Зв\'язок', isIncome: false),
      ];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<List<BusinessAsset>> loadAssets() async => List.from(assetsList);

  @override
  Future<void> saveAssets(List<BusinessAsset> assets) async {
    assetsList = List.from(assets);
  }

  @override
  Future<void> addAsset(BusinessAsset asset) async {
    final idx = assetsList.indexWhere((a) => a.id == asset.id);
    if (idx >= 0) {
      assetsList[idx] = asset;
    } else {
      assetsList.add(asset);
    }
  }

  @override
  Future<void> deleteAsset(String assetId) async {
    assetsList.removeWhere((a) => a.id == assetId);
  }

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => currentBudget;

  @override
  Future<void> saveMonth(MonthlyBudget budget) async {
    currentBudget = budget;
  }

  @override
  Future<void> syncBusinessReport(String monthId) async {}

  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async => {};

  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async => 0.0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
