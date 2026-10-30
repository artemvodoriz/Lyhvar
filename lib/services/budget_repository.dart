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

/// Repository for managing Markdown budget files and categories locally via dart:io.
class BudgetRepository implements IBudgetRepository {
  Directory _budgetDir;
  final Future<String?> Function()? onPickDirectory;
  final Future<Directory> Function()? onGetDefaultDirectory;
  final Future<void> Function(String path)? onPersistDirectory;
  final Future<bool> Function(String path)? onEnsurePermission;

  BudgetRepository({
    required Directory budgetDir,
    this.onPickDirectory,
    this.onGetDefaultDirectory,
    this.onPersistDirectory,
    this.onEnsurePermission,
  }) : _budgetDir = budgetDir;

  Directory get budgetDir => _budgetDir;

  void setBudgetDir(Directory dir) {
    _budgetDir = dir;
  }

  /// Lists all month IDs available in the budget directory (sorted descending).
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
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    final file = File('${_budgetDir.path}/$monthId.md');
    if (!await file.exists()) return null;
    return await MarkdownParser.loadFile(file);
  }

  /// Saves a monthly budget and automatically syncs the standalone business report.
  Future<void> saveMonth(MonthlyBudget budget) async {
    final file = File('${_budgetDir.path}/${budget.monthId}.md');
    await MarkdownParser.saveFile(file, budget);
    await syncBusinessReport(budget.monthId);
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

    final targetMonthId = newTransfer.date.length >= 7
        ? newTransfer.date.substring(0, 7)
        : monthId;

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
  }) async {
    final cats = await loadCategories();
    final idx = cats.indexWhere((c) => c.name == category);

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

      final effectiveIncome = isIncome ? true : existingCat.isIncome;
      cats[idx] = existingCat.copyWith(
        icon: icon ?? existingCat.icon,
        color: color ?? AppColors.hexForCategory(isIncome: effectiveIncome),
        isIncome: effectiveIncome,
        subcategories: currentItems,
      );
    } else {
      final subItems = <SubcategoryModel>[];
      if (subcategory != null && subcategory.isNotEmpty) {
        subItems.add(SubcategoryModel(
          name: subcategory,
          icon: subcategoryIcon,
          color: subcategoryColor ?? AppColors.hexForCategory(isIncome: isIncome),
        ));
      }
      cats.add(CategoryModel(
        name: category,
        icon: icon,
        color: color ?? AppColors.hexForCategory(isIncome: isIncome),
        isIncome: isIncome,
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
  }) async {
    final cats = await loadCategories();
    final idx = cats.indexWhere((c) => c.name == category);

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

  @override
  Future<double> getCreditPaidAmount(String creditAccountName) async {
    final months = await listAvailableMonths();
    double totalPaid = 0.0;
    for (final monthId in months) {
      final budget = await loadMonth(monthId);
      if (budget == null) continue;
      for (final tx in budget.transactions) {
        if (_isCreditPaymentFor(tx, creditAccountName)) {
          totalPaid += tx.amount.abs();
        }
      }
    }
    return totalPaid;
  }

  @override
  Future<List<BusinessAsset>> loadAssets() async {
    final assetFile = File('${_budgetDir.path}/assets.json');
    if (await assetFile.exists()) {
      try {
        final content = await assetFile.readAsString();
        final dynamic decoded = jsonDecode(content);
        if (decoded is List) {
          return decoded
              .whereType<Map<String, dynamic>>()
              .map((e) => BusinessAsset.fromJson(e))
              .toList();
        }
      } catch (_) {}
    }
    return [];
  }

  @override
  Future<void> saveAssets(List<BusinessAsset> assets) async {
    final assetFile = File('${_budgetDir.path}/assets.json');
    const encoder = JsonEncoder.withIndent('  ');
    await assetFile.writeAsString(encoder.convert(assets.map((e) => e.toJson()).toList()));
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
    await BusinessReportService.syncBusinessReport(
      budgetDir: _budgetDir,
      budget: budget,
      assets: assets,
      accounts: accounts,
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

    // Persist to config.json
    try {
      final configFile = File('config.json');
      await configFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert({'dataDirectory': dir.absolute.path}),
      );
    } catch (_) {}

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
    if (onPickDirectory == null) return false;
    final picked = await onPickDirectory!();
    if (picked != null && picked.isNotEmpty) {
      if (onEnsurePermission != null) {
        final hasPerm = await onEnsurePermission!(picked);
        if (!hasPerm) return false;
      }
      final dir = Directory(picked);
      await initializeCleanDirectory(dir);
      final res = await setDataDirectory(picked);
      if (res['success'] == true) {
        if (onPersistDirectory != null) {
          await onPersistDirectory!(picked);
        }
        return true;
      }
    }
    return false;
  }

  @override
  Future<bool> createDefaultDirectory() async {
    Directory targetDir;
    if (onGetDefaultDirectory != null) {
      targetDir = await onGetDefaultDirectory!();
    } else {
      targetDir = Directory('budget_data');
    }
    await initializeCleanDirectory(targetDir);
    final res = await setDataDirectory(targetDir.path);
    if (res['success'] == true) {
      if (onPersistDirectory != null) {
        await onPersistDirectory!(targetDir.path);
      }
      return true;
    }
    return false;
  }

  /// Initializes a clean budget directory with default starter files if they do not exist.
  static Future<void> initializeCleanDirectory(Directory dir) async {
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final categoriesFile = File('${dir.path}/categories.json');
    if (!await categoriesFile.exists()) {
      const defaultCategories = [
        {
          "name": "Продукти",
          "icon": "shopping-cart",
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
          "name": "Транспорт",
          "icon": "car",
          "color": "#F59E0B",
          "isIncome": false,
          "subcategories": []
        },
        {
          "name": "Розваги",
          "icon": "device-gamepad-2",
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
        }
      ];
      await categoriesFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(defaultCategories),
      );
    }

    final accountsFile = File('${dir.path}/accounts.json');
    if (!await accountsFile.exists()) {
      const defaultAccounts = [
        {
          "name": "Готівка",
          "currency": "UAH",
          "icon": "wallet",
          "color": "#10B981"
        },
        {
          "name": "Картка",
          "currency": "UAH",
          "icon": "credit-card",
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
