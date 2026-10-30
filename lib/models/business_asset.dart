/// Represents a business equipment/asset subject to depreciation (AfA).
class BusinessAsset {
  final String id;
  final String name;
  final String purchaseDate; // Format: YYYY-MM-DD
  final double initialCost;
  final String currency; // 'EUR' or 'USD'
  final int usefulLifeMonths; // e.g. 36 for laptops/hardware
  final int businessPercent; // 0-100% allocation for business
  final double? customMonthlyDepreciation;
  final String notes;
  final bool isActive;

  const BusinessAsset({
    required this.id,
    required this.name,
    required this.purchaseDate,
    required this.initialCost,
    this.currency = 'EUR',
    this.usefulLifeMonths = 36,
    this.businessPercent = 100,
    this.customMonthlyDepreciation,
    this.notes = '',
    this.isActive = true,
  });

  /// Total basis value depreciable for business.
  double get businessBasisCost => initialCost * (businessPercent / 100.0);

  /// Standard monthly depreciation amount (positive value).
  double get monthlyDepreciation {
    if (customMonthlyDepreciation != null && customMonthlyDepreciation! > 0) {
      return customMonthlyDepreciation!;
    }
    if (usefulLifeMonths <= 0) return 0.0;
    return businessBasisCost / usefulLifeMonths;
  }

  /// Calculates months elapsed from purchase date to a given month (YYYY-MM).
  int monthsElapsedTo(String monthId) {
    if (purchaseDate.length < 7) return 0;
    final purchaseYear = int.tryParse(purchaseDate.substring(0, 4)) ?? 0;
    final purchaseMonth = int.tryParse(purchaseDate.substring(5, 7)) ?? 0;

    final targetYear = int.tryParse(monthId.substring(0, 4)) ?? 0;
    final targetMonth = int.tryParse(monthId.substring(5, 7)) ?? 0;

    if (purchaseYear == 0 || targetYear == 0) return 0;

    final elapsed = (targetYear - purchaseYear) * 12 + (targetMonth - purchaseMonth);
    return elapsed;
  }

  /// Checks if this asset is depreciable in the target month (YYYY-MM).
  bool isDepreciableInMonth(String monthId) {
    if (!isActive) return false;
    final elapsed = monthsElapsedTo(monthId);
    return elapsed >= 0 && elapsed < usefulLifeMonths;
  }

  /// Depreciation for a target month (returns positive amount, or 0.0 if not active/depreciated).
  double depreciationForMonth(String monthId) {
    if (!isDepreciableInMonth(monthId)) return 0.0;
    return monthlyDepreciation;
  }

  /// Remaining book value at the end of the given month (YYYY-MM).
  double remainingValueAt(String monthId) {
    final elapsed = monthsElapsedTo(monthId);
    if (elapsed < 0) return businessBasisCost;
    final writtenOff = (elapsed + 1).clamp(0, usefulLifeMonths) * monthlyDepreciation;
    final remaining = businessBasisCost - writtenOff;
    return remaining < 0 ? 0.0 : remaining;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'purchaseDate': purchaseDate,
      'initialCost': initialCost,
      'currency': currency,
      'usefulLifeMonths': usefulLifeMonths,
      'businessPercent': businessPercent,
      if (customMonthlyDepreciation != null) 'customMonthlyDepreciation': customMonthlyDepreciation,
      if (notes.isNotEmpty) 'notes': notes,
      'isActive': isActive,
    };
  }

  factory BusinessAsset.fromJson(Map<String, dynamic> json) {
    return BusinessAsset(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name']?.toString() ?? '',
      purchaseDate: json['purchaseDate']?.toString() ?? '',
      initialCost: (json['initialCost'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString() ?? 'EUR',
      usefulLifeMonths: (json['usefulLifeMonths'] as num?)?.toInt() ?? 36,
      businessPercent: (json['businessPercent'] as num?)?.toInt() ?? 100,
      customMonthlyDepreciation: (json['customMonthlyDepreciation'] as num?)?.toDouble(),
      notes: json['notes']?.toString() ?? '',
      isActive: json['isActive'] != false,
    );
  }

  BusinessAsset copyWith({
    String? id,
    String? name,
    String? purchaseDate,
    double? initialCost,
    String? currency,
    int? usefulLifeMonths,
    int? businessPercent,
    double? customMonthlyDepreciation,
    String? notes,
    bool? isActive,
  }) {
    return BusinessAsset(
      id: id ?? this.id,
      name: name ?? this.name,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      initialCost: initialCost ?? this.initialCost,
      currency: currency ?? this.currency,
      usefulLifeMonths: usefulLifeMonths ?? this.usefulLifeMonths,
      businessPercent: businessPercent ?? this.businessPercent,
      customMonthlyDepreciation: customMonthlyDepreciation ?? this.customMonthlyDepreciation,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
    );
  }
}

