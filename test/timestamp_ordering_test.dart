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

    test('BudgetRepository appends new transactions to end of list without sorting', () async {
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

      // Add a record on 2026-10-01
      await repo.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          date: '2026-10-01',
          category: 'Запис Г (Новий перший)',
          account: 'DB Euro',
          amount: -40.0,
        ),
      );

      // Add another record on 2026-10-01
      await repo.addTransaction(
        monthId: '2026-10',
        transaction: const TransactionItem(
          date: '2026-10-01',
          category: 'Запис Д (Новий другий)',
          account: 'DB Euro',
          amount: -5.0,
        ),
      );

      final loaded = await repo.loadMonth('2026-10');
      expect(loaded, isNotNull);
      final txCategories = loaded!.transactions.map((t) => t.category).toList();

      // Records strictly preserve their sequential position in the file as appended:
      expect(txCategories, equals([
        'Запис А',
        'Запис Б',
        'Запис В',
        'Запис Г (Новий перший)',
        'Запис Д (Новий другий)',
      ]));

      // Verify physical markdown file has them strictly at the end
      final rawSaved = await file.readAsString();
      final posA = rawSaved.indexOf('Запис А');
      final posB = rawSaved.indexOf('Запис Б');
      final posV = rawSaved.indexOf('Запис В');
      final posG = rawSaved.indexOf('Запис Г');
      final posD = rawSaved.indexOf('Запис Д');
      expect(posA < posB, isTrue);
      expect(posB < posV, isTrue);
      expect(posV < posG, isTrue);
      expect(posG < posD, isTrue);

      await tempDir.delete(recursive: true);
    });

    test('Feed ordering displays same-day items in reverse file order (bottom-to-top)', () {
      final budget = MonthlyBudget(
        monthId: '2026-10',
        title: 'Жовтень 2026',
        openingBalances: {},
        transfers: const [
          TransferItem(
            date: '2026-10-02',
            description: 'Трансфер 1',
            fromAccount: 'DB Business',
            toAccount: 'DB Euro',
            amount: 100.0,
          ),
        ],
        transactions: const [
          TransactionItem(
            date: '2026-10-01',
            category: 'Продукти (ранній рядок)',
            account: 'DB Euro',
            amount: -10.0,
          ),
          TransactionItem(
            date: '2026-10-01',
            category: 'Кава (пізніший рядок)',
            account: 'DB Euro',
            amount: -3.0,
          ),
          TransactionItem(
            date: '2026-10-02',
            category: 'Обіди (2 жовтня)',
            account: 'DB Euro',
            amount: -15.0,
          ),
        ],
      );

      // Simulate _buildFeedItems logic
      final items = <dynamic>[];
      for (int i = budget.transactions.length - 1; i >= 0; i--) {
        items.add(budget.transactions[i]);
      }
      for (int i = budget.transfers.length - 1; i >= 0; i--) {
        items.add(budget.transfers[i]);
      }

      final indexed = items.asMap().entries.toList();
      indexed.sort((a, b) {
        final dateA = (a.value.date as String).substring(0, 10);
        final dateB = (b.value.date as String).substring(0, 10);
        final cmp = dateB.compareTo(dateA);
        if (cmp != 0) return cmp;
        return a.key.compareTo(b.key);
      });

      final ordered = indexed.map((e) => e.value).toList();

      // Oct 02 items come first
      expect(ordered[0].date, equals('2026-10-02'));
      expect(ordered[1].date, equals('2026-10-02'));

      // On Oct 01: 'Кава (пізніший рядок)' was lower in the file, so it appears BEFORE 'Продукти (ранній рядок)'
      final oct1Items = ordered.where((item) => (item.date as String).startsWith('2026-10-01')).toList();
      expect((oct1Items[0] as TransactionItem).category, equals('Кава (пізніший рядок)'));
      expect((oct1Items[1] as TransactionItem).category, equals('Продукти (ранній рядок)'));
    });
  });
}
