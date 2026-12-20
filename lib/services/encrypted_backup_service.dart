import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../database/app_database.dart';
import '../models/sync_delta.dart';
import 'encryption_service.dart';
import 'sync_merge_engine.dart';

/// Metadata summary of an encrypted Lyhvar backup file for user preview.
class LyhvarBackupSummary {
  final int version;
  final DateTime createdAt;
  final String deviceId;
  final int accountsCount;
  final int monthsCount;
  final int transactionsCount;
  final int transfersCount;
  final String? earliestMonth;
  final String? latestMonth;

  const LyhvarBackupSummary({
    required this.version,
    required this.createdAt,
    required this.deviceId,
    required this.accountsCount,
    required this.monthsCount,
    required this.transactionsCount,
    required this.transfersCount,
    this.earliestMonth,
    this.latestMonth,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'createdAt': createdAt.toIso8601String(),
        'deviceId': deviceId,
        'accountsCount': accountsCount,
        'monthsCount': monthsCount,
        'transactionsCount': transactionsCount,
        'transfersCount': transfersCount,
        'earliestMonth': earliestMonth,
        'latestMonth': latestMonth,
      };

  factory LyhvarBackupSummary.fromJson(Map<String, dynamic> json) {
    return LyhvarBackupSummary(
      version: json['version'] as int? ?? 1,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
      deviceId: json['deviceId']?.toString() ?? '',
      accountsCount: json['accountsCount'] as int? ?? 0,
      monthsCount: json['monthsCount'] as int? ?? 0,
      transactionsCount: json['transactionsCount'] as int? ?? 0,
      transfersCount: json['transfersCount'] as int? ?? 0,
      earliestMonth: json['earliestMonth'] as String?,
      latestMonth: json['latestMonth'] as String?,
    );
  }
}

/// Service providing unified AES-256-GCM encrypted backup (.lyhvar) generation,
/// inspection, and clean restoration.
class EncryptedBackupService {
  final AppDatabase db;
  final EncryptionService encryptionService;

  EncryptedBackupService({
    required this.db,
    EncryptionService? encryptionService,
  }) : encryptionService = encryptionService ?? EncryptionService();

  static const String magicHeader = 'LYHVAR_BACKUP';
  static const int currentFormatVersion = 1;

  /// Creates encrypted backup bytes (*.lyhvar) for all data in the database.
  Future<Uint8List> createEncryptedBackupBytes({required String password}) async {
    final mergeEngine = SyncMergeEngine(db: db);
    final deviceId = await mergeEngine.getDeviceId();
    final delta = await mergeEngine.generateDelta(sinceTimestamp: 0, deviceId: deviceId);

    final monthsList = delta.months.map((m) => m.id).toList()..sort();
    final earliestMonth = monthsList.isNotEmpty ? monthsList.first : null;
    final latestMonth = monthsList.isNotEmpty ? monthsList.last : null;

    final summary = LyhvarBackupSummary(
      version: currentFormatVersion,
      createdAt: DateTime.now(),
      deviceId: deviceId,
      accountsCount: delta.accounts.where((a) => !a.isDeleted).length,
      monthsCount: delta.months.where((m) => !m.isDeleted).length,
      transactionsCount: delta.transactions.where((t) => !t.isDeleted).length,
      transfersCount: delta.transfers.where((t) => !t.isDeleted).length,
      earliestMonth: earliestMonth,
      latestMonth: latestMonth,
    );

    final payloadMap = {
      'magic': magicHeader,
      'version': currentFormatVersion,
      'summary': summary.toJson(),
      'data': delta.toJson(),
    };

    final rawJson = jsonEncode(payloadMap);
    final encryptedPayload = await encryptionService.encryptString(
      plaintext: rawJson,
      password: password,
    );

    final fileString = encryptedPayload.toJsonString();
    return Uint8List.fromList(utf8.encode(fileString));
  }

  /// Inspects and decrypts a .lyhvar file to return summary metadata without modifying the database.
  Future<LyhvarBackupSummary> inspectBackupBytes({
    required List<int> bytes,
    required String password,
  }) async {
    final fileString = utf8.decode(bytes);
    final payload = EncryptedPayload.fromJsonString(fileString);
    final decryptedString = await encryptionService.decryptString(
      payload: payload,
      password: password,
    );

    final Map<String, dynamic> decoded = jsonDecode(decryptedString) as Map<String, dynamic>;
    if (decoded['magic'] != magicHeader) {
      throw const FormatException('Невірний формат файлу резервної копії (відсутній заголовок Lyhvar)');
    }

    final summaryMap = decoded['summary'] as Map<String, dynamic>? ?? {};
    return LyhvarBackupSummary.fromJson(summaryMap);
  }

  /// Restores database completely from encrypted backup bytes, replacing existing records cleanly.
  Future<LyhvarBackupSummary> restoreFromBackupBytes({
    required List<int> bytes,
    required String password,
    File? databaseFileToBackup,
  }) async {
    final fileString = utf8.decode(bytes);
    final payload = EncryptedPayload.fromJsonString(fileString);
    final decryptedString = await encryptionService.decryptString(
      payload: payload,
      password: password,
    );

    final Map<String, dynamic> decoded = jsonDecode(decryptedString) as Map<String, dynamic>;
    if (decoded['magic'] != magicHeader) {
      throw const FormatException('Невірний формат файлу резервної копії');
    }

    final summaryMap = decoded['summary'] as Map<String, dynamic>? ?? {};
    final summary = LyhvarBackupSummary.fromJson(summaryMap);

    final dataMap = decoded['data'] as Map<String, dynamic>?;
    if (dataMap == null) {
      throw const FormatException('Дані резервної копії порожні або пошкоджені');
    }
    final delta = SyncDelta.fromJson(dataMap);

    // 1. Create encrypted safety backup of existing database in private app storage before restoring
    if (databaseFileToBackup != null && await databaseFileToBackup.exists()) {
      try {
        final existingBackupBytes = await createEncryptedBackupBytes(password: password);
        final now = DateTime.now();
        final dateStr =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
        final fileName = 'lyhvar_backup_pre_restore_$dateStr.lyhvar';
        final targetDir = databaseFileToBackup.parent;
        final safetyBackupFile = File('${targetDir.path}/$fileName');
        await safetyBackupFile.writeAsBytes(existingBackupBytes);
      } catch (_) {
        // Ignore if existing database is in an incomplete state
      }
    }

    // 2. Perform atomic clean replacement in database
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

      // Insert all records from backup delta
      for (final a in delta.accounts) {
        await db.into(db.accounts).insertOnConflictUpdate(a.toCompanion(false));
      }
      for (final c in delta.categories) {
        await db.into(db.categories).insertOnConflictUpdate(c.toCompanion(false));
      }
      for (final s in delta.subcategories) {
        await db.into(db.subcategories).insertOnConflictUpdate(s.toCompanion(false));
      }
      for (final m in delta.months) {
        await db.into(db.months).insertOnConflictUpdate(m.toCompanion(false));
      }
      for (final mob in delta.monthOpeningBalances) {
        await db.into(db.monthOpeningBalances).insertOnConflictUpdate(mob.toCompanion(false));
      }
      for (final tx in delta.transactions) {
        await db.into(db.transactions).insertOnConflictUpdate(tx.toCompanion(false));
      }
      for (final tr in delta.transfers) {
        await db.into(db.transfers).insertOnConflictUpdate(tr.toCompanion(false));
      }
      for (final ta in delta.taxAllowances) {
        await db.into(db.taxAllowances).insertOnConflictUpdate(ta.toCompanion(false));
      }
      for (final ba in delta.businessAssets) {
        await db.into(db.businessAssets).insertOnConflictUpdate(ba.toCompanion(false));
      }
      for (final icon in delta.customSvgIcons) {
        await db.into(db.customSvgIcons).insertOnConflictUpdate(icon.toCompanion(false));
      }

      final mergeEngine = SyncMergeEngine(db: db);
      if (delta.mainCurrency != null && delta.mainCurrency!.trim().isNotEmpty) {
        await mergeEngine.setMainCurrency(
          delta.mainCurrency!,
          updatedAt: delta.mainCurrencyUpdatedAt ?? DateTime.now().millisecondsSinceEpoch,
        );
      } else {
        await mergeEngine.clearMainCurrency();
      }
    });

    return summary;
  }
}

