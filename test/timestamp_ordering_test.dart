import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository.dart';
import 'package:lyhvar/services/markdown_parser.dart';

void main() {
  group('Timestamp & Record Sequence Tests', () {
    test('TransactionItem and TransferItem displayDate extracts only YYYY-MM-DD', () {
      const txWithTime = TransactionItem(
        date: '2026-10-24 13:45:20',
        category: 'Покупки',
        account: 'DB Euro',
        amount: -25.50,
      );
      expect(txWithTime.displayDate, equals('2026-10-24'));
      expect(txWithTime.date, equals('2026-10-24 13:45:20'));

      const txWithoutTime = TransactionItem(
        date: '2026-10-01',
        category: 'Квартплата',
        account: 'DB Euro',
        amount: -1000.00,
      );
      expect(txWithoutTime.displayDate, equals('2026-10-01'));
      expect(txWithoutTime.date, equals('2026-10-01'));

      const trWithTime = TransferItem(
        date: '2026-10-24 14:10:05',
        description: 'Трансфер',
        fromAccount: 'DB Business',
        toAccount: 'DB Euro',
        amount: 500.0,
      );
      expect(trWithTime.displayDate, equals('2026-10-24'));
      expect(trWithTime.date, equals('2026-10-24 14:10:05'));

      const trWithoutTime = TransferItem(
        date: '2026-10-02',
        description: 'Трансфер',
        fromAccount: 'DB Business',
        toAccount: 'DB Euro',
        amount: 200.0,
      );
      expect(trWithoutTime.displayDate, equals('2026-10-02'));
    });

    test('MarkdownParser round-trip preserves timestamps and legacy dates', () {
      const content = '''---
month: 2026-10
title: Жовтень 2026
currency_rate_usd_eur: 0.89
opening_balances:
  DB Euro: 1000.00
---

# Бюджет: Жовтень 2026

## Трансфери
| Дата | Опис | Звідки | Куди | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Трансфер 1 | DB Business | DB Euro | 100.00 | EUR |
| 2026-10-24 12:30:00 | Трансфер 2 | DB Business | DB Euro | 200.00 | EUR |

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Продукти |  |  | DB Euro | -20.00 | EUR |
| 2026-10-01 | Кава |  |  | DB Euro | -3.50 | EUR |
| 2026-10-24 09:15:00 | Сніданок |  |  | DB Euro | -15.00 | EUR |
| 2026-10-24 14:45:10 | Обід |  |  | DB Euro | -25.00 | EUR |
''';

      final budget = MarkdownParser.parseContent(monthId: '2026-10', content: content);
      expect(budget.transactions.length, equals(4));
      expect(budget.transactions[0].date, equals('2026-10-01'));
      expect(budget.transactions[1].date, equals('2026-10-01'));
      expect(budget.transactions[2].date, equals('2026-10-24 09:15:00'));
      expect(budget.transactions[3].date, equals('2026-10-24 14:45:10'));

      expect(budget.transfers.length, equals(2));
      expect(budget.transfers[0].date, equals('2026-10-01'));
      expect(budget.transfers[1].date, equals('2026-10-24 12:30:00'));

      final serialized = MarkdownParser.serialize(budget);
      expect(serialized, contains('| 2026-10-24 09:15:00 | Сніданок |'));
      expect(serialized, contains('| 2026-10-24 14:45:10 | Обід |'));
      expect(serialized, contains('| 2026-10-01 | Продукти |'));
    });

    test('BudgetRepository preserves order of legacy records and sorts timestamps', () async {
      final tempDir = await Directory.systemTemp.createTemp('budget_sort_test_');
      final repo = BudgetRepository(budgetDir: tempDir);

      const initialMd = '''---
month: 2026-10
title: Жовтень 2026
---

# Бюджет: Жовтень 2026

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Запис А |  |  | DB Euro | -10.00 | EUR |
| 2026-10-01 | Запис Б |  |  | DB Euro | -20.00 | EUR |
| 2026-10-01 | Запис В |  |  | DB Euro | -30.00 | EUR |
''';

      final file = File('${tempDir.path}/2026-10.md');
      await file.writeAsString(initialMd);

      // Add a record with timestamp on 2026-10-01
      await repo.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          date: '2026-10-01 15:30:00',
          category: 'Запис Г (Новий з часом)',
          account: 'DB Euro',
          amount: -40.0,
        ),
      );

      // Add another record on 2026-10-01 with earlier timestamp
      await repo.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          date: '2026-10-01 10:00:00',
          category: 'Запис Д (Раніший час)',
          account: 'DB Euro',
          amount: -5.0,
        ),
      );

      final loaded = await repo.loadMonth('2026-10');
      expect(loaded, isNotNull);
      final txCategories = loaded!.transactions.map((t) => t.category).toList();

      // Legacy records without time maintain their sequence (A -> B -> C),
      // followed by timestamped records sorted by time (10:00:00 -> 15:30:00).
      expect(txCategories, equals([
        'Запис А',
        'Запис Б',
        'Запис В',
        'Запис Д (Раніший час)',
        'Запис Г (Новий з часом)',
      ]));

      await tempDir.delete(recursive: true);
    });
  });
}
