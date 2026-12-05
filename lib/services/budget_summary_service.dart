import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/monthly_budget.dart';
import 'business_report_service.dart';
import 'currency_rate_service.dart';

/// Stateless financial summary and credit debt calculations shared across screens.
class BudgetSummaryService {
  const BudgetSummaryService._();

  /// Returns remaining credit debt clamped to zero.
  static double calculateCreditRemainingDebt(
    AccountModel account, {
    double totalPaid = 0.0,
  }) {
    if (!account.isCredit) return 0.0;
    final remaining = (account.totalCreditAmount ?? 0.0) - totalPaid;
    return remaining > 0 ? remaining : 0.0;
  }

  /// Sums all income transactions in [budget] converted to [targetCurrency].
  static double calculateTotalIncomeInCurrency(
    MonthlyBudget? budget,
    Map<String, AccountModel> accountMap, {
    String? targetCurrency,
    CurrencyRateService? rateService,
  }) {
    if (budget == null) return 0.0;
    final rates = rateService ?? CurrencyRateService.instance;
    final target = targetCurrency ?? rates.mainCurrency;
    return budget.transactions.fold<double>(0.0, (sum, t) {
      if (!t.isIncome) return sum;
      final curr = t.currency.isNotEmpty
          ? t.currency
          : (accountMap[t.account]?.currency ?? 'EUR');
      return sum + rates.convert(t.amount.abs(), from: curr, to: target);
    });
  }

  /// Sums all expense transactions in [budget] converted to [targetCurrency].
  static double calculateTotalExpenseInCurrency(
    MonthlyBudget? budget,
    Map<String, AccountModel> accountMap, {
    String? targetCurrency,
    CurrencyRateService? rateService,
  }) {
    if (budget == null) return 0.0;
    final rates = rateService ?? CurrencyRateService.instance;
    final target = targetCurrency ?? rates.mainCurrency;
    return budget.transactions.fold<double>(0.0, (sum, t) {
      if (!t.isExpense) return sum;
      final curr = t.currency.isNotEmpty
          ? t.currency
          : (accountMap[t.account]?.currency ?? 'EUR');
      return sum + rates.convert(t.amount.abs(), from: curr, to: target);
    });
  }

  /// Sums all transfers in [budget] converted to [targetCurrency].
  static double calculateTotalTransfersInCurrency(
    MonthlyBudget? budget,
    Map<String, AccountModel> accountMap, {
    String? targetCurrency,
    CurrencyRateService? rateService,
  }) {
    if (budget == null) return 0.0;
    final rates = rateService ?? CurrencyRateService.instance;
    final target = targetCurrency ?? rates.mainCurrency;
    return budget.transfers.fold<double>(0.0, (sum, tr) {
      final curr = tr.currency.isNotEmpty
          ? tr.currency
          : (accountMap[tr.fromAccount]?.currency ?? 'EUR');
      return sum + rates.convert(tr.amount.abs(), from: curr, to: target);
    });
  }

  /// Sums monthly tax allowances in EUR.
  static double calculateTotalAllowancesEur(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    double sum = 0.0;
    for (final item in budget.taxAllowances) {
      sum += item.amount.abs();
    }
    return sum;
  }

  /// Sums depreciable business asset depreciation for [budget.monthId] in EUR.
  static double calculateTotalAssetsDepreciationEur(
    MonthlyBudget? budget,
    List<BusinessAsset> assets,
  ) {
    if (budget == null) return 0.0;
    double sum = 0.0;
    for (final asset in assets.where((a) => a.isDepreciableInMonth(budget.monthId))) {
      sum += asset.depreciationForMonth(budget.monthId);
    }
    return sum;
  }

  /// Sums tax-deductible transactions weighted by business percentage.
  static double calculateTotalTaxDeductionsEur(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    double sum = 0.0;
    for (final tx in budget.transactions) {
      if (BusinessReportService.isTaxDeduction(tx)) {
        final pct = tx.businessPercent ?? 100;
        sum += tx.amount.abs() * (pct / 100.0);
      }
    }
    return sum;
  }

  /// Calculates weighted business revenue for [budget].
  static double calculateBusinessRevenue(
    MonthlyBudget? budget,
    Map<String, AccountModel> accountMap,
  ) {
    if (budget == null) return 0.0;
    double sum = 0.0;
    for (final tx in budget.transactions) {
      if (tx.isIncome && BusinessReportService.isTransactionBusiness(tx, accountMap)) {
        final pct = BusinessReportService.getEffectiveBusinessPercent(tx, accountMap);
        sum += tx.amount * (pct / 100.0);
      }
    }
    return sum;
  }

  /// Calculates total business expenses (operating + depreciation + tax allowances) for [budget].
  static double calculateBusinessTotalExpenses({
    required MonthlyBudget? budget,
    required List<AccountModel> accounts,
    required Map<String, AccountModel> accountMap,
    required List<BusinessAsset> assets,
    required Map<String, String>? creditFirstMonths,
  }) {
    if (budget == null) return 0.0;
    final opExpenseTxs = BusinessReportService.getBusinessExpenses(
      monthId: budget.monthId,
      budget: budget,
      accounts: accounts,
      creditFirstMonths: creditFirstMonths,
    );
    double opExpenses = 0.0;
    for (final tx in opExpenseTxs) {
      final pct = BusinessReportService.getEffectiveBusinessPercent(tx, accountMap);
      opExpenses += tx.amount * (pct / 100.0);
    }

    final depreciation = calculateTotalAssetsDepreciationEur(budget, assets);
    final allowances = calculateTotalAllowancesEur(budget);

    return opExpenses.abs() + depreciation + allowances;
  }

  /// Calculates net business profit for [budget].
  static double calculateNetBusinessProfit({
    required MonthlyBudget? budget,
    required List<AccountModel> accounts,
    required Map<String, AccountModel> accountMap,
    required List<BusinessAsset> assets,
    required Map<String, String>? creditFirstMonths,
  }) {
    final revenue = calculateBusinessRevenue(budget, accountMap);
    final expenses = calculateBusinessTotalExpenses(
      budget: budget,
      accounts: accounts,
      accountMap: accountMap,
      assets: assets,
      creditFirstMonths: creditFirstMonths,
    );
    return revenue - expenses;
  }
}
