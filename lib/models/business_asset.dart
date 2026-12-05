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
  final String? icon;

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
    this.icon,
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
      if (icon != null && icon!.isNotEmpty) 'icon': icon,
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
      icon: json['icon']?.toString(),
    );
  }

  /// Formats the asset as a Markdown table row.
  String toMarkdownRow() {
    final status = isActive ? 'Активний' : 'Списано';
    final notesEscaped = notes.replaceAll('|', '/').trim();
    final iconPart = (icon != null && icon!.isNotEmpty) ? ' $icon |' : '';
    return '| $id | $name | $purchaseDate | ${initialCost.toStringAsFixed(2)} | $currency | $usefulLifeMonths | $businessPercent% | $status | $notesEscaped |$iconPart';
  }

  /// Parses a BusinessAsset from a Markdown table row parts.
  static BusinessAsset? fromMarkdownParts(List<String> parts) {
    if (parts.length < 4) return null;

    final bool hasExplicitId = parts.length >= 7 && (parts[0].startsWith('asset_') || parts[2].contains('-'));

    final String id;
    final String name;
    final String purchaseDate;
    final double initialCost;
    final String currency;
    final int usefulLifeMonths;
    final int businessPercent;
    final bool isActive;
    final String notes;
    final String? icon;

    if (hasExplicitId) {
      id = parts[0].trim();
      name = parts[1].trim();
      purchaseDate = parts[2].trim();
      initialCost = double.tryParse(parts[3].trim().replaceAll(',', '.')) ?? 0.0;
      currency = parts.length > 4 && parts[4].trim().isNotEmpty ? parts[4].trim() : 'EUR';
      usefulLifeMonths = parts.length > 5 ? (int.tryParse(parts[5].trim()) ?? 36) : 36;
      final pctRaw = parts.length > 6 ? parts[6].trim().replaceAll('%', '') : '100';
      businessPercent = int.tryParse(pctRaw) ?? 100;
      final statusStr = parts.length > 7 ? parts[7].trim().toLowerCase() : '';
      isActive = !(statusStr == 'ні' || statusStr == 'списано' || statusStr == 'false' || statusStr == 'inactive');
      notes = parts.length > 8 ? parts[8].trim() : '';
      icon = parts.length > 9 && parts[9].trim().isNotEmpty ? parts[9].trim() : null;
    } else {
      name = parts[0].trim();
      purchaseDate = parts.length > 1 ? parts[1].trim() : '';
      id = 'asset_${name.hashCode.abs()}_${purchaseDate.replaceAll('-', '')}';
      initialCost = parts.length > 2 ? (double.tryParse(parts[2].trim().replaceAll(',', '.')) ?? 0.0) : 0.0;
      currency = parts.length > 3 && parts[3].trim().isNotEmpty ? parts[3].trim() : 'EUR';
      usefulLifeMonths = parts.length > 4 ? (int.tryParse(parts[4].trim()) ?? 36) : 36;
      final pctRaw = parts.length > 5 ? parts[5].trim().replaceAll('%', '') : '100';
      businessPercent = int.tryParse(pctRaw) ?? 100;
      final statusStr = parts.length > 6 ? parts[6].trim().toLowerCase() : '';
      isActive = !(statusStr == 'ні' || statusStr == 'списано' || statusStr == 'false' || statusStr == 'inactive');
      notes = parts.length > 7 ? parts[7].trim() : '';
      icon = parts.length > 8 && parts[8].trim().isNotEmpty ? parts[8].trim() : null;
    }

    return BusinessAsset(
      id: id,
      name: name,
      purchaseDate: purchaseDate,
      initialCost: initialCost,
      currency: currency,
      usefulLifeMonths: usefulLifeMonths,
      businessPercent: businessPercent,
      isActive: isActive,
      notes: notes,
      icon: icon,
    );
  }

  /// Serializes a list of [BusinessAsset] to a clean Markdown document.
  static String serializeList(List<BusinessAsset> assets) {
    final buffer = StringBuffer();
    buffer.writeln('# Бізнес-активи (AfA / Depreciation)');
    buffer.writeln();
    buffer.writeln('| ID | Назва | Дата покупки | Вартість | Валюта | Строк (міс) | Частка | Статус | Примітки |');
    buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
    for (final asset in assets) {
      buffer.writeln(asset.toMarkdownRow());
    }
    buffer.writeln();
    return buffer.toString();
  }

  /// Parses a list of [BusinessAsset] from a Markdown document.
  static List<BusinessAsset> parseMarkdown(String content) {
    final lines = content.split('\n');
    final assets = <BusinessAsset>[];
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (!line.startsWith('|')) continue;
      if (line.startsWith('| :---')) continue;
      if (line.toLowerCase().contains('| назва') || line.toLowerCase().contains('| name')) continue;

      final parts = line.split('|').map((p) => p.trim()).toList();
      if (parts.isNotEmpty && parts.first.isEmpty) parts.removeAt(0);
      if (parts.isNotEmpty && parts.last.isEmpty) parts.removeLast();

      final asset = fromMarkdownParts(parts);
      if (asset != null) {
        assets.add(asset);
      }
    }
    return assets;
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
    String? icon,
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
      icon: icon ?? this.icon,
    );
  }
}

