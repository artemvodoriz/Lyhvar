/// Represents a single budget transaction (expense or income).
class TransactionItem {
  final String date; // Format: YYYY-MM-DD or YYYY-MM-DD HH:mm:ss
  final String category;
  final String subcategory;
  final String note;
  final String account;
  final double amount; // Negative for expense, positive for income
  final String currency; // 'EUR' or 'USD'

  const TransactionItem({
    required this.date,
    required this.category,
    this.subcategory = '',
    this.note = '',
    required this.account,
    required this.amount,
    this.currency = 'EUR',
  });

  bool get isExpense => amount < 0;
  bool get isIncome => amount > 0;

  /// Returns only the date part (YYYY-MM-DD) for UI display, hiding any appended timestamp.
  String get displayDate => date.length >= 10 ? date.substring(0, 10) : date;

  /// Formats the transaction as a Markdown table row.
  String toMarkdownRow() {
    return '| $date | $category | $subcategory | $note | $account | ${amount.toStringAsFixed(2)} | $currency |';
  }

  /// Parses a transaction from Markdown table row cells.
  static TransactionItem? fromMarkdownParts(List<String> parts) {
    if (parts.length < 7) return null;
    final date = parts[0].trim();
    final category = parts[1].trim();
    final subcategory = parts[2].trim();
    final note = parts[3].trim();
    final account = parts[4].trim();
    final amount = double.tryParse(parts[5].trim()) ?? 0.0;
    final currency = parts[6].trim().isEmpty ? 'EUR' : parts[6].trim();

    return TransactionItem(
      date: date,
      category: category,
      subcategory: subcategory,
      note: note,
      account: account,
      amount: amount,
      currency: currency,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date,
      'category': category,
      'subcategory': subcategory,
      'note': note,
      'account': account,
      'amount': amount,
      'currency': currency,
    };
  }

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      date: json['date'] as String? ?? '',
      category: json['category'] as String? ?? '',
      subcategory: json['subcategory'] as String? ?? '',
      note: json['note'] as String? ?? '',
      account: json['account'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'EUR',
    );
  }

  TransactionItem copyWith({
    String? date,
    String? category,
    String? subcategory,
    String? note,
    String? account,
    double? amount,
    String? currency,
  }) {
    return TransactionItem(
      date: date ?? this.date,
      category: category ?? this.category,
      subcategory: subcategory ?? this.subcategory,
      note: note ?? this.note,
      account: account ?? this.account,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
    );
  }
}
