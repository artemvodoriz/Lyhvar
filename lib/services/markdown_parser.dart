import 'dart:io';
import 'package:yaml/yaml.dart';
import '../models/monthly_budget.dart';
import '../models/tax_allowance_item.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';

/// Parses and serializes monthly budget Markdown files compatible with Obsidian.
class MarkdownParser {
  /// Parses Markdown file content into a MonthlyBudget object.
  static MonthlyBudget parseContent({
    required String monthId,
    required String content,
  }) {
    final lines = content.split('\n');

    // Parse YAML frontmatter if present
    String title = 'Бюджет $monthId';
    double exchangeRate = 0.89;
    final openingBalances = <String, double>{};

    int bodyStartIndex = 0;
    if (lines.isNotEmpty && lines.first.trim() == '---') {
      final yamlBuffer = StringBuffer();
      int i = 1;
      while (i < lines.length && lines[i].trim() != '---') {
        yamlBuffer.writeln(lines[i]);
        i++;
      }
      if (i < lines.length) {
        bodyStartIndex = i + 1;
      }

      try {
        final yamlDoc = loadYaml(yamlBuffer.toString());
        if (yamlDoc is YamlMap) {
          if (yamlDoc['title'] != null) {
            title = yamlDoc['title'].toString();
          }
          if (yamlDoc['currency_rate_usd_eur'] != null) {
            exchangeRate = double.tryParse(yamlDoc['currency_rate_usd_eur'].toString()) ?? 0.89;
          }
          final balances = yamlDoc['opening_balances'];
          if (balances is YamlMap) {
            for (final entry in balances.entries) {
              final val = double.tryParse(entry.value.toString()) ?? 0.0;
              openingBalances[entry.key.toString()] = val;
            }
          }
        }
      } catch (_) {
        // Fallback to default values if YAML parsing fails
      }
    }

    final transfers = <TransferItem>[];
    final transactions = <TransactionItem>[];
    final taxAllowances = <TaxAllowanceItem>[];

    String currentSection = '';

    for (int i = bodyStartIndex; i < lines.length; i++) {
      final line = lines[i].trim();

      if (line.startsWith('# ')) {
        title = line.substring(2).replaceAll('Бюджет: ', '').trim();
      } else if (line.startsWith('## Трансфери')) {
        currentSection = 'transfers';
      } else if (line.startsWith('## Транзакції')) {
        currentSection = 'transactions';
      } else if (line.startsWith('## Податкові нарахування') ||
          line.startsWith('## Податкові коригування') ||
          line.startsWith('## Норми') ||
          line.startsWith('## Tax Allowances')) {
        currentSection = 'taxAllowances';
      } else if (line.startsWith('## Підсумки')) {
        currentSection = 'summary';
      } else if (line.startsWith('## ')) {
        currentSection = 'other';
      } else if (line.startsWith('|') &&
          !line.startsWith('| Дата') &&
          !line.startsWith('| Назва') &&
          !line.startsWith('| Name') &&
          !line.startsWith('| :---')) {
        final parts = line.split('|').map((p) => p.trim()).toList();
        // Skip empty boundary strings from split
        if (parts.isNotEmpty && parts.first.isEmpty) parts.removeAt(0);
        if (parts.isNotEmpty && parts.last.isEmpty) parts.removeLast();

        if (currentSection == 'transfers') {
          final transfer = TransferItem.fromMarkdownParts(parts);
          if (transfer != null) transfers.add(transfer);
        } else if (currentSection == 'transactions') {
          final tx = TransactionItem.fromMarkdownParts(parts);
          if (tx != null) transactions.add(tx);
        } else if (currentSection == 'taxAllowances') {
          final allowance = TaxAllowanceItem.fromMarkdownParts(parts: parts, monthId: monthId);
          if (allowance != null) taxAllowances.add(allowance);
        }
      }
    }

    return MonthlyBudget(
      monthId: monthId,
      title: title,
      exchangeRateUsdEur: exchangeRate,
      openingBalances: openingBalances,
      transfers: transfers,
      transactions: transactions,
      taxAllowances: taxAllowances,
    );
  }

  /// Serializes a MonthlyBudget object to an Obsidian-ready Markdown string.
  static String serialize(MonthlyBudget budget) {
    final buffer = StringBuffer();

    // YAML Frontmatter
    buffer.writeln('---');
    buffer.writeln('month: ${budget.monthId}');
    buffer.writeln('title: ${budget.title}');
    buffer.writeln('currency_rate_usd_eur: ${budget.exchangeRateUsdEur.toStringAsFixed(2)}');
    buffer.writeln('opening_balances:');
    for (final entry in budget.openingBalances.entries) {
      buffer.writeln('  ${entry.key}: ${entry.value.toStringAsFixed(2)}');
    }
    buffer.writeln('---');
    buffer.writeln();

    // Title
    buffer.writeln('# Бюджет: ${budget.title}');
    buffer.writeln();

    // Transfers Section
    buffer.writeln('## Трансфери');
    final hasAnyConversion = budget.transfers.any((t) => t.hasConversion);
    if (hasAnyConversion) {
      buffer.writeln('| Дата | Опис | Звідки | Куди | Сума | Валюта | Отримано | Валюта отр. | ID |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
    } else {
      buffer.writeln('| Дата | Опис | Звідки | Куди | Сума | Валюта | ID |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
    }
    for (final tr in budget.transfers) {
      buffer.writeln(tr.toMarkdownRow(includeConversionColumns: hasAnyConversion));
    }
    buffer.writeln();

    // Transactions Section
    buffer.writeln('## Транзакції');
    buffer.writeln('| Дата | Категорія | Підкатегорія | Примітка | Рахунок | Сума | Валюта | Бізнес | ID |');
    buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
    for (final tx in budget.transactions) {
      buffer.writeln(tx.toMarkdownRow());
    }
    buffer.writeln();

    // Tax Allowances Section (only if any exist)
    if (budget.taxAllowances.isNotEmpty) {
      buffer.writeln('## Податкові нарахування');
      buffer.writeln('| Назва | Одиниця | Кількість | Ставка | Сума | Валюта | ID |');
      buffer.writeln('| :--- | :--- | :--- | :--- | :--- | :--- | :--- |');
      for (final item in budget.taxAllowances) {
        buffer.writeln(item.toMarkdownRow());
      }
      buffer.writeln();
    }

    // Summary Section
    buffer.writeln('## Підсумки місяця');
    buffer.writeln('- **Доходи EUR:** ${budget.totalIncomeEur.toStringAsFixed(2)} €');
    buffer.writeln('- **Витрати EUR:** ${budget.totalExpenseEur.toStringAsFixed(2)} €');
    buffer.writeln('- **Чистий результат EUR:** ${budget.netResultEur.toStringAsFixed(2)} €');
    buffer.writeln();

    return buffer.toString();
  }

  /// Reads a budget file from disk.
  static Future<MonthlyBudget> loadFile(File file) async {
    final fileName = file.uri.pathSegments.last;
    final monthId = fileName.replaceAll('.md', '');
    final content = await file.readAsString();
    return parseContent(monthId: monthId, content: content);
  }

  /// Writes a budget file to disk.
  static Future<void> saveFile(File file, MonthlyBudget budget) async {
    final serialized = serialize(budget);
    await file.writeAsString(serialized);
  }
}
