import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Centralized service for fetching, caching, and calculating currency exchange rates.
class CurrencyRateService extends ChangeNotifier {
  static final CurrencyRateService instance = CurrencyRateService._internal();
  factory CurrencyRateService() => instance;
  CurrencyRateService._internal();

  static const String _prefsKeyMainCurrency = 'main_currency';
  static const String _prefsKeyRatesCache = 'currency_rates_cache';
  static const String _prefsKeyRatesUpdatedAt = 'currency_rates_updated_at';

  static const String _primaryApiUrl = 'https://open.er-api.com/v6/latest/EUR';
  static const String _backupApiUrl = 'https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/eur.json';

  /// Standard default baseline rates against EUR (1 EUR = X units) in case of offline first launch.
  static const Map<String, double> defaultRatesToEur = {
    'EUR': 1.0,
    'USD': 1.08,
    'UAH': 45.0,
    'PLN': 4.30,
    'GBP': 0.85,
    'CHF': 0.95,
    'CZK': 25.2,
    'CAD': 1.48,
    'AUD': 1.65,
    'JPY': 165.0,
  };

  String _mainCurrency = 'EUR';
  Map<String, double> _rates = Map.of(defaultRatesToEur);
  DateTime? _lastUpdated;
  bool _isLoading = false;

  String get mainCurrency => _mainCurrency;
  Map<String, double> get rates => Map.unmodifiable(_rates);
  DateTime? get lastUpdated => _lastUpdated;
  bool get isLoading => _isLoading;

  /// Initializes the service from local storage and conditionally triggers background refresh.
  Future<void> init({http.Client? client}) async {
    final prefs = await SharedPreferences.getInstance();
    _mainCurrency = prefs.getString(_prefsKeyMainCurrency) ?? 'EUR';

    final cachedJson = prefs.getString(_prefsKeyRatesCache);
    final lastUpdatedMs = prefs.getInt(_prefsKeyRatesUpdatedAt);
    if (lastUpdatedMs != null) {
      _lastUpdated = DateTime.fromMillisecondsSinceEpoch(lastUpdatedMs);
    }

    if (cachedJson != null) {
      try {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        _rates = decoded.map((k, v) => MapEntry(k.toUpperCase(), (v as num).toDouble()));
        // Ensure EUR base exists
        _rates['EUR'] = 1.0;
      } catch (e) {
        debugPrint('CurrencyRateService: Failed to parse cached rates: $e');
        _rates = Map.of(defaultRatesToEur);
      }
    } else {
      _rates = Map.of(defaultRatesToEur);
    }

    // Refresh if cache is empty or older than 12 hours
    final now = DateTime.now();
    if (_lastUpdated == null || now.difference(_lastUpdated!).inHours >= 12) {
      unawaited(fetchRates(client: client));
    }
  }

  /// Sets the preferred main currency for aggregate balance calculations.
  Future<void> setMainCurrency(String code) async {
    final normalized = code.toUpperCase();
    if (_mainCurrency == normalized) return;

    _mainCurrency = normalized;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyMainCurrency, normalized);
  }

  /// Fetches latest rates from open sources (primary open.er-api.com, fallback jsdelivr CDN).
  Future<bool> fetchRates({http.Client? client, bool force = false}) async {
    final httpClient = client ?? http.Client();
    _isLoading = true;
    notifyListeners();

    try {
      // 1. Primary: open.er-api.com
      final primaryRates = await _fetchFromOpenErApi(httpClient);
      if (primaryRates != null && primaryRates.isNotEmpty) {
        await _applyAndCacheRates(primaryRates);
        _isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('CurrencyRateService: Primary endpoint failed: $e');
    }

    try {
      // 2. Backup: jsdelivr CDN
      final backupRates = await _fetchFromBackupApi(httpClient);
      if (backupRates != null && backupRates.isNotEmpty) {
        await _applyAndCacheRates(backupRates);
        _isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('CurrencyRateService: Backup endpoint failed: $e');
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<Map<String, double>?> _fetchFromOpenErApi(http.Client client) async {
    final response = await client.get(
      Uri.parse(_primaryApiUrl),
      headers: {'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 8));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['result'] == 'success' && data['rates'] is Map) {
        final ratesMap = data['rates'] as Map<String, dynamic>;
        final parsed = <String, double>{};
        for (final entry in ratesMap.entries) {
          if (entry.value is num) {
            parsed[entry.key.toUpperCase()] = (entry.value as num).toDouble();
          }
        }
        parsed['EUR'] = 1.0;
        return parsed;
      }
    }
    return null;
  }

  Future<Map<String, double>?> _fetchFromBackupApi(http.Client client) async {
    final response = await client.get(
      Uri.parse(_backupApiUrl),
      headers: {'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 8));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['eur'] is Map) {
        final ratesMap = data['eur'] as Map<String, dynamic>;
        final parsed = <String, double>{};
        for (final entry in ratesMap.entries) {
          if (entry.value is num) {
            parsed[entry.key.toUpperCase()] = (entry.value as num).toDouble();
          }
        }
        parsed['EUR'] = 1.0;
        return parsed;
      }
    }
    return null;
  }

  Future<void> _applyAndCacheRates(Map<String, double> newRates) async {
    _rates = Map.of(newRates);
    _lastUpdated = DateTime.now();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyRatesCache, jsonEncode(_rates));
    await prefs.setInt(_prefsKeyRatesUpdatedAt, _lastUpdated!.millisecondsSinceEpoch);
  }

  /// Converts [amount] from currency [from] to currency [to] using EUR as the base cross-rate.
  double convert(double amount, {required String from, required String to}) {
    final normFrom = from.toUpperCase();
    final normTo = to.toUpperCase();
    if (normFrom == normTo || amount == 0) return amount;

    final fromRate = _rates[normFrom] ?? defaultRatesToEur[normFrom] ?? 1.0;
    final toRate = _rates[normTo] ?? defaultRatesToEur[normTo] ?? 1.0;

    if (fromRate == 0) return amount;
    final amountInEur = amount / fromRate;
    return amountInEur * toRate;
  }

  /// Calculates total monetary balance across accounts converted into [targetCurrency] (or [mainCurrency]).
  double calculateTotalInMainCurrency({
    required Iterable<dynamic> accounts,
    String? targetCurrency,
  }) {
    final target = targetCurrency ?? _mainCurrency;
    double total = 0.0;
    for (final acc in accounts) {
      final isCredit = (acc.isCredit as bool?) ?? false;
      if (isCredit) continue;

      final balance = (acc.balance as num?)?.toDouble() ?? 0.0;
      final currency = (acc.currency as String?) ?? 'EUR';
      total += convert(balance, from: currency, to: target);
    }
    return total;
  }
}

