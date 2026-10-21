/// Represents a financial account with its name and currency.
class AccountModel {
  final String name;
  final String currency;

  const AccountModel({
    required this.name,
    this.currency = 'EUR',
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'currency': currency,
    };
  }

  factory AccountModel.fromJson(Map<String, dynamic> json) {
    final name = json['name']?.toString() ?? '';
    final curr = json['currency']?.toString() ??
        (name.contains('USD') ? 'USD' : 'EUR');
    return AccountModel(name: name, currency: curr);
  }

  AccountModel copyWith({
    String? name,
    String? currency,
  }) {
    return AccountModel(
      name: name ?? this.name,
      currency: currency ?? this.currency,
    );
  }
}
