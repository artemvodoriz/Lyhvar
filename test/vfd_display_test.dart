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
      expect(VfdDisplay.formatBackground('100.00 E'), equals('~~~.~~ ~'));
      expect(VfdDisplay.formatBackground('+250.50 E'), equals('~~~~.~~ ~'));
      expect(VfdDisplay.formatBackground('50.00 \$'), equals('~~.~~ ~'));
      expect(VfdDisplay.formatBackground('0'), equals('~'));
    });

    test('formatFixedSlot formats numbers and input strings into 13-character fixed slots (X XXX XXX. XX)', () {
      // Numbers in X XXX XXX. XX format
      expect(VfdDisplay.formatFixedSlot(50.0), equals('       50. 00'));
      expect(VfdDisplay.formatFixedSlot(-250.0), equals('    - 250. 00'));
      expect(VfdDisplay.formatFixedSlot(100000.0), equals('  100 000. 00'));
      expect(VfdDisplay.formatFixedSlot(1250000.0), equals('1 250 000. 00'));
      expect(VfdDisplay.formatFixedSlot(0.0), equals('        0. 00'));
      expect(VfdDisplay.formatFixedSlot(1250.5), equals('    1 250. 50'));
      expect(VfdDisplay.formatFixedSlot(-1250.5), equals('   -1 250. 50'));

      // Empty / Keypad input
      expect(VfdDisplay.formatFixedSlot(''), equals('        0. 00'));
      expect(VfdDisplay.formatFixedSlot('5'), equals('        5. 00'));
      expect(VfdDisplay.formatFixedSlot('5.'), equals('        5.   '));
      expect(VfdDisplay.formatFixedSlot('5.5'), equals('        5. 5 '));
      expect(VfdDisplay.formatFixedSlot('5.50'), equals('        5. 50'));
      expect(VfdDisplay.formatFixedSlot('5.55'), equals('        5. 55'));

      // Strips existing currency symbols and signs cleanly
      expect(VfdDisplay.formatFixedSlot('+250.00 €'), equals('      250. 00'));
      expect(VfdDisplay.formatFixedSlot('-250.00 €'), equals('    - 250. 00'));
      expect(VfdDisplay.formatFixedSlot('100.00 \$'), equals('      100. 00'));
    });

    testWidgets('renders both background and foreground layers with 20% background opacity (legacy mode)', (WidgetTester tester) async {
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

      // Verify background opacity is strictly 20%
      expect(bgText.style?.color, equals(testColor.withOpacity(0.20)));
      expect(fgText.style?.color, equals(testColor));

      // Verify font weight is normal (Regular)
      expect(bgText.style?.fontWeight, equals(FontWeight.normal));
      expect(fgText.style?.fontWeight, equals(FontWeight.normal));
    });

    testWidgets('VfdDisplay.fixed aligns active digits pixel-perfectly over underlays without moving', (WidgetTester tester) async {
      const testColor = Color(0xFF10B981);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: VfdDisplay.fixed(
                value: 50.0,
                fontSize: 56,
                color: testColor,
              ),
            ),
          ),
        ),
      );

      // Verify all 9 digit cells render unlit underlays '~'
      final tildeFinder = find.text('~');
      expect(tildeFinder, findsNWidgets(9));

      // Verify active characters '5' and '0'
      final fiveFinder = find.text('5');
      final zeroFinder = find.text('0');
      expect(fiveFinder, findsOneWidget);
      expect(zeroFinder, findsNWidgets(3)); // 1s digit + 2 decimal digits

      // Verify that '5' has the EXACT same TopLeft position as its underlay '~'
      final fivePos = tester.getTopLeft(fiveFinder);
      final stackWithFive = find.ancestor(of: fiveFinder, matching: find.byType(Stack)).first;
      final tildeUnderFive = find.descendant(of: stackWithFive, matching: find.text('~')).first;
      final tildePos = tester.getTopLeft(tildeUnderFive);

      expect(fivePos.dx, equals(tildePos.dx));
      expect(fivePos.dy, equals(tildePos.dy));

      // Verify underlay opacity is strictly 20%
      final tildeText = tester.widget<Text>(tildeUnderFive);
      expect(tildeText.style?.color, equals(testColor.withOpacity(0.20)));

      // Verify active text color
      final fiveText = tester.widget<Text>(fiveFinder);
      expect(fiveText.style?.color, equals(testColor));
    });
  });
}
