import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/widgets/numpad_widget.dart';
import 'package:lyhvar/widgets/transaction_input_panel.dart';
import 'package:lyhvar/widgets/transfer_input_panel.dart';
import 'package:lyhvar/services/localization_service.dart';

void main() {
  final List<AccountModel> testAccounts = [
    AccountModel(name: 'Готівка', currency: 'EUR', color: '#10B981'),
    AccountModel(name: 'Mono', currency: 'EUR', color: '#60A5FA'),
  ];
  final List<CategoryModel> testCategories = [
    CategoryModel(
      name: 'Продукти',
      color: '#EF4444',
      subcategories: [
        SubcategoryModel(name: 'Супермаркет', color: '#EF4444'),
      ],
    ),
  ];

  group('TransactionInputPanel Widget Tests', () {
    testWidgets('Submit button is disabled when amount is empty, enables when amount > 0', (tester) async {
      bool submitted = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              width: 400,
              child: TransactionInputPanel(
                isExpense: true,
                isEditing: false,
                selectedAccount: '',
                selectedCategory: '',
                selectedSubcategory: '',
                note: '',
                amountString: '',
                highlightAccount: false,
                highlightCategory: false,
                blinkAnimation: const AlwaysStoppedAnimation(0.0),
                accounts: testAccounts,
                categories: testCategories,
                onPickAccount: () {},
                onPickCategory: () {},
                onAddNote: () {},
                onClearNote: () {},
                onKeyPress: (_) {},
                onDelete: () {},
                onClear: () {},
                onSubmit: () => submitted = true,
              ),
            ),
          ),
        ),
      );

      // Verify Numpad is present
      expect(find.byType(NumpadWidget), findsOneWidget);

      // Verify submit button is disabled initially
      final submitFinder = find.widgetWithText(ElevatedButton, 'Записати витрату');
      expect(submitFinder, findsOneWidget);
      ElevatedButton btn = tester.widget<ElevatedButton>(submitFinder);
      expect(btn.onPressed, isNull);

      // Rebuild with amount entered ('120')
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              width: 400,
              child: TransactionInputPanel(
                isExpense: true,
                isEditing: false,
                selectedAccount: '',
                selectedCategory: '',
                selectedSubcategory: '',
                note: '',
                amountString: '120',
                highlightAccount: false,
                highlightCategory: false,
                blinkAnimation: const AlwaysStoppedAnimation(0.0),
                accounts: testAccounts,
                categories: testCategories,
                onPickAccount: () {},
                onPickCategory: () {},
                onAddNote: () {},
                onClearNote: () {},
                onKeyPress: (_) {},
                onDelete: () {},
                onClear: () {},
                onSubmit: () => submitted = true,
              ),
            ),
          ),
        ),
      );

      btn = tester.widget<ElevatedButton>(submitFinder);
      expect(btn.onPressed, isNotNull);

      // Tapping submit triggers onSubmit callback
      await tester.tap(submitFinder);
      await tester.pump();
      expect(submitted, isTrue);
    });
  });

  group('TransferInputPanel Widget Tests', () {
    testWidgets('TransferInputPanel renders From and To account indicator buttons and submit button', (tester) async {
      bool submitCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              width: 400,
              child: TransferInputPanel(
                isEditing: false,
                fromAccount: 'DB Euro',
                toAccount: 'PLN Account',
                fromAmountString: '50',
                toAmountString: '200',
                selectedType: 'Трансфер коштів',
                note: '',
                accounts: testAccounts,
                blinkAnimation: const AlwaysStoppedAnimation(0.0),
                onPickFromAccount: () {},
                onPickToAccount: () {},
                onAddNote: () {},
                onClearNote: () {},
                onKeyPress: (_) {},
                onDelete: () {},
                onClear: () {},
                onSubmit: () => submitCalled = true,
              ),
            ),
          ),
        ),
      );

      // Verify indicator buttons display account names
      expect(find.text('DB Euro'), findsOneWidget);
      expect(find.text('PLN Account'), findsOneWidget);

      final saveFinder = find.widgetWithText(ElevatedButton, 'record_transfer'.tr());
      expect(saveFinder, findsOneWidget);
      final btn = tester.widget<ElevatedButton>(saveFinder);
      expect(btn.onPressed, isNotNull);

      await tester.tap(saveFinder);
      await tester.pump();
      expect(submitCalled, isTrue);
    });

    testWidgets('TransferInputPanel allows save without entering amount if toAccount is without account (-)', (tester) async {
      bool submitCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              width: 400,
              child: TransferInputPanel(
                isEditing: false,
                fromAccount: 'DB Euro',
                toAccount: '-',
                fromAmountString: '100',
                toAmountString: '0',
                selectedType: 'Трансфер коштів',
                note: '',
                accounts: testAccounts,
                blinkAnimation: const AlwaysStoppedAnimation(0.0),
                onPickFromAccount: () {},
                onPickToAccount: () {},
                onAddNote: () {},
                onClearNote: () {},
                onKeyPress: (_) {},
                onDelete: () {},
                onClear: () {},
                onSubmit: () => submitCalled = true,
              ),
            ),
          ),
        ),
      );

      final saveFinder = find.widgetWithText(ElevatedButton, 'record_transfer'.tr());
      expect(saveFinder, findsOneWidget);
      final btn = tester.widget<ElevatedButton>(saveFinder);
      expect(btn.onPressed, isNotNull);

      await tester.tap(saveFinder);
      await tester.pump();
      expect(submitCalled, isTrue);
    });
  });
}
