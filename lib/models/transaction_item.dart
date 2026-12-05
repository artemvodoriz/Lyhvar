import '../services/record_id.dart';

/// Represents a single budget transaction (expense or income).
class TransactionItem {
  final String id;
  final String date; // Format: YYYY-MM-DD or YYYY-MM-DD HH:mm:ss
  final String category;
  final String subcategory;
  final String note;
  final String account;
  final double amount; // Negative for expense, positive for income
  final String currency; // 'EUR' or 'USD'
  final int? businessPercent; // 0-100% allocation for business/tax purposes
  final bool isTaxDeduction; // Indicates personal tax deduction/allowance for annual declaration
  final String? taxRole; // e.g. 'health_insurance', 'child_benefit'

  const TransactionItem({
    this.id = '',
    required this.date,
    required this.category,
    this.subcategory = '',
    this.note = '',
    required this.account,
    required this.amount,
    this.currency = 'EUR',
    this.businessPercent,
    this.isTaxDeduction = false,
    this.taxRole,
  });

  bool get isExpense => amount < 0;
  bool get isIncome => amount > 0;
  bool get isBusiness => (businessPercent ?? 0) > 0 || isTaxDeduction;

  /// Effective amount allocated to business based on business percentage.
  double get businessAmount => amount * ((businessPercent ?? 0) / 100.0);

  /// Returns only the date part (YYYY-MM-DD) for UI display, hiding any appended timestamp.
  String get displayDate => date.length >= 10 ? date.substring(0, 10) : date;

  /// Returns persistent ID, generating a fallback on the fly if unassigned.
  String get effectiveId => id.isNotEmpty ? id : RecordId.generate('tx');

  /// Formats the transaction as a Markdown table row with optional business allocation column and ID in the last column.
  String toMarkdownRow() {
    final String bizCol;
    if (isTaxDeduction) {
      if (businessPercent != null && businessPercent! > 0) {
        bizCol = '$businessPercent% [tax]';
      } else {
        bizCol = '[tax]';
      }
    } else if (businessPercent != null) {
      bizCol = '$businessPercent%';
    } else {
      bizCol = '-';
    }
    final idCol = id.isNotEmpty ? id : RecordId.generate('tx');
    return '| $date | $category | $subcategory | $note | $account | ${amount.toStringAsFixed(2)} | $currency | $bizCol | $idCol |';
  }

  /// Parses a transaction from Markdown table row cells.
  /// Supports legacy 7-column, 8-column, and new 9-column format with ID.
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
    bool isTaxDeduction = false;
    String id = '';

    if (parts.length >= 8) {
      final col7 = parts[7].trim();
      final lowerCol7 = col7.toLowerCase();
      if (lowerCol7.contains('[tax]') ||
          lowerCol7.contains('(tax)') ||
          lowerCol7.contains('відрахуван') ||
          lowerCol7.contains('deduction')) {
        isTaxDeduction = true;
      }
      final bizRaw = col7.replaceAll(RegExp(r'\[.*?\]|\(.*?\)|[^0-9]'), '');
      if (bizRaw.isNotEmpty && bizRaw != '-') {
        businessPercent = int.tryParse(bizRaw);
      }
    }

    if (parts.length >= 9) {
      id = parts[8].trim();
    }

    if (id.isEmpty) {
      id = RecordId.generate('tx');
    }

    return TransactionItem(
      id: id,
      date: date,
      category: category,
      subcategory: subcategory,
      note: note,
      account: account,
      amount: amount,
      currency: currency,
      businessPercent: businessPercent,
      isTaxDeduction: isTaxDeduction,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id.isNotEmpty ? id : RecordId.generate('tx'),
      'date': date,
      'category': category,
      'subcategory': subcategory,
      'note': note,
      'account': account,
      'amount': amount,
      'currency': currency,
      if (businessPercent != null) 'businessPercent': businessPercent,
      if (isTaxDeduction) 'isTaxDeduction': true,
      if (taxRole != null && taxRole!.isNotEmpty) 'taxRole': taxRole,
    };
  }

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: json['id'] as String? ?? '',
      date: json['date'] as String? ?? '',
      category: json['category'] as String? ?? '',
      subcategory: json['subcategory'] as String? ?? '',
      note: json['note'] as String? ?? '',
      account: json['account'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'EUR',
      businessPercent: (json['businessPercent'] as num?)?.toInt(),
      isTaxDeduction: json['isTaxDeduction'] as bool? ?? false,
      taxRole: json['taxRole'] as String?,
    );
  }

  TransactionItem copyWith({
    String? id,
    String? date,
    String? category,
    String? subcategory,
    String? note,
    String? account,
    double? amount,
    String? currency,
    int? businessPercent,
    bool? isTaxDeduction,
    String? taxRole,
  }) {
    return TransactionItem(
      id: id ?? this.id,
      date: date ?? this.date,
      category: category ?? this.category,
      subcategory: subcategory ?? this.subcategory,
      note: note ?? this.note,
      account: account ?? this.account,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      businessPercent: businessPercent ?? this.businessPercent,
      isTaxDeduction: isTaxDeduction ?? this.isTaxDeduction,
      taxRole: taxRole ?? this.taxRole,
    );
  }
}
