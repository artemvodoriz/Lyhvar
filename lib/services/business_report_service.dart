import 'dart:io';
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';

/// Generates and manages clean standalone business & tax reports in budget_data/business/YYYY-MM.md.
class BusinessReportService {
  /// Checks whether a transaction is considered a business transaction.
  /// Tax deductions are excluded from operational business transactions.
  static bool isTransactionBusiness(TransactionItem tx, Map<String, AccountModel> accountMap) {
    if (isTaxDeduction(tx)) {
      return false;
    }
    if (tx.businessPercent != null) {
      return tx.businessPercent! > 0;
    }
    final acct = accountMap[tx.account];
    return acct?.isBusiness ?? false;
  }

  /// Checks whether transaction is marked as a tax deduction.
  /// Deductions are exclusively determined by the user's manual assignment (tx.isTaxDeduction).
  static bool isTaxDeduction(TransactionItem tx) {
    return tx.isTaxDeduction;
  }

  /// Gets effective business percentage for a transaction (defaults to 100% if account is business).
  static int getEffectiveBusinessPercent(TransactionItem tx, Map<String, AccountModel> accountMap) {
    if (tx.businessPercent != null) {
      return tx.businessPercent!;
    }
    if (isTaxDeduction(tx)) {
      return 100;
    }
    final acct = accountMap[tx.account];
    return (acct?.isBusiness ?? false) ? 100 : 0;
  }

  /// Checks whether transaction is related to health insurance deduction.
  /// Requires the transaction to be a user-assigned tax deduction with taxRole 'health_insurance'.
  static bool isHealthInsurance(TransactionItem tx) {
    return tx.isTaxDeduction && tx.taxRole == 'health_insurance';
  }

  /// Checks whether transaction is related to child benefit (Kindergeld).
  /// Requires the transaction to be a user-assigned tax deduction with taxRole 'child_benefit'.
  static bool isChildBenefit(TransactionItem tx) {
    return tx.isTaxDeduction && tx.taxRole == 'child_benefit';
  }

  /// Finds the credit account linked to a transaction, if any.
  static AccountModel? findLinkedCreditAccount(TransactionItem tx, List<AccountModel> accounts) {
    for (final acc in accounts) {
      if (!acc.isCredit) continue;
      final target = acc.name.trim().toLowerCase();
      final cat = tx.category.trim().toLowerCase();
      final sub = tx.subcategory.trim().toLowerCase();
      final accName = tx.account.trim().toLowerCase();
      if (accName == target ||
          (sub.isNotEmpty && sub == target) ||
          cat == 'виплата за $target' ||
          cat == 'payment for $target' ||
          ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
          (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
          (cat.startsWith('payment for ') && cat.endsWith(target))) {
        return acc;
      }
    }
    return null;
  }

  /// Extracts operational business expenses for a month, correctly handling installment/credit purchases.
  /// For credit accounts (installments):
  /// - In the earliest/first month containing a business payment for that credit, the entire totalCreditAmount is included as a single expense.
  /// - In subsequent months, installment repayment transactions are excluded from operating expenses to prevent duplicate write-offs.
  static List<TransactionItem> getBusinessExpenses({
    required String monthId,
    required MonthlyBudget budget,
    required List<AccountModel> accounts,
    Map<String, String>? creditFirstMonths,
  }) {
    final accountMap = {for (final a in accounts) a.name: a};
    final List<TransactionItem> businessExpenses = [];
    final Set<String> processedCreditAccountsInMonth = {};

    for (final tx in budget.transactions) {
      if (!tx.isExpense) continue;
      if (!isTransactionBusiness(tx, accountMap)) continue;

      final creditAcc = findLinkedCreditAccount(tx, accounts);
      if (creditAcc == null) {
        businessExpenses.add(tx);
        continue;
      }

      // If credit account has no totalCreditAmount specified, fall back to treating it as regular expense
      if (creditAcc.totalCreditAmount == null || creditAcc.totalCreditAmount! <= 0) {
        businessExpenses.add(tx);
        continue;
      }

      final firstMonth = creditFirstMonths?[creditAcc.name] ?? monthId;
      if (monthId == firstMonth) {
        // First month of installment purchase: include full credit amount ONCE
        if (!processedCreditAccountsInMonth.contains(creditAcc.name)) {
          processedCreditAccountsInMonth.add(creditAcc.name);
          final fullAmount = -creditAcc.totalCreditAmount!.abs();
          final pct = tx.businessPercent ?? (creditAcc.isBusiness ? 100 : 100);
          final noteText = tx.note.isNotEmpty
              ? tx.note
              : 'Повна вартість покупки в розстрочку: ${creditAcc.name}';
          final categoryText = tx.category.isNotEmpty
              ? tx.category
              : 'Виплата за';
          final subcategoryText = tx.subcategory.isNotEmpty
              ? tx.subcategory
              : creditAcc.name;

          businessExpenses.add(
            TransactionItem(
              id: tx.effectiveId,
              date: tx.date,
              category: categoryText,
              subcategory: subcategoryText,
              note: noteText,
              account: tx.account,
              amount: fullAmount,
              currency: creditAcc.currency.isNotEmpty ? creditAcc.currency : tx.currency,
              businessPercent: pct,
              isTaxDeduction: false,
            ),
          );
        }
      } else {
        // Subsequent months (or earlier): exclude installment payment to avoid duplicate write-off
        continue;
      }
    }

    return businessExpenses;
  }

  /// Generates the Obsidian-ready Markdown report string for a given month.
  static String generateReport({
    required String monthId,
    required MonthlyBudget budget,
    required List<BusinessAsset> assets,
    required List<AccountModel> accounts,
    Map<String, String>? creditFirstMonths,
  }) {
    final buffer = StringBuffer();
    final accountMap = {for (final a in accounts) a.name: a};

    // Filter business income and tax deductions
    final businessIncome = <TransactionItem>[];
    final taxDeductionTxs = <TransactionItem>[];
    final healthInsuranceTxs = <TransactionItem>[];
    final childBenefitTxs = <TransactionItem>[];

    for (final tx in budget.transactions) {
      if (isHealthInsurance(tx)) healthInsuranceTxs.add(tx);
      if (isChildBenefit(tx)) childBenefitTxs.add(tx);
      if (isTaxDeduction(tx)) taxDeductionTxs.add(tx);

      final isBiz = isTransactionBusiness(tx, accountMap);
      if (isBiz && tx.isIncome) {
        businessIncome.add(tx);
      }
    }

    // Operating expenses with credit account one-time full write-off handling
    final businessExpenses = getBusinessExpenses(
      monthId: monthId,
      budget: budget,
      accounts: accounts,
      creditFirstMonths: creditFirstMonths,
    );

    // Depreciable assets for this month
    final activeAssets = assets.where((a) => a.isDepreciableInMonth(monthId)).toList();

    // Calculations
    double totalRevenueEur = 0.0;
    for (final tx in businessIncome) {
      final pct = getEffectiveBusinessPercent(tx, accountMap);
      final amt = tx.amount * (pct / 100.0);
      totalRevenueEur += amt;
    }

    double totalExpensesEur = 0.0;
    for (final tx in businessExpenses) {
      final pct = getEffectiveBusinessPercent(tx, accountMap);
      final amt = tx.amount * (pct / 100.0);
      totalExpensesEur += amt;
    }

    double totalDepreciationEur = 0.0;
    for (final asset in activeAssets) {
      final dep = asset.depreciationForMonth(monthId);
      totalDepreciationEur += dep;
    }

    double totalAllowancesEur = 0.0;
    for (final item in budget.taxAllowances) {
      final amt = item.amount.abs();
      totalAllowancesEur += amt;
    }

    // Net Business Profit
    final netProfitEur = totalRevenueEur - totalExpensesEur.abs() - totalDepreciationEur - totalAllowancesEur;

    // Header & Frontmatter
    buffer.writeln('---');
    buffer.writeln('month: $monthId');
    buffer.writeln('type: business_report');
    buffer.writeln('gross_revenue: ${totalRevenueEur.toStringAsFixed(2)}');
    buffer.writeln('operating_expenses: ${(-totalExpensesEur.abs()).toStringAsFixed(2)}');
    buffer.writeln('depreciation: ${(-totalDepreciationEur).toStringAsFixed(2)}');
    buffer.writeln('allowances: ${(-totalAllowancesEur).toStringAsFixed(2)}');
    buffer.writeln('net_profit: ${netProfitEur.toStringAsFixed(2)}');
    buffer.writeln('---');
    buffer.writeln();
    buffer.writeln('# Бізнес-звіт: ${budget.title}');
    buffer.writeln();

    // 1. Business Revenue Table
    buffer.writeln('## Доходи від діяльності (Business Revenue)');
    if (businessIncome.isEmpty) {
      buffer.writeln('*Немає доходів за цей місяць.*');
    } else {
      buffer.writeln('| Дата | Джерело / Опис | Рахунок | Повна сума | Частка | Дохід для податкової | Валюта |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
      for (final tx in businessIncome) {
        final pct = getEffectiveBusinessPercent(tx, accountMap);
        final taxAmt = (tx.amount * (pct / 100.0)).toStringAsFixed(2);
        final desc = tx.note.isNotEmpty ? tx.note : (tx.subcategory.isNotEmpty ? tx.subcategory : tx.category);
        buffer.writeln('| ${tx.displayDate} | $desc | ${tx.account} | ${tx.amount.toStringAsFixed(2)} | $pct% | $taxAmt | ${tx.currency} |');
      }
    }
    buffer.writeln();

    // 2. Operating Expenses Table
    buffer.writeln('## Операційні витрати (Operating Expenses)');
    if (businessExpenses.isEmpty) {
      buffer.writeln('*Немає операційних витрат за цей місяць.*');
    } else {
      buffer.writeln('| Дата | Категорія | Примітка | Рахунок | Повна сума | Частка | Витрата для податкової | Валюта |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
      for (final tx in businessExpenses) {
        final pct = getEffectiveBusinessPercent(tx, accountMap);
        final taxAmt = (tx.amount * (pct / 100.0)).toStringAsFixed(2);
        final cat = tx.subcategory.isNotEmpty ? '${tx.category}: ${tx.subcategory}' : tx.category;
        buffer.writeln('| ${tx.displayDate} | $cat | ${tx.note} | ${tx.account} | ${tx.amount.toStringAsFixed(2)} | $pct% | $taxAmt | ${tx.currency} |');
      }
    }
    buffer.writeln();

    // 3. Depreciation (AfA)
    buffer.writeln('## Амортизація обладнання (AfA / Depreciation)');
    if (activeAssets.isEmpty) {
      buffer.writeln('*Немає активів на амортизації.*');
    } else {
      buffer.writeln('| Актив | Дата покупки | Початкова вартість | Частка | Строк | Амортизація за місяць | Валюта |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
      for (final asset in activeAssets) {
        final dep = asset.depreciationForMonth(monthId).toStringAsFixed(2);
        buffer.writeln('| ${asset.name} | ${asset.purchaseDate} | ${asset.initialCost.toStringAsFixed(2)} | ${asset.businessPercent}% | ${asset.usefulLifeMonths} міс | -$dep | ${asset.currency} |');
      }
    }
    buffer.writeln();

    // 4. Tax Allowances (Home-Office etc.)
    buffer.writeln('## Податкові нарахування (Deductions & Allowances)');
    if (budget.taxAllowances.isEmpty) {
      buffer.writeln('*Немає додаткових нарахувань.*');
    } else {
      buffer.writeln('| Назва статті | Одиниця | Кількість | Ставка | Сума | Валюта |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- |');
      for (final item in budget.taxAllowances) {
        buffer.writeln(item.toMarkdownRow());
      }
    }
    buffer.writeln();

    // 5. Summary (P&L / EÜR)
    buffer.writeln('## Фінансовий результат (P&L / EÜR)');
    buffer.writeln('- **Валовий дохід:** ${totalRevenueEur.toStringAsFixed(2)} €');
    buffer.writeln('- **Операційні витрати:** ${(-totalExpensesEur.abs()).toStringAsFixed(2)} €');
    buffer.writeln('- **Амортизація (AfA):** ${(-totalDepreciationEur).toStringAsFixed(2)} €');
    buffer.writeln('- **Податкові нарахування:** ${(-totalAllowancesEur).toStringAsFixed(2)} €');
    buffer.writeln('- **Чистий оподатковуваний прибуток (Gewinn):** ${netProfitEur.toStringAsFixed(2)} €');
    buffer.writeln();

    // 6. Annual Personal Deductions Block
    buffer.writeln('## Довідка для річної декларації (Податкові відрахування)');
    if (taxDeductionTxs.isNotEmpty) {
      buffer.writeln('| Дата | Категорія | Примітка | Рахунок | Сума | Валюта | ID |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
      for (final tx in taxDeductionTxs) {
        final catDisplay = tx.subcategory.isNotEmpty ? '${tx.category}: ${tx.subcategory}' : tx.category;
        buffer.writeln('| ${tx.date} | $catDisplay | ${tx.note} | ${tx.account} | ${tx.amount.toStringAsFixed(2)} | ${tx.currency} | ${tx.effectiveId} |');
      }
      buffer.writeln();
    }
    final healthSum = healthInsuranceTxs.fold(0.0, (s, t) => s + t.amount.abs());
    final childSum = childBenefitTxs.fold(0.0, (s, t) => s + t.amount.abs());
    buffer.writeln('- **Медичне страхування (Krankenversicherung):** ${healthSum > 0 ? "-${healthSum.toStringAsFixed(2)} €" : "0.00 €"}');
    buffer.writeln('- **Виплати на дітей (Kindergeld):** ${childSum.toStringAsFixed(2)} €');
    buffer.writeln();

    return buffer.toString();
  }

  /// Saves or updates the business companion file budget_data/business/YYYY-MM.md.
  static Future<void> syncBusinessReport({
    required Directory budgetDir,
    required MonthlyBudget budget,
    required List<BusinessAsset> assets,
    required List<AccountModel> accounts,
    Map<String, String>? creditFirstMonths,
  }) async {
    try {
      final businessDir = Directory('${budgetDir.path}/business');
      if (!await businessDir.exists()) {
        await businessDir.create(recursive: true);
      }

      final reportContent = generateReport(
        monthId: budget.monthId,
        budget: budget,
        assets: assets,
        accounts: accounts,
        creditFirstMonths: creditFirstMonths,
      );

      final reportFile = File('${businessDir.path}/${budget.monthId}.md');
      await reportFile.writeAsString(reportContent);
    } catch (_) {
      // Graceful error recovery: report sync should not block main budget operations
    }
  }
}
