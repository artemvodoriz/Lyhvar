import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/transfer_vfd_display.dart';

void main() {
  testWidgets('TransferVfdDisplay renders dual rows with dynamic moving arrows and subline', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: TransferVfdDisplay(
              fromAmountString: '125.50',
              toAmountString: '500.00',
              activeRow: 0,
              fromAccount: 'EUR Cash',
              toAccount: 'PLN Account',
            ),
          ),
        ),
      ),
    );

    // Verify subline renders account names
    expect(find.text('EUR Cash'), findsOneWidget);
    expect(find.text('PLN Account'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);

    // Verify directional signs '-' (source) and '+' (destination) are present in DSEG14 cells
    expect(find.text('-'), findsOneWidget);
    expect(find.text('+'), findsOneWidget);
  });
}
