import 'dart:io';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3_pkg;
import '../database/app_database.dart';
import '../models/sync_delta.dart';
import 'sync_merge_engine.dart';

/// Metadata describing a local SQLite backup file.
class LocalBackupInfo {
  final String path;
  final String fileName;
  final DateTime modifiedAt;
  final int sizeBytes;
  final int accountsCount;
  final int monthsCount;

  const LocalBackupInfo({
    required this.path,
    required this.fileName,
    required this.modifiedAt,
    required this.sizeBytes,
    this.accountsCount = 0,
    this.monthsCount = 0,
  });

  Map<String, dynamic> toJson() => {
        'path': path,
        'fileName': fileName,
        'modifiedAt': modifiedAt.toIso8601String(),
        'sizeBytes': sizeBytes,
        'accountsCount': accountsCount,
        'monthsCount': monthsCount,
      };
}

/// Manages canonical SQLite storage location, non-destructive legacy migration,
/// consistent `VACUUM INTO` backups, rolling daily auto-backups, integrity checks,
/// and safe sync isolation during database reset or disconnect.
class DatabaseSafetyService {
  static const String canonicalFolderName = 'Lyhvar';
  static const String defaultDbFileName = 'lyhvar.sqlite';
  static const String backupsFolderName = 'backups';
  static const String autoBackupsFolderName = 'auto';
  static const int maxAutoBackups = 7;
  static const Duration autoBackupInterval = Duration(hours: 24);

  static const String prefKeyDisconnected = 'lyhvar_db_disconnected';
  static const String prefKeyOnboardingCompleted = 'lyhvar_onboarding_completed';
  static const String prefKeySyncPassword = 'sync_password';
  static const String prefKeySyncProvider = 'sync_provider';
  static const String prefKeySyncLocalDir = 'sync_local_dir';
  static const String prefKeyLegacyCustomDir = 'custom_budget_data_directory';

  /// Formats a timestamp with seconds so rapid consecutive backups never collide.
  static String formatTimestamp(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$y-$m-${d}_$h-$min-$s';
  }

  /// Resolves the canonical private database directory (`<supportDir>/Lyhvar`).
  static Future<Directory> ensureCanonicalDirectory(Directory supportDir) async {
    final canonicalDir = Directory(p.join(supportDir.path, canonicalFolderName));
    if (!await canonicalDir.exists()) {
      await canonicalDir.create(recursive: true);
    }
    return canonicalDir;
  }

  /// Resolves the canonical SQLite database file, non-destructively migrating a legacy
  /// database from `Documents/lyhvar.sqlite` or `<supportDir>/lyhvar.sqlite` when found.
  ///
  /// New installations always create the database in `<supportDir>/Lyhvar/lyhvar.sqlite`.
  static Future<File> resolveCanonicalDatabaseFile({
    required Directory supportDir,
    Directory? documentsDir,
    String? homeDir,
    String dbFileName = defaultDbFileName,
  }) async {
    final canonicalDir = await ensureCanonicalDirectory(supportDir);
    final canonicalDb = File(p.join(canonicalDir.path, dbFileName));

    if (await canonicalDb.exists()) {
      return canonicalDb;
    }

    // Check known legacy locations in priority order without deleting originals.
    final legacyCandidates = <File>[
      if (homeDir != null && homeDir.isNotEmpty)
        File(p.join(homeDir, 'Library', 'Application Support', canonicalFolderName, dbFileName)),
      File(p.join(supportDir.path, dbFileName)),
      if (documentsDir != null) File(p.join(documentsDir.path, dbFileName)),
    ];

    for (final candidate in legacyCandidates) {
      if (p.equals(p.normalize(candidate.path), p.normalize(canonicalDb.path))) {
        continue;
      }
      if (await candidate.exists()) {
        final migrated = await migrateLegacyDatabaseFile(
          sourceFile: candidate,
          targetFile: canonicalDb,
        );
        if (migrated) {
          return canonicalDb;
        }
        // If migration failed for any reason, continue reading the existing legacy file safely.
        return candidate;
      }
    }

    return canonicalDb;
  }

  /// Non-destructively copies [sourceFile] into [targetFile], verifies `PRAGMA integrity_check`,
  /// and leaves the original file untouched (or copied as `.migrated_backup` when safe).
  static Future<bool> migrateLegacyDatabaseFile({
    required File sourceFile,
    required File targetFile,
  }) async {
    try {
      if (!await sourceFile.exists()) return false;
      if (await targetFile.exists()) return true;

      if (!await targetFile.parent.exists()) {
        await targetFile.parent.create(recursive: true);
      }

      final tempTarget = File('${targetFile.path}.migrating_tmp');
      if (await tempTarget.exists()) {
        await tempTarget.delete();
      }

      bool vacuumed = false;
      try {
        final rawDb = sqlite3_pkg.sqlite3.open(
          sourceFile.path,
          mode: sqlite3_pkg.OpenMode.readOnly,
        );
        try {
          final escaped = tempTarget.path.replaceAll("'", "''");
          rawDb.execute("VACUUM INTO '$escaped'");
          vacuumed = true;
        } finally {
          rawDb.close();
        }
      } catch (_) {
        vacuumed = false;
      }

      if (!vacuumed) {
        await sourceFile.copy(tempTarget.path);
      }

      final isValid = await verifyIntegrity(tempTarget);
      if (!isValid) {
        if (await tempTarget.exists()) {
          await tempTarget.delete();
        }
        return false;
      }

      await tempTarget.rename(targetFile.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Verifies SQLite file integrity using `PRAGMA integrity_check`.
  static Future<bool> verifyIntegrity(File dbFile) async {
    try {
      if (!await dbFile.exists()) return false;
      final stat = await dbFile.stat();
      if (stat.size == 0) return false;

      final rawDb = sqlite3_pkg.sqlite3.open(
        dbFile.path,
        mode: sqlite3_pkg.OpenMode.readOnly,
      );
      try {
        final result = rawDb.select('PRAGMA integrity_check');
        if (result.isEmpty) return false;
        final value = result.first.columnAt(0)?.toString().toLowerCase();
        return value == 'ok';
      } finally {
        rawDb.close();
      }
    } catch (_) {
      return false;
    }
  }

  /// Checks whether the open [db] contains any active user accounts or months.
  static Future<({bool hasData, int accountsCount, int monthsCount})> inspectDatabaseState(
    AppDatabase db,
  ) async {
    final accounts = await db.select(db.accounts).get();
    final months = await db.select(db.months).get();
    final activeAccounts = accounts.where((a) => !a.isDeleted).length;
    final activeMonths = months.where((m) => !m.isDeleted).length;
    return (
      hasData: activeAccounts > 0 || activeMonths > 0,
      accountsCount: activeAccounts,
      monthsCount: activeMonths,
    );
  }

  /// Returns counts of active accounts and months inside a standalone SQLite file.
  static ({int accountsCount, int monthsCount}) inspectDatabaseFileCounts(File dbFile) {
    try {
      final rawDb = sqlite3_pkg.sqlite3.open(
        dbFile.path,
        mode: sqlite3_pkg.OpenMode.readOnly,
      );
      try {
        int accountsCount = 0;
        int monthsCount = 0;
        try {
          final accRows = rawDb.select('SELECT COUNT(*) FROM accounts WHERE is_deleted = 0');
          if (accRows.isNotEmpty) {
            accountsCount = (accRows.first.columnAt(0) as num?)?.toInt() ?? 0;
          }
        } catch (_) {}
        try {
          final monthRows = rawDb.select('SELECT COUNT(*) FROM months WHERE is_deleted = 0');
          if (monthRows.isNotEmpty) {
            monthsCount = (monthRows.first.columnAt(0) as num?)?.toInt() ?? 0;
          }
        } catch (_) {}
        return (accountsCount: accountsCount, monthsCount: monthsCount);
      } finally {
        rawDb.close();
      }
    } catch (_) {
      return (accountsCount: 0, monthsCount: 0);
    }
  }

  /// Creates a consistent SQLite backup using `VACUUM INTO` (with file copy fallback)
  /// inside [targetDir], verifies its integrity, and returns the resulting file or `null`
  /// if the database is empty (when [skipIfEmpty] is true) or backup fails.
  static Future<File?> createConsistentBackup({
    required AppDatabase db,
    required Directory targetDir,
    File? fallbackSourceFile,
    String prefix = 'lyhvar_backup',
    bool skipIfEmpty = true,
    DateTime? timestamp,
  }) async {
    try {
      if (skipIfEmpty) {
        final state = await inspectDatabaseState(db);
        if (!state.hasData) return null;
      }

      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final ts = formatTimestamp(timestamp ?? DateTime.now());
      var backupFile = File(p.join(targetDir.path, '${prefix}_$ts.sqlite'));
      int suffix = 1;
      while (await backupFile.exists()) {
        backupFile = File(p.join(targetDir.path, '${prefix}_${ts}_$suffix.sqlite'));
        suffix++;
      }

      final escaped = backupFile.path.replaceAll("'", "''");
      bool created = false;
      try {
        await db.customStatement("VACUUM INTO '$escaped'");
        created = await backupFile.exists();
      } catch (_) {
        created = false;
      }

      if (!created && fallbackSourceFile != null && await fallbackSourceFile.exists()) {
        await fallbackSourceFile.copy(backupFile.path);
        created = await backupFile.exists();
      }

      if (!created) return null;

      final isValid = await verifyIntegrity(backupFile);
      if (!isValid) {
        try {
          await backupFile.delete();
        } catch (_) {}
        return null;
      }

      return backupFile;
    } catch (_) {
      return null;
    }
  }

  /// Creates a rolling daily auto-backup in `<dbDir>/backups/auto/` when the database
  /// contains data and the latest auto-backup is older than [minInterval].
  static Future<File?> ensureDailyAutoBackup({
    required AppDatabase db,
    required Directory dbDir,
    File? fallbackSourceFile,
    Duration minInterval = autoBackupInterval,
    int keepLatest = maxAutoBackups,
    DateTime? now,
  }) async {
    try {
      final state = await inspectDatabaseState(db);
      if (!state.hasData) return null;

      final autoDir = Directory(p.join(dbDir.path, backupsFolderName, autoBackupsFolderName));
      final existing = await _listBackupFilesSorted(autoDir);
      final currentTime = now ?? DateTime.now();

      if (existing.isNotEmpty) {
        final latestStat = await existing.first.stat();
        if (currentTime.difference(latestStat.modified) < minInterval) {
          return null;
        }
      }

      final created = await createConsistentBackup(
        db: db,
        targetDir: autoDir,
        fallbackSourceFile: fallbackSourceFile,
        prefix: 'lyhvar_auto',
        skipIfEmpty: true,
        timestamp: currentTime,
      );

      await rotateBackups(autoDir, keepLatest: keepLatest);
      return created;
    } catch (_) {
      return null;
    }
  }

  /// Deletes the oldest `.sqlite` backup files in [backupDir], keeping only [keepLatest].
  static Future<int> rotateBackups(Directory backupDir, {int keepLatest = maxAutoBackups}) async {
    int deletedCount = 0;
    try {
      final sorted = await _listBackupFilesSorted(backupDir);
      if (sorted.length <= keepLatest) return 0;

      for (int i = keepLatest; i < sorted.length; i++) {
        try {
          await sorted[i].delete();
          deletedCount++;
        } catch (_) {}
      }
    } catch (_) {}
    return deletedCount;
  }

  static Future<List<File>> _listBackupFilesSorted(Directory dir) async {
    if (!await dir.exists()) return [];
    final entities = await dir.list().toList();
    final files = entities
        .whereType<File>()
        .where((f) => f.path.endsWith('.sqlite'))
        .toList();

    final withMtime = <({File file, DateTime mtime})>[];
    for (final f in files) {
      try {
        final stat = await f.stat();
        withMtime.add((file: f, mtime: stat.modified));
      } catch (_) {}
    }

    withMtime.sort((a, b) {
      final timeCmp = b.mtime.compareTo(a.mtime);
      if (timeCmp != 0) return timeCmp;
      return b.file.path.compareTo(a.file.path);
    });

    return withMtime.map((e) => e.file).toList();
  }

  /// Lists available local SQLite backups (both auto and safety backups), newest first.
  static Future<List<LocalBackupInfo>> listLocalBackups(Directory dbDir) async {
    final autoDir = Directory(p.join(dbDir.path, backupsFolderName, autoBackupsFolderName));
    final safetyDir = Directory(p.join(dbDir.path, backupsFolderName));

    final candidates = <File>[
      ...await _listBackupFilesSorted(autoDir),
      ...await _listBackupFilesSorted(safetyDir),
    ];

    final seenPaths = <String>{};
    final result = <LocalBackupInfo>[];
    for (final file in candidates) {
      final norm = p.normalize(file.path);
      if (!seenPaths.add(norm)) continue;
      try {
        final stat = await file.stat();
        final counts = inspectDatabaseFileCounts(file);
        result.add(LocalBackupInfo(
          path: file.path,
          fileName: p.basename(file.path),
          modifiedAt: stat.modified,
          sizeBytes: stat.size,
          accountsCount: counts.accountsCount,
          monthsCount: counts.monthsCount,
        ));
      } catch (_) {}
    }

    result.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return result;
  }

  /// Restores all 10 tables from a local `.sqlite` backup file into [targetDb] atomically,
  /// first creating a consistent safety backup of [targetDb] inside [safetyBackupDir].
  static Future<({int accountsCount, int monthsCount, String? safetyBackupPath})>
      restoreFromLocalBackupFile({
    required AppDatabase targetDb,
    required File backupFile,
    required Directory safetyBackupDir,
    File? fallbackSourceFile,
  }) async {
    if (!await backupFile.exists()) {
      throw FileSystemException('Backup file does not exist', backupFile.path);
    }

    final isValid = await verifyIntegrity(backupFile);
    if (!isValid) {
      throw const FormatException('Backup SQLite file failed integrity check');
    }

    // Read all records from the backup into memory using a temporary read-only DB handle.
    final backupDb = AppDatabase(NativeDatabase(backupFile));
    final SyncDelta delta;
    try {
      final backupMerge = SyncMergeEngine(db: backupDb);
      delta = await backupMerge.generateDelta(
        sinceTimestamp: 0,
        deviceId: 'local_backup_restore',
      );
    } finally {
      await backupDb.close();
    }

    // Save a safety snapshot of the currently active database before replacing rows.
    final safetyBackup = await createConsistentBackup(
      db: targetDb,
      targetDir: safetyBackupDir,
      fallbackSourceFile: fallbackSourceFile,
      prefix: 'lyhvar_pre_restore',
      skipIfEmpty: true,
    );

    // Atomically replace all user-data tables with the backup contents.
    await targetDb.transaction(() async {
      await targetDb.delete(targetDb.transactions).go();
      await targetDb.delete(targetDb.transfers).go();
      await targetDb.delete(targetDb.monthOpeningBalances).go();
      await targetDb.delete(targetDb.months).go();
      await targetDb.delete(targetDb.subcategories).go();
      await targetDb.delete(targetDb.categories).go();
      await targetDb.delete(targetDb.accounts).go();
      await targetDb.delete(targetDb.taxAllowances).go();
      await targetDb.delete(targetDb.businessAssets).go();
      await targetDb.delete(targetDb.customSvgIcons).go();

      for (final a in delta.accounts) {
        await targetDb.into(targetDb.accounts).insertOnConflictUpdate(a.toCompanion(false));
      }
      for (final c in delta.categories) {
        await targetDb.into(targetDb.categories).insertOnConflictUpdate(c.toCompanion(false));
      }
      for (final s in delta.subcategories) {
        await targetDb.into(targetDb.subcategories).insertOnConflictUpdate(s.toCompanion(false));
      }
      for (final m in delta.months) {
        await targetDb.into(targetDb.months).insertOnConflictUpdate(m.toCompanion(false));
      }
      for (final mob in delta.monthOpeningBalances) {
        await targetDb.into(targetDb.monthOpeningBalances).insertOnConflictUpdate(mob.toCompanion(false));
      }
      for (final tx in delta.transactions) {
        await targetDb.into(targetDb.transactions).insertOnConflictUpdate(tx.toCompanion(false));
      }
      for (final tr in delta.transfers) {
        await targetDb.into(targetDb.transfers).insertOnConflictUpdate(tr.toCompanion(false));
      }
      for (final ta in delta.taxAllowances) {
        await targetDb.into(targetDb.taxAllowances).insertOnConflictUpdate(ta.toCompanion(false));
      }
      for (final ba in delta.businessAssets) {
        await targetDb.into(targetDb.businessAssets).insertOnConflictUpdate(ba.toCompanion(false));
      }
      for (final icon in delta.customSvgIcons) {
        await targetDb.into(targetDb.customSvgIcons).insertOnConflictUpdate(icon.toCompanion(false));
      }

      final targetMerge = SyncMergeEngine(db: targetDb);
      if (delta.mainCurrency != null && delta.mainCurrency!.trim().isNotEmpty) {
        await targetMerge.setMainCurrency(
          delta.mainCurrency!,
          updatedAt: delta.mainCurrencyUpdatedAt ?? DateTime.now().millisecondsSinceEpoch,
        );
      } else {
        await targetMerge.clearMainCurrency();
      }
    });

    return (
      accountsCount: delta.accounts.where((a) => !a.isDeleted).length,
      monthsCount: delta.months.where((m) => !m.isDeleted).length,
      safetyBackupPath: safetyBackup?.path,
    );
  }

  /// Disables local sync configuration safely without touching any files in the remote sync folder.
  static Future<void> disableSyncConfig({Directory? dbDir}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefKeySyncPassword);
      await prefs.remove(prefKeySyncLocalDir);
      await prefs.setString(prefKeySyncProvider, 'none');
      await prefs.remove(prefKeyLegacyCustomDir);
    } catch (_) {}

    if (dbDir != null) {
      try {
        final configFile = File(p.join(dbDir.path, 'sync_config.json'));
        if (await configFile.exists()) {
          final ts = formatTimestamp(DateTime.now());
          final disabledFile = File(p.join(dbDir.path, 'sync_config.disabled_$ts.json'));
          await configFile.rename(disabledFile.path);
        }
      } catch (_) {}
    }
  }
}
