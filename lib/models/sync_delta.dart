import 'dart:convert';
import '../database/app_database.dart';

/// Represents a batch of entity changes across all tables since a given timestamp.
class SyncDelta {
  final int timestamp;
  final String deviceId;
  final List<AccountEntry> accounts;
  final List<CategoryEntry> categories;
  final List<SubcategoryEntry> subcategories;
  final List<MonthEntry> months;
  final List<MonthOpeningBalanceEntry> monthOpeningBalances;
  final List<TransactionEntry> transactions;
  final List<TransferEntry> transfers;
  final List<TaxAllowanceEntry> taxAllowances;
  final List<BusinessAssetEntry> businessAssets;
  final List<CustomSvgIconEntry> customSvgIcons;
  final String? mainCurrency;
  final int? mainCurrencyUpdatedAt;

  const SyncDelta({
    required this.timestamp,
    required this.deviceId,
    this.accounts = const [],
    this.categories = const [],
    this.subcategories = const [],
    this.months = const [],
    this.monthOpeningBalances = const [],
    this.transactions = const [],
    this.transfers = const [],
    this.taxAllowances = const [],
    this.businessAssets = const [],
    this.customSvgIcons = const [],
    this.mainCurrency,
    this.mainCurrencyUpdatedAt,
  });

  factory SyncDelta.empty({String deviceId = ''}) => SyncDelta(timestamp: 0, deviceId: deviceId);

  bool get isEmpty =>
      accounts.isEmpty &&
      categories.isEmpty &&
      subcategories.isEmpty &&
      months.isEmpty &&
      monthOpeningBalances.isEmpty &&
      transactions.isEmpty &&
      transfers.isEmpty &&
      taxAllowances.isEmpty &&
      businessAssets.isEmpty &&
      customSvgIcons.isEmpty &&
      mainCurrency == null;

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp,
        'deviceId': deviceId,
        'accounts': accounts.map((e) => e.toJson()).toList(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'subcategories': subcategories.map((e) => e.toJson()).toList(),
        'months': months.map((e) => e.toJson()).toList(),
        'monthOpeningBalances': monthOpeningBalances.map((e) => e.toJson()).toList(),
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'transfers': transfers.map((e) => e.toJson()).toList(),
        'taxAllowances': taxAllowances.map((e) => e.toJson()).toList(),
        'businessAssets': businessAssets.map((e) => e.toJson()).toList(),
        'customSvgIcons': customSvgIcons.map((e) => e.toJson()).toList(),
        if (mainCurrency != null) 'mainCurrency': mainCurrency,
        if (mainCurrencyUpdatedAt != null) 'mainCurrencyUpdatedAt': mainCurrencyUpdatedAt,
      };

  String toJsonString() => jsonEncode(toJson());

  factory SyncDelta.fromJson(Map<String, dynamic> json) {
    return SyncDelta(
      timestamp: json['timestamp'] as int? ?? 0,
      deviceId: json['deviceId'] as String? ?? '',
      accounts: (json['accounts'] as List<dynamic>?)
              ?.map((e) => AccountEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      categories: (json['categories'] as List<dynamic>?)
              ?.map((e) => CategoryEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      subcategories: (json['subcategories'] as List<dynamic>?)
              ?.map((e) => SubcategoryEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      months: (json['months'] as List<dynamic>?)
              ?.map((e) => MonthEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      monthOpeningBalances: (json['monthOpeningBalances'] as List<dynamic>?)
              ?.map((e) => MonthOpeningBalanceEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      transactions: (json['transactions'] as List<dynamic>?)
              ?.map((e) => TransactionEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      transfers: (json['transfers'] as List<dynamic>?)
              ?.map((e) => TransferEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      taxAllowances: (json['taxAllowances'] as List<dynamic>?)
              ?.map((e) => TaxAllowanceEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      businessAssets: (json['businessAssets'] as List<dynamic>?)
              ?.map((e) => BusinessAssetEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      customSvgIcons: (json['customSvgIcons'] as List<dynamic>?)
              ?.map((e) => CustomSvgIconEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      mainCurrency: json['mainCurrency'] as String?,
      mainCurrencyUpdatedAt: json['mainCurrencyUpdatedAt'] as int?,
    );
  }

  factory SyncDelta.fromJsonString(String source) {
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    return SyncDelta.fromJson(decoded);
  }
}

