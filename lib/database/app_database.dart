import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'tables/tables.dart';

part 'app_database.g.dart';

/// Main database instance for the Lyhvar application.
@DriftDatabase(tables: [
  Accounts,
  Categories,
  Subcategories,
  Months,
  MonthOpeningBalances,
  Transactions,
  Transfers,
  TaxAllowances,
  BusinessAssets,
  CustomSvgIcons,
  SyncMetadata,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _defaultConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(accounts, accounts.updatedAt);
            await m.addColumn(accounts, accounts.isDeleted);
            await m.addColumn(categories, categories.updatedAt);
            await m.addColumn(categories, categories.isDeleted);
            await m.addColumn(subcategories, subcategories.updatedAt);
            await m.addColumn(subcategories, subcategories.isDeleted);
            await m.addColumn(months, months.updatedAt);
            await m.addColumn(months, months.isDeleted);
            await m.addColumn(monthOpeningBalances, monthOpeningBalances.updatedAt);
            await m.addColumn(monthOpeningBalances, monthOpeningBalances.isDeleted);
            await m.addColumn(transactions, transactions.updatedAt);
            await m.addColumn(transactions, transactions.isDeleted);
            await m.addColumn(transfers, transfers.updatedAt);
            await m.addColumn(transfers, transfers.isDeleted);
            await m.addColumn(taxAllowances, taxAllowances.updatedAt);
            await m.addColumn(taxAllowances, taxAllowances.isDeleted);
            await m.addColumn(businessAssets, businessAssets.updatedAt);
            await m.addColumn(businessAssets, businessAssets.isDeleted);
            await m.addColumn(customSvgIcons, customSvgIcons.updatedAt);
            await m.addColumn(customSvgIcons, customSvgIcons.isDeleted);
            await m.createTable(syncMetadata);
          }
          if (from < 3) {
            await m.createIndex(idxMobMonthDeleted);
            await m.createIndex(idxMobUpdatedAt);
            await m.createIndex(idxTxMonthDeleted);
            await m.createIndex(idxTxAccountDeleted);
            await m.createIndex(idxTxUpdatedAt);
            await m.createIndex(idxTrMonthDeleted);
            await m.createIndex(idxTrUpdatedAt);
            await m.createIndex(idxTaMonthDeleted);
            await m.createIndex(idxTaUpdatedAt);
          }
        },
      );

  static QueryExecutor _defaultConnection() {
    return LazyDatabase(() async {
      final file = File('budget_data/lyhvar.sqlite');
      return NativeDatabase.createInBackground(file);
    });
  }
}

