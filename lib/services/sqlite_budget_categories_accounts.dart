part of 'sqlite_budget_repository.dart';

/// Category, account, refactoring, audit, and credit payment queries.
mixin _SqliteCategoriesAccountsMixin on _SqliteBudgetRepositoryBase {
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
}
