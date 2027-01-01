import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import '../database/app_database.dart';
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/category_model.dart';
import '../models/custom_svg_icon.dart';
import '../models/monthly_budget.dart';
import '../models/tax_allowance_item.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import 'budget_repository_interface.dart';
import 'business_report_service.dart';
import 'category_refactor_engine.dart';
import 'currency_rate_service.dart';
import 'database_safety_service.dart';
import 'drift_migration_service.dart';
import 'encrypted_backup_service.dart';
import 'markdown_parser.dart';
import 'month_helper.dart';
import 'record_id.dart';
import 'sync_merge_engine.dart';


part 'sqlite_budget_categories_accounts.dart';
part 'sqlite_budget_assets_icons.dart';
part 'sqlite_budget_backup_lifecycle.dart';

typedef BudgetMutationListener = void Function();


/// Shared state and lifecycle hooks for [SqliteBudgetRepository] mixins.
abstract class _SqliteBudgetRepositoryBase implements IBudgetRepository, IAnnualSummaryRepository {
  final AppDatabase db;
  final File? databaseFile;
  Directory? _customDataDir;
  Directory? get customDataDir => _customDataDir;
  final Future<String?> Function({String? dialogTitle})? onPickDirectory;
  final Future<String?> Function({String? dialogTitle, List<String>? allowedExtensions})? onPickFile;
  final Future<Directory> Function()? onGetDefaultDirectory;
  final Future<void> Function(String path)? onPersistDirectory;
  final Future<bool> Function(String path)? onEnsurePermission;

  final List<BudgetMutationListener> _mutationListeners = [];
  bool _isClosed = false;
  Future<void>? _reconcileFuture;
  void addMutationListener(BudgetMutationListener listener) => _mutationListeners.add(listener);
  void removeMutationListener(BudgetMutationListener listener) => _mutationListeners.remove(listener);

  /// Gracefully closes the underlying Drift database and its background isolate
  /// before VM shutdown to prevent native sqlite3 finalizer crashes on macOS exit.
  Future<void> close() async {
    if (_isClosed) return;
    _isClosed = true;
    _mutationListeners.clear();
    try {
      await db.close();
    } catch (_) {}
  }

  void notifyDataMutation() {
    for (final l in List.of(_mutationListeners)) {
      try {
        l();
      } catch (_) {}
    }
  }

  _SqliteBudgetRepositoryBase({
    required this.db,
    Directory? customDataDir,
    this.databaseFile,
    this.onPickDirectory,
    this.onPickFile,
    this.onGetDefaultDirectory,
    this.onPersistDirectory,
    this.onEnsurePermission,
  }) {
    _customDataDir = customDataDir;
  }


  Future<void> _propagateOpeningBalancesFrom(String sourceMonthId);
}

/// SQLite implementation of [IBudgetRepository] powered by Drift.
class SqliteBudgetRepository extends _SqliteBudgetRepositoryBase
    with
        _SqliteCategoriesAccountsMixin,
        _SqliteAssetsIconsMixin,
        _SqliteBackupLifecycleMixin {
  SqliteBudgetRepository({
    required super.db,
    super.customDataDir,
    super.databaseFile,
    super.onPickDirectory,
    super.onPickFile,
    super.onGetDefaultDirectory,
    super.onPersistDirectory,
    super.onEnsurePermission,
  });

  static List<AccountModel> defaultCleanAccountsForCurrency(String currency) {
    final code = currency.trim().toUpperCase();
    return [
      AccountModel(
        name: 'Картка',
        currency: code,
        icon: 'credit_card',
        color: '#3B82F6',
      ),
      AccountModel(
        name: 'Готівка',
        currency: code,
        icon: 'wallet',
        color: '#10B981',
        isCash: true,
      ),
    ];
  }

  static List<AccountModel> get defaultCleanAccounts => defaultCleanAccountsForCurrency('EUR');

  static List<CategoryModel> get defaultCleanCategories => [
    CategoryModel(name: 'Продукти', icon: 'shopping_cart', color: '#3B82F6', isIncome: false),
    CategoryModel(name: 'Житло', icon: 'home', color: '#10B981', isIncome: false),
    CategoryModel(
      name: 'Комунальні платежі',
      icon: 'receipt_2',
      color: '#38BDF8',
      isIncome: false,
      subcategories: const [
        SubcategoryModel(name: 'Електрика', icon: 'bolt'),
        SubcategoryModel(name: 'Опалення', icon: 'flame'),
        SubcategoryModel(name: 'Інтернет', icon: 'wifi'),
        SubcategoryModel(name: 'Вода', icon: 'droplet'),
      ],
    ),
    CategoryModel(
      name: 'Транспорт',
      icon: 'car',
      color: '#F59E0B',
      isIncome: false,
      subcategories: const [
        SubcategoryModel(name: 'Паливо', icon: 'gas_station'),
        SubcategoryModel(name: 'Обслуговування', icon: 'engine'),
        SubcategoryModel(name: 'Страхування', icon: 'shield_check'),
        SubcategoryModel(name: 'Ремонт', icon: 'tool'),
      ],
    ),
    CategoryModel(
      name: 'Подорожі',
      icon: 'plane',
      color: '#14B8A6',
      isIncome: false,
      subcategories: const [
        SubcategoryModel(name: 'Автобус', icon: 'bus'),
        SubcategoryModel(name: 'Потяг', icon: 'train'),
        SubcategoryModel(name: 'Таксі', icon: 'car'),
      ],
    ),
    CategoryModel(name: 'Розваги', icon: 'device_gamepad_2', color: '#8B5CF6', isIncome: false),
    CategoryModel(name: 'Зарплата', icon: 'cash', color: '#10B981', isIncome: true),
    CategoryModel(name: 'Подарунки', icon: 'gift', color: '#10B981', isIncome: true),
    ...CategoryModel.defaultTransferCategories,
  ];


  @override
  Future<List<String>> listAvailableMonths() async {
    final query = db.select(db.months)
      ..where((t) => t.isDeleted.equals(false))
      ..orderBy([(t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc)]);
    final rows = await query.get();
    return rows.map((r) => r.id).toList();
  }

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    await _ensureReconciled();
    return _loadMonthRaw(monthId);
  }

  Future<void> _ensureReconciled() {
    return _reconcileFuture ??= reconcileStaleOpeningBalances();
  }

  /// Reconciles opening balances for any existing subsequent month whose
  /// preceding month was modified more recently than the subsequent month's
  /// opening balances (e.g. when a future month was pre-created early or
  /// earlier-month edits arrived via sync).
  Future<void> reconcileStaleOpeningBalances() async {
    final available = await listAvailableMonths();
    if (available.length <= 1) return;

    final ascending = List<String>.from(available)..sort((a, b) => a.compareTo(b));
    final now = DateTime.now().millisecondsSinceEpoch;

    MonthlyBudget? prevBudget = await _loadMonthRaw(ascending.first);
    for (int i = 1; i < ascending.length; i++) {
      final prevId = ascending[i - 1];
      final nextId = ascending[i];
      if (prevBudget == null) {
        prevBudget = await _loadMonthRaw(nextId);
        continue;
      }

      final prevMaxUpdated = await _getMonthMaxUpdatedAt(prevId);
      final nextMinOpeningUpdated = await _getMinOpeningBalanceUpdatedAt(nextId);

      if (prevMaxUpdated > nextMinOpeningUpdated) {
        prevBudget = await _syncOpeningBalancesStep(prevBudget, nextId, now);
      } else {
        prevBudget = await _loadMonthRaw(nextId);
      }
    }
  }

  Future<int> _getMonthMaxUpdatedAt(String monthId) async {
    int maxTs = 0;

    final monthRow = await (db.select(db.months)..where((t) => t.id.equals(monthId))).getSingleOrNull();
    if (monthRow != null && monthRow.updatedAt > maxTs) {
      maxTs = monthRow.updatedAt;
    }

    final balRows = await (db.select(db.monthOpeningBalances)..where((t) => t.monthId.equals(monthId))).get();
    for (final r in balRows) {
      if (r.updatedAt > maxTs) maxTs = r.updatedAt;
    }

    final txRows = await (db.select(db.transactions)..where((t) => t.monthId.equals(monthId))).get();
    for (final r in txRows) {
      if (r.updatedAt > maxTs) maxTs = r.updatedAt;
    }

    final trRows = await (db.select(db.transfers)..where((t) => t.monthId.equals(monthId))).get();
    for (final r in trRows) {
      if (r.updatedAt > maxTs) maxTs = r.updatedAt;
    }

    return maxTs;
  }

  Future<int> _getMinOpeningBalanceUpdatedAt(String monthId) async {
    final balRows = await (db.select(db.monthOpeningBalances)
          ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
        .get();
    if (balRows.isEmpty) return 0;

    var minTs = balRows.first.updatedAt;
    for (final r in balRows) {
      if (r.updatedAt < minTs) minTs = r.updatedAt;
    }
    return minTs;
  }

  Future<MonthlyBudget?> _syncOpeningBalancesStep(
    MonthlyBudget prevBudget,
    String nextMonthId,
    int now,
  ) async {
    final nextBudget = await _loadMonthRaw(nextMonthId);
    if (nextBudget == null) return null;

    final closing = prevBudget.closingBalances;
    final updatedOpening = Map<String, double>.from(nextBudget.openingBalances);
    final changedEntries = <MapEntry<String, double>>[];

    for (final entry in closing.entries) {
      final oldVal = updatedOpening[entry.key];
      if (oldVal == null || (oldVal - entry.value).abs() > 1e-9) {
        updatedOpening[entry.key] = entry.value;
        changedEntries.add(entry);
      }
    }

    if (changedEntries.isEmpty) return nextBudget;

    await db.transaction(() async {
      for (final entry in changedEntries) {
        await db.into(db.monthOpeningBalances).insertOnConflictUpdate(
              MonthOpeningBalancesCompanion.insert(
                monthId: nextMonthId,
                accountName: entry.key,
                balance: entry.value,
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });

    return nextBudget.copyWith(openingBalances: updatedOpening);
  }

  /// Propagates closing balances from [sourceMonthId] forward to all existing
  /// subsequent months so pre-created future months stay in sync when an earlier
  /// month is modified.
  @override
  Future<void> _propagateOpeningBalancesFrom(String sourceMonthId) async {
    final available = await listAvailableMonths();
    final ascending = available.where((m) => m.compareTo(sourceMonthId) >= 0).toList()
      ..sort((a, b) => a.compareTo(b));
    if (ascending.length <= 1) return;

    MonthlyBudget? prevBudget = await _loadMonthRaw(ascending.first);
    if (prevBudget == null) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    for (int i = 1; i < ascending.length; i++) {
      if (prevBudget == null) break;
      prevBudget = await _syncOpeningBalancesStep(prevBudget, ascending[i], now);
    }
  }

  Future<MonthlyBudget?> _loadMonthRaw(String monthId) async {
    final monthQuery = db.select(db.months)
      ..where((t) => t.id.equals(monthId) & t.isDeleted.equals(false));
    final monthRow = await monthQuery.getSingleOrNull();
    if (monthRow == null) return null;

    // Load opening balances
    final balanceRows = await (db.select(db.monthOpeningBalances)
          ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
        .get();
    final openingBalances = <String, double>{
      for (final b in balanceRows) b.accountName: b.balance,
    };

    // Load transfers
    final transferRows = await (db.select(db.transfers)
          ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
        .get();
    final transfers = transferRows
        .map((r) => TransferItem(
              id: r.id,
              date: r.date,
              description: r.description,
              fromAccount: r.fromAccount,
              toAccount: r.toAccount,
              amount: r.amount,
              currency: r.currency,
              toAmount: r.toAmount,
              toCurrency: r.toCurrency,
            ))
        .toList();

    // Load transactions
    final txRows = await (db.select(db.transactions)
          ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
        .get();
    final transactions = txRows
        .map((r) => TransactionItem(
              id: r.id,
              date: r.date,
              category: r.category,
              subcategory: r.subcategory,
              note: r.note,
              account: r.account,
              amount: r.amount,
              currency: r.currency,
              businessPercent: r.businessPercent,
              isTaxDeduction: r.isTaxDeduction,
              taxRole: r.taxRole,
            ))
        .toList();

    // Load tax allowances
    final allowanceRows = await (db.select(db.taxAllowances)
          ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
        .get();
    final taxAllowances = allowanceRows
        .map((r) => TaxAllowanceItem(
              id: r.id,
              monthId: r.monthId,
              title: r.title,
              unitType: r.unitType,
              unitLabel: r.unitLabel,
              quantity: r.quantity,
              ratePerUnit: r.ratePerUnit,
              amount: r.amount,
              currency: r.currency,
              notes: r.notes,
              icon: r.icon,
            ))
        .toList();

    return MonthlyBudget(
      monthId: monthRow.id,
      title: monthRow.title,
      exchangeRateUsdEur: monthRow.exchangeRateUsdEur,
      openingBalances: openingBalances,
      transfers: transfers,
      transactions: transactions,
      taxAllowances: taxAllowances,
    );
  }

  @override
  Future<MonthlyBudget> createEmptyMonth(String monthId) async {
    final existing = await loadMonth(monthId);
    if (existing != null) return existing;

    final prevMonth = MonthHelper.getPreviousMonthId(monthId);
    var prevBudget = await loadMonth(prevMonth);

    if (prevBudget == null) {
      final available = await listAvailableMonths();
      final priorMonths = available.where((m) => m.compareTo(monthId) < 0).toList();
      if (priorMonths.isNotEmpty) {
        prevBudget = await loadMonth(priorMonths.first);
      }
    }

    final accounts = await loadAccounts();
    final activeDebitAccounts = accounts.where((a) => !a.isCredit && !a.isArchived).toList();

    final opening = <String, double>{};
    if (prevBudget != null) {
      opening.addAll(prevBudget.closingBalances);
      for (final acc in activeDebitAccounts) {
        if (!opening.containsKey(acc.name)) {
          opening[acc.name] = 0.0;
        }
      }
    } else {
      for (final acc in activeDebitAccounts) {
        opening[acc.name] = 0.0;
      }
    }

    final title = MonthHelper.getMonthTitle(monthId);
    final exchangeRate = prevBudget?.exchangeRateUsdEur ?? 0.89;
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction(() async {
      await db.into(db.months).insertOnConflictUpdate(
            MonthsCompanion.insert(
              id: monthId,
              title: title,
              exchangeRateUsdEur: Value(exchangeRate),
              updatedAt: Value(now),
              isDeleted: const Value(false),
            ),
          );

      for (final entry in opening.entries) {
        await db.into(db.monthOpeningBalances).insertOnConflictUpdate(
              MonthOpeningBalancesCompanion.insert(
                monthId: monthId,
                accountName: entry.key,
                balance: entry.value,
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });

    final created = await loadMonth(monthId);
    notifyDataMutation();
    return created!;
  }

  @override
  Future<void> saveMonth(MonthlyBudget budget) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      await db.into(db.months).insertOnConflictUpdate(
            MonthsCompanion.insert(
              id: budget.monthId,
              title: budget.title,
              exchangeRateUsdEur: Value(budget.exchangeRateUsdEur),
              updatedAt: Value(now),
              isDeleted: const Value(false),
            ),
          );

      // Opening balances
      final existingBals = await (db.select(db.monthOpeningBalances)
            ..where((t) => t.monthId.equals(budget.monthId) & t.isDeleted.equals(false)))
          .get();
      final incomingAccounts = budget.openingBalances.keys.toSet();
      for (final b in existingBals) {
        if (!incomingAccounts.contains(b.accountName)) {
          await (db.update(db.monthOpeningBalances)
                ..where((t) => t.monthId.equals(budget.monthId) & t.accountName.equals(b.accountName)))
              .write(MonthOpeningBalancesCompanion(
                isDeleted: const Value(true),
                updatedAt: Value(now),
              ));
        }
      }
      for (final entry in budget.openingBalances.entries) {
        await db.into(db.monthOpeningBalances).insertOnConflictUpdate(
              MonthOpeningBalancesCompanion.insert(
                monthId: budget.monthId,
                accountName: entry.key,
                balance: entry.value,
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }

      // Transfers
      final existingTrs = await (db.select(db.transfers)
            ..where((t) => t.monthId.equals(budget.monthId) & t.isDeleted.equals(false)))
          .get();
      final incomingTrIds = budget.transfers.map((t) => t.effectiveId).toSet();
      for (final tr in existingTrs) {
        if (!incomingTrIds.contains(tr.id)) {
          await (db.update(db.transfers)..where((t) => t.id.equals(tr.id))).write(
            TransfersCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }
      for (final tr in budget.transfers) {
        await db.into(db.transfers).insertOnConflictUpdate(
              TransfersCompanion.insert(
                id: tr.effectiveId,
                monthId: budget.monthId,
                date: tr.date,
                description: Value(tr.description),
                fromAccount: tr.fromAccount,
                toAccount: tr.toAccount,
                amount: tr.amount,
                currency: Value(tr.currency),
                toAmount: Value(tr.toAmount),
                toCurrency: Value(tr.toCurrency),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }

      // Transactions
      final existingTxs = await (db.select(db.transactions)
            ..where((t) => t.monthId.equals(budget.monthId) & t.isDeleted.equals(false)))
          .get();
      final incomingTxIds = budget.transactions.map((tx) => tx.effectiveId).toSet();
      for (final tx in existingTxs) {
        if (!incomingTxIds.contains(tx.id)) {
          await (db.update(db.transactions)..where((t) => t.id.equals(tx.id))).write(
            TransactionsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }
      for (final tx in budget.transactions) {
        await db.into(db.transactions).insertOnConflictUpdate(
              TransactionsCompanion.insert(
                id: tx.effectiveId,
                monthId: budget.monthId,
                date: tx.date,
                category: tx.category,
                subcategory: Value(tx.subcategory),
                note: Value(tx.note),
                account: tx.account,
                amount: tx.amount,
                currency: Value(tx.currency),
                businessPercent: Value(tx.businessPercent),
                isTaxDeduction: Value(tx.isTaxDeduction),
                taxRole: Value(tx.taxRole),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }

      // Tax allowances
      final existingAllowances = await (db.select(db.taxAllowances)
            ..where((t) => t.monthId.equals(budget.monthId) & t.isDeleted.equals(false)))
          .get();
      final incomingAllowanceIds =
          budget.taxAllowances.map((a) => a.id.isNotEmpty ? a.id : '').where((id) => id.isNotEmpty).toSet();
      for (final a in existingAllowances) {
        if (!incomingAllowanceIds.contains(a.id)) {
          await (db.update(db.taxAllowances)..where((t) => t.id.equals(a.id))).write(
            TaxAllowancesCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }
      for (final item in budget.taxAllowances) {
        final allowanceId = item.id.isNotEmpty ? item.id : RecordId.generate('nm');
        await db.into(db.taxAllowances).insertOnConflictUpdate(
              TaxAllowancesCompanion.insert(
                id: allowanceId,
                monthId: budget.monthId,
                title: item.title,
                unitType: Value(item.unitType),
                unitLabel: Value(item.unitLabel),
                quantity: Value(item.quantity),
                ratePerUnit: Value(item.ratePerUnit),
                amount: item.amount,
                currency: Value(item.currency),
                notes: Value(item.notes),
                icon: Value(item.icon),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });
    await _propagateOpeningBalancesFrom(budget.monthId);
    notifyDataMutation();
  }

  Future<void> _ensureMonthExists(String monthId) async {
    final existing = await (db.select(db.months)
          ..where((t) => t.id.equals(monthId) & t.isDeleted.equals(false)))
        .getSingleOrNull();
    if (existing == null) {
      await createEmptyMonth(monthId);
    }
  }

  String _extractMonthId(String date, {required String fallback}) {
    if (date.length >= 7 && RegExp(r'^\d{4}-\d{2}').hasMatch(date)) {
      return date.substring(0, 7);
    }
    return fallback;
  }

  @override
  Future<void> addTransaction({
    required String monthId,
    required TransactionItem transaction,
  }) async {
    await _ensureMonthExists(monthId);
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.transactions).insertOnConflictUpdate(
          TransactionsCompanion.insert(
            id: transaction.effectiveId,
            monthId: monthId,
            date: transaction.date,
            category: transaction.category,
            subcategory: Value(transaction.subcategory),
            note: Value(transaction.note),
            account: transaction.account,
            amount: transaction.amount,
            currency: Value(transaction.currency),
            businessPercent: Value(transaction.businessPercent),
            isTaxDeduction: Value(transaction.isTaxDeduction),
            taxRole: Value(transaction.taxRole),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
    await _propagateOpeningBalancesFrom(monthId);
    notifyDataMutation();
  }

  @override
  Future<void> updateTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem oldTransaction,
    required TransactionItem newTransaction,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final targetId = newTransaction.id.isNotEmpty
        ? newTransaction.id
        : (oldTransaction.id.isNotEmpty ? oldTransaction.id : '');
    final targetMonthId = _extractMonthId(newTransaction.date, fallback: monthId);

    TransactionEntry? existing;
    if (targetId.isNotEmpty) {
      existing = await (db.select(db.transactions)..where((t) => t.id.equals(targetId))).getSingleOrNull();
    } else {
      final txs = await (db.select(db.transactions)
            ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
          .get();
      if (transactionIndex >= 0 && transactionIndex < txs.length) {
        existing = txs[transactionIndex];
      }
    }

    if (existing == null) return;

    final oldMonthId = existing.monthId;
    if (targetMonthId != oldMonthId) {
      await _ensureMonthExists(targetMonthId);
    }

    await (db.update(db.transactions)..where((t) => t.id.equals(existing!.id))).write(
      TransactionsCompanion(
        monthId: Value(targetMonthId),
        date: Value(newTransaction.date),
        category: Value(newTransaction.category),
        subcategory: Value(newTransaction.subcategory),
        note: Value(newTransaction.note),
        account: Value(newTransaction.account),
        amount: Value(newTransaction.amount),
        currency: Value(newTransaction.currency),
        businessPercent: Value(newTransaction.businessPercent),
        isTaxDeduction: Value(newTransaction.isTaxDeduction),
        taxRole: Value(newTransaction.taxRole),
        updatedAt: Value(now),
        isDeleted: const Value(false),
      ),
    );

    final propagateFrom = oldMonthId.compareTo(targetMonthId) <= 0 ? oldMonthId : targetMonthId;
    await _propagateOpeningBalancesFrom(propagateFrom);
    notifyDataMutation();
  }

  @override
  Future<void> deleteTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem transaction,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    String propagateMonthId = monthId;
    if (transaction.id.isNotEmpty) {
      final existing = await (db.select(db.transactions)..where((t) => t.id.equals(transaction.id))).getSingleOrNull();
      if (existing != null) {
        propagateMonthId = existing.monthId;
      }
      await (db.update(db.transactions)..where((t) => t.id.equals(transaction.id))).write(
        TransactionsCompanion(
          isDeleted: const Value(true),
          updatedAt: Value(now),
        ),
      );
    } else {
      final txs = await (db.select(db.transactions)
            ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
          .get();
      if (transactionIndex >= 0 && transactionIndex < txs.length) {
        final existing = txs[transactionIndex];
        propagateMonthId = existing.monthId;
        await (db.update(db.transactions)..where((t) => t.id.equals(existing.id))).write(
          TransactionsCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(now),
          ),
        );
      }
    }
    await _propagateOpeningBalancesFrom(propagateMonthId);
    notifyDataMutation();
  }

  @override
  Future<void> addTransfer({
    required String monthId,
    required TransferItem transfer,
  }) async {
    await _ensureMonthExists(monthId);
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.transfers).insertOnConflictUpdate(
          TransfersCompanion.insert(
            id: transfer.effectiveId,
            monthId: monthId,
            date: transfer.date,
            description: Value(transfer.description),
            fromAccount: transfer.fromAccount,
            toAccount: transfer.toAccount,
            amount: transfer.amount,
            currency: Value(transfer.currency),
            toAmount: Value(transfer.toAmount),
            toCurrency: Value(transfer.toCurrency),
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
    await _propagateOpeningBalancesFrom(monthId);
    notifyDataMutation();
  }

  @override
  Future<void> updateTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem oldTransfer,
    required TransferItem newTransfer,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final targetId = newTransfer.id.isNotEmpty
        ? newTransfer.id
        : (oldTransfer.id.isNotEmpty ? oldTransfer.id : '');
    final targetMonthId = _extractMonthId(newTransfer.date, fallback: monthId);

    TransferEntry? existing;
    if (targetId.isNotEmpty) {
      existing = await (db.select(db.transfers)..where((t) => t.id.equals(targetId))).getSingleOrNull();
    } else {
      final trs = await (db.select(db.transfers)
            ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
          .get();
      if (transferIndex >= 0 && transferIndex < trs.length) {
        existing = trs[transferIndex];
      }
    }

    if (existing == null) return;

    final oldMonthId = existing.monthId;
    if (targetMonthId != oldMonthId) {
      await _ensureMonthExists(targetMonthId);
    }

    await (db.update(db.transfers)..where((t) => t.id.equals(existing!.id))).write(
      TransfersCompanion(
        monthId: Value(targetMonthId),
        date: Value(newTransfer.date),
        description: Value(newTransfer.description),
        fromAccount: Value(newTransfer.fromAccount),
        toAccount: Value(newTransfer.toAccount),
        amount: Value(newTransfer.amount),
        currency: Value(newTransfer.currency),
        toAmount: Value(newTransfer.toAmount),
        toCurrency: Value(newTransfer.toCurrency),
        updatedAt: Value(now),
        isDeleted: const Value(false),
      ),
    );

    final propagateFrom = oldMonthId.compareTo(targetMonthId) <= 0 ? oldMonthId : targetMonthId;
    await _propagateOpeningBalancesFrom(propagateFrom);
    notifyDataMutation();
  }

  @override
  Future<void> deleteTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem transfer,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    String propagateMonthId = monthId;
    if (transfer.id.isNotEmpty) {
      final existing = await (db.select(db.transfers)..where((t) => t.id.equals(transfer.id))).getSingleOrNull();
      if (existing != null) {
        propagateMonthId = existing.monthId;
      }
      await (db.update(db.transfers)..where((t) => t.id.equals(transfer.id))).write(
        TransfersCompanion(
          isDeleted: const Value(true),
          updatedAt: Value(now),
        ),
      );
    } else {
      final trs = await (db.select(db.transfers)
            ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
          .get();
      if (transferIndex >= 0 && transferIndex < trs.length) {
        final existing = trs[transferIndex];
        propagateMonthId = existing.monthId;
        await (db.update(db.transfers)..where((t) => t.id.equals(existing.id))).write(
          TransfersCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(now),
          ),
        );
      }
    }
    await _propagateOpeningBalancesFrom(propagateMonthId);
    notifyDataMutation();
  }

  @override
  Future<List<MonthlyCurrencyTotal>> loadYearCurrencyTotals(String year) async {
    final startMonth = '$year-01';
    final endMonth = '$year-12';
    final rows = await db.customSelect(
      '''
      SELECT
        t.month_id AS month_id,
        COALESCE(
          NULLIF(t.currency, ''),
          NULLIF((
            SELECT a.currency
            FROM accounts a
            WHERE a.name = t.account AND a.is_deleted = 0
            LIMIT 1
          ), ''),
          'EUR'
        ) AS currency,
        CASE WHEN t.amount > 0 THEN 1 ELSE 0 END AS is_income,
        SUM(ABS(t.amount)) AS total
      FROM transactions t
      INNER JOIN months m
        ON m.id = t.month_id AND m.is_deleted = 0
      WHERE t.is_deleted = 0
        AND t.amount != 0
        AND t.month_id >= ? AND t.month_id <= ?
      GROUP BY t.month_id, currency, is_income
      ORDER BY t.month_id ASC
      ''',
      variables: [
        Variable.withString(startMonth),
        Variable.withString(endMonth),
      ],
      readsFrom: {db.transactions, db.months, db.accounts},
    ).get();

    return [
      for (final row in rows)
        MonthlyCurrencyTotal(
          monthId: row.read<String>('month_id'),
          currency: row.read<String>('currency'),
          isIncome: row.read<int>('is_income') == 1,
          total: row.read<double>('total'),
        ),
    ];
  }
}
