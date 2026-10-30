import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/business_asset.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/tax_allowance_item.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/services/business_report_service.dart';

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
  });
}