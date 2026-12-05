import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';

class _MockRepo implements IBudgetRepository {
  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'Гаманець', currency: 'EUR'),
        const AccountModel(
          name: 'Visa Gold',
          currency: 'EUR',
          isCredit: true,
          totalCreditAmount: 1000.0,
        ),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => [
        CategoryModel(name: 'Харчування'),
        CategoryModel(name: 'Зарплата', isIncome: true),
        CategoryModel(name: 'Трансфер', isTransfer: true),
      ];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 50.0, 'Visa Gold': 0.0},
      transfers: [
        TransferItem(
          date: '2026-10-01',
          description: 'Трансфер',
          fromAccount: 'Гаманець',
          toAccount: 'DB Euro',
          amount: 25.0,
          currency: 'EUR',
        ),
      ],
      transactions: [
        TransactionItem(
          date: '2026-10-02',
          category: 'Харчування',
          subcategory: '',
          note: 'Обід',
          account: 'DB Euro',
          amount: -15.0,
          currency: 'EUR',
        ),
        TransactionItem(
          date: '2026-10-03',
          category: 'Зарплата',
          subcategory: '',
          note: 'Аванс',
          account: 'DB Euro',
          amount: 500.0,
          currency: 'EUR',
        ),
        TransactionItem(
          date: '2026-10-04',
          category: 'Payment for Visa Gold',
          subcategory: '',
          note: 'Кредит платіж',
          account: 'DB Euro',
          amount: -100.0,
          currency: 'EUR',
        ),
      ],
    );
  }

  @override
  Future<double> getCreditPaidAmount(String accountName, [String? upToMonthId]) async => 0.0;

  @override
  Future<void> saveAccounts(List<AccountModel> accounts) async {}

  @override
  Future<void> saveCategories(List<CategoryModel> categories) async {}

  @override
  Future<void> saveMonth(MonthlyBudget budget) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Transaction cards have colored borders, clip anti-alias, and matching splash colors', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MockRepo();
    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Verify all Cards rendered in the feed
    final cardFinders = find.byType(Card);
    expect(cardFinders, findsWidgets);

    final cards = tester.widgetList<Card>(cardFinders).toList();

    // Check each Card's clipBehavior and shape
    for (final card in cards) {
      if (card.shape is RoundedRectangleBorder) {
        expect(card.clipBehavior, equals(Clip.antiAlias));
      }
    }

    // Verify Expense Card (Харчування: -15.0)
    final expenseFinder = find.ancestor(
      of: find.text('Харчування'),
      matching: find.byType(Card),
    );
    expect(expenseFinder, findsOneWidget);
    final expenseCard = tester.widget<Card>(expenseFinder);
    final expenseShape = expenseCard.shape as RoundedRectangleBorder;
    expect(expenseShape.borderRadius, equals(BorderRadius.circular(12)));
    expect(expenseShape.side.color, equals(const Color(0xFFEF4444).withValues(alpha: 0.35)));

    final expenseTile = tester.widget<ListTile>(
      find.descendant(of: expenseFinder, matching: find.byType(ListTile)),
    );
    expect(expenseTile.splashColor, equals(const Color(0xFFEF4444).withValues(alpha: 0.20)));
    expect(expenseTile.shape, equals(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));

    // Verify Income Card (Зарплата: +500.0)
    final incomeFinder = find.ancestor(
      of: find.text('Зарплата'),
      matching: find.byType(Card),
    );
    expect(incomeFinder, findsOneWidget);
    final incomeCard = tester.widget<Card>(incomeFinder);
    final incomeShape = incomeCard.shape as RoundedRectangleBorder;
    expect(incomeShape.borderRadius, equals(BorderRadius.circular(12)));
    expect(incomeShape.side.color, equals(const Color(0xFF10B981).withValues(alpha: 0.35)));

    final incomeTile = tester.widget<ListTile>(
      find.descendant(of: incomeFinder, matching: find.byType(ListTile)),
    );
    expect(incomeTile.splashColor, equals(const Color(0xFF10B981).withValues(alpha: 0.20)));
    expect(incomeTile.shape, equals(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));

    // Verify Credit Card (Payment for Visa Gold)
    final creditFinder = find.ancestor(
      of: find.text('Payment for Visa Gold'),
      matching: find.byType(Card),
    );
    expect(creditFinder, findsOneWidget);
    final creditCard = tester.widget<Card>(creditFinder);
    final creditShape = creditCard.shape as RoundedRectangleBorder;
    expect(creditShape.borderRadius, equals(BorderRadius.circular(12)));
    expect(creditShape.side.color, equals(const Color(0xFFF59E0B).withValues(alpha: 0.35)));

    final creditTile = tester.widget<ListTile>(
      find.descendant(of: creditFinder, matching: find.byType(ListTile)),
    );
    expect(creditTile.splashColor, equals(const Color(0xFFF59E0B).withValues(alpha: 0.20)));
    expect(creditTile.shape, equals(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));

    // Verify Transfer Card (Трансфер)
    final transferFinder = find.ancestor(
      of: find.text('Трансфер'),
      matching: find.byType(Card),
    );
    expect(transferFinder, findsOneWidget);
    final transferCard = tester.widget<Card>(transferFinder);
    final transferShape = transferCard.shape as RoundedRectangleBorder;
    expect(transferShape.borderRadius, equals(BorderRadius.circular(12)));
    expect(transferShape.side.color, equals(const Color(0xFF3B82F6).withValues(alpha: 0.35)));

    final transferTile = tester.widget<ListTile>(
      find.descendant(of: transferFinder, matching: find.byType(ListTile)),
    );
    expect(transferTile.splashColor, equals(const Color(0xFF3B82F6).withValues(alpha: 0.20)));
    expect(transferTile.shape, equals(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));
  });
}
