import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository.dart';
import 'package:lyhvar/services/category_refactor_engine.dart';
import 'package:lyhvar/services/markdown_parser.dart';

const String _sample202610Md = '''---
month: 2026-10
title: Жовтень 2026
currency_rate_usd_eur: 0.89
opening_balances:
  DB Euro: 1387.47
  Гаманець: 57.00
  DB Business: 3191.69
  PayPal: 10.44
  Vanda DB: 380.00
  Скарбничка EUR: 1750.00
  Bar USD: 0.00
  BTB USD: 9000.00
---

# Бюджет: Жовтень 2026

## Трансфери
| Дата | Опис | Звідки | Куди | Сума | Валюта | ID |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Трансфер коштів | DB Business | DB Euro | 2000.00 | EUR | tr_mvwkohiyj1ft |
| 2026-10-06 | Трансфер - повернення боргу | BTB USD | - | -1500.00 | USD | tr_mvwkohiyj2fa |
| 2026-10-18 | Трансфер коштів | DB Business | DB Euro | 2000.00 | EUR | tr_mvwkohiyj3in |

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта | Бізнес | ID |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Квартплата |  |  | DB Euro | -1019.00 | EUR | - | tx_mvwkohiyj4gx |
| 2026-10-01 | Комунальні платежі |  | Електника | DB Euro | -71.00 | EUR | - | tx_mvwkohiyj5fo |
| 2026-10-01 | Комунальні платежі |  | Опалення | DB Euro | -117.00 | EUR | - | tx_mvwkohiyj6p8 |
| 2026-10-02 | Харчові та побутові продукти |  | Кауфланд | DB Euro | -98.35 | EUR | - | tx_mvwkohiyj7sv |
| 2026-10-02 | Покупки | Ігри | Grindstone | DB Euro | -6.78 | EUR | - | tx_mvwkohiyj8av |
| 2026-10-04 | Обіди |  | Роксана. Обіди в школі | DB Euro | -50.00 | EUR | - | tx_mvwkohiyj9b1 |
| 2026-10-04 | Покупки. Amazon. |  | Навушники Ванді. Амазон | DB Euro | -24.98 | EUR | - | tx_mvwkohiyja1k |
| 2026-10-05 | Підписка |  | Google Play Pass. Річна | DB Euro | -32.99 | EUR | - | tx_mvwkohiyjbx3 |
| 2026-10-06 | Заробітна плата | ЗП | Заробітна плата | DB Business | 3945.33 | EUR | - | tx_mvwkohiyjcpk |
| 2026-10-06 | Подарунки |  | мені на ДР сумка і гаманець | DB Euro | -94.66 | EUR | - | tx_mvwkohiyjdwl |
| 2026-10-07 | Підписка | Amazon |  | DB Euro | -8.99 | EUR | - | tx_mvwkohiyjelv |
| 2026-10-07 | Покупки | Різне |  | DB Business | -29.73 | EUR | - | tx_mvwkohiyjf5j |
| 2026-10-07 | Покупки | Різне |  | DB Business | -13.34 | EUR | - | tx_mvwkohiyjg9r |
| 2026-10-07 | Покупки | Різне | Книга | DB Euro | -6.72 | EUR | - | tx_mvwkohiyjh0c |
| 2026-10-08 | Підписка |  | YouTube. Kurt | DB Euro | -0.99 | EUR | - | tx_mvwkohiyjis9 |
| 2026-10-10 | Харчові та побутові продукти |  | Kaufland | DB Euro | -121.81 | EUR | - | tx_mvwkohiyjjgi |
| 2026-10-11 | Підписка |  | Домен foxtailgame.com | DB Euro | -24.62 | EUR | - | tx_mvwkohiyjkue |
| 2026-10-11 | Покупки | Різне | Книга | DB Euro | -7.89 | EUR | - | tx_mvwkohiyjl95 |
| 2026-10-13 | Харчові та побутові продукти |  | Kaufland | DB Euro | -102.14 | EUR | - | tx_mvwkohiyjm51 |
| 2026-10-13 | Підписка |  | Adobe | DB Business | -25.99 | EUR | - | tx_mvwkohiyjni4 |
| 2026-10-15 | Сімейні | Страхування |  | DB Euro | -817.05 | EUR | - | tx_mvwkohiyjokk |
| 2026-10-15 | Харчові та побутові продукти |  | kaufland | DB Euro | -97.00 | EUR | - | tx_mvwkohiyjp57 |
| 2026-10-15 | Харчові та побутові продукти |  |  | DB Euro | -9.16 | EUR | - | tx_mvwkohiyjqx8 |
| 2026-10-15 | Різне |  |  | DB Euro | -1.00 | EUR | - | tx_mvwkohiyjrnx |
| 2026-10-17 | Харчові та побутові продукти |  |  | Гаманець | -20.00 | EUR | - | tx_mvwkohiyjsk6 |
| 2026-10-17 | Харчові та побутові продукти |  |  | DB Euro | -44.39 | EUR | - | tx_mvwkohiyjt1v |
| 2026-10-17 | Харчові та побутові продукти |  |  | DB Euro | -20.11 | EUR | - | tx_mvwkohiyjuhu |
| 2026-10-20 | Харчові та побутові продукти | Kaufland |  | DB Euro | -91.80 | EUR | - | tx_mvwkohiyjvy1 |
| 2026-10-20 | Jobcenter |  | Повернення переплати | DB Euro | -120.74 | EUR | - | tx_mvwkohiyjwcd |
| 2026-10-20 | Jobcenter |  |  | DB Euro | -232.96 | EUR | - | tx_mvwkohiyjxo9 |
| 2026-10-20 | Jobcenter |  |  | DB Euro | -110.86 | EUR | - | tx_mvwkohiyjyfz |
| 2026-10-20 | Jobcenter |  |  | DB Euro | -232.96 | EUR | - | tx_mvwkohiyjzoz |
| 2026-10-20 | Заробітна плата | Patreon |  | DB Business | 339.50 | EUR | - | tx_mvwkohiyk0so |
| 2026-10-21 | Подарунки |  |  | Гаманець | -7.50 | EUR | - | tx_mvwkohiyk1wk |
| 2026-10-21 | Харчові та побутові продукти | Rossmann | різні смаколики і подарунок для Міші | DB Euro | -31.09 | EUR | - | tx_mvwkohiyk20v |
| 2026-10-21 | Обіди |  |  | DB Euro | -21.70 | EUR | - | tx_mvwkohiyk3rk |
| 2026-10-27 | Виплата за Макбук | Макбук |  | DB Business | -126.06 | EUR | 100% | tx_mvwkohiyk4kw |

## Податкові нарахування
| Назва | Одиниця | Кількість | Ставка | Сума | Валюта | ID |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Home-Office | дні | 22 | 6.00 | -132.00 | EUR | nm_mvwkohiyk5zt |

## Підсумки місяця
- **Доходи EUR:** 4284.83 €
- **Витрати EUR:** -3841.36 €
- **Чистий результат EUR:** 443.47 €
''';

void main() {
  group('MarkdownParser Tests', () {
    test('Correctly parses existing 2026-10.md file', () async {
      final tempDir = await Directory.systemTemp.createTemp('md_parser_test_');
      final file = File('${tempDir.path}/2026-10.md');
      await file.writeAsString(_sample202610Md);
      expect(await file.exists(), isTrue);

      final budget = await MarkdownParser.loadFile(file);
      expect(budget.monthId, equals('2026-10'));
      expect(budget.title, contains('Жовтень 2026'));
      expect(budget.exchangeRateUsdEur, equals(0.89));
      expect(budget.openingBalances['DB Euro'], equals(1387.47));
      expect(budget.openingBalances['Гаманець'], equals(57.00));
      expect(budget.openingBalances['BTB USD'], equals(9000.00));
      expect(budget.closingBalances['BTB USD'], equals(7500.00));
      expect(budget.transfers.length, equals(3));
      expect(budget.transactions.length, equals(37));

      // Check incomes and expenses calculation
      expect(budget.totalIncomeEur, closeTo(4284.83, 0.01));
      expect(budget.totalExpenseEur, closeTo(-3841.36, 0.01));
      expect(budget.netResultEur, closeTo(443.47, 0.01));

      await tempDir.delete(recursive: true);
    });

    test('Category refactoring updates matching transactions', () async {
      final tempDir = await Directory.systemTemp.createTemp('refactor_test_');

      final sampleMd = '''---
month: 2026-10
title: Жовтень 2026
---

# Бюджет: Жовтень 2026

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | ТестКат |  | Магазин | DB Euro | -50.00 | EUR |
| 2026-10-02 | Інша |  |  | DB Euro | -20.00 | EUR |
''';

      final testFile = File('${tempDir.path}/2026-10.md');
      await testFile.writeAsString(sampleMd);

      final result = await CategoryRefactorEngine.renameCategory(
        directory: tempDir,
        oldCategory: 'ТестКат',
        newCategory: 'ОновленаКат',
      );

      expect(result.totalFilesUpdated, equals(1));
      expect(result.totalRecordsUpdated, equals(1));

      final updatedContent = await testFile.readAsString();
      expect(updatedContent, contains('| ОновленаКат |'));
      expect(updatedContent, isNot(contains('| ТестКат |')));
      expect(updatedContent, contains('| Інша |'));

      await tempDir.delete(recursive: true);
    });

    test('deleteCategory removes category and subcategory from repository', () async {
      final tempDir = await Directory.systemTemp.createTemp('cat_del_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      await repo.registerCategory(category: 'Food', subcategory: 'Groceries');
      await repo.registerCategory(category: 'Transport', subcategory: 'Fuel');

      var cats = await repo.loadCategories();
      expect(cats.length, equals(2));

      // Delete subcategory
      await repo.deleteCategory(category: 'Food', subcategory: 'Groceries');
      cats = await repo.loadCategories();
      final foodCat = cats.firstWhere((c) => c.name == 'Food');
      expect(foodCat.subcategories, isEmpty);

      // Delete entire category
      await repo.deleteCategory(category: 'Transport');
      cats = await repo.loadCategories();
      expect(cats.any((c) => c.name == 'Transport'), isFalse);

      await tempDir.delete(recursive: true);
    });

    test('reorderCategories preserves custom user ordering', () async {
      final tempDir = await Directory.systemTemp.createTemp('reorder_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      await repo.registerCategory(category: 'Cat A');
      await repo.registerCategory(category: 'Cat B');
      await repo.registerCategory(category: 'Cat C');

      var cats = await repo.loadCategories();
      expect(cats.map((c) => c.name).toList(), equals(['Cat A', 'Cat B', 'Cat C']));

      // Move Cat C to front
      final reordered = [cats[2], cats[0], cats[1]];
      await repo.reorderCategories(reordered);

      final reloaded = await repo.loadCategories();
      expect(reloaded.map((c) => c.name).toList(), equals(['Cat C', 'Cat A', 'Cat B']));

      await tempDir.delete(recursive: true);
    });

    test('renameCategory properly updates categories.json in List format', () async {
      final tempDir = await Directory.systemTemp.createTemp('cat_json_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      await repo.registerCategory(category: 'Ком', subcategory: 'платежі');
      var cats = await repo.loadCategories();
      expect(cats.first.name, equals('Ком'));

      final res = await repo.refactorCategory(
        oldCategory: 'Ком',
        newCategory: 'Комунальні платежі',
        clearSubcategories: true,
      );
      expect(res.totalFilesUpdated, greaterThanOrEqualTo(0));

      final updatedCats = await repo.loadCategories();
      expect(updatedCats.first.name, equals('Комунальні платежі'));
      expect(updatedCats.first.subcategories, isEmpty);

      await tempDir.delete(recursive: true);
    });

    test('deleteCategory with deleteFromHistory clears subcategory in .md files', () async {
      final tempDir = await Directory.systemTemp.createTemp('cat_hist_del_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      final sampleMd = '''---
month: 2026-10
---
## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Комунальні платежі | платежі | Електрика | DB Euro | -71.00 | EUR |
''';
      final mdFile = File('${tempDir.path}/2026-10.md');
      await mdFile.writeAsString(sampleMd);

      await repo.registerCategory(category: 'Комунальні платежі', subcategory: 'платежі');

      await repo.deleteCategory(
        category: 'Комунальні платежі',
        subcategory: 'платежі',
        deleteFromHistory: true,
      );

      final updatedContent = await mdFile.readAsString();
      expect(updatedContent, contains('| Комунальні платежі |  | Електрика |'));

      final cats = await repo.loadCategories();
      expect(cats.first.subcategories, isEmpty);

      await tempDir.delete(recursive: true);
    });

    test('updateTransaction modifies record and does not auto-register unknown category', () async {
      final tempDir = await Directory.systemTemp.createTemp('tx_edit_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      await repo.registerCategory(category: 'Офіційні');

      final initialTx = const TransactionItem(
        date: '2026-10-05',
        category: 'СтараКатегорія',
        note: 'Тестова примітка',
        account: 'DB Euro',
        amount: -45.0,
      );

      await repo.addTransaction(monthId: '2026-10', transaction: initialTx);

      // Verify category was not registered in categories.json
      var cats = await repo.loadCategories();
      expect(cats.length, equals(1));
      expect(cats.any((c) => c.name == 'СтараКатегорія'), isFalse);

      final updatedTx = const TransactionItem(
        date: '2026-10-05',
        category: 'РідкіснаКатегорія',
        subcategory: 'Спеціальна',
        note: 'Оновлена примітка',
        account: 'DB Euro',
        amount: -99.0,
      );

      await repo.updateTransaction(
        monthId: '2026-10',
        transactionIndex: 0,
        oldTransaction: initialTx,
        newTransaction: updatedTx,
      );

      final budget = await repo.loadMonth('2026-10');
      expect(budget, isNotNull);
      expect(budget!.transactions.length, equals(1));
      expect(budget.transactions.first.category, equals('РідкіснаКатегорія'));
      expect(budget.transactions.first.subcategory, equals('Спеціальна'));
      expect(budget.transactions.first.amount, equals(-99.0));

      // Crucial requirement: categories.json must STILL not contain РідкіснаКатегорія
      cats = await repo.loadCategories();
      expect(cats.length, equals(1));
      expect(cats.first.name, equals('Офіційні'));
      expect(cats.any((c) => c.name == 'РідкіснаКатегорія'), isFalse);

      // Test deletion
      await repo.deleteTransaction(
        monthId: '2026-10',
        transactionIndex: 0,
        transaction: updatedTx,
      );
      final budgetAfterDel = await repo.loadMonth('2026-10');
      expect(budgetAfterDel!.transactions, isEmpty);

      await tempDir.delete(recursive: true);
    });

    test('Accounts management: add, rename, reorder, delete without polluting history', () async {
      final tempDir = await Directory.systemTemp.createTemp('accounts_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      // Initially loads fallback or empty
      var accounts = await repo.loadAccounts();
      expect(accounts, isNotEmpty);

      // Add a custom account
      await repo.addAccount(const AccountModel(name: 'Revolut Metal', currency: 'EUR'));
      accounts = await repo.loadAccounts();
      expect(accounts.any((a) => a.name == 'Revolut Metal'), isTrue);

      // Save a transaction using this account
      final tx = TransactionItem(
        date: '2026-10-15',
        category: 'Покупки',
        note: 'Тестова покупка',
        account: 'Revolut Metal',
        amount: -50.0,
      );
      await repo.addTransaction(monthId: '2026-10', transaction: tx);

      // Rename account with history update
      final refactorRes = await repo.refactorAccount(
        oldAccount: 'Revolut Metal',
        newAccount: 'Revolut Premium',
        updateHistory: true,
      );
      expect(refactorRes.totalFilesUpdated, equals(1));
      // 1 opening balance entry + 1 transaction record updated
      expect(refactorRes.totalRecordsUpdated, equals(2));

      // Verify transaction now has 'Revolut Premium'
      final budget = await repo.loadMonth('2026-10');
      expect(budget!.transactions.first.account, equals('Revolut Premium'));

      // Delete account from accounts.json
      await repo.deleteAccount('Revolut Premium');
      accounts = await repo.loadAccounts();
      expect(accounts.any((a) => a.name == 'Revolut Premium'), isFalse);

      // Crucial: Past transaction still has 'Revolut Premium'
      final budgetAfterDel = await repo.loadMonth('2026-10');
      expect(budgetAfterDel!.transactions.first.account, equals('Revolut Premium'));

      await tempDir.delete(recursive: true);
    });

    test('Transfers: add, update, delete and verify closing balances with one-way transfer', () async {
      final tempDir = await Directory.systemTemp.createTemp('transfer_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      // Create a test month file with opening balance for BTB USD and DB Euro
      const mdContent = '''---
month: 2026-10
title: Жовтень 2026
currency_rate_usd_eur: 0.89
opening_balances:
  DB Euro: 1000.00
  BTB USD: 9000.00
---

# Бюджет: Жовтень 2026

## Трансфери
| Дата | Опис | Звідки | Куди | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-06 | Трансфер - повернення боргу | BTB USD | - | -1500.00 | USD |

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |

## Підсумки місяця
''';
      final file = File('${tempDir.path}/2026-10.md');
      await file.writeAsString(mdContent);

      final budget = await repo.loadMonth('2026-10');
      expect(budget, isNotNull);
      // Verify BTB USD is 9000 - 1500 = 7500, NOT 10500!
      expect(budget!.closingBalances['BTB USD'], equals(7500.00));
      // Verify transfers do NOT count as expenses
      expect(budget.totalExpenseEur, equals(0.00));
      expect(budget.totalExpenseUsd, equals(0.00));

      // Add a transfer between accounts
      final transfer = TransferItem(
        date: '2026-10-10',
        description: 'Трансфер коштів',
        fromAccount: 'BTB USD',
        toAccount: 'DB Euro',
        amount: 500.0,
        currency: 'USD',
      );
      await repo.addTransfer(monthId: '2026-10', transfer: transfer);

      final updatedBudget = await repo.loadMonth('2026-10');
      expect(updatedBudget!.transfers.length, equals(2));
      expect(updatedBudget.closingBalances['BTB USD'], equals(7000.00));
      expect(updatedBudget.closingBalances['DB Euro'], equals(1500.00));

      await tempDir.delete(recursive: true);
    });

    test('updateAccountOpeningBalance updates opening balance in .md file', () async {
      final tempDir = await Directory.systemTemp.createTemp('balance_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      final mdContent = '''---
month: 2026-10
title: Жовтень 2026
currency_rate_usd_eur: 0.89
opening_balances:
  DB Euro: 1000.00
  BTB USD: 0.00
---

# Бюджет: Жовтень 2026

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |

## Підсумки місяця
''';
      final file = File('${tempDir.path}/2026-10.md');
      await file.writeAsString(mdContent);

      await repo.updateAccountOpeningBalance(
        monthId: '2026-10',
        accountName: 'BTB USD',
        openingBalance: 5432.10,
      );

      final updatedBudget = await repo.loadMonth('2026-10');
      expect(updatedBudget, isNotNull);
      expect(updatedBudget!.openingBalances['BTB USD'], equals(5432.10));
      expect(updatedBudget.closingBalances['BTB USD'], equals(5432.10));

      final rawFileContent = await file.readAsString();
      expect(rawFileContent, contains('BTB USD: 5432.10'));

      await tempDir.delete(recursive: true);
    });

    test('Data directory configuration: getDataDirectory and setDataDirectory', () async {
      final originalConfigFile = File('config.json');
      final originalConfigContent =
          await originalConfigFile.exists() ? await originalConfigFile.readAsString() : null;
      addTearDown(() async {
        if (originalConfigContent != null) {
          await File('config.json').writeAsString(originalConfigContent);
        }
      });

      final tempDir1 = await Directory.systemTemp.createTemp('data_dir_1_');
      final tempDir2 = await Directory.systemTemp.createTemp('data_dir_2_');
      final repo = BudgetRepository(
        budgetDir: tempDir1,
        onPersistDirectory: (_) async {},
      );

      expect(await repo.getDataDirectory(), equals(tempDir1.absolute.path));

      // Put a sample md file in tempDir2
      final sampleMd = '''---
month: 2026-11
title: Листопад 2026
---
# Бюджет: Листопад 2026
''';
      await File('${tempDir2.path}/2026-11.md').writeAsString(sampleMd);
      await File('${tempDir2.path}/categories.json').writeAsString('[]');
      await File('${tempDir2.path}/accounts.json').writeAsString('[]');

      final res = await repo.setDataDirectory(tempDir2.path);
      expect(res['success'], isTrue);
      expect(res['monthsCount'], equals(1));
      expect(res['hasCategories'], isTrue);
      expect(res['hasAccounts'], isTrue);
      expect(await repo.getDataDirectory(), equals(tempDir2.absolute.path));

      final months = await repo.listAvailableMonths();
      expect(months, contains('2026-11'));

      await tempDir1.delete(recursive: true);
      await tempDir2.delete(recursive: true);
    });
  });
}

