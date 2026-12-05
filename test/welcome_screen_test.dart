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

  @override
  Future<bool> createDefaultDirectory() async {
    didCreateDefault = true;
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

    expect(repo.didCreateDefault, isTrue);
    expect(completed, isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('lyhvar_onboarding_completed'), isTrue);
  });
}

