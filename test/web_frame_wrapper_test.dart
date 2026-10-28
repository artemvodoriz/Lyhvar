import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/web_frame_wrapper.dart';

void main() {
  testWidgets('WebFrameWrapper renders child properly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WebFrameWrapper(
          child: Scaffold(
            body: Text('Lyhvar Web'),
          ),
        ),
      ),
    );

    expect(find.text('Lyhvar Web'), findsOneWidget);
  });
}

