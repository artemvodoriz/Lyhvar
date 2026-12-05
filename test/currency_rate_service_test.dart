import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/services/currency_rate_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CurrencyRateService Unit Tests', () {
    test('Default rates and conversion math', () {
      final service = CurrencyRateService.instance;

      // Same currency
      expect(service.convert(100.0, from: 'EUR', to: 'EUR'), 100.0);
      expect(service.convert(0.0, from: 'USD', to: 'EUR'), 0.0);

      // Default baseline: 1 EUR = 1.08 USD, 1 EUR = 45.0 UAH
      // 108 USD -> 100 EUR
      final inEur = service.convert(108.0, from: 'USD', to: 'EUR');
      expect((inEur - 100.0).abs() < 0.01, isTrue);

      // 100 EUR -> 4500 UAH
      final inUah = service.convert(100.0, from: 'EUR', to: 'UAH');
      expect((inUah - 4500.0).abs() < 0.01, isTrue);

      // 108 USD -> 4500 UAH
      final usdToUah = service.convert(108.0, from: 'USD', to: 'UAH');
      expect((usdToUah - 4500.0).abs() < 0.01, isTrue);
    });

    test('calculateTotalInMainCurrency converts and sums non-credit accounts', () {
      final service = CurrencyRateService.instance;

      final accounts = [
        _MockAccount(currency: 'EUR', balance: 100.0),
        _MockAccount(currency: 'USD', balance: 108.0), // = 100 EUR
        _MockAccount(currency: 'UAH', balance: 4500.0), // = 100 EUR
        _MockAccount(currency: 'EUR', balance: 500.0, isCredit: true), // ignored
      ];

      final totalEur = service.calculateTotalInMainCurrency(
        accounts: accounts,
        targetCurrency: 'EUR',
      );

      // 100 + 100 + 100 = 300 EUR
      expect((totalEur - 300.0).abs() < 0.1, isTrue);
    });

    test('Converts transactions in multiple currencies into target currency', () {
      final service = CurrencyRateService.instance;
      final txList = [
        const TransactionItem(date: '2026-10-01', category: 'Food', account: 'Cash EUR', amount: -50.0, currency: 'EUR'),
        const TransactionItem(date: '2026-10-02', category: 'Books', account: 'Card USD', amount: -108.0, currency: 'USD'),
        const TransactionItem(date: '2026-10-03', category: 'Salary', account: 'Bank UAH', amount: 9000.0, currency: 'UAH'),
      ];

      double totalExpEur = 0.0;
      double totalIncEur = 0.0;
      for (final t in txList) {
        final converted = service.convert(t.amount.abs(), from: t.currency, to: 'EUR');
        if (t.isExpense) totalExpEur += converted;
        if (t.isIncome) totalIncEur += converted;
      }

      expect((totalExpEur - 150.0).abs() < 0.1, isTrue); // 50 + 100 = 150 EUR
      expect((totalIncEur - 200.0).abs() < 0.1, isTrue); // 200 EUR
    });

    test('Mock HTTP primary open.er-api.com success updates rates', () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'open.er-api.com') {
          return http.Response(
            jsonEncode({
              'result': 'success',
              'base_code': 'EUR',
              'rates': {
                'EUR': 1.0,
                'USD': 1.20,
                'UAH': 50.0,
              },
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final service = CurrencyRateService.instance;
      final success = await service.fetchRates(client: mockClient, force: true);

      expect(success, isTrue);
      expect(service.rates['USD'], 1.20);
      expect(service.rates['UAH'], 50.0);

      // 120 USD should now equal 100 EUR
      final converted = service.convert(120.0, from: 'USD', to: 'EUR');
      expect((converted - 100.0).abs() < 0.01, isTrue);
    });

    test('Mock HTTP fallback to jsdelivr CDN when primary fails', () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'open.er-api.com') {
          return http.Response('Internal Server Error', 500);
        }
        if (request.url.host == 'cdn.jsdelivr.net') {
          return http.Response(
            jsonEncode({
              'date': '2026-11-08',
              'eur': {
                'eur': 1.0,
                'usd': 1.15,
                'uah': 48.0,
              },
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final service = CurrencyRateService.instance;
      final success = await service.fetchRates(client: mockClient, force: true);

      expect(success, isTrue);
      expect(service.rates['USD'], 1.15);
      expect(service.rates['UAH'], 48.0);
    });

    test('setMainCurrency updates preference and notifies listeners', () async {
      final service = CurrencyRateService.instance;
      bool notified = false;
      void listener() => notified = true;

      service.addListener(listener);
      await service.setMainCurrency('USD');

      expect(service.mainCurrency, 'USD');
      expect(notified, isTrue);

      service.removeListener(listener);

      // Verify persisted in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('main_currency'), 'USD');

      // Reset back to EUR for subsequent tests
      await service.setMainCurrency('EUR');
    });
  });
}

class _MockAccount {
  final String currency;
  final double balance;
  final bool isCredit;
  const _MockAccount({required this.currency, required this.balance, this.isCredit = false});
}
