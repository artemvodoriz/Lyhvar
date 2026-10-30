/// Represents a single budget transaction (expense or income).
class TransactionItem {
  final String date; // Format: YYYY-MM-DD or YYYY-MM-DD HH:mm:ss
  final String category;
  final String subcategory;
  final String note;
  final String account;
  final double amount; // Negative for expense, positive for income
  final String currency; // 'EUR' or 'USD'
  final int? businessPercent; // 0-100% allocation for business/tax purposes
  final String? taxRole; // e.g. 'health_insurance', 'child_benefit'

  const TransactionItem({
    required this.date,
    required this.category,
    this.subcategory = '',
    this.note = '',
    required this.account,
    required this.amount,
    this.currency = 'EUR',
    this.businessPercent,
    this.taxRole,
  });

  bool get isExpense => amount < 0;
  bool get isIncome => amount > 0;
  bool get isBusiness => (businessPercent ?? 0) > 0;

  /// Effective amount allocated to business based on business percentage.
  double get businessAmount => amount * ((businessPercent ?? 0) / 100.0);

  /// Returns only the date part (YYYY-MM-DD) for UI display, hiding any appended timestamp.
  String get displayDate => date.length >= 10 ? date.substring(0, 10) : date;

  /// Formats the transaction as a Markdown table row with optional business allocation column.
  String toMarkdownRow() {
    final bizCol = businessPercent != null ? '$businessPercent%' : '-';
    return '| $date | $category | $subcategory | $note | $account | ${amount.toStringAsFixed(2)} | $currency | $bizCol |';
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

    int? businessPercent;
    if (parts.length >= 8) {
      final bizRaw = parts[7].trim().replaceAll('%', '');
      if (bizRaw.isNotEmpty && bizRaw != '-') {
        businessPercent = int.tryParse(bizRaw);
      }
    }

    return TransactionItem(
      date: date,
      category: category,
      subcategory: subcategory,
      note: note,
      account: account,
      amount: amount,
      currency: currency,
      businessPercent: businessPercent,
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
      if (businessPercent != null) 'businessPercent': businessPercent,
      if (taxRole != null && taxRole!.isNotEmpty) 'taxRole': taxRole,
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
      businessPercent: (json['businessPercent'] as num?)?.toInt(),
      taxRole: json['taxRole'] as String?,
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
    int? businessPercent,
    String? taxRole,
  }) {
    return TransactionItem(
      date: date ?? this.date,
      category: category ?? this.category,
      subcategory: subcategory ?? this.subcategory,
      note: note ?? this.note,
      account: account ?? this.account,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      businessPercent: businessPercent ?? this.businessPercent,
      taxRole: taxRole ?? this.taxRole,
    );
  }
}
