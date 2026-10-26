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
    testWidgets('Step 1 Next button is enabled once fromAmount > 0', (tester) async {
      bool nextCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              width: 400,
              child: TransferInputPanel(
                step: 1,
                isEditing: false,
                fromAccount: '',
                toAccount: '',
                fromAmountString: '50',
                toAmountString: '',
                selectedType: 'Трансфер коштів',
                note: '',
                accounts: testAccounts,
                highlightAccount: false,
                highlightType: false,
                blinkAnimation: const AlwaysStoppedAnimation(0.0),
                onPickAccount: () {},
                onAddNote: () {},
                onClearNote: () {},
                onKeyPress: (_) {},
                onDelete: () {},
                onClear: () {},
                onNext: () => nextCalled = true,
              ),
            ),
          ),
        ),
      );

      final nextFinder = find.widgetWithText(ElevatedButton, 'Далі - Обрати рахунок отримувач');
      expect(nextFinder, findsOneWidget);
      final btn = tester.widget<ElevatedButton>(nextFinder);
      expect(btn.onPressed, isNotNull);

      await tester.tap(nextFinder);
      await tester.pump();
      expect(nextCalled, isTrue);
    });

    testWidgets('Step 2 allows save without entering amount if toAccount is without account (-)', (tester) async {
      bool submitCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 700,
              width: 400,
              child: TransferInputPanel(
                step: 2,
                isEditing: false,
                fromAccount: 'DB Euro',
                toAccount: '-',
                fromAmountString: '100',
                toAmountString: '0',
                selectedType: 'Трансфер коштів',
                note: '',
                accounts: testAccounts,
                highlightAccount: false,
                highlightType: false,
                blinkAnimation: const AlwaysStoppedAnimation(0.0),
                onPickAccount: () {},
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
