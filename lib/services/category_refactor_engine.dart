import 'dart:convert';
import 'dart:io';
import '../models/account_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import 'markdown_parser.dart';
import 'record_id.dart';

/// Result summary of a category refactoring operation.
class RefactoringResult {
  final String oldName;
  final String newName;
  final int totalFilesUpdated;
  final int totalRecordsUpdated;
  final List<String> updatedFileNames;

  const RefactoringResult({
    required this.oldName,
    required this.newName,
    required this.totalFilesUpdated,
    required this.totalRecordsUpdated,
    required this.updatedFileNames,
  });

  @override
  String toString() {
    return 'Refactored "$oldName" -> "$newName": updated $totalRecordsUpdated records across $totalFilesUpdated files.';
  }
}

/// Engine that traverses Markdown budget files and refactors categories across history.
class CategoryRefactorEngine {
  /// Renames a category (and optionally subcategory) across all .md files in the directory.
  static Future<RefactoringResult> renameCategory({
    required Directory directory,
    required String oldCategory,
    required String newCategory,
    String? oldSubcategory,
    String? newSubcategory,
    bool clearSubcategories = false,
    bool? isIncome,
    bool? isTransfer,
  }) async {
    final updatedFileNames = <String>[];
    int totalRecordsUpdated = 0;

    final files = await directory
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.md'))
        .cast<File>()
        .toList();

    // Sort files alphabetically (e.g. 2025-12.md to 2026-10.md)
    files.sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      final fileName = file.uri.pathSegments.last;
      final lines = await file.readAsLines();
      bool fileModified = false;
      bool insideTransactions = false;
      bool insideTransfers = false;
      final newLines = <String>[];

      for (final line in lines) {
        final trimmed = line.trim();

        if (trimmed.startsWith('## Транзакції')) {
          insideTransactions = true;
          insideTransfers = false;
          newLines.add(line);
          continue;
        }

        if (trimmed.startsWith('## Перекази')) {
          insideTransfers = true;
          insideTransactions = false;
          newLines.add(line);
          continue;
        }

        if ((insideTransactions || insideTransfers) && trimmed.startsWith('##')) {
          insideTransactions = false;
          insideTransfers = false;
        }

        if (insideTransactions && trimmed.startsWith('|') && !trimmed.startsWith('| Дата') && !trimmed.startsWith('| :---')) {
          final parts = line.split('|');
          if (parts.length >= 8) {
            // parts[0] is before first pipe
            // parts[1] is Date
            // parts[2] is Category
            // parts[3] is Subcategory
            // parts[4] is Note
            // parts[5] is Account
            // parts[6] is Amount
            // parts[7] is Currency
            final cat = parts[2].trim();
            final subcat = parts[3].trim();
            final amt = double.tryParse(parts[6].trim()) ?? 0.0;
            final isTxIncome = amt > 0;

            bool shouldUpdate = false;
            if (cat == oldCategory) {
              if (isIncome == null || isTxIncome == isIncome) {
                if (oldSubcategory == null || subcat == oldSubcategory) {
                  shouldUpdate = true;
                }
              }
            }

            if (shouldUpdate) {
              parts[2] = ' $newCategory ';
              if (clearSubcategories) {
                parts[3] = '  ';
              } else if (newSubcategory != null) {
                parts[3] = ' $newSubcategory ';
              }
              newLines.add(parts.join('|'));
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            }
          }
        }

        if (insideTransfers && trimmed.startsWith('|') && !trimmed.startsWith('| Дата') && !trimmed.startsWith('| :---')) {
          final parts = line.split('|');
          if (parts.length >= 7) {
            // parts[0] is before first pipe
            // parts[1] is Date
            // parts[2] is Description
            // parts[3] is From
            // parts[4] is To
            // parts[5] is Amount
            // parts[6] is Currency
            final desc = parts[2].trim();
            if (desc == oldCategory) {
              parts[2] = ' $newCategory ';
              newLines.add(parts.join('|'));
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            } else if (desc.startsWith('$oldCategory:')) {
              final remainder = desc.substring(oldCategory.length);
              parts[2] = ' $newCategory$remainder ';
              newLines.add(parts.join('|'));
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            } else if (desc.startsWith('$oldCategory -')) {
              final remainder = desc.substring(oldCategory.length);
              parts[2] = ' $newCategory$remainder ';
              newLines.add(parts.join('|'));
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            }
          }
        }

        newLines.add(line);
      }

      if (fileModified) {
        await file.writeAsString(newLines.join('\n'));
        updatedFileNames.add(fileName);
      }
    }

    // Also update categories.json if it exists in the directory
    final catFile = File('${directory.path}/categories.json');
    if (await catFile.exists()) {
      try {
        final content = await catFile.readAsString();
        final dynamic decoded = jsonDecode(content);

        if (decoded is List) {
          for (var item in decoded) {
            if (item is Map &&
                item['name'] == oldCategory &&
                (isIncome == null || (item['isIncome'] ?? false) == isIncome) &&
                (isTransfer == null || (item['isTransfer'] ?? false) == isTransfer)) {
              item['name'] = newCategory;
              if (clearSubcategories) {
                item['subcategories'] = [];
              } else if (oldSubcategory != null && newSubcategory != null) {
                final subs = item['subcategories'] as List? ?? [];
                for (int i = 0; i < subs.length; i++) {
                  final s = subs[i];
                  final sName = s is Map ? s['name']?.toString() : s?.toString();
                  if (sName == oldSubcategory) {
                    if (newSubcategory.isEmpty) {
                      subs.removeAt(i);
                      i--;
                    } else if (s is Map) {
                      s['name'] = newSubcategory;
                    } else {
                      subs[i] = newSubcategory;
                    }
                  }
                }
              }
            }
          }
          await catFile.writeAsString(const JsonEncoder.withIndent('  ').convert(decoded));
        } else if (decoded is Map<String, dynamic>) {
          if (oldSubcategory != null && newSubcategory != null) {
            // Renaming subcategory
            if (decoded.containsKey(oldCategory)) {
              final subs = List<String>.from(decoded[oldCategory] as List);
              final idx = subs.indexOf(oldSubcategory);
              if (idx != -1) {
                if (newSubcategory.isEmpty) {
                  subs.removeAt(idx);
                } else {
                  subs[idx] = newSubcategory;
                }
                decoded[oldCategory] = subs;
              }
            }
          } else {
            // Renaming main category
            if (decoded.containsKey(oldCategory)) {
              final subs = clearSubcategories ? [] : decoded.remove(oldCategory);
              decoded.remove(oldCategory);
              decoded[newCategory] = subs;
            }
          }
          await catFile.writeAsString(const JsonEncoder.withIndent('  ').convert(decoded));
        }
      } catch (e, stack) {
        stderr.writeln('CategoryRefactorEngine: failed to update categories.json: $e\n$stack');
      }
    }

    return RefactoringResult(
      oldName: oldCategory,
      newName: newCategory,
      totalFilesUpdated: updatedFileNames.length,
      totalRecordsUpdated: totalRecordsUpdated,
      updatedFileNames: updatedFileNames,
    );
  }

  /// Clears a subcategory from all records across all .md files where Category == category and Subcategory == subcategory.
  static Future<int> deleteSubcategoryFromHistory({
    required Directory directory,
    required String category,
    required String subcategory,
  }) async {
    int totalRecordsUpdated = 0;
    final files = await directory
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.md'))
        .cast<File>()
        .toList();

    for (final file in files) {
      final lines = await file.readAsLines();
      bool fileModified = false;
      bool insideTransactions = false;
      final newLines = <String>[];

      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.startsWith('## Транзакції')) {
          insideTransactions = true;
          newLines.add(line);
          continue;
        }
        if (insideTransactions && trimmed.startsWith('##') && !trimmed.startsWith('## Транзакції')) {
          insideTransactions = false;
        }

        if (insideTransactions && trimmed.startsWith('|') && !trimmed.startsWith('| Дата') && !trimmed.startsWith('| :---')) {
          final parts = line.split('|');
          if (parts.length >= 8) {
            final cat = parts[2].trim();
            final subcat = parts[3].trim();
            if (cat == category && subcat == subcategory) {
              parts[3] = '  ';
              newLines.add(parts.join('|'));
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            }
          }
        }
        newLines.add(line);
      }

      if (fileModified) {
        await file.writeAsString(newLines.join('\n'));
      }
    }
    return totalRecordsUpdated;
  }

  /// Renames an account across all .md files (transactions, transfers, opening balances) and accounts.json.
  static Future<RefactoringResult> renameAccount({
    required Directory directory,
    required String oldAccount,
    required String newAccount,
  }) async {
    final updatedFileNames = <String>[];
    int totalRecordsUpdated = 0;

    final files = await directory
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.md'))
        .cast<File>()
        .toList();

    files.sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      final fileName = file.uri.pathSegments.last;
      final lines = await file.readAsLines();
      bool fileModified = false;
      bool insideTransactions = false;
      bool insideTransfers = false;
      bool insideYaml = false;
      bool insideOpeningBalances = false;
      final newLines = <String>[];

      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];
        final trimmed = line.trim();

        // YAML Header: opening_balances
        if (i == 0 && trimmed == '---') {
          insideYaml = true;
          newLines.add(line);
          continue;
        }
        if (insideYaml) {
          if (trimmed == '---') {
            insideYaml = false;
            insideOpeningBalances = false;
            newLines.add(line);
            continue;
          }
          if (trimmed.startsWith('opening_balances:')) {
            insideOpeningBalances = true;
            newLines.add(line);
            continue;
          }
          if (insideOpeningBalances) {
            if (trimmed.startsWith('$oldAccount:')) {
              final colonIndex = line.indexOf(':');
              final rest = line.substring(colonIndex);
              final leadingSpaces = line.substring(0, line.indexOf(oldAccount));
              newLines.add('$leadingSpaces$newAccount$rest');
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            } else if (!line.startsWith(' ') && !line.startsWith('\t')) {
              insideOpeningBalances = false;
            }
          }
        }

        // Section tracking
        if (trimmed.startsWith('## Трансфери')) {
          insideTransfers = true;
          insideTransactions = false;
          newLines.add(line);
          continue;
        }

        if (trimmed.startsWith('## Транзакції')) {
          insideTransactions = true;
          insideTransfers = false;
          newLines.add(line);
          continue;
        }

        if ((insideTransactions || insideTransfers) && trimmed.startsWith('##')) {
          insideTransactions = false;
          insideTransfers = false;
        }

        // Transactions table: parts[5] is Account
        if (insideTransactions && trimmed.startsWith('|') && !trimmed.startsWith('| Дата') && !trimmed.startsWith('| :---')) {
          final parts = line.split('|');
          if (parts.length >= 8) {
            final acc = parts[5].trim();
            if (acc == oldAccount) {
              parts[5] = ' $newAccount ';
              newLines.add(parts.join('|'));
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            }
          }
        }

        // Transfers table: parts[3] is Source Account, parts[4] is Target Account
        if (insideTransfers && trimmed.startsWith('|') && !trimmed.startsWith('| Дата') && !trimmed.startsWith('| :---')) {
          final parts = line.split('|');
          if (parts.length >= 7) {
            bool transferUpdated = false;
            if (parts[3].trim() == oldAccount) {
              parts[3] = ' $newAccount ';
              transferUpdated = true;
            }
            if (parts[4].trim() == oldAccount) {
              parts[4] = ' $newAccount ';
              transferUpdated = true;
            }
            if (transferUpdated) {
              newLines.add(parts.join('|'));
              fileModified = true;
              totalRecordsUpdated++;
              continue;
            }
          }
        }

        newLines.add(line);
      }

      if (fileModified) {
        await file.writeAsString(newLines.join('\n'));
        updatedFileNames.add(fileName);
      }
    }

    // Also update accounts.json
    final accFile = File('${directory.path}/accounts.json');
    if (await accFile.exists()) {
      try {
        final content = await accFile.readAsString();
        final dynamic decoded = jsonDecode(content);
        if (decoded is List) {
          for (var item in decoded) {
            if (item is Map && item['name'] == oldAccount) {
              item['name'] = newAccount;
            } else if (item is String && item == oldAccount) {
              final idx = decoded.indexOf(item);
              decoded[idx] = newAccount;
            }
          }
          await accFile.writeAsString(const JsonEncoder.withIndent('  ').convert(decoded));
        }
      } catch (e, stack) {
        stderr.writeln('CategoryRefactorEngine: failed to update accounts.json: $e\n$stack');
      }
    }

    return RefactoringResult(
      oldName: oldAccount,
      newName: newAccount,
      totalFilesUpdated: updatedFileNames.length,
      totalRecordsUpdated: totalRecordsUpdated,
      updatedFileNames: updatedFileNames,
    );
  }

  /// Audits historical usage of an account across all monthly budget files.
  static Future<AccountUsageAudit> auditAccountUsage({
    required Directory directory,
    required String accountName,
  }) async {
    final monthFileRegex = RegExp(r'^\d{4}-\d{2}\.md$');
    final files = await directory
        .list()
        .where((entity) => entity is File && monthFileRegex.hasMatch(entity.uri.pathSegments.last))
        .cast<File>()
        .toList();

    files.sort((a, b) => a.path.compareTo(b.path));

    int txCount = 0;
    int trCount = 0;
    final affectedMonths = <String>{};

    for (final file in files) {
      final fileName = file.uri.pathSegments.last;
      final monthId = fileName.replaceAll('.md', '');
      try {
        final budget = await MarkdownParser.loadFile(file);
        int fileTx = 0;
        int fileTr = 0;

        for (final tx in budget.transactions) {
          if (tx.account == accountName) {
            fileTx++;
          }
        }

        for (final tr in budget.transfers) {
          if (tr.fromAccount == accountName || tr.toAccount == accountName) {
            fileTr++;
          }
        }

        final hasOpening = (budget.openingBalances[accountName] ?? 0.0) != 0.0;

        if (fileTx > 0 || fileTr > 0 || hasOpening) {
          affectedMonths.add(monthId);
          txCount += fileTx;
          trCount += fileTr;
        }
      } catch (_) {
        // Skip unparsable or corrupted files
      }
    }

    final sortedMonths = affectedMonths.toList()..sort();
    return AccountUsageAudit(
      accountName: accountName,
      transactionCount: txCount,
      transferCount: trCount,
      monthsCount: sortedMonths.length,
      affectedMonths: sortedMonths,
    );
  }

  /// Deletes an account with the chosen strategy: cleanOnly, migrate, safeDecouple, or hardPurge.
  static Future<RefactoringResult> deleteAccount({
    required Directory directory,
    required String accountName,
    required AccountDeleteMode mode,
    String? targetAccount,
  }) async {
    final monthFileRegex = RegExp(r'^\d{4}-\d{2}\.md$');
    final files = await directory
        .list()
        .where((entity) => entity is File && monthFileRegex.hasMatch(entity.uri.pathSegments.last))
        .cast<File>()
        .toList();

    files.sort((a, b) => a.path.compareTo(b.path));

    final updatedFileNames = <String>[];
    int totalRecordsUpdated = 0;

    for (final file in files) {
      final fileName = file.uri.pathSegments.last;
      MonthlyBudget budget;
      try {
        budget = await MarkdownParser.loadFile(file);
      } catch (_) {
        continue;
      }

      bool modified = false;
      var openingBalances = Map<String, double>.from(budget.openingBalances);
      var transactions = List<TransactionItem>.from(budget.transactions);
      var transfers = List<TransferItem>.from(budget.transfers);

      switch (mode) {
        case AccountDeleteMode.cleanOnly:
          if (openingBalances.containsKey(accountName)) {
            openingBalances.remove(accountName);
            modified = true;
            totalRecordsUpdated++;
          }
          break;

        case AccountDeleteMode.migrate:
          if (targetAccount == null || targetAccount.isEmpty) {
            throw ArgumentError('targetAccount must be specified for migrate mode');
          }

          // 1. Merge opening balances
          if (openingBalances.containsKey(accountName)) {
            final oldVal = openingBalances.remove(accountName) ?? 0.0;
            openingBalances[targetAccount] = (openingBalances[targetAccount] ?? 0.0) + oldVal;
            modified = true;
            totalRecordsUpdated++;
          }

          // 2. Migrate transactions
          final newTxs = <TransactionItem>[];
          for (final tx in transactions) {
            if (tx.account == accountName) {
              String cat = tx.category;
              if (cat.trim().toLowerCase().startsWith('виплата за ') &&
                  cat.trim().substring(11).trim() == accountName) {
                cat = 'виплата за $targetAccount';
              }
              newTxs.add(tx.copyWith(account: targetAccount, category: cat));
              modified = true;
              totalRecordsUpdated++;
            } else {
              newTxs.add(tx);
            }
          }
          transactions = newTxs;

          // 3. Migrate transfers
          final newTrs = <TransferItem>[];
          final extraTxs = <TransactionItem>[];
          for (final tr in transfers) {
            final isFromOld = tr.fromAccount == accountName;
            final isToOld = tr.toAccount == accountName;
            final isFromTarget = tr.fromAccount == targetAccount;
            final isToTarget = tr.toAccount == targetAccount;

            final isMutual = (isFromOld && isToTarget) || (isFromTarget && isToOld);

            if (isMutual) {
              // Internal mutual transfer is cancelled
              modified = true;
              totalRecordsUpdated++;

              // Check for asymmetric fee/difference
              final fromAmt = tr.amount.abs();
              final toAmt = tr.effectiveToAmount;
              final diff = fromAmt - toAmt;
              if (diff.abs() > 0.001 && diff > 0) {
                extraTxs.add(TransactionItem(
                  id: RecordId.generate('tx'),
                  date: tr.displayDate,
                  category: 'Різниця / комісія переказу',
                  note: tr.description.isNotEmpty
                      ? 'Різниця / комісія переказу: ${tr.description}'
                      : 'Різниця / комісія переказу',
                  account: targetAccount,
                  amount: -diff.abs(),
                  currency: tr.currency,
                ));
                totalRecordsUpdated++;
              }
            } else if (isFromOld) {
              newTrs.add(tr.copyWith(fromAccount: targetAccount));
              modified = true;
              totalRecordsUpdated++;
            } else if (isToOld) {
              newTrs.add(tr.copyWith(toAccount: targetAccount));
              modified = true;
              totalRecordsUpdated++;
            } else {
              newTrs.add(tr);
            }
          }
          transfers = newTrs;
          transactions.addAll(extraTxs);
          break;

        case AccountDeleteMode.safeDecouple:
          // 1. Remove opening balance
          if (openingBalances.containsKey(accountName)) {
            openingBalances.remove(accountName);
            modified = true;
            totalRecordsUpdated++;
          }

          // 2. Remove transactions on deleted account
          final beforeTxCount = transactions.length;
          transactions = transactions.where((t) => t.account != accountName).toList();
          final removedTxs = beforeTxCount - transactions.length;
          if (removedTxs > 0) {
            modified = true;
            totalRecordsUpdated += removedTxs;
          }

          // 3. Decouple transfers
          final newTrs = <TransferItem>[];
          final extraTxs = <TransactionItem>[];
          for (final tr in transfers) {
            final isFromOld = tr.fromAccount == accountName;
            final isToOld = tr.toAccount == accountName;

            if (isFromOld && isToOld) {
              // Internal transfer inside deleted account
              modified = true;
              totalRecordsUpdated++;
            } else if (isFromOld && tr.toAccount != '-') {
              // Money entered surviving toAccount -> Income
              extraTxs.add(TransactionItem(
                id: RecordId.generate('tx'),
                date: tr.displayDate,
                category: 'Трансфер з видаленого рахунку',
                note: tr.description,
                account: tr.toAccount,
                amount: tr.effectiveToAmount.abs(),
                currency: tr.effectiveToCurrency,
              ));
              modified = true;
              totalRecordsUpdated++;
            } else if (isToOld && tr.fromAccount != '-') {
              // Money left surviving fromAccount -> Expense
              extraTxs.add(TransactionItem(
                id: RecordId.generate('tx'),
                date: tr.displayDate,
                category: 'Трансфер на видалений рахунок',
                note: tr.description,
                account: tr.fromAccount,
                amount: -tr.amount.abs(),
                currency: tr.currency,
              ));
              modified = true;
              totalRecordsUpdated++;
            } else if (isFromOld && tr.toAccount == '-') {
              // Outgoing from deleted account to void
              modified = true;
              totalRecordsUpdated++;
            } else {
              newTrs.add(tr);
            }
          }
          transfers = newTrs;
          transactions.addAll(extraTxs);
          break;

        case AccountDeleteMode.hardPurge:
          if (openingBalances.containsKey(accountName)) {
            openingBalances.remove(accountName);
            modified = true;
            totalRecordsUpdated++;
          }
          final beforeTxCount = transactions.length;
          transactions = transactions.where((t) => t.account != accountName).toList();
          final removedTxs = beforeTxCount - transactions.length;
          if (removedTxs > 0) {
            modified = true;
            totalRecordsUpdated += removedTxs;
          }

          final beforeTrCount = transfers.length;
          transfers = transfers.where((t) => t.fromAccount != accountName && t.toAccount != accountName).toList();
          final removedTrs = beforeTrCount - transfers.length;
          if (removedTrs > 0) {
            modified = true;
            totalRecordsUpdated += removedTrs;
          }
          break;
      }

      if (modified) {
        final updatedBudget = budget.copyWith(
          openingBalances: openingBalances,
          transactions: transactions,
          transfers: transfers,
        );
        await MarkdownParser.saveFile(file, updatedBudget);
        updatedFileNames.add(fileName);
      }
    }

    // Always remove account from accounts.json
    final accFile = File('${directory.path}/accounts.json');
    if (await accFile.exists()) {
      try {
        final content = await accFile.readAsString();
        final dynamic decoded = jsonDecode(content);
        if (decoded is List) {
          decoded.removeWhere((item) {
            if (item is Map && item['name'] == accountName) return true;
            if (item is String && item == accountName) return true;
            return false;
          });
          await accFile.writeAsString(const JsonEncoder.withIndent('  ').convert(decoded));
        }
      } catch (e, stack) {
        stderr.writeln('CategoryRefactorEngine: failed to update accounts.json: $e\n$stack');
      }
    }

    return RefactoringResult(
      oldName: accountName,
      newName: targetAccount ?? '',
      totalFilesUpdated: updatedFileNames.length,
      totalRecordsUpdated: totalRecordsUpdated,
      updatedFileNames: updatedFileNames,
    );
  }
}
