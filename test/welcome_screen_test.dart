import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/screens/welcome_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockWelcomeRepo implements IBudgetRepository {
  bool didCreateDefault = false;
  String? createdMainCurrency;
  bool didReconnect = false;
  Map<String, dynamic>? previousInfo;

  @override
  Future<Map<String, dynamic>?> getPreviousDatabaseInfo() async => previousInfo;

  @override
  Future<bool> reconnectPreviousDatabase() async {
    didReconnect = true;
    return true;
  }

  @override
  Future<bool> createDefaultDirectory({String? mainCurrency}) async {
    didCreateDefault = true;
    createdMainCurrency = mainCurrency;
    return true;
  }

  @override
  Future<bool> isDatabaseActive() async => false;

  @override
  Future<List<String>> listAvailableMonths() async => [];

  @override
  Future<List<AccountModel>> loadAccounts() async => [];

  @override
  Future<List<CategoryModel>> loadCategories() async => [];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('WelcomeScreen displays title and 3 core options', (tester) async {
    final repo = _MockWelcomeRepo();
    bool completed = false;

    await tester.pumpWidget(MaterialApp(
      home: WelcomeScreen(
        repository: repo,
        onCompleted: () => completed = true,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('ЛИХВАР'), findsOneWidget);
    expect(find.text('Створити новий бюджет'), findsOneWidget);
    expect(find.text('Відновити з файлу (.lyhvar)'), findsOneWidget);
    expect(find.text('Підключити синхронізацію'), findsOneWidget);
    expect(completed, isFalse);
  });

  testWidgets('Tapping "Створити новий бюджет" calls createDefaultDirectory and finishes onboarding', (tester) async {
    final repo = _MockWelcomeRepo();
    bool completed = false;

    await tester.pumpWidget(MaterialApp(
      home: WelcomeScreen(
        repository: repo,
        onCompleted: () => completed = true,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Створити новий бюджет'));
    await tester.pumpAndSettle();

    // Mandatory currency picker appears with confirm disabled until selection.
    expect(find.text('Оберіть головну валюту'), findsOneWidget);
    final createBtn = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Створити нову'),
    );
    expect(createBtn.onPressed, isNull);

    await tester.tap(find.textContaining('UAH'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Створити нову'));
    await tester.pumpAndSettle();

    expect(repo.didCreateDefault, isTrue);
    expect(repo.createdMainCurrency, equals('UAH'));
    expect(completed, isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('lyhvar_onboarding_completed'), isTrue);
  });

  testWidgets('WelcomeScreen shows reconnect option when previous database exists', (tester) async {
    final repo = _MockWelcomeRepo()
      ..previousInfo = {
        'source': 'active_disconnected',
        'accountsCount': 3,
        'monthsCount': 5,
        'modifiedAt': '2026-12-20T12:00:00.000',
      };
    bool completed = false;

    await tester.pumpWidget(MaterialApp(
      home: WelcomeScreen(
        repository: repo,
        onCompleted: () => completed = true,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Повернутися до попередньої бази'), findsOneWidget);
    await tester.tap(find.text('Повернутися до попередньої бази'));
    await tester.pumpAndSettle();

    expect(repo.didReconnect, isTrue);
    expect(completed, isTrue);
  });
}

