import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/database/app_database.dart';
import 'package:lyhvar/models/sync_delta.dart';
import 'package:lyhvar/services/sqlite_budget_repository.dart';
import 'package:lyhvar/services/sync_merge_engine.dart';

void main() {
  group('SyncMergeEngine Tests', () {
    late AppDatabase db;
    late SqliteBudgetRepository repo;
    late SyncMergeEngine engine;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = SqliteBudgetRepository(db: db);
      engine = SyncMergeEngine(db: db);
    });

    tearDown(() async {
      await db.close();
    });

    test('generateDelta only returns records updated after sinceTimestamp', () async {
      final t1 = 1000;
      final t2 = 2000;

      // Insert account at t1
      await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              id: 'Cash',
              name: 'Cash',
              updatedAt: Value(t1),
            ),
          );

      // Insert account at t2
      await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              id: 'Card',
              name: 'Card',
              updatedAt: Value(t2),
            ),
          );

      final deltaAll = await engine.generateDelta(sinceTimestamp: 0);
      expect(deltaAll.accounts.length, 2);

      final deltaSinceT1 = await engine.generateDelta(sinceTimestamp: t1);
      expect(deltaSinceT1.accounts.length, 1);
      expect(deltaSinceT1.accounts.first.name, 'Card');

      final deltaSinceT2 = await engine.generateDelta(sinceTimestamp: t2);
      expect(deltaSinceT2.accounts.isEmpty, isTrue);
    });

    test('mergeDelta applies remote changes when remote updatedAt is newer (LWW)', () async {
      final t1 = 1000;
      final t2 = 2000;

      // Local has account with EUR at t1
      await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              id: 'Bank',
              name: 'Bank',
              currency: const Value('EUR'),
              updatedAt: Value(t1),
            ),
          );

      // Remote has account with USD at t2
      final remoteDelta = SyncDelta(
        timestamp: t2,
        deviceId: 'remote-device',
        accounts: [
          AccountEntry(
            id: 'Bank',
            name: 'Bank',
            currency: 'USD',
            isCredit: false,
            isCash: false,
            isPaymentSystem: false,
            isBusiness: false,
            isArchived: false,
            orderIndex: 0,
            updatedAt: t2,
            isDeleted: false,
          ),
        ],
      );

      final result = await engine.mergeDelta(remoteDelta);
      expect(result.appliedChanges, 1);
      expect(result.skippedChanges, 0);

      final updatedAccounts = await repo.loadAccounts();
      expect(updatedAccounts.first.currency, 'USD');
    });

    test('mergeDelta skips remote changes when local updatedAt is newer', () async {
      final t1 = 1000;
      final t2 = 2000;

      // Local has account with EUR at t2 (newer)
      await db.into(db.accounts).insert(
            AccountsCompanion.insert(
              id: 'Bank',
              name: 'Bank',
              currency: const Value('EUR'),
              updatedAt: Value(t2),
            ),
          );

      // Remote has older account with USD at t1
      final remoteDelta = SyncDelta(
        timestamp: t1,
        deviceId: 'remote-device',
        accounts: [
          AccountEntry(
            id: 'Bank',
            name: 'Bank',
            currency: 'USD',
            isCredit: false,
            isCash: false,
            isPaymentSystem: false,
            isBusiness: false,
            isArchived: false,
            orderIndex: 0,
            updatedAt: t1,
            isDeleted: false,
          ),
        ],
      );

      final result = await engine.mergeDelta(remoteDelta);
      expect(result.appliedChanges, 0);
      expect(result.skippedChanges, 1);

      final accounts = await repo.loadAccounts();
      expect(accounts.first.currency, 'EUR');
    });

    test('mergeDelta propagates remote soft-deletion tombstone', () async {
      final t1 = 1000;
      final t2 = 2000;

      // Local has active transaction at t1
      await db.into(db.months).insert(
            MonthsCompanion.insert(
              id: '2026-10',
              title: 'Жовтень 2026',
              updatedAt: Value(t1),
            ),
          );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: 'tx-1',
              monthId: '2026-10',
              date: '2026-10-01',
              category: 'Food',
              account: 'Bank',
              amount: 50.0,
              updatedAt: Value(t1),
            ),
          );

      // Verify transaction is visible
      final monthBefore = await repo.loadMonth('2026-10');
      expect(monthBefore!.transactions.length, 1);

      // Remote sends tombstone (isDeleted: true) at t2
      final remoteDelta = SyncDelta(
        timestamp: t2,
        deviceId: 'phone-device',
        transactions: [
          TransactionEntry(
            id: 'tx-1',
            monthId: '2026-10',
            date: '2026-10-01',
            category: 'Food',
            subcategory: '',
            note: '',
            account: 'Bank',
            amount: 50.0,
            currency: 'EUR',
            isTaxDeduction: false,
            updatedAt: t2,
            isDeleted: true,
          ),
        ],
      );

      final mergeRes = await engine.mergeDelta(remoteDelta);
      expect(mergeRes.appliedChanges, 1);

      // Verification: transaction is now excluded from repo.loadMonth queries
      final monthAfter = await repo.loadMonth('2026-10');
      expect(monthAfter!.transactions.isEmpty, isTrue);

      // But row still exists in SQLite with isDeleted: true to keep tombstone
      final rawRow = await (db.select(db.transactions)..where((t) => t.id.equals('tx-1'))).getSingle();
      expect(rawRow.isDeleted, isTrue);
    });

    test('DeviceId and metadata persistence roundtrip', () async {
      final id1 = await engine.getDeviceId();
      expect(id1, isNotEmpty);

      // Same engine should return identical device id
      final id2 = await engine.getDeviceId();
      expect(id2, equals(id1));

      // Check lastSyncTimestamp
      expect(await engine.getLastSyncTimestamp(), 0);
      await engine.setLastSyncTimestamp(123456789);
      expect(await engine.getLastSyncTimestamp(), 123456789);
    });
  });
}
