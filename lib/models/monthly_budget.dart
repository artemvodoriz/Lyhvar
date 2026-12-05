import 'tax_allowance_item.dart';
import 'transaction_item.dart';
import 'transfer_item.dart';

/// Represents a complete budget month loaded from a Markdown file.
class MonthlyBudget {
  final String monthId; // e.g. '2026-10'
  final String title; // e.g. 'Жовтень 2026'
  final double exchangeRateUsdEur; // e.g. 0.89
  final Map<String, double> openingBalances;
  final List<TransferItem> transfers;
  final List<TransactionItem> transactions;
  final List<TaxAllowanceItem> taxAllowances;

  MonthlyBudget({
    required this.monthId,
    required this.title,
    this.exchangeRateUsdEur = 0.89,
    required this.openingBalances,
    required this.transfers,
    required this.transactions,
    this.taxAllowances = const [],
  });

  /// Creates a copy of this [MonthlyBudget] with optionally updated fields.
  MonthlyBudget copyWith({
    String? monthId,
    String? title,
    double? exchangeRateUsdEur,
    Map<String, double>? openingBalances,
    List<TransferItem>? transfers,
    List<TransactionItem>? transactions,
    List<TaxAllowanceItem>? taxAllowances,
  }) {
    return MonthlyBudget(
      monthId: monthId ?? this.monthId,
      title: title ?? this.title,
      exchangeRateUsdEur: exchangeRateUsdEur ?? this.exchangeRateUsdEur,
      openingBalances: openingBalances ?? this.openingBalances,
      transfers: transfers ?? this.transfers,
      transactions: transactions ?? this.transactions,
      taxAllowances: taxAllowances ?? this.taxAllowances,
    );
  }

  /// Total EUR income for the month.
  double get totalIncomeEur {
    return transactions
        .where((t) => t.isIncome && t.currency == 'EUR')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Total EUR expenses for the month (negative number).
  double get totalExpenseEur {
    return transactions
        .where((t) => t.isExpense && t.currency == 'EUR')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Net EUR balance result for the month.
  double get netResultEur => totalIncomeEur + totalExpenseEur;

  /// Total USD income for the month.
  double get totalIncomeUsd {
    return transactions
        .where((t) => t.isIncome && t.currency == 'USD')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Total USD expenses for the month.
  double get totalExpenseUsd {
    return transactions
        .where((t) => t.isExpense && t.currency == 'USD')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Net USD balance result.
  double get netResultUsd => totalIncomeUsd + totalExpenseUsd;

  /// Calculates closing balance for each account.
  Map<String, double> get closingBalances {
    final balances = Map<String, double>.from(openingBalances);

    // Apply transfers
    for (final tr in transfers) {
      final amt = tr.amount.abs();
      // Money enters destination account if specified
      if (tr.toAccount != '-' && tr.toAccount.isNotEmpty) {
        balances[tr.toAccount] = (balances[tr.toAccount] ?? 0.0) + tr.effectiveToAmount;
      }
      // Money leaves source account if specified
      if (tr.fromAccount != '-' && tr.fromAccount.isNotEmpty) {
        balances[tr.fromAccount] = (balances[tr.fromAccount] ?? 0.0) - amt;
      }
    }

    // Apply transactions
    for (final tx in transactions) {
      balances[tx.account] = (balances[tx.account] ?? 0.0) + tx.amount;
    }

    return balances;
  }
}
