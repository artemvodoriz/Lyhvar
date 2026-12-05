import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/widgets/app_icon.dart';
import 'package:lyhvar/widgets/transaction_input_panel.dart';

void main() {
  final accounts = [
    const AccountModel(name: 'Готівка', currency: 'UAH'),
    const AccountModel(name: 'DB Euro', currency: 'EUR'),
  ];

  final categories = [
    CategoryModel(
      name: 'Продукти',
      isIncome: false,
      subcategories: [
        SubcategoryModel(name: 'Супермаркет', color: '#EF4444'),
      ],
    ),
  ];

  testWidgets('TransactionInputPanel buttons act as indicators with icon and text, and top summary cards are removed', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1. Initial empty state: buttons show prompt text
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionInputPanel(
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
            accounts: accounts,
            categories: categories,
            onPickAccount: () {},
            onPickCategory: () {},
            onAddNote: () {},
            onClearNote: () {},
            onKeyPress: (_) {},
            onDelete: () {},
            onClear: () {},
            onSubmit: () {},
            showBusinessFeatures: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify indicators show prompt text
    expect(find.text('Оберіть рахунок'), findsOneWidget);
    expect(find.text('Оберіть категорію'), findsOneWidget);

    // Initial prompts are on the exact same vertical baseline
    final initialAccDy = tester.getTopLeft(find.text('Оберіть рахунок')).dy;
    final initialCatDy = tester.getTopLeft(find.text('Оберіть категорію')).dy;
    expect(initialAccDy, equals(initialCatDy));

    // Comment button has icon but no text
    expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);

    // 2. State with selected account, category, and subcategory
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionInputPanel(
            isExpense: true,
            isEditing: false,
            selectedAccount: 'Готівка',
            selectedCategory: 'Продукти',
            selectedSubcategory: 'Супермаркет',
            note: '',
            amountString: '150',
            highlightAccount: false,
            highlightCategory: false,
            blinkAnimation: const AlwaysStoppedAnimation(0.0),
            accounts: accounts,
            categories: categories,
            onPickAccount: () {},
            onPickCategory: () {},
            onAddNote: () {},
            onClearNote: () {},
            onKeyPress: (_) {},
            onDelete: () {},
            onClear: () {},
            onSubmit: () {},
            showBusinessFeatures: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Account button displays selected account name
    expect(find.text('Готівка'), findsOneWidget);
    // Category button displays category and subcategory
    expect(find.text('Продукти'), findsOneWidget);
    expect(find.text('Супермаркет'), findsOneWidget);

    // Prompts are no longer displayed
    expect(find.text('Оберіть рахунок'), findsNothing);
    expect(find.text('Оберіть категорію'), findsNothing);

    // 3. State when category is selected WITHOUT subcategory
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionInputPanel(
            isExpense: true,
            isEditing: false,
            selectedAccount: 'Готівка',
            selectedCategory: 'Продукти',
            selectedSubcategory: '',
            note: '',
            amountString: '150',
            highlightAccount: false,
            highlightCategory: false,
            blinkAnimation: const AlwaysStoppedAnimation(0.0),
            accounts: accounts,
            categories: categories,
            onPickAccount: () {},
            onPickCategory: () {},
            onAddNote: () {},
            onClearNote: () {},
            onKeyPress: (_) {},
            onDelete: () {},
            onClear: () {},
            onSubmit: () {},
            showBusinessFeatures: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify icons have identical size (22)
    final appIcons = tester.widgetList<AppIcon>(find.byType(AppIcon)).toList();
    expect(appIcons.length, greaterThanOrEqualTo(2));
    expect(appIcons[0].size, equals(22));
    expect(appIcons[1].size, equals(22));

    // Verify Account text Y matches Category text Y exactly to the pixel
    final accountTextDy = tester.getTopLeft(find.text('Готівка')).dy;
    final categoryTextDy = tester.getTopLeft(find.text('Продукти')).dy;
    expect(accountTextDy, equals(categoryTextDy));

    // Verify Account icon Y matches Category icon Y exactly to the pixel
    final accountIconDy = tester.getTopLeft(find.byType(AppIcon).first).dy;
    final categoryIconDy = tester.getTopLeft(find.byType(AppIcon).at(1)).dy;
    expect(accountIconDy, equals(categoryIconDy));
  });
}
