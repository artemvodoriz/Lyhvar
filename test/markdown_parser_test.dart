import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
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

  });
}
