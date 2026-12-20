import 'dart:math';
import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../models/sync_delta.dart';

/// Summary report returned after merging a [SyncDelta].
class SyncMergeResult {
  final int appliedChanges;
  final int skippedChanges;
  final int highestTimestamp;

  const SyncMergeResult({
    required this.appliedChanges,
    required this.skippedChanges,
    required this.highestTimestamp,
  });

  @override
  String toString() =>
      'SyncMergeResult(applied: $appliedChanges, skipped: $skippedChanges, maxTime: $highestTimestamp)';
}

/// Core reconciliation engine implementing Last-Write-Wins (LWW) conflict resolution.
class SyncMergeEngine {
  static const String metaKeyMainCurrency = 'main_currency';
  static const String metaKeyMainCurrencyUpdatedAt = 'main_currency_updated_at';

  final AppDatabase db;

  const SyncMergeEngine({required this.db});

  /// Reads the database-scoped main currency code, if stored.
  Future<String?> getMainCurrency() async {
    final val = await getMetadata(metaKeyMainCurrency);
    if (val == null || val.trim().isEmpty) return null;
    return val.trim().toUpperCase();
  }

  /// Reads the timestamp of the last explicit main currency update, or 0 if unset.
  Future<int> getMainCurrencyUpdatedAt() async {
    final str = await getMetadata(metaKeyMainCurrencyUpdatedAt);
    return str != null ? int.tryParse(str) ?? 0 : 0;
  }

  /// Persists the database-scoped main currency code with a timestamp for LWW sync.
  Future<void> setMainCurrency(String code, {int? updatedAt}) async {
    final normalized = code.trim().toUpperCase();
    final ts = updatedAt ?? DateTime.now().millisecondsSinceEpoch;
    await setMetadata(metaKeyMainCurrency, normalized);
    await setMetadata(metaKeyMainCurrencyUpdatedAt, ts.toString());
  }

  /// Clears stored main currency metadata (used before restoring legacy snapshots without one).
  Future<void> clearMainCurrency() async {
    await (db.delete(db.syncMetadata)
          ..where((t) => t.key.isIn([metaKeyMainCurrency, metaKeyMainCurrencyUpdatedAt])))
        .go();
  }

  /// Infers the most frequent currency among active accounts (non-archived first).
  Future<String?> inferMainCurrencyFromAccounts() async {
    final allAccounts = (await db.select(db.accounts).get()).where((a) => !a.isDeleted).toList();
    if (allAccounts.isEmpty) return null;

    final activeNonArchived = allAccounts.where((a) => !a.isArchived).toList();
    final pool = activeNonArchived.isNotEmpty ? activeNonArchived : allAccounts;

    final counts = <String, int>{};
    for (final a in pool) {
      final code = a.currency.trim().toUpperCase();
      if (code.isEmpty) continue;
      counts[code] = (counts[code] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;

    String? bestCode;
    int bestCount = -1;
    for (final entry in counts.entries) {
      if (entry.value > bestCount) {
        bestCount = entry.value;
        bestCode = entry.key;
      }
    }
    return bestCode;
  }

  /// Reads a metadata key from [SyncMetadata].
  Future<String?> getMetadata(String key) async {
    final row = await (db.select(db.syncMetadata)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// Writes a metadata key-value pair to [SyncMetadata].
  Future<void> setMetadata(String key, String value) async {
    await db.into(db.syncMetadata).insertOnConflictUpdate(
          SyncMetadataCompanion.insert(
            key: key,
            value: value,
          ),
        );
  }

  /// Returns the timestamp of the last successful sync, or 0 if never synced.
  Future<int> getLastSyncTimestamp() async {
    final str = await getMetadata('last_sync_timestamp');
    return str != null ? int.tryParse(str) ?? 0 : 0;
  }

  /// Saves the last successful sync timestamp.
  Future<void> setLastSyncTimestamp(int timestamp) async {
    await setMetadata('last_sync_timestamp', timestamp.toString());
  }

  /// Retrieves or generates a persistent device identifier.
  Future<String> getDeviceId() async {
    var id = await getMetadata('device_id');
    if (id == null || id.isEmpty) {
      final random = Random.secure();
      final values = List<int>.generate(16, (i) => random.nextInt(256));
      id = values.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await setMetadata('device_id', id);
    }
    return id;
  }

  /// Generates a [SyncDelta] containing all local modifications since [sinceTimestamp].
  Future<SyncDelta> generateDelta({
    required int sinceTimestamp,
    String? deviceId,
  }) async {
    final devId = deviceId ?? await getDeviceId();
    final now = DateTime.now().millisecondsSinceEpoch;

    final accounts = await (db.select(db.accounts)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final categories = await (db.select(db.categories)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final subcategories = await (db.select(db.subcategories)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final months = await (db.select(db.months)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final monthOpeningBalances = await (db.select(db.monthOpeningBalances)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final transactions = await (db.select(db.transactions)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final transfers = await (db.select(db.transfers)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final taxAllowances = await (db.select(db.taxAllowances)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final businessAssets = await (db.select(db.businessAssets)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final customSvgIcons = await (db.select(db.customSvgIcons)
          ..where((t) => sinceTimestamp == 0
              ? t.isDeleted.equals(false)
              : t.updatedAt.isBiggerThanValue(sinceTimestamp)))
        .get();

    final storedCurrency = await getMainCurrency();
    final storedCurrencyTs = await getMainCurrencyUpdatedAt();
    final includeMainCurrency = storedCurrency != null &&
        (sinceTimestamp == 0 || storedCurrencyTs > sinceTimestamp);

    return SyncDelta(
      timestamp: now,
      deviceId: devId,
      accounts: accounts,
      categories: categories,
      subcategories: subcategories,
      months: months,
      monthOpeningBalances: monthOpeningBalances,
      transactions: transactions,
      transfers: transfers,
      taxAllowances: taxAllowances,
      businessAssets: businessAssets,
      customSvgIcons: customSvgIcons,
      mainCurrency: includeMainCurrency ? storedCurrency : null,
      mainCurrencyUpdatedAt: includeMainCurrency ? storedCurrencyTs : null,
    );
  }

  /// Merges a remote [SyncDelta] into the local database using Last-Write-Wins (LWW).
  /// If [isBaseline] is true, existing local user-data tables are cleared atomically
  /// inside the transaction before applying the remote snapshot so two distinct
  /// databases can never mix together.
  Future<SyncMergeResult> mergeDelta(SyncDelta remoteDelta, {bool isBaseline = false}) async {
    int applied = 0;
    int skipped = 0;
    int highestTimestamp = 0;

    void trackTime(int time) {
      if (time > highestTimestamp) {
        highestTimestamp = time;
      }
    }

    await db.transaction(() async {
      if (isBaseline) {
        await db.delete(db.transactions).go();
        await db.delete(db.transfers).go();
        await db.delete(db.taxAllowances).go();
        await db.delete(db.monthOpeningBalances).go();
        await db.delete(db.months).go();
        await db.delete(db.subcategories).go();
        await db.delete(db.categories).go();
        await db.delete(db.accounts).go();
        await db.delete(db.businessAssets).go();
        await db.delete(db.customSvgIcons).go();
      }

      Future<void> mergeTable<Tbl extends Table, Row extends DataClass>({
        required TableInfo<Tbl, Row> table,
        required List<Row> incoming,
        required String Function(Row) keyOf,
        required int Function(Row) updatedAtOf,
        required Insertable<Row> Function(Row) toCompanion,
      }) async {
        if (incoming.isEmpty) return;

        final Map<String, int>? localUpdatedAt = isBaseline
            ? null
            : {
                for (final r in await db.select(table).get()) keyOf(r): updatedAtOf(r),
              };

        final List<Insertable<Row>> toWrite = [];
        for (final inc in incoming) {
          final incTime = updatedAtOf(inc);
          trackTime(incTime);
          final existingTime = localUpdatedAt?[keyOf(inc)];
          if (isBaseline || existingTime == null || incTime >= existingTime) {
            toWrite.add(toCompanion(inc));
            applied++;
          } else {
            skipped++;
          }
        }

        if (toWrite.isNotEmpty) {
          await db.batch((batch) {
            batch.insertAllOnConflictUpdate(table, toWrite);
          });
        }
      }

      await mergeTable(
        table: db.accounts,
        incoming: remoteDelta.accounts,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.categories,
        incoming: remoteDelta.categories,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.subcategories,
        incoming: remoteDelta.subcategories,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.months,
        incoming: remoteDelta.months,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.monthOpeningBalances,
        incoming: remoteDelta.monthOpeningBalances,
        keyOf: (r) => '${r.monthId}\x00${r.accountName}',
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.transactions,
        incoming: remoteDelta.transactions,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.transfers,
        incoming: remoteDelta.transfers,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.taxAllowances,
        incoming: remoteDelta.taxAllowances,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.businessAssets,
        incoming: remoteDelta.businessAssets,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );
      await mergeTable(
        table: db.customSvgIcons,
        incoming: remoteDelta.customSvgIcons,
        keyOf: (r) => r.id,
        updatedAtOf: (r) => r.updatedAt,
        toCompanion: (r) => r.toCompanion(false),
      );

      // LWW merge for database-scoped main currency metadata.
      if (remoteDelta.mainCurrency != null && remoteDelta.mainCurrency!.trim().isNotEmpty) {
        final incCurrency = remoteDelta.mainCurrency!.trim().toUpperCase();
        final incTime = remoteDelta.mainCurrencyUpdatedAt ?? 0;
        trackTime(incTime);
        final localCurrency = await getMainCurrency();
        final localTime = await getMainCurrencyUpdatedAt();
        if (isBaseline || localCurrency == null || incTime >= localTime) {
          await setMainCurrency(incCurrency, updatedAt: incTime);
          applied++;
        } else {
          skipped++;
        }
      } else if (isBaseline) {
        // Legacy baseline snapshot without mainCurrency: clear old metadata so the app
        // infers currency from the restored snapshot's accounts rather than keeping stale state.
        await clearMainCurrency();
      }
    });

    return SyncMergeResult(
      appliedChanges: applied,
      skippedChanges: skipped,
      highestTimestamp: highestTimestamp,
    );
  }
}

