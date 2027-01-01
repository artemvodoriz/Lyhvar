import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/database/app_database.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/services/category_refactor_engine.dart';
import 'package:lyhvar/services/sqlite_budget_repository.dart';

void main() {
  group('Category Separation Tests (Income vs Expense Parity)', () {
    late Directory tempDir;
    late AppDatabase db;
    late SqliteBudgetRepository repository;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cat_sep_test_');
      db = AppDatabase(NativeDatabase.memory());
      repository = SqliteBudgetRepository(db: db);
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CategoryModel equality and unique id distinguish income, expense, and transfer', () {
      final expenseCat = CategoryModel(
        name: 'Звірка',
        icon: 'scale',
        color: '#EF4444',
        isIncome: false,
      );
      final incomeCat = CategoryModel(
        name: 'Звірка',
        icon: 'scale',
        color: '#10B981',
        isIncome: true,
      );
      final transferCat = CategoryModel(
        name: 'Звірка',
        icon: 'arrows_left_right',
        color: '#3B82F6',
        isTransfer: true,
      );

      expect(expenseCat.id, equals('expense_Звірка'));
      expect(incomeCat.id, equals('income_Звірка'));
      expect(transferCat.id, equals('transfer_Звірка'));

      expect(expenseCat == incomeCat, isFalse);
      expect(expenseCat == transferCat, isFalse);
      expect(incomeCat == transferCat, isFalse);

      final duplicateExpense = CategoryModel(
        name: 'Звірка',
        isIncome: false,
      );
      expect(expenseCat == duplicateExpense, isTrue);
    });

    test('registerCategory preserves and separates identical category names in Expense and Income', () async {
      // 1. Create expense category 'Звірка'
      await repository.registerCategory(
        category: 'Звірка',
        icon: 'scale',
        color: '#EF4444',
        isIncome: false,
      );

      var cats = await repository.loadCategories();
      expect(cats.length, 1);
      expect(cats.first.name, 'Звірка');
      expect(cats.first.isIncome, isFalse);

      // 2. Create income category 'Звірка' with identical name
      await repository.registerCategory(
        category: 'Звірка',
        icon: 'scale',
        color: '#10B981',
        isIncome: true,
      );

      cats = await repository.loadCategories();
      expect(cats.length, 2);

      final expenses = cats.where((c) => !c.isIncome && !c.isTransfer).toList();
      final incomes = cats.where((c) => c.isIncome && !c.isTransfer).toList();

      expect(expenses.length, 1);
      expect(expenses.first.name, 'Звірка');
      expect(expenses.first.isIncome, isFalse);
      expect(expenses.first.color, '#EF4444');

      expect(incomes.length, 1);
      expect(incomes.first.name, 'Звірка');
      expect(incomes.first.isIncome, isTrue);
      expect(incomes.first.color, '#10B981');

      // 3. Add subcategory to expense 'Звірка' without affecting income 'Звірка'
      await repository.registerCategory(
        category: 'Звірка',
        subcategory: 'Коригування',
        isIncome: false,
      );

      cats = await repository.loadCategories();
      final updatedExpenses = cats.where((c) => !c.isIncome && !c.isTransfer).toList();
      final updatedIncomes = cats.where((c) => c.isIncome && !c.isTransfer).toList();

      expect(updatedExpenses.first.subcategories, contains('Коригування'));
      expect(updatedIncomes.first.subcategories, isEmpty);

      // 4. Delete expense 'Звірка' leaving income 'Звірка' intact
      await repository.deleteCategory(
        category: 'Звірка',
        isIncome: false,
      );

      cats = await repository.loadCategories();
      expect(cats.length, 1);
      expect(cats.first.name, 'Звірка');
      expect(cats.first.isIncome, isTrue);
    });

    test('CategoryRefactorEngine renames only the category matching isIncome type', () async {
      final catFile = File('${tempDir.path}/categories.json');
      await catFile.writeAsString('''[
  {
    "name": "Звірка",
    "color": "#EF4444",
    "isIncome": false,
    "subcategories": []
  },
  {
    "name": "Звірка",
    "color": "#10B981",
    "isIncome": true,
    "subcategories": []
  }
]''');

      final monthFile = File('${tempDir.path}/2026-10.md');
      await monthFile.writeAsString('''# Жовтень 2026

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта | Бізнес | ID |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Звірка |  | Витрата | DB Euro | -50.00 | EUR | - | tx1 |
| 2026-10-02 | Звірка |  | Прибуток | DB Euro | 100.00 | EUR | - | tx2 |
''');

      await CategoryRefactorEngine.renameCategory(
        directory: tempDir,
        oldCategory: 'Звірка',
        newCategory: 'Звірка витратна',
        isIncome: false,
      );

      final monthContent = await monthFile.readAsString();
      expect(monthContent, contains('| Звірка витратна |  | Витрата | DB Euro | -50.00 |'));
      expect(monthContent, contains('| Звірка |  | Прибуток | DB Euro | 100.00 |'));

      final updatedCatsRaw = await catFile.readAsString();
      expect(updatedCatsRaw, contains('"Звірка витратна"'));
      expect(updatedCatsRaw, contains('"Звірка"'));
    });
  });
}
