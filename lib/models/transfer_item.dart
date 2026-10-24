/// Represents a fund transfer between accounts or debt settlement.
class TransferItem {
  final String date; // Format: YYYY-MM-DD or YYYY-MM-DD HH:mm:ss
  final String description;
  final String fromAccount;
  final String toAccount;
  final double amount;
  final String currency; // 'EUR' or 'USD'

  const TransferItem({
    required this.date,
    required this.description,
    required this.fromAccount,
    required this.toAccount,
    required this.amount,
    this.currency = 'EUR',
  });

  /// Returns only the date part (YYYY-MM-DD) for UI display, hiding any appended timestamp.
  String get displayDate => date.length >= 10 ? date.substring(0, 10) : date;

  /// Formats the transfer as a Markdown table row.
  String toMarkdownRow() {
    return '| $date | $description | $fromAccount | $toAccount | ${amount.toStringAsFixed(2)} | $currency |';
  }

  /// Parses a transfer from Markdown table row cells.
  static TransferItem? fromMarkdownParts(List<String> parts) {
    if (parts.length < 6) return null;
    final date = parts[0].trim();
    final description = parts[1].trim();
    final fromAccount = parts[2].trim();
    final toAccount = parts[3].trim();
    final amount = double.tryParse(parts[4].trim()) ?? 0.0;
    final currency = parts[5].trim().isEmpty ? 'EUR' : parts[5].trim();

    return TransferItem(
      date: date,
      description: description,
      fromAccount: fromAccount,
      toAccount: toAccount,
      amount: amount,
      currency: currency,
    );
  }

  /// Converts transfer to JSON map.
  Map<String, dynamic> toJson() {
    return {
      'date': date,
      'description': description,
      'fromAccount': fromAccount,
      'toAccount': toAccount,
      'amount': amount,
      'currency': currency,
    };
  }

  /// Creates a TransferItem from JSON map.
  factory TransferItem.fromJson(Map<String, dynamic> json) {
    return TransferItem(
      date: json['date'] as String? ?? '',
      description: json['description'] as String? ?? '',
      fromAccount: json['fromAccount'] as String? ?? '',
      toAccount: json['toAccount'] as String? ?? '-',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'EUR',
    );
  }
}
