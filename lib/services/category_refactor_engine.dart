import 'dart:convert';
import 'dart:io';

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

            bool shouldUpdate = false;
            if (cat == oldCategory) {
              if (oldSubcategory == null || subcat == oldSubcategory) {
                shouldUpdate = true;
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
            if (item is Map && item['name'] == oldCategory) {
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
}
