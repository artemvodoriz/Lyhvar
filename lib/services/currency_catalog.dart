/// Centralized catalog of currencies used across the application.
class CurrencyCatalog {
  static const List<Map<String, String>> majorCurrencies = [
    {'code': 'EUR', 'symbol': '€', 'label': 'EUR (€)'},
    {'code': 'USD', 'symbol': '\$', 'label': 'USD (\$)'},
    {'code': 'UAH', 'symbol': '₴', 'label': 'UAH (₴)'},
    {'code': 'GBP', 'symbol': '£', 'label': 'GBP (£)'},
    {'code': 'PLN', 'symbol': 'zł', 'label': 'PLN (zł)'},
    {'code': 'CHF', 'symbol': 'Fr', 'label': 'CHF (Fr)'},
    {'code': 'JPY', 'symbol': '¥', 'label': 'JPY (¥)'},
    {'code': 'CAD', 'symbol': 'C\$', 'label': 'CAD (C\$)'},
    {'code': 'AUD', 'symbol': 'A\$', 'label': 'AUD (A\$)'},
    {'code': 'CZK', 'symbol': 'Kč', 'label': 'CZK (Kč)'},
  ];

  /// Returns the currency symbol for the given currency code (e.g., '€' for 'EUR').
  static String getSymbol(String code) {
    for (final c in majorCurrencies) {
      if (c['code'] == code) return c['symbol'] ?? code;
    }
    return code;
  }
}

