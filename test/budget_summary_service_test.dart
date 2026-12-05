import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/tax_allowance_item.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_summary_service.dart';

void main() {
  group('BudgetSummaryService', () {
    test('calculateCreditRemainingDebt clamps to zero and ignores non-credit accounts', () {
      const credit = AccountModel(
        name: 'Loan',
        isCredit: true,
        totalCreditAmount: 1000.0,
      );
      const debit = AccountModel(name: 'Card', isCredit: false, totalCreditAmount: 500.0);

      expect(BudgetSummaryService.calculateCreditRemainingDebt(credit, totalPaid: 250.0), 750.0);
      expect(BudgetSummaryService.calculateCreditRemainingDebt(credit, totalPaid: 1200.0), 0.0);
      expect(BudgetSummaryService.calculateCreditRemainingDebt(debit, totalPaid: 100.0), 0.0);
    });

    test('calculates income, expenses, transfers, allowances, and tax deductions', () {
      const accMap = {
        'Card': AccountModel(name: 'Card', currency: 'EUR'),
        'Biz': AccountModel(name: 'Biz', currency: 'EUR', isBusiness: true),
      };
      final budget = MonthlyBudget(
        monthId: '2026-11',
        title: 'Nov 2026',
        openingBalances: const {'Card': 1000.0},
        transactions: const [
          TransactionItem(
            date: '2026-11-01',
            category: 'Salary',
            account: 'Card',
            amount: 2000.0,
            currency: 'EUR',
          ),
          TransactionItem(
            date: '2026-11-02',
            category: 'Client',
            account: 'Biz',
            amount: 500.0,
            currency: 'EUR',
            businessPercent: 100,
          ),
          TransactionItem(
            date: '2026-11-03',
            category: 'Food',
            account: 'Card',
            amount: -150.0,
            currency: 'EUR',
          ),
          TransactionItem(
            date: '2026-11-04',
            category: 'Insurance',
            account: 'Card',
            amount: -200.0,
            currency: 'EUR',
            isTaxDeduction: true,
            businessPercent: 50,
          ),
        ],
        transfers: const [
          TransferItem(
            date: '2026-11-05',
            description: 'Move',
            fromAccount: 'Card',
            toAccount: 'Biz',
            amount: 300.0,
            currency: 'EUR',
          ),
        ],
        taxAllowances: const [
          TaxAllowanceItem(
            id: 'a1',
            monthId: '2026-11',
            title: 'Home office',
            amount: 120.0,
          ),
        ],
      );

      expect(
        BudgetSummaryService.calculateTotalIncomeInCurrency(
          budget,
          accMap,
          targetCurrency: 'EUR',
        ),
        2500.0,
      );
      expect(
        BudgetSummaryService.calculateTotalExpenseInCurrency(
          budget,
          accMap,
          targetCurrency: 'EUR',
        ),
        350.0,
      );
      expect(
        BudgetSummaryService.calculateTotalTransfersInCurrency(
          budget,
          accMap,
          targetCurrency: 'EUR',
        ),
        300.0,
      );
      expect(BudgetSummaryService.calculateTotalAllowancesEur(budget), 120.0);
      expect(BudgetSummaryService.calculateTotalTaxDeductionsEur(budget), 100.0);
      expect(BudgetSummaryService.calculateBusinessRevenue(budget, accMap), 500.0);
    });
  });
}
