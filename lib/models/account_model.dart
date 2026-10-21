/// Represents a financial account with its name, currency, icon, and color.
class AccountModel {
  final String name;
  final String currency;
  final String? icon;
  final String? color;

  const AccountModel({
    required this.name,
    this.currency = 'EUR',
    this.icon,
    this.color,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'currency': currency,
      if (icon != null && icon!.isNotEmpty) 'icon': icon,
      if (color != null && color!.isNotEmpty) 'color': color,
    };
  }

  factory AccountModel.fromJson(Map<String, dynamic> json) {
    final name = json['name']?.toString() ?? '';
    final curr = json['currency']?.toString() ??
        (name.contains('USD') ? 'USD' : 'EUR');
    final icon = json['icon']?.toString();
    final color = json['color']?.toString();
    return AccountModel(
      name: name,
      currency: curr,
      icon: icon,
      color: color,
    );
  }

  AccountModel copyWith({
    String? name,
    String? currency,
    String? icon,
    String? color,
  }) {
    return AccountModel(
      name: name ?? this.name,
      currency: currency ?? this.currency,
      icon: icon ?? this.icon,
      color: color ?? this.color,
    );
  }
}
