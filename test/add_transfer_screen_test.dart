import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/screens/add_transfer_screen.dart';
import 'package:lyhvar/widgets/vfd_display.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';

class MockBudgetRepository implements IBudgetRepository {
  final MonthlyBudget? mockBudget;
  TransferItem? lastAddedTransfer;

  MockBudgetRepository({this.mockBudget});

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'DB Business', currency: 'EUR'),
        const AccountModel(name: 'BTB USD', currency: 'USD'),
      ];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async => mockBudget;

  @override
  Future<void> addTransfer({required String monthId, required TransferItem transfer}) async {
    lastAddedTransfer = transfer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('AddTransferScreen Step 1 -> Step 2 full flow and back navigation', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final budget = MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {
        'DB Business': 2500.0,
        'DB Euro': 1000.0,
      },
      transfers: [],
      transactions: [],
    );
    final repo = MockBudgetRepository(mockBudget: budget);

    await tester.pumpWidget(
      MaterialApp(
        home: AddTransferScreen(
          repository: repo,
          currentMonthId: '2026-10',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verify Step 1: Top date selector is visible
    expect(find.byTooltip('Попередній день'), findsOneWidget);
    expect(find.byTooltip('Наступний день'), findsOneWidget);

    // Initial state: 'Рахунок не обрано' is visible inside amount card
    expect(find.text('Рахунок не обрано'), findsOneWidget);

    // Next button is disabled when amount is empty
    final nextBtnFinder = find.text('Далі - Обрати рахунок отримувач');
    expect(nextBtnFinder, findsOneWidget);
    var nextButton = tester.widget<ElevatedButton>(find.ancestor(of: nextBtnFinder, matching: find.byType(ElevatedButton)));
    expect(nextButton.enabled, isFalse);

    // Pick source account: DB Business
    await tester.tap(find.text('Оберіть рахунок').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Business').last);
    await tester.pumpAndSettle();

    // Projected balance sub-line shows DB Business opening balance (2500.00 €) with south_west arrow
    expect(find.byIcon(Icons.south_west), findsOneWidget);
    expect(find.text('2500.00 €'), findsOneWidget);

    // Enter 300 via numpad
    await tester.tap(find.widgetWithText(InkWell, '3'));
    await tester.pump();
    await tester.tap(find.widgetWithText(InkWell, '0'));
    await tester.pump();
    await tester.tap(find.widgetWithText(InkWell, '0'));
    await tester.pump();

    // Projected balance should now be 2200.00 € (2500 - 300)
    expect(find.text('2200.00 €'), findsOneWidget);

    // Next button is now enabled
    nextButton = tester.widget<ElevatedButton>(find.ancestor(of: nextBtnFinder, matching: find.byType(ElevatedButton)));
    expect(nextButton.enabled, isTrue);

    // 2. Tap Next to go to Step 2
    await tester.tap(nextBtnFinder);
    await tester.pumpAndSettle();

    // In Step 2: AppBar title shows 'Трансфер (Крок 2: Куди)'
    expect(find.text('Трансфер (Крок 2: Куди)'), findsOneWidget);

    // Date selector bar is still present with the same date
    expect(find.byTooltip('Попередній день'), findsOneWidget);

    // Amount was automatically copied over from Step 1 (300)
    final vfdStep2 = tester.widget<VfdDisplay>(find.byType(VfdDisplay));
    expect(vfdStep2.value, equals('300'));

    // Save button exists
    final saveBtnFinder = find.text('Зберегти трансфер');
    expect(saveBtnFinder, findsOneWidget);

    // Select destination account: DB Euro
    await tester.tap(find.text('Оберіть рахунок').first);
    await tester.pumpAndSettle();
    // Requirement 1: Step 2 account picker MUST NOT offer the Step 1 account (DB Business)
    expect(find.text('DB Business'), findsNothing);
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // In Step 2, destination projected balance is 1000 + 300 = 1300.00 € with north_east arrow
    expect(find.byIcon(Icons.north_east), findsOneWidget);
    expect(find.text('1300.00 €'), findsOneWidget);

    // 3. Test back navigation: Tapping back arrow in AppBar returns to Step 1
    final backArrow = find.byIcon(Icons.arrow_back);
    await tester.tap(backArrow);
    await tester.pumpAndSettle();

    // We are back in Step 1!
    expect(find.text('Трансфер (Крок 1: Звідки)'), findsOneWidget);
    expect(find.text('2200.00 €'), findsOneWidget);

    // Requirement 2: If we change fromAccount in Step 1 to 'DB Euro' (which was toAccount),
    // then toAccount must be reset when advancing to Step 2
    await tester.tap(find.text('DB Business').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // Advance back to Step 2
    await tester.tap(nextBtnFinder);
    await tester.pumpAndSettle();
    expect(find.text('Трансфер (Крок 2: Куди)'), findsOneWidget);
    // Destination account was reset because of conflict!
    expect(find.text('Оберіть рахунок'), findsWidgets);

    // Go back to Step 1 and restore DB Business as source account
    await tester.tap(backArrow);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Business').last);
    await tester.pumpAndSettle();

    // Advance to Step 2 again
    await tester.tap(nextBtnFinder);
    await tester.pumpAndSettle();

    // Select DB Euro as destination
    await tester.tap(find.text('Оберіть рахунок').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    // 4. Test "Без рахунку (-)"
    await tester.tap(find.text('DB Euro').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Без рахунку (-)'));
    await tester.pumpAndSettle();

    // Verify amount is zeroed out as requested
    final vfdZeroed = tester.widget<VfdDisplay>(find.byType(VfdDisplay));
    expect(vfdZeroed.value, equals('0'));
    expect(find.text('Без зарахування (-)'), findsOneWidget);

    // Requirement 3: Re-selecting an account must restore the amount from Step 1 (300)
    await tester.tap(find.text('(без рахунку)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DB Euro').last);
    await tester.pumpAndSettle();

    final vfdRestored = tester.widget<VfdDisplay>(find.byType(VfdDisplay));
    expect(vfdRestored.value, equals('300'));

    // 5. Test Transfer Type Picker
    expect(find.text('Трансфер коштів'), findsWidgets);
    await tester.tap(find.text('Трансфер коштів').first);
    await tester.pumpAndSettle();

    // Verify all 4 types exist in picker sheet
    expect(find.text('Продаж валюти'), findsOneWidget);
    expect(find.text('Отримання готівки'), findsOneWidget);
    expect(find.text('Поповнення рахунку'), findsOneWidget);

    // Pick 'Поповнення рахунку'
    await tester.tap(find.text('Поповнення рахунку'));
    await tester.pumpAndSettle();
    expect(find.text('Поповнення рахунку'), findsWidgets);

    // 6. Submit transfer
    await tester.tap(saveBtnFinder);
    await tester.pumpAndSettle();

    // Screen pops
    expect(find.byType(AddTransferScreen), findsNothing);

    // Verify repository received the transfer
    expect(repo.lastAddedTransfer, isNotNull);
    expect(repo.lastAddedTransfer!.fromAccount, equals('DB Business'));
    expect(repo.lastAddedTransfer!.toAccount, equals('DB Euro'));
    expect(repo.lastAddedTransfer!.amount, equals(300.0));
    expect(repo.lastAddedTransfer!.description, equals('Поповнення рахунку'));
  });
}
