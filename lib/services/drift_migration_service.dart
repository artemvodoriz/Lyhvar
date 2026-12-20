import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/category_model.dart';
import '../models/custom_svg_icon.dart';
import 'markdown_parser.dart';
import 'record_id.dart';

/// Handles one-time migration from Markdown and JSON files to SQLite via Drift.
class DriftMigrationService {
  final AppDatabase db;

  const DriftMigrationService({required this.db});

  /// Checks if the database is currently empty (no accounts and no months).
  Future<bool> isDatabaseEmpty() async {
    final accounts = await db.select(db.accounts).get();
    final months = await db.select(db.months).get();
    return accounts.where((a) => !a.isDeleted).isEmpty &&
        months.where((m) => !m.isDeleted).isEmpty;
  }

  /// Migrates all budget files and JSON metadata from [sourceDir] into [db].
  Future<int> migrateFromDirectory(Directory sourceDir) async {
    if (!await sourceDir.exists()) return 0;

    int totalMonthsMigrated = 0;

    await db.transaction(() async {
      // 1. Migrate Accounts
      final accountsFile = File('${sourceDir.path}/accounts.json');
      if (await accountsFile.exists()) {
        try {
          final content = await accountsFile.readAsString();
          final dynamic decoded = jsonDecode(content);
          if (decoded is List) {
            final accounts = decoded.map((e) => AccountModel.fromJson(e as Map<String, dynamic>)).toList();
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
                    ),
                  );
            }
          }
        } catch (_) {}
      }

      // 2. Migrate Categories & Subcategories
      final categoriesFile = File('${sourceDir.path}/categories.json');
      if (await categoriesFile.exists()) {
        try {
          final content = await categoriesFile.readAsString();
          final dynamic decoded = jsonDecode(content);
          List<CategoryModel> categories = [];
          if (decoded is List) {
            categories = decoded.map((e) => CategoryModel.fromJson(e as Map<String, dynamic>)).toList();
          } else if (decoded is Map<String, dynamic>) {
            categories = decoded.entries.map((e) {
              final subs = (e.value as List<dynamic>?)?.map((s) => s.toString()).toList() ?? [];
              return CategoryModel(name: e.key, subcategories: subs);
            }).toList();
          }

          for (int i = 0; i < categories.length; i++) {
            final cat = categories[i];
            final catId = '${cat.name}_${cat.isIncome ? "inc" : "exp"}_${cat.isTransfer ? "tr" : "std"}';
            await db.into(db.categories).insertOnConflictUpdate(
                  CategoriesCompanion.insert(
                    id: catId,
                    name: cat.name,
                    icon: Value(cat.icon),
                    color: Value(cat.color),
                    isIncome: Value(cat.isIncome),
                    isTransfer: Value(cat.isTransfer),
                    orderIndex: Value(i),
                  ),
                );

            for (int j = 0; j < cat.subcategoryItems.length; j++) {
              final sub = cat.subcategoryItems[j];
              final subId = '${catId}_${sub.name}';
              await db.into(db.subcategories).insertOnConflictUpdate(
                    SubcategoriesCompanion.insert(
                      id: subId,
                      categoryId: catId,
                      name: sub.name,
                      icon: Value(sub.icon),
                      color: Value(sub.color),
                      orderIndex: Value(j),
                    ),
                  );
            }
          }
        } catch (_) {}
      }

      // 3. Migrate Custom Icons
      final iconsFile = File('${sourceDir.path}/custom_icons.json');
      if (await iconsFile.exists()) {
        try {
          final content = await iconsFile.readAsString();
          final dynamic decoded = jsonDecode(content);
          if (decoded is List) {
            final icons = decoded.map((e) => CustomSvgIcon.fromJson(e as Map<String, dynamic>)).toList();
            for (final icon in icons) {
              await db.into(db.customSvgIcons).insertOnConflictUpdate(
                    CustomSvgIconsCompanion.insert(
                      id: icon.id,
                      name: icon.name,
                      category: Value(icon.category),
                      svgString: icon.svgString,
                      tags: Value(jsonEncode(icon.tags)),
                    ),
                  );
            }
          }
        } catch (_) {}
      }

      // 4. Migrate Business Assets
      final assetsMdFile = File('${sourceDir.path}/business/assets.md');
      List<BusinessAsset> assets = [];
      if (await assetsMdFile.exists()) {
        try {
          final content = await assetsMdFile.readAsString();
          assets = BusinessAsset.parseMarkdown(content);
        } catch (_) {}
      }
      if (assets.isEmpty) {
        final assetsJsonFile = File('${sourceDir.path}/assets.json');
        if (await assetsJsonFile.exists()) {
          try {
            final content = await assetsJsonFile.readAsString();
            final dynamic decoded = jsonDecode(content);
            if (decoded is List) {
              assets = decoded.whereType<Map<String, dynamic>>().map((e) => BusinessAsset.fromJson(e)).toList();
            }
          } catch (_) {}
        }
      }
      for (final asset in assets) {
        await db.into(db.businessAssets).insertOnConflictUpdate(
              BusinessAssetsCompanion.insert(
                id: asset.id,
                name: asset.name,
                purchaseDate: asset.purchaseDate,
                initialCost: asset.initialCost,
                currency: Value(asset.currency),
                usefulLifeMonths: Value(asset.usefulLifeMonths),
                businessPercent: Value(asset.businessPercent),
                customMonthlyDepreciation: Value(asset.customMonthlyDepreciation),
                notes: Value(asset.notes),
                isActive: Value(asset.isActive),
                icon: Value(asset.icon),
              ),
            );
      }

      // 5. Migrate Monthly Budget Files (*.md)
      final entities = await sourceDir.list().toList();
      final mdFiles = entities
          .whereType<File>()
          .where((f) => RegExp(r'^\d{4}-\d{2}\.md$').hasMatch(f.uri.pathSegments.last))
          .toList();

      for (final file in mdFiles) {
        final budget = await MarkdownParser.loadFile(file);

        // Insert Month
        await db.into(db.months).insertOnConflictUpdate(
              MonthsCompanion.insert(
                id: budget.monthId,
                title: budget.title,
                exchangeRateUsdEur: Value(budget.exchangeRateUsdEur),
              ),
            );

        // Insert Opening Balances
        for (final entry in budget.openingBalances.entries) {
          await db.into(db.monthOpeningBalances).insertOnConflictUpdate(
                MonthOpeningBalancesCompanion.insert(
                  monthId: budget.monthId,
                  accountName: entry.key,
                  balance: entry.value,
                ),
              );
        }

        // Insert Transactions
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
                ),
              );
        }

        // Insert Transfers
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
                ),
              );
        }

        // Insert Tax Allowances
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
                ),
              );
        }

        totalMonthsMigrated++;
      }
    });

    return totalMonthsMigrated;
  }
}
