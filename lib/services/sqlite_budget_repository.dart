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

typedef BudgetMutationListener = void Function();

/// SQLite implementation of [IBudgetRepository] powered by Drift.
class SqliteBudgetRepository implements IBudgetRepository {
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

  SqliteBudgetRepository({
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

  @override
  Future<void> addTransaction({
    required String monthId,
    required TransactionItem transaction,
  }) async {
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

    if (targetId.isNotEmpty) {
      await (db.update(db.transactions)..where((t) => t.id.equals(targetId))).write(
        TransactionsCompanion(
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
    } else {
      final txs = await (db.select(db.transactions)
            ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
          .get();
      if (transactionIndex >= 0 && transactionIndex < txs.length) {
        final existing = txs[transactionIndex];
        await (db.update(db.transactions)..where((t) => t.id.equals(existing.id))).write(
          TransactionsCompanion(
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
      }
    }
    await _propagateOpeningBalancesFrom(monthId);
    notifyDataMutation();
  }

  @override
  Future<void> deleteTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem transaction,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (transaction.id.isNotEmpty) {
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
        await (db.update(db.transactions)..where((t) => t.id.equals(existing.id))).write(
          TransactionsCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(now),
          ),
        );
      }
    }
    await _propagateOpeningBalancesFrom(monthId);
    notifyDataMutation();
  }

  @override
  Future<void> addTransfer({
    required String monthId,
    required TransferItem transfer,
  }) async {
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

    if (targetId.isNotEmpty) {
      await (db.update(db.transfers)..where((t) => t.id.equals(targetId))).write(
        TransfersCompanion(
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
    } else {
      final trs = await (db.select(db.transfers)
            ..where((t) => t.monthId.equals(monthId) & t.isDeleted.equals(false)))
          .get();
      if (transferIndex >= 0 && transferIndex < trs.length) {
        final existing = trs[transferIndex];
        await (db.update(db.transfers)..where((t) => t.id.equals(existing.id))).write(
          TransfersCompanion(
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
      }
    }
    await _propagateOpeningBalancesFrom(monthId);
    notifyDataMutation();
  }

  @override
  Future<void> deleteTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem transfer,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (transfer.id.isNotEmpty) {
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
        await (db.update(db.transfers)..where((t) => t.id.equals(existing.id))).write(
          TransfersCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(now),
          ),
        );
      }
    }
    await _propagateOpeningBalancesFrom(monthId);
    notifyDataMutation();
  }

  @override
  Future<List<CategoryModel>> loadCategories() async {
    final catRows = await (db.select(db.categories)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm(expression: t.orderIndex, mode: OrderingMode.asc)]))
        .get();

    final subRows = await (db.select(db.subcategories)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm(expression: t.orderIndex, mode: OrderingMode.asc)]))
        .get();

    final subMap = <String, List<SubcategoryModel>>{};
    for (final s in subRows) {
      subMap.putIfAbsent(s.categoryId, () => []).add(
            SubcategoryModel(
              name: s.name,
              icon: s.icon,
              color: s.color,
            ),
          );
    }

    return catRows.map((c) {
      final subs = subMap[c.id] ?? [];
      return CategoryModel(
        name: c.name,
        icon: c.icon,
        color: c.color,
        isIncome: c.isIncome,
        isTransfer: c.isTransfer,
        subcategories: subs,
      );
    }).toList();
  }

  @override
  Future<void> saveCategories(List<CategoryModel> categories) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      final existingCats = await (db.select(db.categories)..where((t) => t.isDeleted.equals(false))).get();
      final existingSubs = await (db.select(db.subcategories)..where((t) => t.isDeleted.equals(false))).get();

      final incomingCatIds = <String>{};
      final incomingSubIds = <String>{};

      for (int i = 0; i < categories.length; i++) {
        final cat = categories[i];
        final catId = '${cat.name}_${cat.isIncome ? "inc" : "exp"}_${cat.isTransfer ? "tr" : "std"}';
        incomingCatIds.add(catId);

        await db.into(db.categories).insertOnConflictUpdate(
              CategoriesCompanion.insert(
                id: catId,
                name: cat.name,
                icon: Value(cat.icon),
                color: Value(cat.color),
                isIncome: Value(cat.isIncome),
                isTransfer: Value(cat.isTransfer),
                orderIndex: Value(i),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );

        for (int j = 0; j < cat.subcategoryItems.length; j++) {
          final sub = cat.subcategoryItems[j];
          final subId = '${catId}_${sub.name}';
          incomingSubIds.add(subId);

          await db.into(db.subcategories).insertOnConflictUpdate(
                SubcategoriesCompanion.insert(
                  id: subId,
                  categoryId: catId,
                  name: sub.name,
                  icon: Value(sub.icon),
                  color: Value(sub.color),
                  orderIndex: Value(j),
                  updatedAt: Value(now),
                  isDeleted: const Value(false),
                ),
              );
        }
      }

      for (final exCat in existingCats) {
        if (!incomingCatIds.contains(exCat.id)) {
          await (db.update(db.categories)..where((t) => t.id.equals(exCat.id))).write(
            CategoriesCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }

      for (final exSub in existingSubs) {
        if (!incomingSubIds.contains(exSub.id)) {
          await (db.update(db.subcategories)..where((t) => t.id.equals(exSub.id))).write(
            SubcategoriesCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }
    });
    notifyDataMutation();
  }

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
    final categories = await loadCategories();
    final idx = categories.indexWhere(
      (c) => c.name == category && c.isIncome == isIncome && c.isTransfer == isTransfer,
    );

    if (idx != -1) {
      final existingCat = categories[idx];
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

      categories[idx] = existingCat.copyWith(
        icon: icon ?? existingCat.icon,
        color: color ?? existingCat.color,
        subcategories: currentItems,
      );
    } else {
      final newSubs = <SubcategoryModel>[];
      if (subcategory != null && subcategory.isNotEmpty) {
        newSubs.add(SubcategoryModel(
          name: subcategory,
          icon: subcategoryIcon,
          color: subcategoryColor,
        ));
      }
      categories.add(CategoryModel(
        name: category,
        icon: icon,
        color: color,
        isIncome: isIncome,
        isTransfer: isTransfer,
        subcategories: newSubs,
      ));
    }

    await saveCategories(categories);
  }

  @override
  Future<void> deleteCategory({
    required String category,
    String? subcategory,
    bool deleteFromHistory = false,
    bool? isIncome,
    bool? isTransfer,
  }) async {
    final categories = await loadCategories();

    if (subcategory != null && subcategory.isNotEmpty) {
      for (int i = 0; i < categories.length; i++) {
        final cat = categories[i];
        if (cat.name == category &&
            (isIncome == null || cat.isIncome == isIncome) &&
            (isTransfer == null || cat.isTransfer == isTransfer)) {
          final updatedSubs = cat.subcategoryItems.where((s) => s.name != subcategory).toList();
          categories[i] = cat.copyWith(subcategories: updatedSubs);
        }
      }
      await saveCategories(categories);

      if (deleteFromHistory) {
        final now = DateTime.now().millisecondsSinceEpoch;
        await (db.update(db.transactions)
              ..where((t) => t.category.equals(category) & t.subcategory.equals(subcategory)))
            .write(TransactionsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ));
      } else {
        final now = DateTime.now().millisecondsSinceEpoch;
        await (db.update(db.transactions)
              ..where((t) => t.category.equals(category) & t.subcategory.equals(subcategory)))
            .write(TransactionsCompanion(
              subcategory: const Value(''),
              updatedAt: Value(now),
            ));
      }
    } else {
      categories.removeWhere(
        (c) => c.name == category &&
            (isIncome == null || c.isIncome == isIncome) &&
            (isTransfer == null || c.isTransfer == isTransfer),
      );
      await saveCategories(categories);

      if (deleteFromHistory) {
        final now = DateTime.now().millisecondsSinceEpoch;
        await (db.update(db.transactions)..where((t) => t.category.equals(category)))
            .write(TransactionsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ));
      }
    }
  }

  @override
  Future<void> reorderCategories(List<CategoryModel> reordered) async {
    await saveCategories(reordered);
  }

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
    int updatedRecords = 0;
    final affectedMonths = <String>{};
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction(() async {
      // 1. Update transactions
      final allTxs = await (db.select(db.transactions)
            ..where((t) => t.category.equals(oldCategory) & t.isDeleted.equals(false)))
          .get();

      for (final tx in allTxs) {
        bool shouldUpdate = false;
        String finalSub = tx.subcategory;

        if (oldSubcategory != null && oldSubcategory.isNotEmpty) {
          if (tx.subcategory == oldSubcategory) {
            shouldUpdate = true;
            finalSub = newSubcategory ?? (clearSubcategories ? '' : oldSubcategory);
          }
        } else {
          shouldUpdate = true;
          if (clearSubcategories) {
            finalSub = '';
          } else if (newSubcategory != null && newSubcategory.isNotEmpty) {
            finalSub = newSubcategory;
          }
        }

        if (shouldUpdate) {
          await (db.update(db.transactions)..where((t) => t.id.equals(tx.id))).write(
            TransactionsCompanion(
              category: Value(newCategory),
              subcategory: Value(finalSub),
              updatedAt: Value(now),
            ),
          );
          updatedRecords++;
          affectedMonths.add(tx.monthId);
        }
      }

      // 2. Update Categories & Subcategories table
      final categories = await loadCategories();
      final idx = categories.indexWhere(
        (c) => c.name == oldCategory &&
            (isIncome == null || c.isIncome == isIncome) &&
            (isTransfer == null || c.isTransfer == isTransfer),
      );

      if (idx != -1) {
        final existingCat = categories[idx];
        var subs = List<SubcategoryModel>.from(existingCat.subcategoryItems);

        if (oldSubcategory != null && oldSubcategory.isNotEmpty) {
          final subIdx = subs.indexWhere((s) => s.name == oldSubcategory);
          if (subIdx != -1) {
            if (clearSubcategories) {
              subs.removeAt(subIdx);
            } else if (newSubcategory != null) {
              subs[subIdx] = subs[subIdx].copyWith(name: newSubcategory);
            }
          }
        } else if (clearSubcategories) {
          subs.clear();
        }

        categories[idx] = existingCat.copyWith(
          name: newCategory,
          subcategories: subs,
        );
        await saveCategories(categories);
      }
    });

    return RefactoringResult(
      oldName: oldCategory,
      newName: newCategory,
      totalFilesUpdated: affectedMonths.length,
      totalRecordsUpdated: updatedRecords,
      updatedFileNames: affectedMonths.map((m) => '$m.md').toList(),
    );
  }

  @override
  Future<List<AccountModel>> loadAccounts() async {
    final rows = await (db.select(db.accounts)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm(expression: t.orderIndex, mode: OrderingMode.asc)]))
        .get();

    return rows
        .map((r) => AccountModel(
              name: r.name,
              currency: r.currency,
              icon: r.icon,
              color: r.color,
              isCredit: r.isCredit,
              isCash: r.isCash,
              isPaymentSystem: r.isPaymentSystem,
              isBusiness: r.isBusiness,
              totalCreditAmount: r.totalCreditAmount,
              monthlyPayment: r.monthlyPayment,
              creditStartDate: r.creditStartDate,
              isArchived: r.isArchived,
            ))
        .toList();
  }

  @override
  Future<void> saveAccounts(List<AccountModel> accounts) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      final existingAccounts = await (db.select(db.accounts)..where((t) => t.isDeleted.equals(false))).get();
      final incomingNames = accounts.map((a) => a.name).toSet();

      for (final ex in existingAccounts) {
        if (!incomingNames.contains(ex.name)) {
          await (db.update(db.accounts)..where((t) => t.id.equals(ex.id))).write(
            AccountsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }

      for (int i = 0; i < accounts.length; i++) {
        final a = accounts[i];
        await db.into(db.accounts).insertOnConflictUpdate(
              AccountsCompanion.insert(
                id: a.name,
                name: a.name,
                currency: Value(a.currency),
                icon: Value(a.icon),
                color: Value(a.color),
                isCredit: Value(a.isCredit),
                isCash: Value(a.isCash),
                isPaymentSystem: Value(a.isPaymentSystem),
                isBusiness: Value(a.isBusiness),
                totalCreditAmount: Value(a.totalCreditAmount),
                monthlyPayment: Value(a.monthlyPayment),
                creditStartDate: Value(a.creditStartDate),
                isArchived: Value(a.isArchived),
                orderIndex: Value(i),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });
    notifyDataMutation();
  }

  @override
  Future<void> addAccount(AccountModel account) async {
    final accounts = await loadAccounts();
    final idx = accounts.indexWhere((a) => a.name == account.name);
    if (idx != -1) {
      accounts[idx] = account;
    } else {
      accounts.add(account);
    }
    await saveAccounts(accounts);
  }

  @override
  Future<AccountUsageAudit> auditAccountUsage(String accountName) async {
    final txRows = await (db.select(db.transactions)
          ..where((t) => t.account.equals(accountName) & t.isDeleted.equals(false)))
        .get();
    final trRows = await (db.select(db.transfers)
          ..where((t) => (t.fromAccount.equals(accountName) | t.toAccount.equals(accountName)) & t.isDeleted.equals(false)))
        .get();
    final balRows = await (db.select(db.monthOpeningBalances)
          ..where((t) =>
              t.accountName.equals(accountName) & t.balance.isBiggerThanValue(0.0) & t.isDeleted.equals(false)))
        .get();

    final affected = <String>{};
    for (final tx in txRows) {
      affected.add(tx.monthId);
    }
    for (final tr in trRows) {
      affected.add(tr.monthId);
    }
    for (final b in balRows) {
      affected.add(b.monthId);
    }

    final sortedMonths = affected.toList()..sort();
    return AccountUsageAudit(
      accountName: accountName,
      transactionCount: txRows.length,
      transferCount: trRows.length,
      monthsCount: sortedMonths.length,
      affectedMonths: sortedMonths,
    );
  }

  @override
  Future<RefactoringResult> deleteAccount(
    String accountName, {
    AccountDeleteMode mode = AccountDeleteMode.cleanOnly,
    String? targetAccount,
  }) async {
    int updatedRecords = 0;
    final affectedMonths = <String>{};
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction(() async {
      switch (mode) {
        case AccountDeleteMode.cleanOnly:
          final deletedBals = await (db.update(db.monthOpeningBalances)
                ..where((t) => t.accountName.equals(accountName)))
              .write(MonthOpeningBalancesCompanion(
                isDeleted: const Value(true),
                updatedAt: Value(now),
              ));
          updatedRecords += deletedBals;
          break;

        case AccountDeleteMode.migrate:
          if (targetAccount == null || targetAccount.isEmpty) {
            throw ArgumentError('targetAccount must be specified for migrate mode');
          }
          // Merge opening balances
          final oldBals = await (db.select(db.monthOpeningBalances)
                ..where((t) => t.accountName.equals(accountName) & t.isDeleted.equals(false)))
              .get();
          for (final b in oldBals) {
            final targetBal = await (db.select(db.monthOpeningBalances)
                  ..where((t) =>
                      t.monthId.equals(b.monthId) & t.accountName.equals(targetAccount) & t.isDeleted.equals(false)))
                .getSingleOrNull();

            final newAmount = (targetBal?.balance ?? 0.0) + b.balance;
            await db.into(db.monthOpeningBalances).insertOnConflictUpdate(
                  MonthOpeningBalancesCompanion.insert(
                    monthId: b.monthId,
                    accountName: targetAccount,
                    balance: newAmount,
                    updatedAt: Value(now),
                    isDeleted: const Value(false),
                  ),
                );
            updatedRecords++;
            affectedMonths.add(b.monthId);
          }
          await (db.update(db.monthOpeningBalances)..where((t) => t.accountName.equals(accountName))).write(
            MonthOpeningBalancesCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );

          // Update transactions
          final txCount = await (db.update(db.transactions)..where((t) => t.account.equals(accountName)))
              .write(TransactionsCompanion(
                account: Value(targetAccount),
                updatedAt: Value(now),
              ));
          updatedRecords += txCount;

          // Update transfers
          final trFromCount = await (db.update(db.transfers)..where((t) => t.fromAccount.equals(accountName)))
              .write(TransfersCompanion(
                fromAccount: Value(targetAccount),
                updatedAt: Value(now),
              ));
          final trToCount = await (db.update(db.transfers)..where((t) => t.toAccount.equals(accountName)))
              .write(TransfersCompanion(
                toAccount: Value(targetAccount),
                updatedAt: Value(now),
              ));
          updatedRecords += trFromCount + trToCount;
          break;

        case AccountDeleteMode.safeDecouple:
          await (db.update(db.monthOpeningBalances)..where((t) => t.accountName.equals(accountName))).write(
            MonthOpeningBalancesCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
          final txDecoupled = await (db.update(db.transactions)..where((t) => t.account.equals(accountName)))
              .write(TransactionsCompanion(
                account: const Value(''),
                updatedAt: Value(now),
              ));
          final trFromDecoupled = await (db.update(db.transfers)..where((t) => t.fromAccount.equals(accountName)))
              .write(TransfersCompanion(
                fromAccount: const Value('-'),
                updatedAt: Value(now),
              ));
          final trToDecoupled = await (db.update(db.transfers)..where((t) => t.toAccount.equals(accountName)))
              .write(TransfersCompanion(
                toAccount: const Value('-'),
                updatedAt: Value(now),
              ));
          updatedRecords += txDecoupled + trFromDecoupled + trToDecoupled;
          break;

        case AccountDeleteMode.hardPurge:
          final delBals = await (db.update(db.monthOpeningBalances)
                ..where((t) => t.accountName.equals(accountName)))
              .write(MonthOpeningBalancesCompanion(
                isDeleted: const Value(true),
                updatedAt: Value(now),
              ));
          final delTxs = await (db.update(db.transactions)..where((t) => t.account.equals(accountName)))
              .write(TransactionsCompanion(
                isDeleted: const Value(true),
                updatedAt: Value(now),
              ));
          final delTrs = await (db.update(db.transfers)
                ..where((t) => t.fromAccount.equals(accountName) | t.toAccount.equals(accountName)))
              .write(TransfersCompanion(
                isDeleted: const Value(true),
                updatedAt: Value(now),
              ));
          updatedRecords += delBals + delTxs + delTrs;
          break;
      }

      // Remove from accounts table
      await (db.update(db.accounts)..where((t) => t.name.equals(accountName))).write(
        AccountsCompanion(
          isDeleted: const Value(true),
          updatedAt: Value(now),
        ),
      );
    });

    notifyDataMutation();
    return RefactoringResult(
      oldName: accountName,
      newName: targetAccount ?? '',
      totalFilesUpdated: affectedMonths.length,
      totalRecordsUpdated: updatedRecords,
      updatedFileNames: affectedMonths.map((m) => '$m.md').toList(),
    );
  }

  @override
  Future<RefactoringResult> refactorAccount({
    required String oldAccount,
    required String newAccount,
    bool updateHistory = true,
  }) async {
    int updatedRecords = 0;
    final affectedMonths = <String>{};
    final now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction(() async {
      // 1. Update Accounts table
      final acc = await (db.select(db.accounts)..where((t) => t.name.equals(oldAccount))).getSingleOrNull();
      if (acc != null) {
        await (db.update(db.accounts)..where((t) => t.id.equals(acc.id))).write(
          AccountsCompanion(
            name: Value(newAccount),
            updatedAt: Value(now),
          ),
        );
      }

      if (updateHistory) {
        // Opening balances
        final bals = await (db.select(db.monthOpeningBalances)
              ..where((t) => t.accountName.equals(oldAccount) & t.isDeleted.equals(false)))
            .get();
        for (final b in bals) {
          await (db.update(db.monthOpeningBalances)
                ..where((t) => t.monthId.equals(b.monthId) & t.accountName.equals(oldAccount)))
              .write(MonthOpeningBalancesCompanion(
                isDeleted: const Value(true),
                updatedAt: Value(now),
              ));
          await db.into(db.monthOpeningBalances).insertOnConflictUpdate(
                MonthOpeningBalancesCompanion.insert(
                  monthId: b.monthId,
                  accountName: newAccount,
                  balance: b.balance,
                  updatedAt: Value(now),
                  isDeleted: const Value(false),
                ),
              );
          updatedRecords++;
          affectedMonths.add(b.monthId);
        }

        // Transactions
        final txCount = await (db.update(db.transactions)..where((t) => t.account.equals(oldAccount)))
            .write(TransactionsCompanion(
              account: Value(newAccount),
              updatedAt: Value(now),
            ));
        updatedRecords += txCount;

        // Transfers
        final trFrom = await (db.update(db.transfers)..where((t) => t.fromAccount.equals(oldAccount)))
            .write(TransfersCompanion(
              fromAccount: Value(newAccount),
              updatedAt: Value(now),
            ));
        final trTo = await (db.update(db.transfers)..where((t) => t.toAccount.equals(oldAccount)))
            .write(TransfersCompanion(
              toAccount: Value(newAccount),
              updatedAt: Value(now),
            ));
        updatedRecords += trFrom + trTo;
      }
    });

    notifyDataMutation();
    return RefactoringResult(
      oldName: oldAccount,
      newName: newAccount,
      totalFilesUpdated: affectedMonths.length,
      totalRecordsUpdated: updatedRecords,
      updatedFileNames: affectedMonths.map((m) => '$m.md').toList(),
    );
  }

  @override
  Future<void> updateAccountOpeningBalance({
    required String monthId,
    required String accountName,
    required double openingBalance,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.monthOpeningBalances).insertOnConflictUpdate(
          MonthOpeningBalancesCompanion.insert(
            monthId: monthId,
            accountName: accountName,
            balance: openingBalance,
            updatedAt: Value(now),
            isDeleted: const Value(false),
          ),
        );
    await _propagateOpeningBalancesFrom(monthId);
    notifyDataMutation();
  }

  @override
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]) async {
    final txQuery = db.select(db.transactions)
      ..where((t) => upToMonthId != null
          ? (t.isDeleted.equals(false) & t.monthId.isSmallerOrEqualValue(upToMonthId))
          : t.isDeleted.equals(false));
    final trQuery = db.select(db.transfers)
      ..where((t) => upToMonthId != null
          ? (t.isDeleted.equals(false) &
              t.toAccount.equals(creditAccountName) &
              t.monthId.isSmallerOrEqualValue(upToMonthId))
          : (t.isDeleted.equals(false) & t.toAccount.equals(creditAccountName)));

    final results = await Future.wait([txQuery.get(), trQuery.get()]);
    final txRows = results[0] as List<TransactionEntry>;
    final trRows = results[1] as List<TransferEntry>;

    double totalPaid = 0.0;
    for (final tx in txRows) {
      if (_isCreditPaymentFields(tx.category, tx.subcategory, creditAccountName)) {
        totalPaid += tx.amount.abs();
      }
    }
    for (final tr in trRows) {
      totalPaid += tr.amount.abs();
    }
    return totalPaid;
  }

  bool _isCreditPaymentFields(String category, String subcategory, String creditAccountName) {
    final cat = category.trim().toLowerCase();
    final sub = subcategory.trim().toLowerCase();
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
  Future<Map<String, String>> getCreditFirstPaymentMonths() async {
    final ranges = await _scanCreditPaymentMonths();
    return ranges.map((k, v) => MapEntry(k, v.first));
  }

  @override
  Future<Map<String, String>> getCreditLastPaymentMonths() async {
    final ranges = await _scanCreditPaymentMonths();
    return ranges.map((k, v) => MapEntry(k, v.last));
  }

  Future<Map<String, ({String first, String last})>> _scanCreditPaymentMonths() async {
    final accounts = await loadAccounts();
    final creditAccounts = accounts.where((a) => a.isCredit).toList();
    if (creditAccounts.isEmpty) return {};

    final results = await Future.wait([
      (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get(),
      (db.select(db.transfers)..where((t) => t.isDeleted.equals(false))).get(),
    ]);
    final txRows = results[0] as List<TransactionEntry>;
    final trRows = results[1] as List<TransferEntry>;

    final Map<String, String> firstMonths = {};
    final Map<String, String> lastMonths = {};

    for (final acc in creditAccounts) {
      if (acc.creditStartMonth != null && acc.creditStartMonth!.isNotEmpty) {
        firstMonths[acc.name] = acc.creditStartMonth!;
      }
    }

    void recordMonth(String accName, String monthId) {
      final existingFirst = firstMonths[accName];
      if (existingFirst == null || monthId.compareTo(existingFirst) < 0) {
        firstMonths[accName] = monthId;
      }
      final existingLast = lastMonths[accName];
      if (existingLast == null || monthId.compareTo(existingLast) > 0) {
        lastMonths[accName] = monthId;
      }
    }

    for (final tx in txRows) {
      final txItem = TransactionItem(
        id: tx.id,
        date: tx.date,
        category: tx.category,
        subcategory: tx.subcategory,
        note: tx.note,
        account: tx.account,
        amount: tx.amount,
        currency: tx.currency,
        businessPercent: tx.businessPercent,
        isTaxDeduction: tx.isTaxDeduction,
        taxRole: tx.taxRole,
      );
      for (final acc in creditAccounts) {
        if (BusinessReportService.findLinkedCreditAccount(txItem, [acc]) != null ||
            _isCreditPaymentFields(tx.category, tx.subcategory, acc.name) ||
            tx.account == acc.name) {
          recordMonth(acc.name, tx.monthId);
        }
      }
    }

    final creditNames = {for (final acc in creditAccounts) acc.name};
    for (final tr in trRows) {
      if (creditNames.contains(tr.toAccount)) {
        recordMonth(tr.toAccount, tr.monthId);
      }
      if (creditNames.contains(tr.fromAccount)) {
        recordMonth(tr.fromAccount, tr.monthId);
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
  Future<Map<String, String>> getCreditFirstBusinessMonths() async {
    final accounts = await loadAccounts();
    final creditAccounts = accounts.where((a) => a.isCredit).toList();
    if (creditAccounts.isEmpty) return {};

    final txRows = await (db.select(db.transactions)
          ..where((t) => t.isDeleted.equals(false) & t.amount.isSmallerThanValue(0.0)))
        .get();

    final accountMap = {for (final a in accounts) a.name: a};
    final Map<String, String> firstMonths = {};

    for (final tx in txRows) {
      final txItem = TransactionItem(
        id: tx.id,
        date: tx.date,
        category: tx.category,
        subcategory: tx.subcategory,
        note: tx.note,
        account: tx.account,
        amount: tx.amount,
        currency: tx.currency,
        businessPercent: tx.businessPercent,
        isTaxDeduction: tx.isTaxDeduction,
        taxRole: tx.taxRole,
      );
      if (!BusinessReportService.isTransactionBusiness(txItem, accountMap)) continue;

      final creditAcc = BusinessReportService.findLinkedCreditAccount(txItem, accounts);
      if (creditAcc != null) {
        final existing = firstMonths[creditAcc.name];
        if (existing == null || tx.monthId.compareTo(existing) < 0) {
          firstMonths[creditAcc.name] = tx.monthId;
        }
      }
    }
    return firstMonths;
  }

  @override
  Future<List<BusinessAsset>> loadAssets() async {
    final rows = await (db.select(db.businessAssets)..where((t) => t.isDeleted.equals(false))).get();
    return rows
        .map((r) => BusinessAsset(
              id: r.id,
              name: r.name,
              purchaseDate: r.purchaseDate,
              initialCost: r.initialCost,
              currency: r.currency,
              usefulLifeMonths: r.usefulLifeMonths,
              businessPercent: r.businessPercent,
              customMonthlyDepreciation: r.customMonthlyDepreciation,
              notes: r.notes,
              isActive: r.isActive,
              icon: r.icon,
            ))
        .toList();
  }

  @override
  Future<void> saveAssets(List<BusinessAsset> assets) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      final existing = await (db.select(db.businessAssets)..where((t) => t.isDeleted.equals(false))).get();
      final incomingIds = assets.map((a) => a.id).toSet();

      for (final ex in existing) {
        if (!incomingIds.contains(ex.id)) {
          await (db.update(db.businessAssets)..where((t) => t.id.equals(ex.id))).write(
            BusinessAssetsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }

      for (final a in assets) {
        await db.into(db.businessAssets).insertOnConflictUpdate(
              BusinessAssetsCompanion.insert(
                id: a.id,
                name: a.name,
                purchaseDate: a.purchaseDate,
                initialCost: a.initialCost,
                currency: Value(a.currency),
                usefulLifeMonths: Value(a.usefulLifeMonths),
                businessPercent: Value(a.businessPercent),
                customMonthlyDepreciation: Value(a.customMonthlyDepreciation),
                notes: Value(a.notes),
                isActive: Value(a.isActive),
                icon: Value(a.icon),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });
    notifyDataMutation();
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
    // In SQLite mode, all business operations and assets are stored directly in SQLite tables.
    // Companion business/YYYY-MM.md files are only written during explicit Markdown export.
  }

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async {
    final rows = await (db.select(db.customSvgIcons)..where((t) => t.isDeleted.equals(false))).get();
    return rows.map((r) {
      List<String> tags = [];
      try {
        final decoded = jsonDecode(r.tags);
        if (decoded is List) {
          tags = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
      return CustomSvgIcon(
        id: r.id,
        name: r.name,
        category: r.category,
        svgString: r.svgString,
        tags: tags,
      );
    }).toList();
  }

  @override
  Future<void> saveCustomIcons(List<CustomSvgIcon> icons) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction(() async {
      final existing = await (db.select(db.customSvgIcons)..where((t) => t.isDeleted.equals(false))).get();
      final incomingIds = icons.map((i) => i.id).toSet();

      for (final ex in existing) {
        if (!incomingIds.contains(ex.id)) {
          await (db.update(db.customSvgIcons)..where((t) => t.id.equals(ex.id))).write(
            CustomSvgIconsCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }

      for (final icon in icons) {
        await db.into(db.customSvgIcons).insertOnConflictUpdate(
              CustomSvgIconsCompanion.insert(
                id: icon.id,
                name: icon.name,
                category: Value(icon.category),
                svgString: icon.svgString,
                tags: Value(jsonEncode(icon.tags)),
                updatedAt: Value(now),
                isDeleted: const Value(false),
              ),
            );
      }
    });
    notifyDataMutation();
  }

  @override
  Future<String?> fetchSvgFromAddress(String address) async {
    final clean = address.trim();
    if (clean.isEmpty) return null;

    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      try {
        final response = await http.get(Uri.parse(clean));
        if (response.statusCode == 200) {
          final body = response.body.trim();
          if (body.contains('<svg')) return body;
        }
      } catch (_) {}
    } else {
      try {
        final file = File(clean);
        if (await file.exists()) {
          final content = await file.readAsString();
          if (content.contains('<svg')) return content;
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Future<String> getDataDirectory() async {
    return _customDataDir?.path ?? '';
  }

  @override
  Future<Map<String, dynamic>> setDataDirectory(String path) async {
    _customDataDir = Directory(path);
    return {'success': true, 'dataDirectory': path};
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
        if (await dir.exists()) {
          final migrationService = DriftMigrationService(db: db);
          await migrationService.migrateFromDirectory(dir);
        }
        _customDataDir = dir;
        if (onPersistDirectory != null) {
          await onPersistDirectory!(dir.path);
        }
        return true;
      }
    } catch (_) {}
    return false;
  }

  String? _lastSafetyBackupPath;
  void Function()? _onSyncDisabled;

  @override
  void setSyncDisabledCallback(void Function()? callback) {
    _onSyncDisabled = callback;
  }

  @override
  String? get lastSafetyBackupPath => _lastSafetyBackupPath;

  @override
  Future<bool> createDefaultDirectory({String? mainCurrency}) async {
    try {
      _lastSafetyBackupPath = null;

      final dbDir = databaseFile?.parent;
      final resolvedCurrency =
          (mainCurrency ?? CurrencyRateService.instance.mainCurrency).trim().toUpperCase();

      // 1. Pause/disable local sync configuration BEFORE modifying tables so a fresh
      // database can never overwrite or merge with an existing remote sync folder.
      _onSyncDisabled?.call();
      await DatabaseSafetyService.disableSyncConfig(dbDir: dbDir);

      // 2. Create a consistent VACUUM INTO safety backup of existing data (skip if empty).
      if (dbDir != null) {
        final backupDir = Directory(p.join(dbDir.path, DatabaseSafetyService.backupsFolderName));
        final backupFile = await DatabaseSafetyService.createConsistentBackup(
          db: db,
          targetDir: backupDir,
          fallbackSourceFile: databaseFile,
          prefix: 'lyhvar_backup',
          skipIfEmpty: true,
        );
        _lastSafetyBackupPath = backupFile?.path;
      }

      // 3. Wipe all tables in SQLite
      await db.transaction(() async {
        await db.delete(db.transactions).go();
        await db.delete(db.transfers).go();
        await db.delete(db.monthOpeningBalances).go();
        await db.delete(db.months).go();
        await db.delete(db.subcategories).go();
        await db.delete(db.categories).go();
        await db.delete(db.accounts).go();
        await db.delete(db.taxAllowances).go();
        await db.delete(db.businessAssets).go();
        await db.delete(db.customSvgIcons).go();
        await db.delete(db.syncMetadata).go();
      });

      // 4. Persist the database-scoped main currency right after clearing metadata.
      final mergeEngine = SyncMergeEngine(db: db);
      await mergeEngine.setMainCurrency(resolvedCurrency);
      await CurrencyRateService.instance.setMainCurrency(resolvedCurrency);

      // 5. Clear legacy external directory references; non-sync users do not need one.
      _customDataDir = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
        await prefs.remove(DatabaseSafetyService.prefKeyLegacyCustomDir);
      } catch (_) {}

      // 6. Initialize clean starter accounts strictly in the chosen main currency.
      await saveAccounts(defaultCleanAccountsForCurrency(resolvedCurrency));

      // 7. Initialize clean current calendar month
      final now = DateTime.now();
      final currentMonthId = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      await createEmptyMonth(currentMonthId);

      // 8. Initialize clean starter categories
      await saveCategories(defaultCleanCategories);

      notifyDataMutation();
      return true;
    } catch (_) {
      return false;
    }
  }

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
  Future<Map<String, dynamic>> exportSqliteBackup({String? targetDirectoryPath}) async {
    try {
      String? dirPath = targetDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку для резервної копії SQLite');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      final targetDir = Directory(dirPath.trim());
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final now = DateTime.now();
      final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
      final fileName = 'lyhvar_backup_$dateStr.sqlite';
      final targetFile = File('${targetDir.path}/$fileName');

      final escapedTarget = targetFile.path.replaceAll("'", "''");
      try {
        if (await targetFile.exists()) {
          await targetFile.delete();
        }
        await db.customStatement("VACUUM INTO '$escapedTarget'");
      } catch (_) {
        final sourceFile = databaseFile ?? File('${_customDataDir?.path ?? 'budget_data'}/lyhvar.sqlite');
        if (await sourceFile.exists()) {
          await sourceFile.copy(targetFile.path);
        } else {
          return {'success': false, 'error': 'Вихідний файл бази lyhvar.sqlite не знайдено'};
        }
      }

      return {
        'success': true,
        'path': targetFile.path,
        'directory': targetDir.path,
        'fileName': fileName,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> exportMarkdownBackup({
    String? targetDirectoryPath,
    List<String>? monthIds,
  }) async {
    try {
      String? dirPath = targetDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку для експорту Markdown');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      final targetDir = Directory(dirPath.trim());
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final monthsToExport = monthIds ?? await listAvailableMonths();
      int exportedCount = 0;

      // Accounts
      final accounts = await loadAccounts();
      final accountsFile = File('${targetDir.path}/accounts.json');
      await accountsFile.writeAsString(const JsonEncoder.withIndent('  ').convert(accounts.map((a) => a.toJson()).toList()));

      // Categories
      final categories = await loadCategories();
      final categoriesFile = File('${targetDir.path}/categories.json');
      await categoriesFile.writeAsString(const JsonEncoder.withIndent('  ').convert(categories.map((c) => c.toJson()).toList()));

      // Assets
      final assets = await loadAssets();
      if (assets.isNotEmpty) {
        final assetsFile = File('${targetDir.path}/assets.json');
        await assetsFile.writeAsString(const JsonEncoder.withIndent('  ').convert(assets.map((a) => a.toJson()).toList()));

        // Also write business/assets.md
        final businessDir = Directory('${targetDir.path}/business');
        if (!await businessDir.exists()) await businessDir.create(recursive: true);
        final assetsMdFile = File('${businessDir.path}/assets.md');
        await assetsMdFile.writeAsString(BusinessAsset.serializeList(assets));
      }

      // Custom Icons
      final icons = await loadCustomIcons();
      if (icons.isNotEmpty) {
        final iconsFile = File('${targetDir.path}/custom_icons.json');
        await iconsFile.writeAsString(const JsonEncoder.withIndent('  ').convert(icons.map((i) => i.toJson()).toList()));
      }

      // Export months and companion business reports
      final creditFirstMonths = await getCreditFirstBusinessMonths();
      for (final mId in monthsToExport) {
        final budget = await loadMonth(mId);
        if (budget == null) continue;
        final md = MarkdownParser.serialize(budget);
        final f = File('${targetDir.path}/$mId.md');
        await f.writeAsString(md);
        exportedCount++;

        // Export corresponding business/YYYY-MM.md companion file
        await BusinessReportService.syncBusinessReport(
          budgetDir: targetDir,
          budget: budget,
          assets: assets,
          accounts: accounts,
          creditFirstMonths: creditFirstMonths,
        );
      }

      // If source directory has any extra files in business/, copy them over as well
      if (_customDataDir != null) {
        final srcBusiness = Directory('${_customDataDir!.path}/business');
        if (await srcBusiness.exists()) {
          final targetBusiness = Directory('${targetDir.path}/business');
          if (!await targetBusiness.exists()) await targetBusiness.create(recursive: true);
          await for (final entity in srcBusiness.list()) {
            if (entity is File && entity.path.endsWith('.md')) {
              final fileName = entity.uri.pathSegments.last;
              final targetFile = File('${targetBusiness.path}/$fileName');
              if (!await targetFile.exists()) {
                await entity.copy(targetFile.path);
              }
            }
          }
        }
      }

      return {
        'success': true,
        'exportedCount': exportedCount,
        'directory': targetDir.path,
      };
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
      String? dirPath = targetDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку для збереження Excel-звіту');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      final targetDir = Directory(dirPath.trim());
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final file = File('${targetDir.path}/$fileName');
      await file.writeAsBytes(bytes);

      return {
        'success': true,
        'path': file.path,
        'directory': targetDir.path,
        'fileName': fileName,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> importSqliteBackup({String? sourceFilePath}) async {
    try {
      String? filePath = sourceFilePath;
      if (filePath == null || filePath.trim().isEmpty) {
        if (onPickFile != null) {
          filePath = await onPickFile!(
            dialogTitle: 'Оберіть файл резервної копії SQLite (*.sqlite)',
            allowedExtensions: ['sqlite', 'db'],
          );
        }
      }

      if (filePath == null || filePath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      if (onEnsurePermission != null) {
        await onEnsurePermission!(filePath.trim());
      }

      final src = File(filePath.trim());
      if (!await src.exists()) {
        return {'success': false, 'error': 'Файл не знайдено: $filePath'};
      }

      if (databaseFile != null) {
        if (await databaseFile!.exists()) {
          final now = DateTime.now();
          final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
          final backupFile = File('${databaseFile!.parent.path}/lyhvar_pre_restore_$dateStr.sqlite');
          await databaseFile!.copy(backupFile.path);
        }
        await src.copy(databaseFile!.path);
      }

      notifyDataMutation();
      return {
        'success': true,
        'fileName': p.basename(filePath.trim()),
        'path': databaseFile?.path ?? filePath.trim(),
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> importMarkdownBackup({String? sourceDirectoryPath}) async {
    try {
      String? dirPath = sourceDirectoryPath;
      if (dirPath == null || dirPath.trim().isEmpty) {
        if (onPickDirectory != null) {
          dirPath = await onPickDirectory!(dialogTitle: 'Оберіть папку з Markdown для імпорту в базу даних');
        }
      }

      if (dirPath == null || dirPath.trim().isEmpty) {
        return {'success': false, 'cancelled': true};
      }

      if (onEnsurePermission != null) {
        await onEnsurePermission!(dirPath.trim());
      }

      final dir = Directory(dirPath.trim());
      if (!await dir.exists()) {
        return {'success': false, 'error': 'Папка не існує: $dirPath'};
      }

      final migrationService = DriftMigrationService(db: db);
      final count = await migrationService.migrateFromDirectory(dir);
      final accounts = await loadAccounts();
      final months = await listAvailableMonths();

      if (accounts.isEmpty && months.isEmpty && count == 0) {
        return {
          'success': false,
          'error': 'У вказаній папці не знайдено даних бюджету (accounts.json або *.md), або доступ заблоковано дозволами Android.',
        };
      }

      notifyDataMutation();
      return {
        'success': true,
        'directory': dir.path,
        'count': count,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> exportEncryptedBackup({
    required String password,
    String? targetDirectoryPath,
  }) async {
    try {
      final service = EncryptedBackupService(db: db);
      final bytes = await service.createEncryptedBackupBytes(password: password);
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final fileName = 'lyhvar_backup_$dateStr.lyhvar';

      final saved = await saveExportedFile(
        bytes: bytes,
        fileName: fileName,
        targetDirectoryPath: targetDirectoryPath,
      );

      return {
        'success': true,
        'bytes': bytes,
        'fileName': fileName,
        'path': saved['path'] ?? fileName,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> inspectEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async {
    try {
      final service = EncryptedBackupService(db: db);
      final summary = await service.inspectBackupBytes(bytes: bytes, password: password);
      return {'success': true, 'summary': summary.toJson()};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<Map<String, dynamic>> restoreEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async {
    try {
      final service = EncryptedBackupService(db: db);
      final summary = await service.restoreFromBackupBytes(
        bytes: bytes,
        password: password,
        databaseFileToBackup: databaseFile,
      );
      await syncMainCurrencyFromDatabase();
      notifyDataMutation();
      return {'success': true, 'summary': summary.toJson()};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<bool> isDatabaseActive() async {
    try {
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      return state.hasData;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> disconnectDatabase() async {
    try {
      _onSyncDisabled?.call();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, true);
      await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, false);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> reconnectPreviousDatabase() async {
    try {
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      final prefs = await SharedPreferences.getInstance();
      if (state.hasData) {
        await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
        await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, true);
        await syncMainCurrencyFromDatabase();
        return true;
      }

      // Fallback: if current DB was wiped/empty, try restoring from the newest local backup.
      final backups = await listLocalBackups();
      if (backups.isNotEmpty) {
        final res = await restoreFromLocalBackup(backups.first['path'] as String);
        if (res['success'] == true) {
          await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
          await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, true);
          await syncMainCurrencyFromDatabase();
          return true;
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Map<String, dynamic>?> getPreviousDatabaseInfo() async {
    try {
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      if (state.hasData) {
        DateTime? modifiedAt;
        if (databaseFile != null && await databaseFile!.exists()) {
          final stat = await databaseFile!.stat();
          modifiedAt = stat.modified;
        }
        return {
          'source': 'active_disconnected',
          'accountsCount': state.accountsCount,
          'monthsCount': state.monthsCount,
          'modifiedAt': (modifiedAt ?? DateTime.now()).toIso8601String(),
        };
      }

      final backups = await listLocalBackups();
      if (backups.isNotEmpty) {
        final latest = backups.first;
        return {
          'source': 'local_backup',
          'path': latest['path'],
          'accountsCount': latest['accountsCount'],
          'monthsCount': latest['monthsCount'],
          'modifiedAt': latest['modifiedAt'],
        };
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listLocalBackups() async {
    final dbDir = databaseFile?.parent;
    if (dbDir == null) return const [];
    final list = await DatabaseSafetyService.listLocalBackups(dbDir);
    return list.map((b) => b.toJson()).toList();
  }

  @override
  Future<Map<String, dynamic>> restoreFromLocalBackup(String backupPath) async {
    try {
      final dbDir = databaseFile?.parent;
      final safetyDir = dbDir != null
          ? Directory(p.join(dbDir.path, DatabaseSafetyService.backupsFolderName))
          : Directory.systemTemp;

      final res = await DatabaseSafetyService.restoreFromLocalBackupFile(
        targetDb: db,
        backupFile: File(backupPath),
        safetyBackupDir: safetyDir,
        fallbackSourceFile: databaseFile,
      );
      _lastSafetyBackupPath = res.safetyBackupPath;
      await syncMainCurrencyFromDatabase();
      notifyDataMutation();
      return {
        'success': true,
        'accountsCount': res.accountsCount,
        'monthsCount': res.monthsCount,
        'safetyBackupPath': res.safetyBackupPath,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  @override
  Future<String?> getDatabaseMainCurrency() async {
    return SyncMergeEngine(db: db).getMainCurrency();
  }

  @override
  Future<void> setDatabaseMainCurrency(String code) async {
    final normalized = code.trim().toUpperCase();
    await SyncMergeEngine(db: db).setMainCurrency(normalized);
    await CurrencyRateService.instance.setMainCurrency(normalized);
    notifyDataMutation();
  }

  @override
  Future<String> syncMainCurrencyFromDatabase() async {
    final mergeEngine = SyncMergeEngine(db: db);
    var resolved = await mergeEngine.getMainCurrency();

    if (resolved == null) {
      // Legacy database without stored main_currency: infer from active accounts,
      // falling back to the app's current currency, and persist with timestamp 0
      // so an explicit remote setting wins on future syncs.
      resolved = await mergeEngine.inferMainCurrencyFromAccounts() ??
          CurrencyRateService.instance.mainCurrency;
      final state = await DatabaseSafetyService.inspectDatabaseState(db);
      if (state.hasData) {
        await mergeEngine.setMainCurrency(resolved, updatedAt: 0);
      }
    }

    await CurrencyRateService.instance.setMainCurrency(resolved);
    return resolved;
  }
}
