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

      // Verify background opacity is strictly 10%
      expect(bgText.style?.color, equals(testColor.withValues(alpha: 0.10)));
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

      // Verify underlay opacity is strictly 10%
      final tildeText = tester.widget<Text>(tildeUnderFive);
      expect(tildeText.style?.color, equals(testColor.withValues(alpha: 0.10)));

      // Verify active text color
      final fiveText = tester.widget<Text>(fiveFinder);
      expect(fiveText.style?.color, equals(testColor));
    });

    testWidgets('RollingVfdDisplay animates analog countdown roll-down when value cleared', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RollingVfdDisplay(
              value: 556.38,
              fontSize: 72,
              color: Colors.green,
            ),
          ),
        ),
      );
      await tester.pump();

      // Check initial active numbers
      expect(find.text('5'), findsNWidgets(2));
      expect(find.text('6'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);

      // Now switch to empty value
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RollingVfdDisplay(
              value: '',
              fontSize: 72,
              color: Colors.red,
            ),
          ),
        ),
      );
      // Advance by one tick (50ms at 44ms step): 5->4, 6->5, 3->2, 8->7
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('4'), findsNWidgets(2));
      expect(find.text('5'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);

      // Advance by 500ms: full roll-down completes and all numbers vanish
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('4'), findsNothing);
      expect(find.text('5'), findsNothing);
      expect(find.text('6'), findsNothing);
      expect(find.text('7'), findsNothing);
      expect(find.text('8'), findsNothing);

      // Now switch back to 556.38 (like returning from record to home screen)
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RollingVfdDisplay(
              value: 556.38,
              fontSize: 72,
              color: Colors.green,
            ),
          ),
        ),
      );

      // On next tick (50ms), slots should have stepped up to 1 (0 -> 1)
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('1'), findsWidgets);

      // Halfway (160ms), digits are rolling towards target
      await tester.pump(const Duration(milliseconds: 160));

      // After 400ms, full roll-up completes to 556.38
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('5'), findsNWidgets(2));
      expect(find.text('6'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
    });

    test('createPhosphorGlow generates multi-layer phosphor bloom shadows', () {
      const color = Color(0xFF10B981);
      const fontSize = 72.0;
      final shadows = VfdDisplay.createPhosphorGlow(color, fontSize);

      expect(shadows.length, equals(3));
      expect(shadows[0].blurRadius, closeTo(fontSize * 0.03, 0.001));
      expect(shadows[1].blurRadius, closeTo(fontSize * 0.16, 0.001));
      expect(shadows[2].blurRadius, closeTo(fontSize * 0.52, 0.001));
    });

    test('createSublineGlow generates phosphor shadows for labels and icons', () {
      const color = Color(0xFF10B981);
      final shadows = VfdDisplay.createSublineGlow(color);

      expect(shadows.length, equals(3));
      expect(shadows[0].blurRadius, equals(1.0));
      expect(shadows[1].blurRadius, equals(2.5));
      expect(shadows[2].blurRadius, equals(5.0));
    });

    test('createButtonGlow generates 3-layer phosphor bloom shadows with large envelope for buttons', () {
      const color = Color(0xFFEF4444);
      final shadows = VfdDisplay.createButtonGlow(color, 22.0);

      expect(shadows.length, equals(3));
      expect(shadows[0].blurRadius, greaterThanOrEqualTo(1.2));
      expect(shadows[1].blurRadius, greaterThanOrEqualTo(5.0));
      expect(shadows[2].blurRadius, greaterThanOrEqualTo(16.0));
    });

    testWidgets('VfdDisplay renders foreground segments with multi-layer bloom and VfdTubeFlicker', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VfdDisplay.fixed(
              value: 123.45,
              fontSize: 72,
              color: const Color(0xFF10B981),
            ),
          ),
        ),
      );

      // Verify VfdTubeFlicker wraps active lit characters
      expect(find.byType(VfdTubeFlicker), findsWidgets);

      // Verify lit text has multi-layer bloom shadows
      final digitText = tester.widget<Text>(find.text('1'));
      expect(digitText.style?.shadows, isNotNull);
      expect(digitText.style!.shadows!.length, equals(3));
    });

    testWidgets('VfdDisplay.fixed highlights units or cents with VfdInputBlinkCell based on inputBlinkTarget', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VfdDisplay.fixed(
              value: '12',
              fontSize: 72,
              color: const Color(0xFFEF4444),
              inputBlinkTarget: VfdInputBlinkTarget.units,
            ),
          ),
        ),
      );

      final unitBlinkCells = tester.widgetList<VfdInputBlinkCell>(
        find.byWidgetPredicate((w) => w is VfdInputBlinkCell && w.active),
      );
      expect(unitBlinkCells.length, equals(2));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VfdDisplay.fixed(
              value: '12.',
              fontSize: 72,
              color: const Color(0xFFEF4444),
              inputBlinkTarget: VfdInputBlinkTarget.cents,
            ),
          ),
        ),
      );

      final centsBlinkCells = tester.widgetList<VfdInputBlinkCell>(
        find.byWidgetPredicate((w) => w is VfdInputBlinkCell && w.active),
      );
      expect(centsBlinkCells.length, equals(2));
    });
  });
}

