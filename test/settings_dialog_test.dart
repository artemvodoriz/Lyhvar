import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/screens/settings_dialog.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';

class MockFolderRepository implements IBudgetRepository {
  bool isDbActive = true;
  bool createDefaultCalled = false;
  String? createdMainCurrency;
  bool exportEncryptedCalled = false;
  bool disconnectCalled = false;
  String? safetyBackupPath;

  @override
  String? get lastSafetyBackupPath => safetyBackupPath;

  @override
  Future<List<Map<String, dynamic>>> listLocalBackups() async => const [];

  @override
  Future<bool> disconnectDatabase() async {
    disconnectCalled = true;
    return true;
  }

  @override
  Future<bool> isDatabaseActive() async => isDbActive;

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-11'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'Main Card', currency: 'EUR'),
      ];

  @override
  Future<List<CategoryModel>> loadCategories() async => [];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<bool> createDefaultDirectory({String? mainCurrency}) async {
    createDefaultCalled = true;
    createdMainCurrency = mainCurrency;
    isDbActive = true;
    return true;
  }

  @override
  Future<Map<String, dynamic>> exportEncryptedBackup({
    required String password,
    String? targetDirectoryPath,
  }) async {
    exportEncryptedCalled = true;
    return {'success': true, 'fileName': 'backup.lyhvar'};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await LocalizationService.instance.init();
  });

  group('SettingsDialog / Database Management Dialog Widget Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });
    testWidgets('Renders unified title, status badge, encrypted backup, and sync sections', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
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
      expect(find.text('База даних'), findsOneWidget);

      // Active status & counts
      expect(find.text('База даних активна'), findsOneWidget);
      expect(find.text('Рахунків: 1 | Періодів: 1'), findsOneWidget);

      // Unified Encrypted Backup section
      expect(find.text('РЕЗЕРВНА КОПІЯ (AES-256-GCM)'), findsOneWidget);
      expect(find.text('Створити копію'), findsOneWidget);
      expect(find.text('Відновити з копії'), findsOneWidget);

      // Cloud Sync Section
      expect(find.text('ХМАРНА СИНХРОНІЗАЦІЯ'), findsOneWidget);
      expect(find.text('Налаштування синхронізації'), findsOneWidget);

      // Reset Section
      expect(find.text('СКИДАННЯ'), findsOneWidget);
      expect(find.text('Очистити та створити нову базу'), findsOneWidget);

      // Verify old Markdown & raw SQLite sections are removed
      expect(find.text('МАРКДАУН'), findsNothing);
      expect(find.text('дані з MD'), findsNothing);
      expect(find.text('дані в MD'), findsNothing);
      expect(find.text('базу SQLite'), findsNothing);
    });

    testWidgets('Exporting encrypted backup prompts for password and succeeds', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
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

      // Tap "Створити копію"
      await tester.tap(find.text('Створити копію'));
      await tester.pumpAndSettle();

      // Modal prompt
      expect(find.text('Створити резервну копію'), findsOneWidget);
      expect(find.text('Пароль шифрування'), findsOneWidget);

      // Enter password
      await tester.enterText(find.byType(TextField), 'TestMasterPass123!');
      await tester.tap(find.text('Експортувати'));
      await tester.pumpAndSettle();

      expect(repo.exportEncryptedCalled, isTrue);
      expect(find.textContaining('backup.lyhvar'), findsOneWidget);
    });

    testWidgets('Resetting database prompts for confirmation and executes cleanly', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = MockFolderRepository();
      repo.safetyBackupPath = '/tmp/lyhvar_safety.sqlite';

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

      // Tap reset
      await tester.tap(find.text('Очистити та створити нову базу'));
      await tester.pumpAndSettle();

      // Confirm dialog appears
      expect(find.text('Створити нову базу?'), findsOneWidget);
      await tester.tap(find.text('Створити нову'));
      await tester.pumpAndSettle();

      // Mandatory main currency picker appears with confirm disabled initially
      expect(find.text('Оберіть головну валюту'), findsOneWidget);
      final confirmBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Створити нову'),
      );
      expect(confirmBtn.onPressed, isNull);

      await tester.tap(find.textContaining('USD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Створити нову'));
      await tester.pumpAndSettle();

      expect(repo.createDefaultCalled, isTrue);
      expect(repo.createdMainCurrency, equals('USD'));
      expect(find.textContaining('Створено нову чисту базу даних!'), findsOneWidget);
    });

    testWidgets('Disconnecting database asks confirmation and invokes onDisconnected without deleting data', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = MockFolderRepository();
      bool callbackInvoked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SettingsDialog.show(
                  context,
                  repository: repo,
                  onDisconnected: () => callbackInvoked = true,
                ),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Відключити базу (на стартовий екран)'));
      await tester.pumpAndSettle();

      expect(find.text('Відключити поточну базу?'), findsOneWidget);
      await tester.tap(find.text('Відключити'));
      await tester.pumpAndSettle();

      expect(repo.disconnectCalled, isTrue);
      expect(repo.createDefaultCalled, isFalse);
      expect(callbackInvoked, isTrue);
    });
  });
}
