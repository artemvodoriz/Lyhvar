import 'dart:convert';
import 'dart:io';
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/category_model.dart';
import '../models/custom_svg_icon.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import 'budget_repository_interface.dart';
import 'business_report_service.dart';
import 'category_refactor_engine.dart';
import 'app_colors.dart';
import 'markdown_parser.dart';
import 'month_helper.dart';

/// Repository for managing Markdown budget files and categories locally via dart:io.
class BudgetRepository implements IBudgetRepository {
  Directory _budgetDir;
  final Future<String?> Function({String? dialogTitle})? onPickDirectory;
  final Future<Directory> Function()? onGetDefaultDirectory;
  final Future<void> Function(String path)? onPersistDirectory;
  final Future<bool> Function(String path)? onEnsurePermission;

  BudgetRepository({
    required Directory budgetDir,
    this.onPickDirectory,
    this.onGetDefaultDirectory,
    this.onPersistDirectory,
    this.onEnsurePermission,
  // ignore: prefer_initializing_formals
  }) : _budgetDir = budgetDir;

  String? _lastSafetyBackupPath;

  @override
  String? get lastSafetyBackupPath => _lastSafetyBackupPath;

  Directory get budgetDir => _budgetDir;

  void setBudgetDir(Directory dir) {
    _budgetDir = dir;
  }

  /// Lists all month IDs available in the budget directory (sorted descending).
  @override
  Future<List<String>> listAvailableMonths() async {
    try {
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
    } catch (_) {
      return [];
    }
  }

  /// Loads a specific month's budget.
  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    final file = File('${_budgetDir.path}/$monthId.md');
    if (!await file.exists()) return null;
    return await MarkdownParser.loadFile(file);
  }

  /// Creates a new empty month file with opening balances from neighboring month, saves it, and syncs business report.
  @override
  Future<MonthlyBudget> createEmptyMonth(String monthId) async {
    final file = File('${_budgetDir.path}/$monthId.md');
    if (await file.exists()) {
      final existing = await loadMonth(monthId);
      if (existing != null) return existing;
    }

    final prevMonth = MonthHelper.getPreviousMonthId(monthId);
    var prevBudget = await loadMonth(prevMonth);
    double? fallbackRate;

    if (prevBudget == null) {
      final available = await listAvailableMonths();
      // available is sorted descending (latest first).
      // Find the latest month that is chronologically prior to monthId.
      final priorMonths = available.where((m) => m.compareTo(monthId) < 0).toList();
      if (priorMonths.isNotEmpty) {
        prevBudget = await loadMonth(priorMonths.first);
      }
    }

    final accounts = await loadAccounts();

    // Active debit accounts (excluding credit accounts and archived accounts)
    final activeDebitAccounts = accounts.where((a) => !a.isCredit && !a.isArchived).toList();

    Map<String, double> opening;
    if (prevBudget != null) {
      opening = Map<String, double>.from(prevBudget.closingBalances);
      fallbackRate = prevBudget.exchangeRateUsdEur;
    } else {
      final nextMonth = MonthHelper.getNextMonthId(monthId);
      var nextBudget = await loadMonth(nextMonth);
      if (nextBudget == null) {
        final available = await listAvailableMonths();
        // Find the earliest month that is chronologically after monthId.
        final futureMonths = available.where((m) => m.compareTo(monthId) > 0).toList();
        if (futureMonths.isNotEmpty) {
          nextBudget = await loadMonth(futureMonths.last);
        }
      }

      if (nextBudget != null) {
        opening = Map<String, double>.from(nextBudget.openingBalances);
        fallbackRate = nextBudget.exchangeRateUsdEur;
      } else {
        opening = {for (final a in activeDebitAccounts) a.name: 0.0};
      }
    }

    // Never include credit or archived accounts in opening balances
    final creditAccountNames = accounts.where((a) => a.isCredit).map((a) => a.name.toLowerCase()).toSet();
    final archivedAccountNames = accounts.where((a) => a.isArchived).map((a) => a.name.toLowerCase()).toSet();
    opening.removeWhere((name, _) =>
        creditAccountNames.contains(name.toLowerCase()) ||
        archivedAccountNames.contains(name.toLowerCase()));

    // Populate missing active debit accounts with 0.0
    for (final a in activeDebitAccounts) {
      opening.putIfAbsent(a.name, () => 0.0);
    }

    final newBudget = MonthlyBudget(
      monthId: monthId,
      title: MonthHelper.getMonthTitle(monthId),
      exchangeRateUsdEur: fallbackRate ?? 0.89,
      openingBalances: opening,
      transfers: [],
      transactions: [],
      taxAllowances: [],
    );

    await saveMonth(newBudget, propagate: false);
    return newBudget;
  }

  /// Saves a monthly budget, automatically syncs the standalone business report,
  /// and propagates closing balances forward to subsequent existing months.
  @override
  Future<void> saveMonth(MonthlyBudget budget, {bool propagate = true}) async {
    final file = File('${_budgetDir.path}/${budget.monthId}.md');
    await MarkdownParser.saveFile(file, budget);
    await syncBusinessReport(budget.monthId);
    if (propagate) {
      await _propagateOpeningBalancesFrom(budget.monthId, initialBudget: budget);
    }
  }

  Future<void> _propagateOpeningBalancesFrom(
    String sourceMonthId, {
    MonthlyBudget? initialBudget,
  }) async {
    final available = await listAvailableMonths();
    final ascending = available.where((m) => m.compareTo(sourceMonthId) >= 0).toList()
      ..sort((a, b) => a.compareTo(b));
    if (ascending.length <= 1) return;

    MonthlyBudget? prevBudget = initialBudget ?? await loadMonth(ascending.first);
    if (prevBudget == null) return;

    for (int i = 1; i < ascending.length; i++) {
      final nextMonthId = ascending[i];
      final nextBudget = await loadMonth(nextMonthId);
      if (nextBudget == null) continue;

      final closing = prevBudget!.closingBalances;
      final updatedOpening = Map<String, double>.from(nextBudget.openingBalances);
      bool changed = false;

      for (final entry in closing.entries) {
        final oldVal = updatedOpening[entry.key];
        if (oldVal == null || (oldVal - entry.value).abs() > 1e-9) {
          updatedOpening[entry.key] = entry.value;
          changed = true;
        }
      }

      if (changed) {
        final updatedNext = nextBudget.copyWith(openingBalances: updatedOpening);
        await saveMonth(updatedNext, propagate: false);
        prevBudget = updatedNext;
      } else {
        prevBudget = nextBudget;
      }
    }
  }

  /// Adds a new transaction to the specified month (creates the file if not exists).
  @override
  Future<void> addTransaction({
    required String monthId,
    required TransactionItem transaction,
    bool autoRegisterCategory = false,
  }) async {
    var budget = await loadMonth(monthId);
    budget ??= await createEmptyMonth(monthId);

    final updatedTxs = List<TransactionItem>.from(budget.transactions)..add(transaction);
    budget = budget.copyWith(transactions: updatedTxs);

    await saveMonth(budget);

    final isCreditPayment = transaction.category.trim().toLowerCase().startsWith('виплата за') ||
        transaction.category.trim().toLowerCase().startsWith('payment for');
    if (autoRegisterCategory && !isCreditPayment) {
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
      if (oldTransaction.id.isNotEmpty) {
        final idIdx = txs.indexWhere((t) => t.id == oldTransaction.id);
        if (idIdx != -1) targetIndex = idIdx;
      }
      if (targetIndex >= txs.length ||
          (oldTransaction.id.isEmpty &&
              (txs[targetIndex].date != oldTransaction.date ||
                  txs[targetIndex].amount != oldTransaction.amount ||
                  txs[targetIndex].category != oldTransaction.category))) {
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

      final updatedBudget = oldBudget.copyWith(transactions: txs);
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
    if (transaction.id.isNotEmpty) {
      final idIdx = txs.indexWhere((t) => t.id == transaction.id);
      if (idIdx != -1) targetIndex = idIdx;
    }
    if (targetIndex >= txs.length ||
        (transaction.id.isEmpty &&
            (txs[targetIndex].date != transaction.date ||
                txs[targetIndex].amount != transaction.amount ||
                txs[targetIndex].category != transaction.category))) {
      targetIndex = txs.indexWhere((t) =>
          t.date == transaction.date &&
          t.amount == transaction.amount &&
          t.category == transaction.category &&
          t.account == transaction.account);
    }

    if (targetIndex != -1 && targetIndex < txs.length) {
      txs.removeAt(targetIndex);
    }

    final updatedBudget = budget.copyWith(transactions: txs);
    await saveMonth(updatedBudget);
  }

  /// Adds a new transfer to the specified month.
  @override
  Future<void> addTransfer({
    required String monthId,
    required TransferItem transfer,
  }) async {
    var budget = await loadMonth(monthId);
    budget ??= await createEmptyMonth(monthId);

    final updatedTransfers = List<TransferItem>.from(budget.transfers)..add(transfer);
    budget = budget.copyWith(transfers: updatedTransfers);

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

    final targetMonthId = newTransfer.date.length >= 7
        ? newTransfer.date.substring(0, 7)
        : monthId;

    if (targetMonthId == monthId) {
      final trs = List<TransferItem>.from(oldBudget.transfers);
      int targetIndex = transferIndex;
      if (oldTransfer.id.isNotEmpty) {
        final idIdx = trs.indexWhere((t) => t.id == oldTransfer.id);
        if (idIdx != -1) targetIndex = idIdx;
      }
      if (targetIndex >= trs.length ||
          (oldTransfer.id.isEmpty &&
              (trs[targetIndex].date != oldTransfer.date ||
                  trs[targetIndex].amount != oldTransfer.amount ||
                  trs[targetIndex].fromAccount != oldTransfer.fromAccount))) {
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

      final updatedBudget = oldBudget.copyWith(transfers: trs);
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
    if (transfer.id.isNotEmpty) {
      final idIdx = trs.indexWhere((t) => t.id == transfer.id);
      if (idIdx != -1) targetIndex = idIdx;
    }
    if (targetIndex >= trs.length ||
        (transfer.id.isEmpty &&
            (trs[targetIndex].date != transfer.date ||
                trs[targetIndex].amount != transfer.amount ||
                trs[targetIndex].fromAccount != transfer.fromAccount))) {
      targetIndex = trs.indexWhere((t) =>
          t.date == transfer.date &&
          t.amount == transfer.amount &&
          t.fromAccount == transfer.fromAccount &&
          t.toAccount == transfer.toAccount);
    }

    if (targetIndex != -1 && targetIndex < trs.length) {
      trs.removeAt(targetIndex);
    }

    final updatedBudget = budget.copyWith(transfers: trs);
    await saveMonth(updatedBudget);
  }

  static List<CategoryModel> get defaultTransferCategories => CategoryModel.defaultTransferCategories;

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

  /// Persists categories list to categories.json.
  @override
  Future<void> saveCategories(List<CategoryModel> categories) async {
    final catFile = File('${_budgetDir.path}/categories.json');
    final listJson = categories.map((c) => c.toJson()).toList();
    await catFile.writeAsString(const JsonEncoder.withIndent('  ').convert(listJson));
  }

  /// Adds or updates a category and optional subcategory, maintaining custom order and icons/colors.
  @override
  Future<void> registerCategory({
    required String category,
    String? subcategory,
    String? icon,
    String? color,
    String? subcategoryIcon,
    String? subcategoryColor,
    bool isIncome = false,
    bool isTransfer = false,
  }) async {
    final cats = await loadCategories();
    final idx = cats.indexWhere((c) =>
        c.name == category &&
        c.isIncome == isIncome &&
        c.isTransfer == isTransfer);

    if (idx != -1) {
      final existingCat = cats[idx];
      var currentItems = List<SubcategoryModel>.from(existingCat.subcategoryItems);

      if (subcategory != null && subcategory.isNotEmpty) {
        final subIdx = currentItems.indexWhere((s) => s.name == subcategory);
        if (subIdx == -1) {
          currentItems.add(SubcategoryModel(
            name: subcategory,
            icon: subcategoryIcon,
            color: subcategoryColor,
          ));
        } else if (subcategoryIcon != null || subcategoryColor != null) {
          currentItems[subIdx] = currentItems[subIdx].copyWith(
            icon: subcategoryIcon ?? currentItems[subIdx].icon,
            color: subcategoryColor ?? currentItems[subIdx].color,
          );
        }
      }

      cats[idx] = existingCat.copyWith(
        icon: icon ?? existingCat.icon,
        color: color ?? AppColors.hexForCategory(isIncome: isIncome, isTransfer: isTransfer),
        isIncome: isIncome,
        isTransfer: isTransfer,
        subcategories: currentItems,
      );
    } else {
      final subItems = <SubcategoryModel>[];
      if (subcategory != null && subcategory.isNotEmpty) {
        subItems.add(SubcategoryModel(
          name: subcategory,
          icon: subcategoryIcon,
          color: subcategoryColor ?? AppColors.hexForCategory(isIncome: isIncome, isTransfer: isTransfer),
        ));
      }
      cats.add(CategoryModel(
        name: category,
        icon: icon,
        color: color ?? AppColors.hexForCategory(isIncome: isIncome, isTransfer: isTransfer),
        isIncome: isIncome,
        isTransfer: isTransfer,
        subcategories: subItems,
      ));
    }

    await saveCategories(cats);
  }

  @override
  Future<void> deleteCategory({
    required String category,
    String? subcategory,
    bool deleteFromHistory = false,
    bool? isIncome,
    bool? isTransfer,
  }) async {
    final cats = await loadCategories();
    final idx = cats.indexWhere((c) =>
        c.name == category &&
        (isIncome == null || c.isIncome == isIncome) &&
        (isTransfer == null || c.isTransfer == isTransfer));

    if (idx != -1) {
      if (subcategory != null && subcategory.isNotEmpty) {
        final currentSubs = List<SubcategoryModel>.from(cats[idx].subcategoryItems)
          ..removeWhere((s) => s.name == subcategory);
        cats[idx] = cats[idx].copyWith(subcategories: currentSubs);
      } else {
        cats.removeAt(idx);
      }
      await saveCategories(cats);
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
    await saveCategories(reordered);
  }

  /// Performs refactoring of a category across all .md files and categories.json.
  @override
  Future<RefactoringResult> refactorCategory({
    required String oldCategory,
    required String newCategory,
    String? oldSubcategory,
    String? newSubcategory,
    bool clearSubcategories = false,
    bool? isIncome,
    bool? isTransfer,
  }) async {
    return await CategoryRefactorEngine.renameCategory(
      directory: _budgetDir,
      oldCategory: oldCategory,
      newCategory: newCategory,
      oldSubcategory: oldSubcategory,
      newSubcategory: newSubcategory,
      clearSubcategories: clearSubcategories,
      isIncome: isIncome,
      isTransfer: isTransfer,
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
  Future<AccountUsageAudit> auditAccountUsage(String accountName) async {
    return await CategoryRefactorEngine.auditAccountUsage(
      directory: _budgetDir,
      accountName: accountName,
    );
  }

  @override
  Future<RefactoringResult> deleteAccount(
    String accountName, {
    AccountDeleteMode mode = AccountDeleteMode.cleanOnly,
    String? targetAccount,
  }) async {
    final result = await CategoryRefactorEngine.deleteAccount(
      directory: _budgetDir,
      accountName: accountName,
      mode: mode,
      targetAccount: targetAccount,
    );
    for (final monthFileName in result.updatedFileNames) {
      final mId = monthFileName.replaceAll('.md', '');
      try {
        await syncBusinessReport(mId);
      } catch (_) {}
    }
    return result;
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
    final updatedBudget = budget.copyWith(openingBalances: updatedBalances);
    await saveMonth(updatedBudget);
  }

  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async {
    final months = await listAvailableMonths();
    double totalPaid = 0.0;
    for (final monthId in months) {
      if (upToMonthId != null && monthId.compareTo(upToMonthId) > 0) {
        continue;
      }
      final budget = await loadMonth(monthId);
      if (budget == null) continue;
      for (final tx in budget.transactions) {
        if (_isCreditPaymentFor(tx, creditAccountName)) {
          totalPaid += tx.amount.abs();
        }
      }
      for (final tr in budget.transfers) {
        if (tr.toAccount == creditAccountName) {
          totalPaid += tr.amount.abs();
        }
      }
    }
    return totalPaid;
  }

  Future<Map<String, ({String first, String last})>> _scanCreditPaymentMonths() async {
    final months = await listAvailableMonths();
    // listAvailableMonths is sorted descending; sort ascending for chronological order
    final sortedMonths = List<String>.from(months)..sort();
    final accounts = await loadAccounts();
    final creditAccounts = accounts.where((a) => a.isCredit).toList();
    if (creditAccounts.isEmpty) return {};

    final Map<String, String> firstMonths = {};
    final Map<String, String> lastMonths = {};

    for (final acc in creditAccounts) {
      if (acc.creditStartMonth != null && acc.creditStartMonth!.isNotEmpty) {
        firstMonths[acc.name] = acc.creditStartMonth!;
      }
    }

    for (final monthId in sortedMonths) {
      final budget = await loadMonth(monthId);
      if (budget == null) continue;

      for (final acc in creditAccounts) {
        bool hasPayment = false;
        for (final tx in budget.transactions) {
          if (BusinessReportService.findLinkedCreditAccount(tx, [acc]) != null ||
              _isCreditPaymentFor(tx, acc.name) ||
              tx.account == acc.name) {
            hasPayment = true;
            break;
          }
        }
        if (!hasPayment) {
          for (final tr in budget.transfers) {
            if (tr.toAccount == acc.name || tr.fromAccount == acc.name) {
              hasPayment = true;
              break;
            }
          }
        }
        if (hasPayment) {
          if (!firstMonths.containsKey(acc.name)) {
            firstMonths[acc.name] = monthId;
          }
          lastMonths[acc.name] = monthId;
        }
      }
    }

    final Map<String, ({String first, String last})> result = {};
    for (final accName in firstMonths.keys) {
      result[accName] = (
        first: firstMonths[accName]!,
        last: lastMonths[accName] ?? firstMonths[accName]!,
      );
    }
    return result;
  }

  @override
  Future<Map<String, String>> getCreditFirstPaymentMonths() async {
    final ranges = await _scanCreditPaymentMonths();
    return ranges.map((k, v) => MapEntry(k, v.first));
  }

  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async {
    final ranges = await _scanCreditPaymentMonths();
    return ranges.map((k, v) => MapEntry(k, v.last));
  }

  @override
  Future<Map<String, String>> getCreditFirstBusinessMonths() async {
    final months = await listAvailableMonths();
    // listAvailableMonths is sorted descending; sort ascending for chronological order
    final sortedMonths = List<String>.from(months)..sort();
    final accounts = await loadAccounts();
    final creditAccounts = accounts.where((a) => a.isCredit).toList();
    if (creditAccounts.isEmpty) return {};

    final accountMap = {for (final a in accounts) a.name: a};
    final Map<String, String> firstMonths = {};

    for (final monthId in sortedMonths) {
      final budget = await loadMonth(monthId);
      if (budget == null) continue;

      for (final tx in budget.transactions) {
        if (!tx.isExpense) continue;
        if (!BusinessReportService.isTransactionBusiness(tx, accountMap)) continue;

        final creditAcc = BusinessReportService.findLinkedCreditAccount(tx, accounts);
        if (creditAcc != null && !firstMonths.containsKey(creditAcc.name)) {
          firstMonths[creditAcc.name] = monthId;
        }
      }
    }
    return firstMonths;
  }

  @override
  Future<List<BusinessAsset>> loadAssets() async {
    // 1. Prioritize clean Markdown file in the business section
    final mdFile = File('${_budgetDir.path}/business/assets.md');
    if (await mdFile.exists()) {
      try {
        final content = await mdFile.readAsString();
        final assets = BusinessAsset.parseMarkdown(content);
        if (assets.isNotEmpty) return assets;
      } catch (_) {}
    }

    // 2. Fallback / migration from legacy assets.json
    final jsonFile = File('${_budgetDir.path}/assets.json');
    if (await jsonFile.exists()) {
      try {
        final content = await jsonFile.readAsString();
        final dynamic decoded = jsonDecode(content);
        if (decoded is List) {
          final list = decoded
              .whereType<Map<String, dynamic>>()
              .map((e) => BusinessAsset.fromJson(e))
              .toList();
          if (list.isNotEmpty) {
            // Auto-migrate to business/assets.md
            await saveAssets(list);
          }
          return list;
        }
      } catch (_) {}
    }
    return [];
  }

  @override
  Future<void> saveAssets(List<BusinessAsset> assets) async {
    final businessDir = Directory('${_budgetDir.path}/business');
    if (!await businessDir.exists()) {
      await businessDir.create(recursive: true);
    }

    // 1. Save to human-readable Markdown file in business directory
    final mdFile = File('${businessDir.path}/assets.md');
    await mdFile.writeAsString(BusinessAsset.serializeList(assets));

    // 2. Keep JSON mirror for backward compatibility
    final jsonFile = File('${_budgetDir.path}/assets.json');
    const encoder = JsonEncoder.withIndent('  ');
    await jsonFile.writeAsString(encoder.convert(assets.map((e) => e.toJson()).toList()));
  }

  @override
  Future<void> addAsset(BusinessAsset asset) async {
    final assets = List<BusinessAsset>.from(await loadAssets());
    final index = assets.indexWhere((a) => a.id == asset.id);
    if (index >= 0) {
      assets[index] = asset;
    } else {
      assets.add(asset);
    }
    await saveAssets(assets);
  }

  @override
  Future<void> deleteAsset(String assetId) async {
    final assets = List<BusinessAsset>.from(await loadAssets());
    assets.removeWhere((a) => a.id == assetId);
    await saveAssets(assets);
  }

  @override
  Future<void> syncBusinessReport(String monthId) async {
    final budget = await loadMonth(monthId);
    if (budget == null) return;
    final assets = await loadAssets();
    final accounts = await loadAccounts();
    final creditFirstMonths = await getCreditFirstBusinessMonths();
    await BusinessReportService.syncBusinessReport(
      budgetDir: _budgetDir,
      budget: budget,
      assets: assets,
      accounts: accounts,
      creditFirstMonths: creditFirstMonths,
    );
  }

  bool _isCreditPaymentFor(TransactionItem tx, String creditAccountName) {
    final cat = tx.category.trim().toLowerCase();
    final sub = tx.subcategory.trim().toLowerCase();
    final target = creditAccountName.trim().toLowerCase();
    if (sub.isNotEmpty && sub == target) return true;
    if (cat == 'виплата за $target' || cat == 'payment for $target') return true;
    if ((cat == 'виплата за' || cat == 'payment for') && sub == target) return true;
    if (cat.startsWith('виплата за ') || cat.startsWith('payment for ')) {
      return cat.endsWith(target);
    }
    return false;
  }

  @override
  Future<String> getDataDirectory() async {
    return _budgetDir.absolute.path;
  }

  @override
  Future<Map<String, dynamic>> setDataDirectory(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return {'success': false, 'error': 'Шлях не може бути порожнім'};
    }

    final dir = Directory(trimmed);
    if (!await dir.exists()) {
      try {
        await dir.create(recursive: true);
      } catch (e) {
        return {
          'success': false,
          'error': 'Не вдалося створити або відкрити папку: $e',
        };
      }
    }

    _budgetDir = dir;

    // Persist to config.json or custom persister
    if (onPersistDirectory != null) {
      try {
        await onPersistDirectory!(dir.absolute.path);
      } catch (_) {}
    } else {
      try {
        final configFile = File('config.json');
        await configFile.writeAsString(
          const JsonEncoder.withIndent('  ').convert({'dataDirectory': dir.absolute.path}),
        );
      } catch (_) {}
    }

    final months = await listAvailableMonths();
    final hasCategories = await File('${dir.path}/categories.json').exists();
    final hasAccounts = await File('${dir.path}/accounts.json').exists();
    final hasCustomIcons = await File('${dir.path}/custom_icons.json').exists();

    return {
      'success': true,
      'dataDirectory': dir.absolute.path,
      'monthsCount': months.length,
      'hasCategories': hasCategories,
      'hasAccounts': hasAccounts,
      'hasCustomIcons': hasCustomIcons,
    };
  }

  @override
  Future<bool> pickDirectoryOnDevice() async {
    try {
      if (onPickDirectory == null) return false;
      final picked = await onPickDirectory!(
        dialogTitle: 'Оберіть наявну папку з даними Lyhvar',
      );
      if (picked != null && picked.trim().isNotEmpty) {
        final cleanPicked = picked.trim();
        if (onEnsurePermission != null) {
          final hasPerm = await onEnsurePermission!(cleanPicked);
          if (!hasPerm) return false;
        }
        final dir = Directory(cleanPicked);
        await initializeCleanDirectory(dir);
        final res = await setDataDirectory(cleanPicked);
        if (res['success'] == true) {
          if (onPersistDirectory != null) {
            await onPersistDirectory!(cleanPicked);
          }
          return true;
        }
      }
    } catch (e) {
      stderr.writeln('Error picking database directory: $e');
    }
    return false;
  }

  @override
  Future<bool> createDefaultDirectory({String? mainCurrency}) async {
    try {
      String? picked;
      if (onPickDirectory != null) {
        picked = await onPickDirectory!(
          dialogTitle: 'Оберіть папку або диск, де створити базу Lyhvar',
        );
      } else if (onGetDefaultDirectory != null) {
        final targetDir = await onGetDefaultDirectory!();
        picked = targetDir.path;
      }

      if (picked == null || picked.trim().isEmpty) {
        return false;
      }

      final cleanPicked = picked.trim();
      final hasLyhvarFiles = await File('$cleanPicked/categories.json').exists();
      final isLyhvarFolder = cleanPicked.endsWith('/Lyhvar') ||
          cleanPicked.endsWith('\\Lyhvar') ||
          cleanPicked.endsWith('/budget_data') ||
          cleanPicked.endsWith('\\budget_data');

      final String targetPath;
      if (hasLyhvarFiles || isLyhvarFolder) {
        targetPath = cleanPicked;
      } else {
        targetPath = '$cleanPicked/Lyhvar';
      }

      if (onEnsurePermission != null) {
        final hasPerm = await onEnsurePermission!(targetPath);
        if (!hasPerm) return false;
      }

      final targetDir = Directory(targetPath);
      await initializeCleanDirectory(targetDir, mainCurrency: mainCurrency);
      final res = await setDataDirectory(targetDir.path);
      if (res['success'] == true) {
        if (onPersistDirectory != null) {
          await onPersistDirectory!(targetDir.path);
        }
        return true;
      }
    } catch (e) {
      stderr.writeln('Error creating database directory: $e');
    }
    return false;
  }

  /// Initializes a clean budget directory with default starter files if they do not exist.
  static Future<void> initializeCleanDirectory(Directory dir, {String? mainCurrency}) async {
    final resolvedCurrency = (mainCurrency ?? 'UAH').trim().toUpperCase();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final categoriesFile = File('${dir.path}/categories.json');
    if (!await categoriesFile.exists()) {
      const defaultCategories = [
        {
          "name": "Продукти",
          "icon": "shopping_cart",
          "color": "#3B82F6",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Житло",
          "icon": "home",
          "color": "#10B981",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Комунальні платежі",
          "icon": "receipt_2",
          "color": "#38BDF8",
          "isIncome": false,
          "subcategories": [
            {"name": "Електрика", "icon": "bolt"},
            {"name": "Опалення", "icon": "flame"},
            {"name": "Інтернет", "icon": "wifi"},
            {"name": "Вода", "icon": "droplet"}
          ]
        },
        {
          "name": "Транспорт",
          "icon": "car",
          "color": "#F59E0B",
          "isIncome": false,
          "subcategories": [
            {"name": "Паливо", "icon": "gas_station"},
            {"name": "Обслуговування", "icon": "engine"},
            {"name": "Страхування", "icon": "shield_check"},
            {"name": "Ремонт", "icon": "tool"}
          ]
        },
        {
          "name": "Подорожі",
          "icon": "plane",
          "color": "#14B8A6",
          "isIncome": false,
          "subcategories": [
            {"name": "Автобус", "icon": "bus"},
            {"name": "Потяг", "icon": "train"},
            {"name": "Таксі", "icon": "car"}
          ]
        },
        {
          "name": "Розваги",
          "icon": "device_gamepad_2",
          "color": "#8B5CF6",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Зарплата",
          "icon": "cash",
          "color": "#10B981",
          "isIncome": true,
          "subcategories": []
        },
        {
          "name": "Подарунки",
          "icon": "gift",
          "color": "#10B981",
          "isIncome": true,
          "subcategories": []
        },
        {
          "name": "Трансфер коштів",
          "icon": "arrows_left_right",
          "color": "#3B82F6",
          "isTransfer": true,
          "subcategories": []
        },
        {
          "name": "Продаж валюти",
          "icon": "currency_dollar",
          "color": "#3B82F6",
          "isTransfer": true,
          "subcategories": []
        },
        {
          "name": "Отримання готівки",
          "icon": "cash",
          "color": "#3B82F6",
          "isTransfer": true,
          "subcategories": []
        },
        {
          "name": "Поповнення рахунку",
          "icon": "credit_card",
          "color": "#3B82F6",
          "isTransfer": true,
          "subcategories": []
        }
      ];
      await categoriesFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(defaultCategories),
      );
    }

    final accountsFile = File('${dir.path}/accounts.json');
    if (!await accountsFile.exists()) {
      final defaultAccounts = [
        {
          "name": "Готівка",
          "currency": resolvedCurrency,
          "icon": "wallet",
          "color": "#10B981",
          "isCash": true
        },
        {
          "name": "Картка",
          "currency": resolvedCurrency,
          "icon": "credit_card",
          "color": "#3B82F6"
        }
      ];
      await accountsFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(defaultAccounts),
      );
    }

    final customIconsFile = File('${dir.path}/custom_icons.json');
    if (!await customIconsFile.exists()) {
      await customIconsFile.writeAsString('[]');
    }

    try {
      final files = dir.listSync();
      final hasMd = files.any((f) => f is File && f.path.endsWith('.md'));
      if (!hasMd) {
        final now = DateTime.now();
        final mId = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        const ukrMonths = [
          '', 'Січень', 'Лютий', 'Березень', 'Квітень', 'Травень', 'Червень',
          'Липень', 'Серпень', 'Вересень', 'Жовтень', 'Листопад', 'Грудень'
        ];
        final title = '${ukrMonths[now.month]} ${now.year}';
        final initialContent = '''---
month: "$mId"
title: "$title"
exchangeRateUsdEur: 0.89
openingBalances:
  "Готівка": 0.0
  "Картка": 0.0
---

# Залишки на початок місяця
- Готівка: 0.00 UAH
- Картка: 0.00 UAH

# Трансфери між рахунками
| Дата | Звідки | Куди | Сума списання | Сума зарахування | Тип | Коментар |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |

# Транзакції
| Дата | Категорія | Підкатегорія | Опис | Рахунок | Сума | Валюта |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |

# Залишки на кінець місяця
- Готівка: 0.00 UAH
- Картка: 0.00 UAH
''';
        final monthFile = File('${dir.path}/$mId.md');
        await monthFile.writeAsString(initialContent);
      }
    } catch (_) {}
  }

  /// Loads custom SVG icons from custom_icons.json.
  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async {
    final file = File('${_budgetDir.path}/custom_icons.json');
    if (await file.exists()) {
      try {
        final content = await file.readAsString();
        final dynamic decoded = jsonDecode(content);
        if (decoded is List) {
          bool needsMigration = false;
          final icons = decoded.map((e) {
            final map = e as Map<String, dynamic>;
            if (map['category'] != CustomSvgIcon.defaultCategory) {
              needsMigration = true;
            }
            return CustomSvgIcon.fromJson(map);
          }).toList();

          if (needsMigration) {
            await saveCustomIcons(icons);
          }
          return icons;
        }
      } catch (_) {}
    }
    return [];
  }

  /// Persists custom SVG icons to custom_icons.json.
  @override
  Future<void> saveCustomIcons(List<CustomSvgIcon> icons) async {
    final file = File('${_budgetDir.path}/custom_icons.json');
    final listJson = icons.map((i) => i.toJson()).toList();
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(listJson));
  }

  /// Fetches raw SVG text from a web URL (http/https) or reads it from a local file path.
  @override
  Future<String?> fetchSvgFromAddress(String address) async {
    final trimmed = address.trim();
    if (trimmed.isEmpty) return null;

    final extractedHref = CustomSvgIcon.extractHrefUrl(trimmed);
    final target = extractedHref ?? trimmed;

    if (target.startsWith('http://') || target.startsWith('https://')) {
      try {
        final client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 10);
        final request = await client.getUrl(Uri.parse(target));
        request.headers.set('User-Agent', 'LyhvarBudgetApp/1.0');
        final response = await request.close();
        if (response.statusCode == HttpStatus.ok) {
          final bytes = await response.fold<List<int>>([], (acc, b) => acc..addAll(b));
          client.close();
          return utf8.decode(bytes, allowMalformed: true);
        }
        client.close();
      } catch (_) {}
      return null;
    }

    try {
      var filePath = target;
      if (filePath.startsWith('file://')) {
        filePath = Uri.parse(filePath).toFilePath();
      }
      final file = File(filePath);
      if (await file.exists()) {
        return await file.readAsString();
      }
    } catch (_) {}

    return null;
  }

  static Future<Directory> resolveInitialBudgetDir({String fallbackPath = 'budget_data'}) async {
    try {
      final configFile = File('config.json');
      if (await configFile.exists()) {
        final content = await configFile.readAsString();
        final dynamic data = jsonDecode(content);
        if (data is Map && data['dataDirectory'] != null) {
          final dirPath = data['dataDirectory'].toString();
          final dir = Directory(dirPath);
          if (await dir.exists()) return dir;
        }
      }
    } catch (_) {}
    return Directory(fallbackPath);
  }



  @override
  Future<Map<String, dynamic>> exportSqliteBackup({String? targetDirectoryPath}) async {
    return {'success': false, 'error': 'SQLite не використовується в файловому репозиторії'};
  }

  @override
  Future<Map<String, dynamic>> exportMarkdownBackup({
    String? targetDirectoryPath,
    List<String>? monthIds,
  }) async {
    try {
      final dirPath = targetDirectoryPath ?? (onPickDirectory != null ? await onPickDirectory!() : null);
      if (dirPath == null || dirPath.isEmpty) return {'success': false, 'cancelled': true};
      final targetDir = Directory(dirPath);
      if (!await targetDir.exists()) await targetDir.create(recursive: true);

      final monthsToExport = monthIds ?? await listAvailableMonths();
      int count = 0;
      for (final mId in monthsToExport) {
        final b = await loadMonth(mId);
        if (b != null) {
          final f = File('${targetDir.path}/$mId.md');
          await f.writeAsString(MarkdownParser.serialize(b));
          count++;
        }
      }

      // Copy metadata files if present
      for (final metaName in ['accounts.json', 'categories.json', 'assets.json', 'custom_icons.json']) {
        final src = File('${budgetDir.path}/$metaName');
        if (await src.exists()) {
          await src.copy('${targetDir.path}/$metaName');
        }
      }

      // Copy business files if present
      final srcBusiness = Directory('${budgetDir.path}/business');
      if (await srcBusiness.exists()) {
        final targetBusiness = Directory('${targetDir.path}/business');
        if (!await targetBusiness.exists()) await targetBusiness.create(recursive: true);
        await for (final entity in srcBusiness.list()) {
          if (entity is File && entity.path.endsWith('.md')) {
            final fileName = entity.uri.pathSegments.last;
            await entity.copy('${targetBusiness.path}/$fileName');
          }
        }
      }

      final assets = await loadAssets();
      if (assets.isNotEmpty) {
        final targetBusiness = Directory('${targetDir.path}/business');
        if (!await targetBusiness.exists()) await targetBusiness.create(recursive: true);
        final assetsMdFile = File('${targetBusiness.path}/assets.md');
        if (!await assetsMdFile.exists()) {
          await assetsMdFile.writeAsString(BusinessAsset.serializeList(assets));
        }
      }
      return {'success': true, 'exportedCount': count, 'directory': targetDir.path};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> saveExportedFile({
    required List<int> bytes,
    required String fileName,
    String? targetDirectoryPath,
  }) async {
    try {
      final dirPath = targetDirectoryPath ?? (onPickDirectory != null ? await onPickDirectory!(dialogTitle: 'Оберіть папку для збереження Excel-звіту') : null);
      if (dirPath == null || dirPath.isEmpty) return {'success': false, 'cancelled': true};
      final targetDir = Directory(dirPath);
      if (!await targetDir.exists()) await targetDir.create(recursive: true);

      final file = File('${targetDir.path}/$fileName');
      await file.writeAsBytes(bytes);
      return {'success': true, 'path': file.path, 'fileName': fileName};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> importSqliteBackup({String? sourceFilePath}) async {
    return {
      'success': false,
      'error': 'Операція підтримується тільки для бази даних SQLite',
    };
  }

  @override
  Future<Map<String, dynamic>> importMarkdownBackup({String? sourceDirectoryPath}) async {
    try {
      final picked = sourceDirectoryPath ?? (onPickDirectory != null ? await onPickDirectory!(dialogTitle: 'Оберіть папку Markdown для імпорту') : null);
      if (picked == null || picked.isEmpty) return {'success': false, 'cancelled': true};
      final sourceDir = Directory(picked);
      if (!await sourceDir.exists()) return {'success': false, 'error': 'Папка не існує'};

      int imported = 0;
      await for (final entity in sourceDir.list()) {
        if (entity is File && entity.path.endsWith('.md')) {
          final fileName = entity.uri.pathSegments.last;
          await entity.copy('${_budgetDir.path}/$fileName');
          imported++;
        }
      }
      return {'success': true, 'importedCount': imported};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> exportEncryptedBackup({
    required String password,
    String? targetDirectoryPath,
  }) async =>
      {'success': false, 'error': 'Операція підтримується тільки для бази даних SQLite'};

  @override
  Future<Map<String, dynamic>> inspectEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async =>
      {'success': false, 'error': 'Операція підтримується тільки для бази даних SQLite'};

  @override
  Future<Map<String, dynamic>> restoreEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async =>
      {'success': false, 'error': 'Операція підтримується тільки для бази даних SQLite'};

  @override
  Future<bool> isDatabaseActive() async {
    try {
      final months = await listAvailableMonths();
      if (months.isNotEmpty) return true;
      final accounts = await loadAccounts();
      return accounts.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> disconnectDatabase() async => false;

  @override
  Future<bool> reconnectPreviousDatabase() async => false;

  @override
  Future<Map<String, dynamic>?> getPreviousDatabaseInfo() async => null;

  @override
  Future<List<Map<String, dynamic>>> listLocalBackups() async => const [];

  @override
  Future<Map<String, dynamic>> restoreFromLocalBackup(String backupPath) async =>
      {'success': false, 'error': 'Операція підтримується тільки для бази даних SQLite'};

  @override
  void setSyncDisabledCallback(void Function()? callback) {}

  @override
  Future<String?> getDatabaseMainCurrency() async => null;

  @override
  Future<void> setDatabaseMainCurrency(String code) async {}

  @override
  Future<String> syncMainCurrencyFromDatabase() async => '';
}
