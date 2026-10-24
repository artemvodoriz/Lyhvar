import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/services/icon_catalog.dart';
import 'package:lyhvar/services/localization_service.dart';
import 'package:lyhvar/widgets/app_icon.dart';
import 'package:lyhvar/widgets/icon_picker_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await LocalizationService.instance.init();
    await LocalizationService.instance.setLanguage('uk');
  });

  group('IconPickerDialog Widget Tests', () {
    testWidgets('Renders centered title with no icon, no search field, and symmetrical bottom buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showIconPickerDialog(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Centered title with text only
      expect(find.text('Оберіть іконку'), findsOneWidget);
      final titleCenter = find.ancestor(
        of: find.text('Оберіть іконку'),
        matching: find.byType(Center),
      );
      expect(titleCenter, findsOneWidget);

      // No CircleAvatar or close button in title bar
      expect(find.byType(CircleAvatar), findsNothing);

      // No search field
      expect(find.byType(TextField), findsNothing);

      // Categories exist
      expect(find.text('Всі'), findsOneWidget);
      expect(find.text('Мої SVG'), findsOneWidget);
      expect(find.text('Фінанси'), findsOneWidget);

      // Bottom buttons: Скасувати and Обрати
      expect(find.text('Скасувати'), findsOneWidget);
      expect(find.text('Обрати'), findsOneWidget);

      // Check button sizes and shapes
      final cancelBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Скасувати'));
      expect((cancelBtn.style?.minimumSize?.resolve({}) ?? Size.zero), equals(const Size(110, 42)));

      final selectBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Обрати'));
      expect((selectBtn.style?.minimumSize?.resolve({}) ?? Size.zero), equals(const Size(110, 42)));
    });

    testWidgets('Icons do not show text names/labels and have size 32', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showIconPickerDialog(context, initialIconId: 'wallet'),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Icon names like 'Гаманець' should not be displayed in the tiles
      expect(find.text('Гаманець'), findsNothing);

      // AppIcons should have size 32
      final appIcons = tester.widgetList<AppIcon>(find.byType(AppIcon));
      expect(appIcons.isNotEmpty, isTrue);
      expect(appIcons.first.size, equals(32.0));
    });

    testWidgets('In "Мої SVG" category, the first item is the plus tile to add an icon', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showIconPickerDialog(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Switch to "Мої SVG" category
      await tester.tap(find.text('Мої SVG'));
      await tester.pumpAndSettle();

      // Plus icon tile must be visible
      expect(find.byIcon(TablerIcons.plus), findsOneWidget);

      // Tap the plus icon tile to open custom icon dialog
      await tester.tap(find.byIcon(TablerIcons.plus));
      await tester.pumpAndSettle();

      // Dialog "Додати свою іконку" is shown
      expect(find.text('Додати свою іконку'), findsOneWidget);

      // Centered title
      final addTitleCenter = find.ancestor(
        of: find.text('Додати свою іконку'),
        matching: find.byType(Center),
      );
      expect(addTitleCenter, findsOneWidget);

      // Only one input field (for SVG/URL) and one button "Вставити"
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Вставити'), findsOneWidget);

      // Name, tags, and category dropdowns must be absent
      expect(find.text('Назва іконки *'), findsNothing);
      expect(find.text('Теги для пошуку (через кому)'), findsNothing);
      expect(find.text('Категорія'), findsNothing);

      // Symmetrical buttons Скасувати and Зберегти
      expect(find.text('Скасувати'), findsNWidgets(2)); // outer and inner dialog
      expect(find.text('Зберегти'), findsOneWidget);

      final saveBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Зберегти'));
      expect((saveBtn.style?.minimumSize?.resolve({}) ?? Size.zero), equals(const Size(110, 42)));
    });

    testWidgets('Submitting invalid SVG code flashes error and clears field without snackbar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showIconPickerDialog(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Switch to "Мої SVG" and open add dialog
      await tester.tap(find.text('Мої SVG'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(TablerIcons.plus));
      await tester.pumpAndSettle();

      // Enter invalid text
      await tester.enterText(find.byType(TextField), 'totally invalid junk not an svg');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      // Field should be cleared on invalid input
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, isEmpty);

      // No SnackBar should be displayed
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('Valid SVG code is parsed, rendered in preview, and saves into catalog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showIconPickerDialog(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Switch to "Мої SVG" and open add dialog
      await tester.tap(find.text('Мої SVG'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(TablerIcons.plus));
      await tester.pumpAndSettle();

      const validSvg = '<svg viewBox="0 0 24 24"><path d="M12 2L2 22h20L12 2z"/></svg>';
      await tester.enterText(find.byType(TextField), validSvg);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // Text field retains text on valid input
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, isNotEmpty);

      // Save icon
      await tester.tap(find.text('Зберегти'));
      await tester.pumpAndSettle();

      // Add dialog is closed, back to icon picker in "Мої SVG"
      expect(find.text('Додати свою іконку'), findsNothing);
      expect(find.text('Оберіть іконку'), findsOneWidget);

      // Catalog should now contain the new custom icon
      expect(IconCatalog.allCustomIcons.any((i) => i.svgString.contains('M12 2L2 22h20L12 2z')), isTrue);
    });
  });
}
