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
  final double? initialPaidAmount;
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
    this.initialPaidAmount,
    this.isArchived = false,
  });

  bool get isCard => !isCredit && !isCash && !isPaymentSystem;
  bool get isBank => isCard;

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
      if (initialPaidAmount != null) 'initialPaidAmount': initialPaidAmount,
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
    final initialPaidAmount = (json['initialPaidAmount'] as num?)?.toDouble();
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
      initialPaidAmount: initialPaidAmount,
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
    double? initialPaidAmount,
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
      initialPaidAmount: initialPaidAmount ?? this.initialPaidAmount,
      isArchived: isArchived ?? this.isArchived,
    );
  }
}
