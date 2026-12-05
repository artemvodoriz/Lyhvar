import '../services/record_id.dart';

/// Represents a monthly tax deduction / allowance (flat rate, per-day home-office, mileage, etc.).
class TaxAllowanceItem {
  final String id;
  final String monthId; // e.g. '2026-10'
  final String title; // e.g. 'Home-Office'
  final String unitType; // 'days', 'distance', 'hours', 'flat', 'custom'
  final String unitLabel; // e.g. 'дні', 'км', 'год', 'фікс'
  final double quantity; // e.g. 18.0
  final double ratePerUnit; // e.g. 6.0
  final double amount; // Negative for expense deduction (e.g. -108.0)
  final String currency; // 'EUR' or 'USD'
  final String notes;
  final String? icon;

  const TaxAllowanceItem({
    required this.id,
    required this.monthId,
    required this.title,
    this.unitType = 'days',
    this.unitLabel = 'дні',
    this.quantity = 1.0,
    this.ratePerUnit = 0.0,
    required this.amount,
    this.currency = 'EUR',
    this.notes = '',
    this.icon,
  });

  /// Helper factory to calculate amount automatically from quantity and rate.
  factory TaxAllowanceItem.calculate({
    String? id,
    required String monthId,
    required String title,
    String unitType = 'days',
    String unitLabel = 'дні',
    required double quantity,
    required double ratePerUnit,
    String currency = 'EUR',
    String notes = '',
    String? icon,
  }) {
    final effectiveQty = unitType == 'flat' ? 1.0 : quantity;
    final absAmount = unitType == 'flat' ? ratePerUnit : (effectiveQty * ratePerUnit);
    return TaxAllowanceItem(
      id: (id != null && id.isNotEmpty) ? id : RecordId.generate('nm'),
      monthId: monthId,
      title: title,
      unitType: unitType,
      unitLabel: unitLabel,
      quantity: effectiveQty,
      ratePerUnit: ratePerUnit,
      amount: -absAmount.abs(), // deductions are negative
      currency: currency,
      notes: notes,
      icon: icon,
    );
  }

  /// Formats the allowance as a Markdown table row with ID in the last column.
  String toMarkdownRow() {
    final qtyStr = quantity % 1 == 0 ? quantity.toInt().toString() : quantity.toStringAsFixed(2);
    final rateStr = ratePerUnit.toStringAsFixed(2);
    final amtStr = amount.toStringAsFixed(2);
    final effectiveId = id.isNotEmpty ? id : RecordId.generate('nm');
    final iconPart = (icon != null && icon!.isNotEmpty) ? ' $icon |' : '';
    return '| $title | $unitLabel | $qtyStr | $rateStr | $amtStr | $currency | $effectiveId |$iconPart';
  }

  /// Parses from Markdown parts. Supports 6-column, 7-column, and 8-column formats.
  static TaxAllowanceItem? fromMarkdownParts({
    required List<String> parts,
    required String monthId,
  }) {
    if (parts.length < 5) return null;
    final title = parts[0].trim();
    final unitLabel = parts[1].trim();
    final quantity = double.tryParse(parts[2].trim()) ?? 1.0;
    final ratePerUnit = double.tryParse(parts[3].trim()) ?? 0.0;
    final amount = double.tryParse(parts[4].trim()) ?? -(quantity * ratePerUnit);
    final currency = parts.length >= 6 && parts[5].trim().isNotEmpty ? parts[5].trim() : 'EUR';
    final id = (parts.length >= 7 && parts[6].trim().isNotEmpty)
        ? parts[6].trim()
        : RecordId.generate('nm');
    final icon = (parts.length >= 8 && parts[7].trim().isNotEmpty)
        ? parts[7].trim()
        : null;

    String unitType = 'custom';
    final lowerUnit = unitLabel.toLowerCase();
    if (lowerUnit.contains('дні') || lowerUnit.contains('day') || lowerUnit.contains('tage')) {
      unitType = 'days';
    } else if (lowerUnit.contains('км') || lowerUnit.contains('km') || lowerUnit.contains('mi') || lowerUnit.contains('мил')) {
      unitType = 'distance';
    } else if (lowerUnit.contains('год') || lowerUnit.contains('hour') || lowerUnit.contains('stund')) {
      unitType = 'hours';
    } else if (lowerUnit.contains('фікс') || lowerUnit.contains('flat') || lowerUnit.contains('pauschal')) {
      unitType = 'flat';
    }

    return TaxAllowanceItem(
      id: id,
      monthId: monthId,
      title: title,
      unitType: unitType,
      unitLabel: unitLabel,
      quantity: quantity,
      ratePerUnit: ratePerUnit,
      amount: amount,
      currency: currency,
      icon: icon,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id.isNotEmpty ? id : RecordId.generate('nm'),
      'monthId': monthId,
      'title': title,
      'unitType': unitType,
      'unitLabel': unitLabel,
      'quantity': quantity,
      'ratePerUnit': ratePerUnit,
      'amount': amount,
      'currency': currency,
      if (notes.isNotEmpty) 'notes': notes,
      if (icon != null && icon!.isNotEmpty) 'icon': icon,
    };
  }

  factory TaxAllowanceItem.fromJson(Map<String, dynamic> json) {
    return TaxAllowanceItem(
      id: json['id']?.toString() ?? '',
      monthId: json['monthId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      unitType: json['unitType']?.toString() ?? 'days',
      unitLabel: json['unitLabel']?.toString() ?? 'дні',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1.0,
      ratePerUnit: (json['ratePerUnit'] as num?)?.toDouble() ?? 0.0,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString() ?? 'EUR',
      notes: json['notes']?.toString() ?? '',
      icon: json['icon']?.toString(),
    );
  }

  TaxAllowanceItem copyWith({
    String? id,
    String? monthId,
    String? title,
    String? unitType,
    String? unitLabel,
    double? quantity,
    double? ratePerUnit,
    double? amount,
    String? currency,
    String? notes,
    String? icon,
  }) {
    return TaxAllowanceItem(
      id: id ?? this.id,
      monthId: monthId ?? this.monthId,
      title: title ?? this.title,
      unitType: unitType ?? this.unitType,
      unitLabel: unitLabel ?? this.unitLabel,
      quantity: quantity ?? this.quantity,
      ratePerUnit: ratePerUnit ?? this.ratePerUnit,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      notes: notes ?? this.notes,
      icon: icon ?? this.icon,
    );
  }
}
