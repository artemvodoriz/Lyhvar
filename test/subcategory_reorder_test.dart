import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/screens/categories_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';

class _SubcategoryTestBudgetRepo implements IBudgetRepository {
  List<CategoryModel> categories;
  List<CategoryModel>? lastSavedCategories;

  _SubcategoryTestBudgetRepo({required this.categories});

  @override
  Future<List<CategoryModel>> loadCategories() async => List.from(categories);

  @override
  Future<void> saveCategories(List<CategoryModel> newCats) async {
    lastSavedCategories = List.from(newCats);
    categories = List.from(newCats);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    await LocalizationService.instance.init();
  });

  testWidgets('Subcategory chips display drag indicators and reorder on drag within the category', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final initialCategories = [
      CategoryModel(
        name: 'Харчування',
        icon: 'groceries',
        color: '#EF4444',
        isIncome: false,
        subcategories: ['Кафе', 'Супермаркет', 'Доставка'],
      ),
    ];

    final repo = _SubcategoryTestBudgetRepo(categories: initialCategories);
    bool notifiedChanged = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CategoriesScreen(
            repository: repo,
            onCategoriesChanged: () {
              notifiedChanged = true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify all 3 subcategory chips are present
    expect(find.text('Кафе'), findsOneWidget);
    expect(find.text('Супермаркет'), findsOneWidget);
    expect(find.text('Доставка'), findsOneWidget);

    // Subcategories have drag indicators because there are > 1 subcategories
    expect(find.byIcon(Icons.drag_indicator), findsWidgets);

    // Verify initial order: ['Кафе', 'Супермаркет', 'Доставка']
    final cafeFinder = find.byKey(const ValueKey('Харчування_sub_Кафе_drag'));
    final supermarketFinder = find.byKey(const ValueKey('Харчування_sub_Супермаркет_drag'));
    final deliveryFinder = find.byKey(const ValueKey('Харчування_sub_Доставка_drag'));

    expect(cafeFinder, findsOneWidget);
    expect(supermarketFinder, findsOneWidget);
    expect(deliveryFinder, findsOneWidget);

    final cafeTarget = find.byKey(const ValueKey('Харчування_sub_Кафе_target'));
    expect(cafeTarget, findsOneWidget);

    // Long press on "Доставка" (index 2) and drag it to "Кафе" (index 0)
    final deliveryCenter = tester.getCenter(deliveryFinder);
    final cafeCenter = tester.getCenter(cafeTarget);

    final gesture = await tester.startGesture(deliveryCenter);
    // Wait for the 150ms delay of LongPressDraggable to trigger
    await tester.pump(const Duration(milliseconds: 200));

    // Move to target
    await gesture.moveTo(cafeCenter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Release finger/mouse to drop
    await gesture.up();
    await tester.pumpAndSettle();

    // Verify saveCategories was called with reordered subcategories:
    // ['Доставка', 'Кафе', 'Супермаркет']
    expect(repo.lastSavedCategories, isNotNull);
    final updatedSubs = repo.lastSavedCategories!.first.subcategories;
    expect(updatedSubs, equals(['Доставка', 'Кафе', 'Супермаркет']));
    expect(notifiedChanged, isTrue);

    // Now drag "Супермаркет" (index 2) to "Кафе" (now index 1)
    final supermarketFinderNow = find.byKey(const ValueKey('Харчування_sub_Супермаркет_drag'));
    final cafeTargetNow = find.byKey(const ValueKey('Харчування_sub_Кафе_target'));

    final gesture2 = await tester.startGesture(tester.getCenter(supermarketFinderNow));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture2.moveTo(tester.getCenter(cafeTargetNow));
    await tester.pump();
    await gesture2.up();
    await tester.pumpAndSettle();

    expect(repo.lastSavedCategories!.first.subcategories, equals(['Доставка', 'Супермаркет', 'Кафе']));
  });

  testWidgets('Single subcategory does not have drag handles and normal tap opens edit dialog', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final initialCategories = [
      CategoryModel(
        name: 'Транспорт',
        icon: 'car',
        color: '#EF4444',
        isIncome: false,
        subcategories: ['Пальне'],
      ),
    ];

    final repo = _SubcategoryTestBudgetRepo(categories: initialCategories);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CategoriesScreen(repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify single subcategory
    expect(find.text('Пальне'), findsOneWidget);

    // Tap on 'Пальне' chip
    await tester.tap(find.text('Пальне'));
    await tester.pumpAndSettle();

    // Verify edit subcategory dialog opened
    expect(find.text('Редагувати підкатегорію'), findsOneWidget);
    expect(find.text('Пальне'), findsWidgets);

    // Close dialog
    await tester.tap(find.text('Скасувати'));
    await tester.pumpAndSettle();
  });

  testWidgets('Hovering directly in the gap between subcategory cards shifts neighbors and reorders', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final initialCategories = [
      CategoryModel(
        name: 'Харчування',
        icon: 'groceries',
        color: '#EF4444',
        isIncome: false,
        subcategories: ['Кафе', 'Супермаркет', 'Доставка'],
      ),
    ];

    final repo = _SubcategoryTestBudgetRepo(categories: initialCategories);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CategoriesScreen(repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cafeTarget = find.byKey(const ValueKey('Харчування_sub_Кафе_target'));
    final supermarketTarget = find.byKey(const ValueKey('Харчування_sub_Супермаркет_target'));
    final deliveryDrag = find.byKey(const ValueKey('Харчування_sub_Доставка_drag'));

    final cafeRect = tester.getRect(cafeTarget);
    final supermarketRect = tester.getRect(supermarketTarget);
    final gapCenter = Offset((cafeRect.right + supermarketRect.left) / 2, cafeRect.center.dy);

    final gesture = await tester.startGesture(tester.getCenter(deliveryDrag));
    await tester.pump(const Duration(milliseconds: 200));

    await gesture.moveTo(gapCenter);
    await tester.pumpAndSettle();

    final animatedContainers = tester.widgetList<AnimatedContainer>(
      find.descendant(
        of: find.byType(CategoriesScreen),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final translations = animatedContainers
        .where((c) => c.transform != null)
        .map((c) => c.transform!.getTranslation().x)
        .toList();

    expect(translations, contains(-5.0));
    expect(translations, contains(5.0));

    await gesture.up();
    await tester.pumpAndSettle();

    expect(repo.lastSavedCategories!.first.subcategories, equals(['Кафе', 'Доставка', 'Супермаркет']));
  });
}
