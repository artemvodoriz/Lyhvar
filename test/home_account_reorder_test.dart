import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/main.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/screens/home_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';

class _MockReorderRepository implements IBudgetRepository {
  List<AccountModel> accounts;

  _MockReorderRepository({required this.accounts});

  @override
  Future<List<String>> listAvailableMonths() async => ['2026-10'];

  @override
  Future<List<AccountModel>> loadAccounts() async => List.from(accounts);

  @override
  Future<void> saveAccounts(List<AccountModel> newAccounts) async {
    accounts = List.from(newAccounts);
  }

  @override
  Future<List<CategoryModel>> loadCategories() async => [];

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async => [];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: '2026-10',
      title: 'Жовтень 2026',
      openingBalances: {'Alpha': 100.0, 'Beta': 200.0, 'Gamma': 300.0},
      transfers: [],
      transactions: [],
    );
  }

  @override
  Future<double> getCreditPaidAmount(String accountName, [String? upToMonthId]) async => 0.0;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  testWidgets('Gap between account cards widens during reorder drag', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MockReorderRepository(
      accounts: const [
        AccountModel(name: 'Alpha', currency: 'EUR'),
        AccountModel(name: 'Beta', currency: 'EUR', isCash: true),
        AccountModel(name: 'Gamma', currency: 'EUR', isPaymentSystem: true),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    final alphaDrag = find.byKey(const ValueKey('account_card_drag_Alpha'));
    final betaCell = find.byKey(const ValueKey('account_card_target_Beta'));
    final gammaCell = find.byKey(const ValueKey('account_card_target_Gamma'));

    expect(alphaDrag, findsOneWidget);
    expect(betaCell, findsOneWidget);
    expect(gammaCell, findsOneWidget);

    // 1. Long press Alpha to begin drag
    final gesture = await tester.startGesture(tester.getCenter(alphaDrag));
    await tester.pump(const Duration(milliseconds: 300));

    // 2. Move towards the gap between Beta and Gamma (right half of Beta)
    final betaRect = tester.getRect(betaCell);
    final betaRightHalf = Offset(betaRect.left + betaRect.width * 0.75, betaRect.center.dy);
    await gesture.moveTo(betaRightHalf);
    await tester.pumpAndSettle();

    // In this slot (between Beta and Gamma):
    // Beta shifts left (-5px) and Gamma shifts right (+5px).
    final animatedContainers = tester.widgetList<AnimatedContainer>(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(AnimatedContainer),
      ),
    );

    // Verify translations are applied on the card containers
    final translations = animatedContainers
        .where((c) => c.transform != null)
        .map((c) => c.transform!.getTranslation().x)
        .toList();

    expect(translations, contains(-5.0), reason: 'Left card (Beta) must shift left to widen gap');
    expect(translations, contains(5.0), reason: 'Right card (Gamma) must shift right to widen gap');

    // 3. Drop into the gap between Beta and Gamma
    await gesture.up();
    await tester.pumpAndSettle();

    // Alpha was moved from 0 to between Beta (old 1) and Gamma (old 2) -> new order: Beta, Alpha, Gamma
    expect(repo.accounts[0].name, 'Beta');
    expect(repo.accounts[1].name, 'Alpha');
    expect(repo.accounts[2].name, 'Gamma');
  });

  testWidgets('Dragging to edge activates only one boundary card shift', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MockReorderRepository(
      accounts: const [
        AccountModel(name: 'Alpha', currency: 'EUR'),
        AccountModel(name: 'Beta', currency: 'EUR', isCash: true),
        AccountModel(name: 'Gamma', currency: 'EUR', isPaymentSystem: true),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    // Drag Gamma (index 2) to the left edge of Alpha (index 0)
    final gammaDrag = find.byKey(const ValueKey('account_card_drag_Gamma'));
    final alphaCell = find.byKey(const ValueKey('account_card_target_Alpha'));

    final gesture = await tester.startGesture(tester.getCenter(gammaDrag));
    await tester.pump(const Duration(milliseconds: 300));

    final alphaRect = tester.getRect(alphaCell);
    final alphaLeftHalf = Offset(alphaRect.left + alphaRect.width * 0.25, alphaRect.center.dy);
    await gesture.moveTo(alphaLeftHalf);
    await tester.pumpAndSettle();

    // At the start of the row, only Alpha shifts right (+5px) with its left edge glowing
    final animatedContainers = tester.widgetList<AnimatedContainer>(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(AnimatedContainer),
      ),
    );

    final translations = animatedContainers
        .where((c) => c.transform != null)
        .map((c) => c.transform!.getTranslation().x)
        .toList();

    expect(translations, contains(5.0), reason: 'Alpha shifts right');
    expect(translations.where((x) => x == -5.0).length, 0, reason: 'No card shifts left at left row edge');

    // Drop Gamma to become the very first card
    await gesture.up();
    await tester.pumpAndSettle();

    expect(repo.accounts[0].name, 'Gamma');
    expect(repo.accounts[1].name, 'Alpha');
    expect(repo.accounts[2].name, 'Beta');
  });

  testWidgets('Hovering directly inside the physical gap between cards activates gap reorder', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MockReorderRepository(
      accounts: const [
        AccountModel(name: 'Alpha', currency: 'EUR'),
        AccountModel(name: 'Beta', currency: 'EUR', isCash: true),
        AccountModel(name: 'Gamma', currency: 'EUR', isPaymentSystem: true),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    final alphaDrag = find.byKey(const ValueKey('account_card_drag_Alpha'));
    final betaCell = find.byKey(const ValueKey('account_card_target_Beta'));
    final gammaCell = find.byKey(const ValueKey('account_card_target_Gamma'));

    final gesture = await tester.startGesture(tester.getCenter(alphaDrag));
    await tester.pump(const Duration(milliseconds: 300));

    // Move directly to the center of the 8px physical gap between Beta and Gamma
    final betaRect = tester.getRect(betaCell);
    final gammaRect = tester.getRect(gammaCell);
    final gapCenter = Offset((betaRect.right + gammaRect.left) / 2, betaRect.center.dy);

    await gesture.moveTo(gapCenter);
    await tester.pumpAndSettle();

    final animatedContainers = tester.widgetList<AnimatedContainer>(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(AnimatedContainer),
      ),
    );

    final translations = animatedContainers
        .where((c) => c.transform != null)
        .map((c) => c.transform!.getTranslation().x)
        .toList();

    expect(translations, contains(-5.0), reason: 'Beta shifts left when hovering directly in gap');
    expect(translations, contains(5.0), reason: 'Gamma shifts right when hovering directly in gap');

    // Drop in the gap
    await gesture.up();
    await tester.pumpAndSettle();

    expect(repo.accounts[0].name, 'Beta');
    expect(repo.accounts[1].name, 'Alpha');
    expect(repo.accounts[2].name, 'Gamma');
  });

  testWidgets('Dragged account card keeps full card size feedback without collapsing', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _MockReorderRepository(
      accounts: const [
        AccountModel(name: 'Alpha', currency: 'EUR'),
        AccountModel(name: 'Beta', currency: 'EUR', isCash: true),
      ],
    );

    await tester.pumpWidget(LyhvarApp(repository: repo));
    await tester.pumpAndSettle();

    final alphaDrag = find.byKey(const ValueKey('account_card_drag_Alpha'));
    final originalSize = tester.getSize(alphaDrag);
    final gesture = await tester.startGesture(tester.getCenter(alphaDrag));
    await tester.pump(const Duration(milliseconds: 300));

    // Feedback root SizedBox should match the original full card width and height
    final feedbackRootFinder = find.descendant(
      of: find.byType(Overlay),
      matching: find.byWidgetPredicate(
        (w) => w is SizedBox && w.width == originalSize.width && w.height == 52.0,
      ),
    );
    expect(feedbackRootFinder, findsOneWidget, reason: 'Feedback keeps full card size');

    // Release gesture
    await gesture.up();
    await tester.pumpAndSettle();
  });
}

