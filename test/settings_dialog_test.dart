import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/screens/settings_dialog.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';

class MockFolderRepository implements IBudgetRepository {
  bool pickCalled = false;
  bool createDefaultCalled = false;

  @override
  Future<bool> pickDirectoryOnDevice() async {
    pickCalled = true;
    return true;
  }

  @override
  Future<bool> createDefaultDirectory() async {
    createDefaultCalled = true;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await LocalizationService.instance.init();
  });

  group('SettingsDialog / Data Folder Dialog Widget Tests', () {
    testWidgets('Renders centered title with no icon, 2 main buttons, and cancel button', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = MockFolderRepository();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SettingsDialog.show(context, repository: repo),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      // Title
      expect(find.text('Папка даних'), findsOneWidget);

      // Subtitle
      expect(find.text('Оберіть папку на пристрої або створіть чисту за замовчуванням.'), findsOneWidget);

      // Buttons
      expect(find.text('Створити дефолтну папку'), findsOneWidget);
      expect(find.text('Обрати папку на пристрої'), findsOneWidget);
      expect(find.text('Скасувати'), findsOneWidget);

      // No path text field
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Tapping "Створити дефолтну папку" triggers createDefaultDirectory', (WidgetTester tester) async {
      final repo = MockFolderRepository();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SettingsDialog.show(context, repository: repo),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Створити дефолтну папку'));
      await tester.pumpAndSettle();

      expect(repo.createDefaultCalled, isTrue);
      // Dialog should be dismissed on success
      expect(find.text('Папка даних'), findsNothing);
    });

    testWidgets('Tapping "Обрати папку на пристрої" triggers pickDirectoryOnDevice', (WidgetTester tester) async {
      final repo = MockFolderRepository();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SettingsDialog.show(context, repository: repo),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Обрати папку на пристрої'));
      await tester.pumpAndSettle();

      expect(repo.pickCalled, isTrue);
      // Dialog should be dismissed on success
      expect(find.text('Папка даних'), findsNothing);
    });
  });
}
