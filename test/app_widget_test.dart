import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/services/budget_repository.dart';

void main() {
  testWidgets('LyhvarApp renders dashboard title', (WidgetTester tester) async {
    final repo = BudgetRepository(budgetDir: Directory('budget_data'));

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Лихвар'), findsOneWidget);
  });
}
