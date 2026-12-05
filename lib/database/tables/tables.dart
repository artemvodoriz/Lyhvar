import 'package:drift/drift.dart';

/// Common mixin for tables that support incremental synchronization.
mixin SyncableTable on Table {
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
}

/// Database schema definition for accounts.
@DataClassName('AccountEntry')
class Accounts extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get currency => text().withDefault(const Constant('EUR'))();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  BoolColumn get isCredit => boolean().withDefault(const Constant(false))();
  BoolColumn get isCash => boolean().withDefault(const Constant(false))();
  BoolColumn get isPaymentSystem => boolean().withDefault(const Constant(false))();
  BoolColumn get isBusiness => boolean().withDefault(const Constant(false))();
  RealColumn get totalCreditAmount => real().nullable()();
  RealColumn get monthlyPayment => real().nullable()();
  TextColumn get creditStartDate => text().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get orderIndex => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for categories.
@DataClassName('CategoryEntry')
class Categories extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  BoolColumn get isIncome => boolean().withDefault(const Constant(false))();
  BoolColumn get isTransfer => boolean().withDefault(const Constant(false))();
  IntColumn get orderIndex => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for subcategories.
@DataClassName('SubcategoryEntry')
class Subcategories extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get categoryId => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  IntColumn get orderIndex => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for months.
@DataClassName('MonthEntry')
class Months extends Table with SyncableTable {
  TextColumn get id => text()(); // e.g. '2026-10'
  TextColumn get title => text()();
  RealColumn get exchangeRateUsdEur => real().withDefault(const Constant(0.89))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for month opening balances per account.
@TableIndex(name: 'idx_mob_month_deleted', columns: {#monthId, #isDeleted})
@TableIndex(name: 'idx_mob_updated_at', columns: {#updatedAt})
@DataClassName('MonthOpeningBalanceEntry')
class MonthOpeningBalances extends Table with SyncableTable {
  TextColumn get monthId => text()();
  TextColumn get accountName => text()();
  RealColumn get balance => real()();

  @override
  Set<Column> get primaryKey => {monthId, accountName};
}

/// Database schema definition for transactions.
@TableIndex(name: 'idx_tx_month_deleted', columns: {#monthId, #isDeleted})
@TableIndex(name: 'idx_tx_account_deleted', columns: {#account, #isDeleted})
@TableIndex(name: 'idx_tx_updated_at', columns: {#updatedAt})
@DataClassName('TransactionEntry')
class Transactions extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get monthId => text()();
  TextColumn get date => text()();
  TextColumn get category => text()();
  TextColumn get subcategory => text().withDefault(const Constant(''))();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get account => text()();
  RealColumn get amount => real()();
  TextColumn get currency => text().withDefault(const Constant('EUR'))();
  IntColumn get businessPercent => integer().nullable()();
  BoolColumn get isTaxDeduction => boolean().withDefault(const Constant(false))();
  TextColumn get taxRole => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for transfers.
@TableIndex(name: 'idx_tr_month_deleted', columns: {#monthId, #isDeleted})
@TableIndex(name: 'idx_tr_updated_at', columns: {#updatedAt})
@DataClassName('TransferEntry')
class Transfers extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get monthId => text()();
  TextColumn get date => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get fromAccount => text()();
  TextColumn get toAccount => text()();
  RealColumn get amount => real()();
  TextColumn get currency => text().withDefault(const Constant('EUR'))();
  RealColumn get toAmount => real().nullable()();
  TextColumn get toCurrency => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for tax allowances.
@TableIndex(name: 'idx_ta_month_deleted', columns: {#monthId, #isDeleted})
@TableIndex(name: 'idx_ta_updated_at', columns: {#updatedAt})
@DataClassName('TaxAllowanceEntry')
class TaxAllowances extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get monthId => text()();
  TextColumn get title => text()();
  TextColumn get unitType => text().withDefault(const Constant('days'))();
  TextColumn get unitLabel => text().withDefault(const Constant('дні'))();
  RealColumn get quantity => real().withDefault(const Constant(1.0))();
  RealColumn get ratePerUnit => real().withDefault(const Constant(0.0))();
  RealColumn get amount => real()();
  TextColumn get currency => text().withDefault(const Constant('EUR'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get icon => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for business assets.
@DataClassName('BusinessAssetEntry')
class BusinessAssets extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get purchaseDate => text()();
  RealColumn get initialCost => real()();
  TextColumn get currency => text().withDefault(const Constant('EUR'))();
  IntColumn get usefulLifeMonths => integer().withDefault(const Constant(36))();
  IntColumn get businessPercent => integer().withDefault(const Constant(100))();
  RealColumn get customMonthlyDepreciation => real().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get icon => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for custom SVG icons.
@DataClassName('CustomSvgIconEntry')
class CustomSvgIcons extends Table with SyncableTable {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get category => text().withDefault(const Constant('Мої SVG'))();
  TextColumn get svgString => text()();
  TextColumn get tags => text().withDefault(const Constant('[]'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Key-value storage for synchronization metadata and state.
@DataClassName('SyncMetadataEntry')
class SyncMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}


