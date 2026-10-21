import 'dart:convert';
import 'dart:io';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import 'budget_repository_interface.dart';
import 'category_refactor_engine.dart';
import 'markdown_parser.dart';

/// Repository for managing Markdown budget files and categories locally via dart:io.
class BudgetRepository implements IBudgetRepository {
  Directory _budgetDir;

  BudgetRepository({required Directory budgetDir}) : _budgetDir = budgetDir;

  Directory get budgetDir => _budgetDir;

  void setBudgetDir(Directory dir) {
    _budgetDir = dir;
  }

  /// Lists all month IDs available in the budget directory (sorted descending).
  Future<List<String>> listAvailableMonths() async {
    if (!await _budgetDir.exists()) return [];

    final files = await _budgetDir
        .list()
        .where((e) => e is File && e.path.endsWith('.md'))
        .cast<File>()
        .toList();

    final months = files
        .map((f) => f.uri.pathSegments.last.replaceAll('.md', ''))
        .where((m) => RegExp(r'^\d{4}-\d{2}$').hasMatch(m))
        .toList();

    months.sort((a, b) => b.compareTo(a)); // Descending: latest first
    return months;
  }

  /// Loads a specific month's budget.
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    final file = File('${_budgetDir.path}/$monthId.md');
    if (!await file.exists()) return null;
    return await MarkdownParser.loadFile(file);
  }

  /// Saves a monthly budget.
  Future<void> saveMonth(MonthlyBudget budget) async {
    final file = File('${_budgetDir.path}/${budget.monthId}.md');
    await MarkdownParser.saveFile(file, budget);
  }

  /// Adds a new transaction to the specified month (creates the file if not exists).
  @override
  Future<void> addTransaction({
    required String monthId,
    required TransactionItem transaction,
    bool autoRegisterCategory = false,
  }) async {
    var budget = await loadMonth(monthId);

    if (budget == null) {
      // Create a fresh monthly budget if file doesn't exist yet
      final prevMonth = _getPreviousMonthId(monthId);
      final prevBudget = await loadMonth(prevMonth);
      final opening = prevBudget?.closingBalances ?? <String, double>{
        'DB Euro': 0.0,
        'Гаманець': 0.0,
        'DB Business': 0.0,
        'PayPal': 0.0,
        'Vanda DB': 0.0,
        'Bar EUR': 0.0,
        'Bar USD': 0.0,
        'BTB USD': 0.0,
      };

      budget = MonthlyBudget(
        monthId: monthId,
        title: _getMonthTitle(monthId),
        openingBalances: opening,
        transfers: [],
        transactions: [transaction],
      );
    } else {
      final updatedTxs = List<TransactionItem>.from(budget.transactions)..add(transaction);
      // Sort transactions chronologically
      updatedTxs.sort((a, b) => a.date.compareTo(b.date));

      budget = MonthlyBudget(
        monthId: budget.monthId,
        title: budget.title,
        exchangeRateUsdEur: budget.exchangeRateUsdEur,
        openingBalances: budget.openingBalances,
        transfers: budget.transfers,
        transactions: updatedTxs,
      );
    }

    await saveMonth(budget);

    if (autoRegisterCategory) {
      await registerCategory(
        category: transaction.category,
        subcategory: transaction.subcategory.isNotEmpty ? transaction.subcategory : null,
      );
    }
  }

  /// Updates an existing transaction in the specified month.
  @override
  Future<void> updateTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem oldTransaction,
    required TransactionItem newTransaction,
  }) async {
    final oldBudget = await loadMonth(monthId);
    if (oldBudget == null) return;

    final targetMonthId = newTransaction.date.length >= 7
        ? newTransaction.date.substring(0, 7)
        : monthId;

    if (targetMonthId == monthId) {
      final txs = List<TransactionItem>.from(oldBudget.transactions);
      int targetIndex = transactionIndex;
      if (targetIndex >= txs.length ||
          txs[targetIndex].date != oldTransaction.date ||
          txs[targetIndex].amount != oldTransaction.amount ||
          txs[targetIndex].category != oldTransaction.category) {
        targetIndex = txs.indexWhere((t) =>
            t.date == oldTransaction.date &&
            t.amount == oldTransaction.amount &&
            t.category == oldTransaction.category &&
            t.account == oldTransaction.account);
      }

      if (targetIndex != -1 && targetIndex < txs.length) {
        txs[targetIndex] = newTransaction;
      } else {
        txs.add(newTransaction);
      }
      txs.sort((a, b) => a.date.compareTo(b.date));

      final updatedBudget = MonthlyBudget(
        monthId: oldBudget.monthId,
        title: oldBudget.title,
        exchangeRateUsdEur: oldBudget.exchangeRateUsdEur,
        openingBalances: oldBudget.openingBalances,
        transfers: oldBudget.transfers,
        transactions: txs,
      );
      await saveMonth(updatedBudget);
    } else {
      // Transaction moved to another month
      await deleteTransaction(
        monthId: monthId,
        transactionIndex: transactionIndex,
        transaction: oldTransaction,
      );
      await addTransaction(
        monthId: targetMonthId,
        transaction: newTransaction,
        autoRegisterCategory: false,
      );
    }
  }

  /// Deletes an existing transaction from the specified month.
  @override
  Future<void> deleteTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem transaction,
  }) async {
    final budget = await loadMonth(monthId);
    if (budget == null) return;

    final txs = List<TransactionItem>.from(budget.transactions);
    int targetIndex = transactionIndex;
    if (targetIndex >= txs.length ||
        txs[targetIndex].date != transaction.date ||
        txs[targetIndex].amount != transaction.amount ||
        txs[targetIndex].category != transaction.category) {
      targetIndex = txs.indexWhere((t) =>
          t.date == transaction.date &&
          t.amount == transaction.amount &&
          t.category == transaction.category &&
          t.account == transaction.account);
    }

    if (targetIndex != -1 && targetIndex < txs.length) {
      txs.removeAt(targetIndex);
    }

    final updatedBudget = MonthlyBudget(
      monthId: budget.monthId,
      title: budget.title,
      exchangeRateUsdEur: budget.exchangeRateUsdEur,
      openingBalances: budget.openingBalances,
      transfers: budget.transfers,
      transactions: txs,
    );
    await saveMonth(updatedBudget);
  }

  /// Adds a new transfer to the specified month.
  @override
  Future<void> addTransfer({
    required String monthId,
    required TransferItem transfer,
  }) async {
    var budget = await loadMonth(monthId);

    if (budget == null) {
      final prevMonth = _getPreviousMonthId(monthId);
      final prevBudget = await loadMonth(prevMonth);
      final opening = prevBudget?.closingBalances ?? <String, double>{
        'DB Euro': 0.0,
        'Гаманець': 0.0,
        'DB Business': 0.0,
        'PayPal': 0.0,
        'Vanda DB': 0.0,
        'Bar EUR': 0.0,
        'Bar USD': 0.0,
        'BTB USD': 0.0,
      };

      budget = MonthlyBudget(
        monthId: monthId,
        title: _getMonthTitle(monthId),
        openingBalances: opening,
        transfers: [transfer],
        transactions: [],
      );
    } else {
      final updatedTransfers = List<TransferItem>.from(budget.transfers)..add(transfer);
      updatedTransfers.sort((a, b) => a.date.compareTo(b.date));

      budget = MonthlyBudget(
        monthId: budget.monthId,
        title: budget.title,
        exchangeRateUsdEur: budget.exchangeRateUsdEur,
        openingBalances: budget.openingBalances,
        transfers: updatedTransfers,
        transactions: budget.transactions,
      );
    }

    await saveMonth(budget);
  }

  /// Updates an existing transfer in the specified month.
  @override
  Future<void> updateTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem oldTransfer,
    required TransferItem newTransfer,
  }) async {
    final oldBudget = await loadMonth(monthId);
    if (oldBudget == null) return;

    final targetMonthId = newTransfer.date.substring(0, 7);

    if (targetMonthId == monthId) {
      final trs = List<TransferItem>.from(oldBudget.transfers);
      int targetIndex = transferIndex;
      if (targetIndex >= trs.length ||
          trs[targetIndex].date != oldTransfer.date ||
          trs[targetIndex].amount != oldTransfer.amount ||
          trs[targetIndex].fromAccount != oldTransfer.fromAccount) {
        targetIndex = trs.indexWhere((t) =>
            t.date == oldTransfer.date &&
            t.amount == oldTransfer.amount &&
            t.fromAccount == oldTransfer.fromAccount &&
            t.toAccount == oldTransfer.toAccount);
      }

      if (targetIndex != -1 && targetIndex < trs.length) {
        trs[targetIndex] = newTransfer;
      } else {
        trs.add(newTransfer);
      }

      trs.sort((a, b) => a.date.compareTo(b.date));

      final updatedBudget = MonthlyBudget(
        monthId: oldBudget.monthId,
        title: oldBudget.title,
        exchangeRateUsdEur: oldBudget.exchangeRateUsdEur,
        openingBalances: oldBudget.openingBalances,
        transfers: trs,
        transactions: oldBudget.transactions,
      );
      await saveMonth(updatedBudget);
    } else {
      await deleteTransfer(
        monthId: monthId,
        transferIndex: transferIndex,
        transfer: oldTransfer,
      );
      await addTransfer(
        monthId: targetMonthId,
        transfer: newTransfer,
      );
    }
  }

  /// Deletes an existing transfer from the specified month.
  @override
  Future<void> deleteTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem transfer,
  }) async {
    final budget = await loadMonth(monthId);
    if (budget == null) return;

    final trs = List<TransferItem>.from(budget.transfers);
    int targetIndex = transferIndex;
    if (targetIndex >= trs.length ||
        trs[targetIndex].date != transfer.date ||
        trs[targetIndex].amount != transfer.amount ||
        trs[targetIndex].fromAccount != transfer.fromAccount) {
      targetIndex = trs.indexWhere((t) =>
          t.date == transfer.date &&
          t.amount == transfer.amount &&
          t.fromAccount == transfer.fromAccount &&
          t.toAccount == transfer.toAccount);
    }

    if (targetIndex != -1 && targetIndex < trs.length) {
      trs.removeAt(targetIndex);
    }

    final updatedBudget = MonthlyBudget(
      monthId: budget.monthId,
      title: budget.title,
      exchangeRateUsdEur: budget.exchangeRateUsdEur,
      openingBalances: budget.openingBalances,
      transfers: trs,
      transactions: budget.transactions,
    );
    await saveMonth(updatedBudget);
  }

  /// Loads all categories from categories.json (preserving custom user order).
  @override
  Future<List<CategoryModel>> loadCategories() async {
    final catFile = File('${_budgetDir.path}/categories.json');
    if (await catFile.exists()) {
      try {
        final content = await catFile.readAsString();
        final dynamic decoded = jsonDecode(content);
        if (decoded is List) {
          return decoded.map((e) => CategoryModel.fromJson(e as Map<String, dynamic>)).toList();
        } else if (decoded is Map<String, dynamic>) {
          return decoded.entries.map((e) {
            final subs = (e.value as List<dynamic>?)?.map((s) => s.toString()).toList() ?? [];
            return CategoryModel(name: e.key, subcategories: subs);
          }).toList();
        }
      } catch (_) {}
    }
    return [];
  }

  /// Adds or updates a category and optional subcategory, maintaining custom order.
  @override
  Future<void> registerCategory({
    required String category,
    String? subcategory,
  }) async {
    final cats = await loadCategories();
    final idx = cats.indexWhere((c) => c.name == category);

    if (idx != -1) {
      if (subcategory != null && subcategory.isNotEmpty) {
        final currentSubs = List<String>.from(cats[idx].subcategories);
        if (!currentSubs.contains(subcategory)) {
          currentSubs.add(subcategory);
          cats[idx] = cats[idx].copyWith(subcategories: currentSubs);
        }
      }
    } else {
      cats.add(CategoryModel(
        name: category,
        subcategories: subcategory != null && subcategory.isNotEmpty ? [subcategory] : [],
      ));
    }

    await reorderCategories(cats);
  }

  @override
  Future<void> deleteCategory({
    required String category,
    String? subcategory,
    bool deleteFromHistory = false,
  }) async {
    final cats = await loadCategories();
    final idx = cats.indexWhere((c) => c.name == category);

    if (idx != -1) {
      if (subcategory != null && subcategory.isNotEmpty) {
        final currentSubs = List<String>.from(cats[idx].subcategories)..remove(subcategory);
        cats[idx] = cats[idx].copyWith(subcategories: currentSubs);
      } else {
        cats.removeAt(idx);
      }
      await reorderCategories(cats);
    }

    if (deleteFromHistory && subcategory != null && subcategory.isNotEmpty) {
      await CategoryRefactorEngine.deleteSubcategoryFromHistory(
        directory: _budgetDir,
        category: category,
        subcategory: subcategory,
      );
    }
  }

  /// Persists user-defined custom ordering of categories to categories.json.
  @override
  Future<void> reorderCategories(List<CategoryModel> reordered) async {
    final catFile = File('${_budgetDir.path}/categories.json');
    final listJson = reordered.map((c) => c.toJson()).toList();
    await catFile.writeAsString(const JsonEncoder.withIndent('  ').convert(listJson));
  }

  /// Performs refactoring of a category across all .md files and categories.json.
  @override
  Future<RefactoringResult> refactorCategory({
    required String oldCategory,
    required String newCategory,
    String? oldSubcategory,
    String? newSubcategory,
    bool clearSubcategories = false,
  }) async {
    return await CategoryRefactorEngine.renameCategory(
      directory: _budgetDir,
      oldCategory: oldCategory,
      newCategory: newCategory,
      oldSubcategory: oldSubcategory,
      newSubcategory: newSubcategory,
      clearSubcategories: clearSubcategories,
    );
  }

  @override
  Future<List<AccountModel>> loadAccounts() async {
    final accFile = File('${_budgetDir.path}/accounts.json');
    if (await accFile.exists()) {
      try {
        final content = await accFile.readAsString();
        final dynamic decoded = jsonDecode(content);
        if (decoded is List) {
          return decoded.map((e) {
            if (e is Map<String, dynamic>) {
              return AccountModel.fromJson(e);
            } else {
              final str = e.toString();
              return AccountModel(name: str, currency: str.contains('USD') ? 'USD' : 'EUR');
            }
          }).toList();
        }
      } catch (_) {}
    }
    return [
      const AccountModel(name: 'DB Euro', currency: 'EUR'),
      const AccountModel(name: 'Гаманець', currency: 'EUR'),
      const AccountModel(name: 'DB Business', currency: 'EUR'),
      const AccountModel(name: 'PayPal', currency: 'EUR'),
      const AccountModel(name: 'Vanda DB', currency: 'EUR'),
      const AccountModel(name: 'Bar EUR', currency: 'EUR'),
      const AccountModel(name: 'Bar USD', currency: 'USD'),
      const AccountModel(name: 'BTB USD', currency: 'USD'),
    ];
  }

  @override
  Future<void> saveAccounts(List<AccountModel> accounts) async {
    final accFile = File('${_budgetDir.path}/accounts.json');
    const encoder = JsonEncoder.withIndent('  ');
    await accFile.writeAsString(encoder.convert(accounts.map((e) => e.toJson()).toList()));
  }

  @override
  Future<void> addAccount(AccountModel account) async {
    final accounts = List<AccountModel>.from(await loadAccounts());
    if (!accounts.any((a) => a.name == account.name)) {
      accounts.add(account);
      await saveAccounts(accounts);
    }
  }

  @override
  Future<void> deleteAccount(String accountName) async {
    final accounts = List<AccountModel>.from(await loadAccounts());
    accounts.removeWhere((a) => a.name == accountName);
    await saveAccounts(accounts);
  }

  @override
  Future<RefactoringResult> refactorAccount({
    required String oldAccount,
    required String newAccount,
    bool updateHistory = true,
  }) async {
    if (updateHistory) {
      return await CategoryRefactorEngine.renameAccount(
        directory: _budgetDir,
        oldAccount: oldAccount,
        newAccount: newAccount,
      );
    } else {
      final accounts = List<AccountModel>.from(await loadAccounts());
      final idx = accounts.indexWhere((a) => a.name == oldAccount);
      if (idx != -1) {
        accounts[idx] = accounts[idx].copyWith(name: newAccount);
        await saveAccounts(accounts);
      }
      return RefactoringResult(
        oldName: oldAccount,
        newName: newAccount,
        totalFilesUpdated: 0,
        totalRecordsUpdated: 0,
        updatedFileNames: [],
      );
    }
  }

  @override
  Future<void> updateAccountOpeningBalance({
    required String monthId,
    required String accountName,
    required double openingBalance,
  }) async {
    final budget = await loadMonth(monthId);
    if (budget == null) return;
    final updatedBalances = Map<String, double>.from(budget.openingBalances);
    updatedBalances[accountName] = openingBalance;
    final updatedBudget = MonthlyBudget(
      monthId: budget.monthId,
      title: budget.title,
      exchangeRateUsdEur: budget.exchangeRateUsdEur,
      openingBalances: updatedBalances,
      transfers: budget.transfers,
      transactions: budget.transactions,
    );
    await saveMonth(updatedBudget);
  }

  String _getPreviousMonthId(String monthId) {
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    int year = int.parse(parts[0]);
    int month = int.parse(parts[1]);
    if (month == 1) {
      year--;
      month = 12;
    } else {
      month--;
    }
    return '$year-${month.toString().padLeft(2, '0')}';
  }

  String _getMonthTitle(String monthId) {
    const uaMonths = [
      '', 'Січень', 'Лютий', 'Березень', 'Квітень', 'Травень', 'Червень',
      'Липень', 'Серпень', 'Вересень', 'Жовтень', 'Листопад', 'Грудень'
    ];
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    final m = int.tryParse(parts[1]) ?? 0;
    final y = parts[0];
    if (m >= 1 && m <= 12) {
      return '${uaMonths[m]} $y';
    }
    return monthId;
  }
}
