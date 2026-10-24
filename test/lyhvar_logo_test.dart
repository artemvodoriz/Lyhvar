import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/lyhvar_logo.dart';

void main() {
  testWidgets('LyhvarLogo renders CustomPaint with specified size', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: LyhvarLogo(size: 48),
          ),
        ),
      ),
    );

    final logoFinder = find.byType(LyhvarLogo);
    expect(logoFinder, findsOneWidget);

    final sizedBoxFinder = find.descendant(
      of: logoFinder,
      matching: find.byType(SizedBox),
    );
    expect(sizedBoxFinder, findsOneWidget);

    final sizedBox = tester.widget<SizedBox>(sizedBoxFinder);
    expect(sizedBox.width, 48.0);
    expect(sizedBox.height, 48.0);

    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('LyhvarLogo supports custom color override without errors', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: LyhvarLogo(size: 32, color: Colors.white, glow: false),
          ),
        ),
      ),
    );

    expect(find.byType(LyhvarLogo), findsOneWidget);
  });
}
