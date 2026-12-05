import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/widgets/vfd_display.dart';
import 'package:lyhvar/widgets/transfer_vfd_display.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/markdown_parser.dart';

class _CrossCurrencyMockRepo implements IBudgetRepository {
  final MonthlyBudget? currentBudget;
  TransferItem? savedTransfer;

  _CrossCurrencyMockRepo([this.currentBudget]);

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-07'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'Bar USD', currency: 'USD'),
        const AccountModel(name: 'Гаманець', currency: 'EUR'),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(name: 'Продаж валюти', isTransfer: true),
      ];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    return currentBudget ??
        MonthlyBudget(
          monthId: '2026-07',
          title: 'Липень 2026',
          openingBalances: {'Bar USD': 7600.0, 'Гаманець': 211.50},
          transfers: [
            const TransferItem(
              id: 'tr_mvwkohiud9zd',
              date: '2026-07-02',
              description: 'Продаж валюти',
              fromAccount: 'Bar USD',
              toAccount: 'Гаманець',
              amount: 7600.0,
              currency: 'USD',
              toAmount: 6333.0,
              toCurrency: 'EUR',
            ),
          ],
          transactions: [],
        );
  }

  @override
  Future<void> addTransfer({required String monthId, required TransferItem transfer}) async {
    savedTransfer = transfer;
  }

  @override
  Future<void> updateTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem oldTransfer,
    required TransferItem newTransfer,
  }) async {
    savedTransfer = newTransfer;
  }

  @override
  Future<double> getCreditPaidAmount(String accountName, [String? upToMonthId]) async => 0.0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Cross-currency and multi-amount transfer tests', () {
    test('TransferItem serializes and parses 9-column Markdown correctly', () {
      final tr = const TransferItem(
        id: 'tr_test_123',
        date: '2026-07-02',
        description: 'Продаж валюти',
        fromAccount: 'Bar USD',
        toAccount: 'Гаманець',
        amount: 7600.0,
        currency: 'USD',
        toAmount: 6333.0,
        toCurrency: 'EUR',
      );

      final row = tr.toMarkdownRow();
      expect(row, equals('| 2026-07-02 | Продаж валюти | Bar USD | Гаманець | 7600.00 | USD | 6333.00 | EUR | tr_test_123 |'));

      final parts = row.split('|').map((p) => p.trim()).toList();
      if (parts.first.isEmpty) parts.removeAt(0);
      if (parts.last.isEmpty) parts.removeLast();

      final parsed = TransferItem.fromMarkdownParts(parts);
      expect(parsed, isNotNull);
      expect(parsed!.id, equals('tr_test_123'));
      expect(parsed.fromAccount, equals('Bar USD'));
      expect(parsed.toAccount, equals('Гаманець'));
      expect(parsed.amount, equals(7600.0));
      expect(parsed.currency, equals('USD'));
      expect(parsed.toAmount, equals(6333.0));
      expect(parsed.toCurrency, equals('EUR'));
      expect(parsed.effectiveToAmount, equals(6333.0));
      expect(parsed.effectiveToCurrency, equals('EUR'));
      expect(parsed.hasConversion, isTrue);
    });

    test('TransferItem parses legacy 7-column Markdown seamlessly', () {
      const row = '| 2026-10-01 | Трансфер коштів | DB Business | DB Euro | 2000.00 | EUR | tr_mvwkohiyj1ft |';
      final parts = row.split('|').map((p) => p.trim()).toList();
      if (parts.first.isEmpty) parts.removeAt(0);
      if (parts.last.isEmpty) parts.removeLast();

      final parsed = TransferItem.fromMarkdownParts(parts);
      expect(parsed, isNotNull);
      expect(parsed!.id, equals('tr_mvwkohiyj1ft'));
      expect(parsed.fromAccount, equals('DB Business'));
      expect(parsed.toAccount, equals('DB Euro'));
      expect(parsed.amount, equals(2000.0));
      expect(parsed.currency, equals('EUR'));
      expect(parsed.toAmount, isNull);
      expect(parsed.effectiveToAmount, equals(2000.0));
      expect(parsed.effectiveToCurrency, equals('EUR'));
      expect(parsed.hasConversion, isFalse);
    });

    test('MonthlyBudget.closingBalances applies exact amounts to each respective account', () {
      final budget = MonthlyBudget(
        monthId: '2026-07',
        title: 'Липень 2026',
        openingBalances: {
          'Bar USD': 7600.0,
          'Гаманець': 211.50,
          'DB Euro': 1000.0,
        },
        transfers: [
          const TransferItem(
            id: 'tr_fx_1',
            date: '2026-07-02',
            description: 'Продаж валюти',
            fromAccount: 'Bar USD',
            toAccount: 'Гаманець',
            amount: 7600.0,
            currency: 'USD',
            toAmount: 6333.0,
            toCurrency: 'EUR',
          ),
          const TransferItem(
            id: 'tr_std_2',
            date: '2026-07-05',
            description: 'Трансфер',
            fromAccount: 'Гаманець',
            toAccount: 'DB Euro',
            amount: 500.0,
            currency: 'EUR',
          ),
        ],
        transactions: [],
      );

      final closing = budget.closingBalances;
      // Bar USD: 7600 - 7600 = 0.00
      expect(closing['Bar USD'], equals(0.0));
      // Гаманець: 211.50 + 6333.00 - 500.00 = 6044.50
      expect(closing['Гаманець'], equals(6044.50));
      // DB Euro: 1000.00 + 500.00 = 1500.00
      expect(closing['DB Euro'], equals(1500.00));
    });

    test('MarkdownParser serialize and parse preserves cross-currency transfer data', () {
      final original = MonthlyBudget(
        monthId: '2026-07',
        title: 'Липень 2026',
        openingBalances: {'Bar USD': 7600.0, 'Гаманець': 200.0},
        transfers: [
          const TransferItem(
            id: 'tr_fx_1',
            date: '2026-07-02',
            description: 'Продаж валюти',
            fromAccount: 'Bar USD',
            toAccount: 'Гаманець',
            amount: 7600.0,
            currency: 'USD',
            toAmount: 6333.0,
            toCurrency: 'EUR',
          ),
        ],
        transactions: [],
      );

      final markdown = MarkdownParser.serialize(original);
      final parsed = MarkdownParser.parseContent(content: markdown, monthId: '2026-07');

      expect(parsed.transfers.length, equals(1));
      final tr = parsed.transfers.first;
      expect(tr.fromAccount, equals('Bar USD'));
      expect(tr.amount, equals(7600.0));
      expect(tr.currency, equals('USD'));
      expect(tr.toAccount, equals('Гаманець'));
      expect(tr.toAmount, equals(6333.0));
      expect(tr.toCurrency, equals('EUR'));
      expect(tr.effectiveToAmount, equals(6333.0));
    });

    testWidgets('Transfer card displays conversion format and opens edit with correct amounts', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _CrossCurrencyMockRepo();
      await tester.pumpWidget(LyhvarApp(repository: repo));
      await tester.pumpAndSettle();

      // In home feed, check that conversion transfer shows: 7600.00 $ ➔ 6333.00 €
      expect(find.text('7600.00 \$ ➔ 6333.00 €'), findsOneWidget);

      // Tap on the transfer card to edit
      await tester.tap(find.text('7600.00 \$ ➔ 6333.00 €'));
      await tester.pumpAndSettle();

      // Unified transfer edit: should show Bar USD and Гаманець
      expect(find.text('Bar USD'), findsWidgets);
      expect(find.text('Гаманець'), findsWidgets);

      final vfdFinder = find.byType(TransferVfdDisplay);
      expect(vfdFinder, findsOneWidget);
      final vfdWidget = tester.widget<TransferVfdDisplay>(vfdFinder);
      expect(vfdWidget.fromAmountString, equals('7600'));
      expect(vfdWidget.toAmountString, equals('6333'));

      // Save the edited transfer
      final saveBtnFinder = find.widgetWithText(ElevatedButton, 'Зберегти зміни');
      await tester.tap(saveBtnFinder);
      await tester.pumpAndSettle();

      // Verify that saved transfer kept both 7600 sent and 6333 received
      expect(repo.savedTransfer, isNotNull);
      expect(repo.savedTransfer!.amount, equals(7600.0));
      expect(repo.savedTransfer!.toAmount, equals(6333.0));
      expect(repo.savedTransfer!.currency, equals('USD'));
      expect(repo.savedTransfer!.toCurrency, equals('EUR'));
    });

    testWidgets('Transfer card in account-filtered feed also displays both amounts', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _CrossCurrencyMockRepo();
      await tester.pumpWidget(LyhvarApp(repository: repo));
      await tester.pumpAndSettle();

      // Filter by Bar USD account
      await tester.tap(find.text('Bar USD').first);
      await tester.pumpAndSettle();

      // In account-filtered feed, check that transfer card displays both amounts
      expect(find.text('7600.00 \$ ➔ 6333.00 €'), findsOneWidget);
    });
  });
}
