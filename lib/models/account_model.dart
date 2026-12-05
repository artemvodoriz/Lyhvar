/// Represents a financial account with its name, currency, icon, and color.
/// Supports standard liquid accounts (card, cash, payment system) and credit/installment accounts.
class AccountModel {
  final String name;
  final String currency;
  final String? icon;
  final String? color;
  final bool isCredit;
  final bool isCash;
  final bool isPaymentSystem;
  final bool isBusiness;
  final double? totalCreditAmount;
  final double? monthlyPayment;
  final String? creditStartDate;
  final bool isArchived;

  const AccountModel({
    required this.name,
    this.currency = 'EUR',
    this.icon,
    this.color,
    this.isCredit = false,
    this.isCash = false,
    this.isPaymentSystem = false,
    this.isBusiness = false,
    this.totalCreditAmount,
    this.monthlyPayment,
    this.creditStartDate,
    this.isArchived = false,
  });

  bool get isCard => !isCredit && !isCash && !isPaymentSystem;
  bool get isBank => isCard;

  /// Returns the inception month string ('YYYY-MM') for credit accounts, if set.
  String? get creditStartMonth {
    if (creditStartDate == null || creditStartDate!.isEmpty) return null;
    if (creditStartDate!.length >= 7) return creditStartDate!.substring(0, 7);
    return creditStartDate;
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'currency': currency,
      if (icon != null && icon!.isNotEmpty) 'icon': icon,
      if (color != null && color!.isNotEmpty) 'color': color,
      if (isCredit) 'isCredit': true,
      if (isCash) 'isCash': true,
      if (isPaymentSystem) 'isPaymentSystem': true,
      if (isBusiness) 'isBusiness': true,
      if (totalCreditAmount != null) 'totalCreditAmount': totalCreditAmount,
      if (monthlyPayment != null) 'monthlyPayment': monthlyPayment,
      if (creditStartDate != null && creditStartDate!.isNotEmpty) 'creditStartDate': creditStartDate,
      if (isArchived) 'isArchived': true,
    };
  }

  factory AccountModel.fromJson(Map<String, dynamic> json) {
    final name = json['name']?.toString() ?? '';
    final curr = json['currency']?.toString() ??
        (name.contains('USD') ? 'USD' : 'EUR');
    final icon = json['icon']?.toString();
    final color = json['color']?.toString();
    final isCredit = json['isCredit'] == true;
    final isBusiness = json['isBusiness'] == true ||
        name.toLowerCase().contains('business') ||
        name.toLowerCase().contains('бізнес');
    final isPaymentSystem = json['isPaymentSystem'] == true ||
        (!isCredit &&
            (color == '#A78BFA' ||
                name.toLowerCase().contains('paypal') ||
                name.toLowerCase().contains('klarna') ||
                name.toLowerCase().contains('payoneer') ||
                name.toLowerCase().contains('пейпел') ||
                name.toLowerCase().contains('пайонір') ||
                name.toLowerCase().contains('платіжн')));
    final isCash = !isPaymentSystem &&
        (json['isCash'] == true ||
            (!isCredit &&
                (color == '#10B981' ||
                    name.toLowerCase().contains('готівка') ||
                    name.toLowerCase() == 'гаманець' ||
                    name.toLowerCase().contains('cash'))));
    final totalCreditAmount = (json['totalCreditAmount'] as num?)?.toDouble();
    final monthlyPayment = (json['monthlyPayment'] as num?)?.toDouble();
    final creditStartDate = json['creditStartDate']?.toString();
    final isArchived = json['isArchived'] == true;

    return AccountModel(
      name: name,
      currency: curr,
      icon: icon,
      color: color,
      isCredit: isCredit,
      isCash: isCash,
      isPaymentSystem: isPaymentSystem,
      isBusiness: isBusiness,
      totalCreditAmount: totalCreditAmount,
      monthlyPayment: monthlyPayment,
      creditStartDate: creditStartDate,
      isArchived: isArchived,
    );
  }

  AccountModel copyWith({
    String? name,
    String? currency,
    String? icon,
    String? color,
    bool? isCredit,
    bool? isCash,
    bool? isPaymentSystem,
    bool? isBusiness,
    double? totalCreditAmount,
    double? monthlyPayment,
    String? creditStartDate,
    bool? isArchived,
  }) {
    return AccountModel(
      name: name ?? this.name,
      currency: currency ?? this.currency,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isCredit: isCredit ?? this.isCredit,
      isCash: isCash ?? this.isCash,
      isPaymentSystem: isPaymentSystem ?? this.isPaymentSystem,
      isBusiness: isBusiness ?? this.isBusiness,
      totalCreditAmount: totalCreditAmount ?? this.totalCreditAmount,
      monthlyPayment: monthlyPayment ?? this.monthlyPayment,
      creditStartDate: creditStartDate ?? this.creditStartDate,
      isArchived: isArchived ?? this.isArchived,
    );
  }
}

/// Operational strategies for account deletion and refactoring.
enum AccountDeleteMode {
  cleanOnly,
  migrate,
  safeDecouple,
  hardPurge,
}

/// Represents the audit results of an account's historical usage across budget files.
class AccountUsageAudit {
  final String accountName;
  final int transactionCount;
  final int transferCount;
  final int monthsCount;
  final List<String> affectedMonths;

  const AccountUsageAudit({
    required this.accountName,
    required this.transactionCount,
    required this.transferCount,
    required this.monthsCount,
    required this.affectedMonths,
  });

  bool get isEmpty => transactionCount == 0 && transferCount == 0;
  int get totalRecords => transactionCount + transferCount;

  Map<String, dynamic> toJson() => {
    'accountName': accountName,
    'transactionCount': transactionCount,
    'transferCount': transferCount,
    'monthsCount': monthsCount,
    'affectedMonths': affectedMonths,
  };

  factory AccountUsageAudit.fromJson(Map<String, dynamic> json) => AccountUsageAudit(
    accountName: json['accountName'] as String? ?? '',
    transactionCount: json['transactionCount'] as int? ?? 0,
    transferCount: json['transferCount'] as int? ?? 0,
    monthsCount: json['monthsCount'] as int? ?? 0,
    affectedMonths: (json['affectedMonths'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
  );
}
