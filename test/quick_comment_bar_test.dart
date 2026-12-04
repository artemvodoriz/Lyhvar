import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/widgets/quick_comment_bar.dart';
import 'package:lyhvar/widgets/transaction_input_panel.dart';
import 'package:lyhvar/widgets/transfer_input_panel.dart';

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

  group('QuickCommentBar standalone tests', () {
    testWidgets('Empty state shows circular floating button with purple outline icon', (tester) async {
      bool addTapped = false;
      bool clearTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: QuickCommentBar(
                note: '',
                maxWidth: 360,
                onAddNote: () => addTapped = true,
                onClearNote: () => clearTapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify outline icon is displayed
      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.byType(TextField), findsNothing);

      // Verify button size is 44x44
      final animContainer = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
      expect(animContainer.constraints?.maxWidth ?? 44.0, equals(44.0));

      // Tap the circular button to expand
      await tester.tap(find.byIcon(Icons.chat_bubble_outline));
      await tester.pumpAndSettle();

      expect(addTapped, isTrue);
      expect(clearTapped, isFalse);
      // Now TextField is present and focused
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('Submitting text via Enter turns icon filled and keeps capsule visible', (tester) async {
      String currentNote = '';

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 360,
                  child: QuickCommentBar(
                    note: currentNote,
                    maxWidth: 360,
                    onNoteChanged: (val) => setState(() => currentNote = val),
                    onClearNote: () => setState(() => currentNote = ''),
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // 1. Initially circular button
      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);

      // 2. Tap to expand
      await tester.tap(find.byIcon(Icons.chat_bubble_outline));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);

      // 3. Enter text and submit with Enter
      await tester.enterText(find.byType(TextField), 'Покупки до свята');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // 4. In confirmed state: filled purple icon, text visible, capsule stays
      expect(find.text('Покупки до свята'), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      // 5. Tap close button: clears note and collapses back to circular button
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('Покупки до свята'), findsNothing);
      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble), findsNothing);
    });

    testWidgets('Dismissing keyboard with empty text collapses back to circular icon', (tester) async {
      String currentNote = '';

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 360,
                  child: QuickCommentBar(
                    note: currentNote,
                    maxWidth: 360,
                    onNoteChanged: (val) => setState(() => currentNote = val),
                    onClearNote: () => setState(() => currentNote = ''),
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // Tap to expand
      await tester.tap(find.byIcon(Icons.chat_bubble_outline));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);

      // Simulate soft keyboard opening
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      // Simulate Android Back dismissing keyboard (viewInsets drops to zero)
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();

      // Should collapse back to circular outline icon
      expect(find.byType(TextField), findsNothing);
      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    });

    testWidgets('Dismissing keyboard with entered text commits note into capsule', (tester) async {
      String currentNote = '';

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 360,
                  child: QuickCommentBar(
                    note: currentNote,
                    maxWidth: 360,
                    onNoteChanged: (val) => setState(() => currentNote = val),
                    onClearNote: () => setState(() => currentNote = ''),
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // Tap to expand
      await tester.tap(find.byIcon(Icons.chat_bubble_outline));
      await tester.pumpAndSettle();

      // Type some text
      await tester.enterText(find.byType(TextField), 'Коментар до витрати');
      await tester.pump();

      // Simulate soft keyboard opening
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      // Simulate Android Back dismissing keyboard
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();

      // Should submit text and show confirmed capsule with text
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Коментар до витрати'), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble), findsOneWidget);
    });
  });

  group('Panels layout tests with QuickCommentBar', () {
    testWidgets('TransactionInputPanel has 2 bottom indicator buttons and QuickCommentBar above them', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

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
              amountString: '250',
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

      // QuickCommentBar is present with outline icon
      expect(find.byType(QuickCommentBar), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);

      // Verify 2 bottom buttons are present: Account ('Готівка') and Category ('Продукти')
      expect(find.text('Готівка'), findsOneWidget);
      expect(find.text('Продукти'), findsOneWidget);

      final accBox = tester.getRect(find.text('Готівка'));
      final catBox = tester.getRect(find.text('Продукти'));
      final commentIconBox = tester.getRect(find.byIcon(Icons.chat_bubble_outline));

      // QuickCommentBar is above the bottom indicator buttons
      expect(commentIconBox.bottom, lessThan(accBox.top));
      expect(commentIconBox.bottom, lessThan(catBox.top));
    });

    testWidgets('TransferInputPanel has 3 bottom indicator buttons and QuickCommentBar above them', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransferInputPanel(
              fromAccount: 'Готівка',
              toAccount: 'DB Euro',
              fromAmountString: '100',
              toAmountString: '100',
              selectedType: 'Трансфер коштів',
              note: 'Поповнення картки',
              accounts: accounts,
              blinkAnimation: const AlwaysStoppedAnimation(0.0),
              onPickFromAccount: () {},
              onPickToAccount: () {},
              onPickType: () {},
              onAddNote: () {},
              onClearNote: () {},
              onKeyPress: (_) {},
              onDelete: () {},
              onClear: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // QuickCommentBar is present with filled note preview
      expect(find.byType(QuickCommentBar), findsOneWidget);
      expect(find.text('Поповнення картки'), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble), findsOneWidget);

      // Verify 3 bottom buttons: From Account, Transfer Type, To Account
      expect(find.text('Готівка'), findsOneWidget);
      expect(find.text('Трансфер коштів'), findsOneWidget);
      expect(find.text('DB Euro'), findsOneWidget);

      final fromBox = tester.getRect(find.text('Готівка'));
      final noteBox = tester.getRect(find.text('Поповнення картки'));

      // QuickCommentBar is positioned above the buttons
      expect(noteBox.bottom, lessThan(fromBox.top));
    });
  });
}
