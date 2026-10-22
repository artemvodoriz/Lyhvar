import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/vfd_display.dart';

void main() {
  group('VfdDisplay Unit & Widget Tests', () {
    test('formatForeground converts € to E', () {
      expect(VfdDisplay.formatForeground('100.00 €'), equals('100.00 E'));
      expect(VfdDisplay.formatForeground('+250.50 €'), equals('+250.50 E'));
      expect(VfdDisplay.formatForeground('50.00 \$'), equals('50.00 \$'));
    });

    test('formatBackground maps digits/symbols to ~ and preserves spaces and periods', () {
      // 100.00 E -> ~~~.~~ ~
      expect(VfdDisplay.formatBackground('100.00 E'), equals('~~~.~~ ~'));
      // +250.50 E -> ~~~~.~~ ~
      expect(VfdDisplay.formatBackground('+250.50 E'), equals('~~~~.~~ ~'));
      // 50.00 $ -> ~~.~~ ~
      expect(VfdDisplay.formatBackground('50.00 \$'), equals('~~.~~ ~'));
      // 0 -> ~
      expect(VfdDisplay.formatBackground('0'), equals('~'));
    });

    testWidgets('renders both background and foreground layers with correct styles', (WidgetTester tester) async {
      const testColor = Color(0xFF10B981);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: VfdDisplay(
                text: '+250.00 €',
                fontSize: 48,
                color: testColor,
              ),
            ),
          ),
        ),
      );

      final bgFinder = find.byKey(const ValueKey('vfd_background'));
      final fgFinder = find.byKey(const ValueKey('vfd_foreground'));

      expect(bgFinder, findsOneWidget);
      expect(fgFinder, findsOneWidget);

      final bgText = tester.widget<Text>(bgFinder);
      final fgText = tester.widget<Text>(fgFinder);

      // Verify text contents
      expect(bgText.data, equals('~~~~.~~ ~'));
      expect(fgText.data, equals('+250.00 E'));

      // Verify font families
      expect(bgText.style?.fontFamily, equals('DSEG14'));
      expect(fgText.style?.fontFamily, equals('DSEG14'));

      // Verify background opacity is exactly 10%
      expect(bgText.style?.color, equals(testColor.withOpacity(0.10)));
      expect(fgText.style?.color, equals(testColor));

      // Verify font weight is normal (Regular)
      expect(bgText.style?.fontWeight, equals(FontWeight.normal));
      expect(fgText.style?.fontWeight, equals(FontWeight.normal));
    });
  });
}
