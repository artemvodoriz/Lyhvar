import 'dart:io';
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';

/// Generates and manages clean standalone business & tax reports in budget_data/business/YYYY-MM.md.
class BusinessReportService {
  /// Checks whether a transaction is considered a business transaction.
  static bool isTransactionBusiness(TransactionItem tx, Map<String, AccountModel> accountMap) {
    if (tx.businessPercent != null) {
      return tx.businessPercent! > 0;
    }
    final acct = accountMap[tx.account];
    return acct?.isBusiness ?? false;
  }

  /// Gets effective business percentage for a transaction (defaults to 100% if account is business).
  static int getEffectiveBusinessPercent(TransactionItem tx, Map<String, AccountModel> accountMap) {
    if (tx.businessPercent != null) {
      return tx.businessPercent!;
    }
    final acct = accountMap[tx.account];
    return (acct?.isBusiness ?? false) ? 100 : 0;
  }

  /// Checks whether transaction is related to health insurance deduction.
  static bool isHealthInsurance(TransactionItem tx) {
    if (tx.taxRole == 'health_insurance') return true;
    final cat = '${tx.category} ${tx.subcategory} ${tx.note}'.toLowerCase();
    return cat.contains('страхуван') ||
        cat.contains('insurance') ||
        cat.contains('kranken') ||
        cat.contains('медичн');
  }

  /// Checks whether transaction is related to child benefit (Kindergeld).
  static bool isChildBenefit(TransactionItem tx) {
    if (tx.taxRole == 'child_benefit') return true;
    final cat = '${tx.category} ${tx.subcategory} ${tx.note}'.toLowerCase();
    return cat.contains('kindergeld') ||
        cat.contains('дитяч') ||
        cat.contains('допомога на діт');
  }

  /// Generates the Obsidian-ready Markdown report string for a given month.
  static String generateReport({
    required String monthId,
    required MonthlyBudget budget,
    required List<BusinessAsset> assets,
    required List<AccountModel> accounts,
  }) {
    final buffer = StringBuffer();
    final accountMap = {for (final a in accounts) a.name: a};

    // Filter business income and expenses
    final businessIncome = <TransactionItem>[];
    final businessExpenses = <TransactionItem>[];
    final healthInsuranceTxs = <TransactionItem>[];
    final childBenefitTxs = <TransactionItem>[];

    for (final tx in budget.transactions) {
      if (isHealthInsurance(tx)) healthInsuranceTxs.add(tx);
      if (isChildBenefit(tx)) childBenefitTxs.add(tx);

      final isBiz = isTransactionBusiness(tx, accountMap);
      if (isBiz) {
        if (tx.isIncome) {
          businessIncome.add(tx);
        } else if (tx.isExpense) {
          businessExpenses.add(tx);
        }
      }
    }

    // Depreciable assets for this month
    final activeAssets = assets.where((a) => a.isDepreciableInMonth(monthId)).toList();

    // Calculations
    double totalRevenueEur = 0.0;
    for (final tx in businessIncome) {
      final pct = getEffectiveBusinessPercent(tx, accountMap);
      final amt = tx.amount * (pct / 100.0);
      if (tx.currency == 'EUR') {
        totalRevenueEur += amt;
      } else {
        totalRevenueEur += amt * budget.exchangeRateUsdEur;
      }
    }

    double totalExpensesEur = 0.0;
    for (final tx in businessExpenses) {
      final pct = getEffectiveBusinessPercent(tx, accountMap);
      final amt = tx.amount * (pct / 100.0);
      if (tx.currency == 'EUR') {
        totalExpensesEur += amt;
      } else {
        totalExpensesEur += amt * budget.exchangeRateUsdEur;
      }
    }

    double totalDepreciationEur = 0.0;
    for (final asset in activeAssets) {
      final dep = asset.depreciationForMonth(monthId);
      if (asset.currency == 'EUR') {
        totalDepreciationEur += dep;
      } else {
        totalDepreciationEur += dep * budget.exchangeRateUsdEur;
      }
    }

    double totalAllowancesEur = 0.0;
    for (final item in budget.taxAllowances) {
      final amt = item.amount.abs();
      if (item.currency == 'EUR') {
        totalAllowancesEur += amt;
      } else {
        totalAllowancesEur += amt * budget.exchangeRateUsdEur;
      }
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
    buffer.writeln('## Довідка для річної декларації (Особисті витрати/виплати)');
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
      );

      final reportFile = File('${businessDir.path}/${budget.monthId}.md');
      await reportFile.writeAsString(reportContent);
    } catch (_) {
      // Graceful error recovery: report sync should not block main budget operations
    }
  }
}
