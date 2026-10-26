import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/services/app_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppHaptics Service Tests', () {
    test('buttonClick executes cleanly without throwing', () async {
      // Should not throw even in headless test environments
      expect(AppHaptics.buttonClick(), completes);
    });

    test('selectionTick executes cleanly without throwing', () async {
      // Should not throw even in headless test environments
      expect(AppHaptics.selectionTick(), completes);
    });
  });
}
