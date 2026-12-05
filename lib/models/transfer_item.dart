import '../services/record_id.dart';

/// Represents a fund transfer between accounts or debt settlement.
class TransferItem {
  final String id;
  final String date; // Format: YYYY-MM-DD or YYYY-MM-DD HH:mm:ss
  final String description;
  final String fromAccount;
  final String toAccount;
  final double amount;
  final String currency; // 'EUR' or 'USD'
  final double? toAmount;
  final String? toCurrency;

  const TransferItem({
    this.id = '',
    required this.date,
    required this.description,
    required this.fromAccount,
    required this.toAccount,
    required this.amount,
    this.currency = 'EUR',
    this.toAmount,
    this.toCurrency,
  });

  /// Returns only the date part (YYYY-MM-DD) for UI display, hiding any appended timestamp.
  String get displayDate => date.length >= 10 ? date.substring(0, 10) : date;

  /// Returns persistent ID, generating a fallback on the fly if unassigned.
  String get effectiveId => id.isNotEmpty ? id : RecordId.generate('tr');

  /// The effective amount entering the destination account.
  /// If toAmount is provided, returns toAmount.abs(). Otherwise falls back to amount.abs().
  double get effectiveToAmount => toAmount?.abs() ?? amount.abs();

  /// The effective currency for the destination account.
  String get effectiveToCurrency => (toCurrency != null && toCurrency!.isNotEmpty) ? toCurrency! : currency;

  /// Whether this transfer specifies a different received amount or cross-currency conversion.
  bool get hasConversion =>
      (toAmount != null && toAmount != amount.abs()) ||
      (toCurrency != null && toCurrency != currency);

  /// Formats the transfer as a Markdown table row with optional destination amount/currency and ID in the last column.
  String toMarkdownRow({bool includeConversionColumns = false}) {
    if (hasConversion || includeConversionColumns) {
      final toAmtStr = (toAccount == '-') ? '-' : effectiveToAmount.toStringAsFixed(2);
      final toCurrStr = (toAccount == '-') ? '-' : effectiveToCurrency;
      return '| $date | $description | $fromAccount | $toAccount | ${amount.toStringAsFixed(2)} | $currency | $toAmtStr | $toCurrStr | $effectiveId |';
    }
    return '| $date | $description | $fromAccount | $toAccount | ${amount.toStringAsFixed(2)} | $currency | $effectiveId |';
  }

  /// Parses a transfer from Markdown table row cells.
  /// Supports legacy 6-column, 7-column (with ID), and modern 8/9-column (with toAmount/toCurrency).
  static TransferItem? fromMarkdownParts(List<String> parts) {
    if (parts.length < 6) return null;
    final date = parts[0].trim();
    final description = parts[1].trim();
    final fromAccount = parts[2].trim();
    final toAccount = parts[3].trim();
    final amount = double.tryParse(parts[4].trim()) ?? 0.0;
    final currency = parts[5].trim().isEmpty ? 'EUR' : parts[5].trim();

    double? toAmount;
    String? toCurrency;
    String id = '';

    if (parts.length == 6) {
      // Legacy 6-column: date, desc, from, to, amount, currency
      id = RecordId.generate('tr');
    } else if (parts.length == 7) {
      // 7-column format: date, desc, from, to, amount, currency, id
      id = parts[6].trim().isNotEmpty ? parts[6].trim() : RecordId.generate('tr');
    } else if (parts.length == 8) {
      // 8-column format: date, desc, from, to, amount, currency, toAmount, id
      final rawToAmt = parts[6].trim();
      if (rawToAmt != '-' && rawToAmt.isNotEmpty) {
        toAmount = double.tryParse(rawToAmt);
      }
      id = parts[7].trim().isNotEmpty ? parts[7].trim() : RecordId.generate('tr');
    } else {
      // 9+ column format: date, desc, from, to, amount, currency, toAmount, toCurrency, id
      final rawToAmt = parts[6].trim();
      if (rawToAmt != '-' && rawToAmt.isNotEmpty) {
        toAmount = double.tryParse(rawToAmt);
      }
      final rawToCurr = parts[7].trim();
      if (rawToCurr != '-' && rawToCurr.isNotEmpty) {
        toCurrency = rawToCurr;
      }
      id = parts[8].trim().isNotEmpty ? parts[8].trim() : RecordId.generate('tr');
    }

    return TransferItem(
      id: id,
      date: date,
      description: description,
      fromAccount: fromAccount,
      toAccount: toAccount,
      amount: amount,
      currency: currency,
      toAmount: toAmount,
      toCurrency: toCurrency,
    );
  }

  /// Converts transfer to JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': effectiveId,
      'date': date,
      'description': description,
      'fromAccount': fromAccount,
      'toAccount': toAccount,
      'amount': amount,
      'currency': currency,
      if (toAmount != null) 'toAmount': toAmount,
      if (toCurrency != null) 'toCurrency': toCurrency,
    };
  }

  /// Creates a TransferItem from JSON map.
  factory TransferItem.fromJson(Map<String, dynamic> json) {
    return TransferItem(
      id: json['id'] as String? ?? '',
      date: json['date'] as String? ?? '',
      description: json['description'] as String? ?? '',
      fromAccount: json['fromAccount'] as String? ?? '',
      toAccount: json['toAccount'] as String? ?? '-',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'EUR',
      toAmount: (json['toAmount'] as num?)?.toDouble(),
      toCurrency: json['toCurrency'] as String?,
    );
  }

  TransferItem copyWith({
    String? id,
    String? date,
    String? description,
    String? fromAccount,
    String? toAccount,
    double? amount,
    String? currency,
    double? toAmount,
    String? toCurrency,
  }) {
    return TransferItem(
      id: id ?? this.id,
      date: date ?? this.date,
      description: description ?? this.description,
      fromAccount: fromAccount ?? this.fromAccount,
      toAccount: toAccount ?? this.toAccount,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      toAmount: toAmount ?? this.toAmount,
      toCurrency: toCurrency ?? this.toCurrency,
    );
  }
}
