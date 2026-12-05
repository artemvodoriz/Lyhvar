import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/tax_allowance_item.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/markdown_parser.dart';
import 'package:lyhvar/services/record_id.dart';

void main() {
  group('RecordId Generator Tests', () {
    test('Generates IDs with specified prefixes', () {
      final txId = RecordId.generate('tx');
      final trId = RecordId.generate('tr');
      final nmId = RecordId.generate('nm');
      final asId = RecordId.generate('as');

      expect(txId.startsWith('tx_'), isTrue);
      expect(trId.startsWith('tr_'), isTrue);
      expect(nmId.startsWith('nm_'), isTrue);
      expect(asId.startsWith('as_'), isTrue);

      expect(RecordId.isValid(txId, prefix: 'tx'), isTrue);
      expect(RecordId.isValid(trId, prefix: 'tr'), isTrue);
      expect(RecordId.isValid(nmId, prefix: 'nm'), isTrue);
      expect(RecordId.isValid(asId, prefix: 'as'), isTrue);
    });

    test('Generates 1,000 unique IDs without collision in rapid sequence', () {
      final ids = <String>{};
      for (int i = 0; i < 1000; i++) {
        final id = RecordId.generate('tx');
        expect(ids.contains(id), isFalse, reason: 'Duplicate ID generated: $id');
        ids.add(id);
      }
      expect(ids.length, equals(1000));
    });

    test('Validates ID format correctly', () {
      expect(RecordId.isValid('tx_mgt7k8p9'), isTrue);
      expect(RecordId.isValid('invalid_format'), isFalse);
      expect(RecordId.isValid(''), isFalse);
      expect(RecordId.isValid('tx_123', prefix: 'tr'), isFalse);
    });
  });

  group('Markdown ID Serialization & Backwards Compatibility', () {
    test('TransactionItem serializes ID in the 9th (last) column', () {
      const tx = TransactionItem(
        id: 'tx_test123',
        date: '2026-10-01',
        category: 'Продукти',
        subcategory: 'Сільпо',
        note: 'Кава',
        account: 'DB Euro',
        amount: -12.50,
        currency: 'EUR',
        businessPercent: 50,
      );

      final row = tx.toMarkdownRow();
      expect(row, equals('| 2026-10-01 | Продукти | Сільпо | Кава | DB Euro | -12.50 | EUR | 50% | tx_test123 |'));

      final parts = row.split('|').map((p) => p.trim()).toList();
      parts.removeWhere((p) => p.isEmpty);
      expect(parts.length, equals(9));
      expect(parts.last, equals('tx_test123'));
    });

    test('TransactionItem parses legacy 7-column, 8-column, and new 9-column rows', () {
      // 1. Legacy 7-column
      final legacy7 = ['2026-10-01', 'Їжа', '', '', 'DB Euro', '-10.00', 'EUR'];
      final tx7 = TransactionItem.fromMarkdownParts(legacy7);
      expect(tx7, isNotNull);
      expect(tx7!.id.startsWith('tx_'), isTrue);
      expect(tx7.category, equals('Їжа'));

      // 2. Legacy 8-column with business
      final legacy8 = ['2026-10-01', 'Зв\'язок', '', 'Інтернет', 'DB Euro', '-30.00', 'EUR', '100%'];
      final tx8 = TransactionItem.fromMarkdownParts(legacy8);
      expect(tx8, isNotNull);
      expect(tx8!.id.startsWith('tx_'), isTrue);
      expect(tx8.businessPercent, equals(100));

      // 3. New 9-column with explicit ID
      final new9 = ['2026-10-01', 'Зв\'язок', '', 'Інтернет', 'DB Euro', '-30.00', 'EUR', '100%', 'tx_explicit_id'];
      final tx9 = TransactionItem.fromMarkdownParts(new9);
      expect(tx9, isNotNull);
      expect(tx9!.id, equals('tx_explicit_id'));
    });

    test('TransferItem serializes and parses ID in 7th (last) column', () {
      const tr = TransferItem(
        id: 'tr_test456',
        date: '2026-10-02',
        description: 'Переказ коштів',
        fromAccount: 'DB Business',
        toAccount: 'DB Euro',
        amount: 500.0,
        currency: 'EUR',
      );

      final row = tr.toMarkdownRow();
      expect(row, equals('| 2026-10-02 | Переказ коштів | DB Business | DB Euro | 500.00 | EUR | tr_test456 |'));

      // Parse legacy 6-column
      final legacy6 = ['2026-10-02', 'Переказ', 'Acc1', 'Acc2', '100.00', 'EUR'];
      final trLegacy = TransferItem.fromMarkdownParts(legacy6);
      expect(trLegacy, isNotNull);
      expect(trLegacy!.id.startsWith('tr_'), isTrue);

      // Parse new 7-column
      final new7 = ['2026-10-02', 'Переказ', 'Acc1', 'Acc2', '100.00', 'EUR', 'tr_saved_id'];
      final trNew = TransferItem.fromMarkdownParts(new7);
      expect(trNew, isNotNull);
      expect(trNew!.id, equals('tr_saved_id'));
    });

    test('TaxAllowanceItem serializes and parses ID in 7th (last) column', () {
      final allowance = TaxAllowanceItem(
        id: 'nm_test789',
        monthId: '2026-10',
        title: 'Home-Office',
        unitType: 'days',
        unitLabel: 'дні',
        quantity: 18,
        ratePerUnit: 6.0,
        amount: -108.0,
        currency: 'EUR',
      );

      final row = allowance.toMarkdownRow();
      expect(row, equals('| Home-Office | дні | 18 | 6.00 | -108.00 | EUR | nm_test789 |'));

      // Parse legacy 6-column
      final legacy6 = ['Home-Office', 'дні', '18', '6.00', '-108.00', 'EUR'];
      final aLegacy = TaxAllowanceItem.fromMarkdownParts(parts: legacy6, monthId: '2026-10');
      expect(aLegacy, isNotNull);
      expect(aLegacy!.id.startsWith('nm_'), isTrue);

      // Parse new 7-column
      final new7 = ['Home-Office', 'дні', '18', '6.00', '-108.00', 'EUR', 'nm_saved_id'];
      final aNew = TaxAllowanceItem.fromMarkdownParts(parts: new7, monthId: '2026-10');
      expect(aNew, isNotNull);
      expect(aNew!.id, equals('nm_saved_id'));
    });

    test('MarkdownParser serialize and parseContent round-trips with IDs in last column', () {
      final sampleMd = '''---
month: 2026-10
title: Жовтень 2026
currency_rate_usd_eur: 0.89
opening_balances:
  DB Euro: 1000.00
---

# Бюджет: Жовтень 2026

## Трансфери
| Дата | Опис | Звідки | Куди | Сума | Валюта | ID |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Трансфер | DB Business | DB Euro | 100.00 | EUR | tr_round_trip |

## Транзакції
| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта | Бізнес | ID |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-10-01 | Покупки | Різне | Книга | DB Euro | -25.00 | EUR | 100% | tx_round_trip |

## Податкові нарахування
| Назва | Одиниця | Кількість | Ставка | Сума | Валюта | ID |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Home-Office | дні | 10 | 6.00 | -60.00 | EUR | nm_round_trip |

## Підсумки місяця
- **Доходи EUR:** 0.00 €
- **Витрати EUR:** -25.00 €
- **Чистий результат EUR:** -25.00 €
''';

      final budget = MarkdownParser.parseContent(monthId: '2026-10', content: sampleMd);
      expect(budget.transactions.length, equals(1));
      expect(budget.transactions.first.id, equals('tx_round_trip'));

      expect(budget.transfers.length, equals(1));
      expect(budget.transfers.first.id, equals('tr_round_trip'));

      expect(budget.taxAllowances.length, equals(1));
      expect(budget.taxAllowances.first.id, equals('nm_round_trip'));

      final serialized = MarkdownParser.serialize(budget);
      expect(serialized, contains('| 2026-10-01 | Покупки | Різне | Книга | DB Euro | -25.00 | EUR | 100% | tx_round_trip |'));
      expect(serialized, contains('| 2026-10-01 | Трансфер | DB Business | DB Euro | 100.00 | EUR | tr_round_trip |'));
      expect(serialized, contains('| Home-Office | дні | 10 | 6.00 | -60.00 | EUR | nm_round_trip |'));
    });
  });
}

