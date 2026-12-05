import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/button_dot_grid.dart';

void main() {
  group('ButtonDotGrid Widget & Painter Tests', () {
    testWidgets('renders CustomPaint with ButtonDotGridPainter', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 56,
              child: ButtonDotGrid(
                color: Color(0xFFEF4444),
                maxAlpha: 0.28,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(ButtonDotGrid), findsOneWidget);
      final customPaintFinder = find.descendant(
        of: find.byType(ButtonDotGrid),
        matching: find.byType(CustomPaint),
      );
      expect(customPaintFinder, findsOneWidget);

      final customPaint = tester.widget<CustomPaint>(customPaintFinder);
      expect(customPaint.painter, isA<ButtonDotGridPainter>());
      final painter = customPaint.painter as ButtonDotGridPainter;
      expect(painter.color, equals(const Color(0xFFEF4444)));
      expect(painter.maxAlpha, equals(0.28));
      expect(painter.spacing, equals(ButtonDotGrid.defaultSpacing));
      expect(painter.dotRadius, equals(ButtonDotGrid.defaultDotRadius));
    });

    testWidgets('renders with default active alpha and dot radius when omitted', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 56,
              child: ButtonDotGrid(
                color: Color(0xFFEF4444),
              ),
            ),
          ),
        ),
      );

      final customPaint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(ButtonDotGrid),
          matching: find.byType(CustomPaint),
        ),
      );
      final painter = customPaint.painter as ButtonDotGridPainter;
      expect(painter.maxAlpha, equals(ButtonDotGrid.defaultActiveAlpha));
      expect(painter.dotRadius, equals(ButtonDotGrid.defaultDotRadius));
      expect(painter.spacing, equals(ButtonDotGrid.defaultSpacing));
    });

    testWidgets('returns SizedBox.shrink when maxAlpha is 0', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 56,
              child: ButtonDotGrid(
                color: Color(0xFFEF4444),
                maxAlpha: 0.0,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(ButtonDotGrid), findsOneWidget);
      final customPaintFinder = find.descendant(
        of: find.byType(ButtonDotGrid),
        matching: find.byType(CustomPaint),
      );
      expect(customPaintFinder, findsNothing);
    });

    test('ButtonDotGridPainter shouldRepaint triggers correctly on property change', () {
      const p1 = ButtonDotGridPainter(color: Color(0xFFEF4444), maxAlpha: 0.28);
      const p2 = ButtonDotGridPainter(color: Color(0xFFEF4444), maxAlpha: 0.28);
      const p3 = ButtonDotGridPainter(color: Color(0xFF10B981), maxAlpha: 0.28);
      const p4 = ButtonDotGridPainter(color: Color(0xFFEF4444), maxAlpha: 0.12);

      expect(p1.shouldRepaint(p2), isFalse);
      expect(p1.shouldRepaint(p3), isTrue);
      expect(p1.shouldRepaint(p4), isTrue);
    });
  });
}
