import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_sync_provider.dart';
import 'database_safety_service.dart';
import 'encryption_service.dart';
import 'local_folder_sync_provider.dart';
import 'mobile_budget_init.dart';
import 'saf_folder_sync_provider.dart';
import 'sqlite_budget_repository.dart';
import 'sync_coordinator.dart';
import 'sync_merge_engine.dart';

/// Manages background synchronization for native platforms (Android, macOS, iOS, Linux, Windows).
///
/// Features:
/// 1. Automatic debounced delta generation and push whenever local data is modified.
/// 2. Lifecycle-aware background polling (every 30 seconds while active) to check for remote delta files.
/// 3. Automatic decryption, LWW merging, and deletion of foreign deltas.
/// 4. Notification callback to refresh UI views seamlessly.
class NativeSyncManager {
  static const Duration _pollingInterval = Duration(seconds: 30);

  final SqliteBudgetRepository repository;
  final VoidCallback? onDataChanged;

  Timer? _debounceTimer;
  Timer? _pollingTimer;
  AppLifecycleListener? _lifecycleListener;
  bool _isSyncing = false;
  bool _isRunning = false;

  NativeSyncManager({
    required this.repository,
    this.onDataChanged,
  });

  /// Starts listening to mutations and launches background polling.
  void start() {
    if (_isRunning) return;
    _isRunning = true;
    repository.addMutationListener(notifyLocalMutation);
    _attachLifecycleListener();
    _startPolling();

    // Trigger an initial sync check shortly after app startup
    Future.delayed(const Duration(seconds: 2), () {
      if (_isRunning) {
        _checkAndSyncRemoteChanges();
      }
    });
  }

  /// Stops all timers and removes mutation listeners.
  void stop() {
    _isRunning = false;
    repository.removeMutationListener(notifyLocalMutation);
    _debounceTimer?.cancel();
    _pollingTimer?.cancel();
    _lifecycleListener?.dispose();
    _lifecycleListener = null;
  }

  void _attachLifecycleListener() {
    _lifecycleListener?.dispose();
    try {
      _lifecycleListener = AppLifecycleListener(
        onPause: () => _pollingTimer?.cancel(),
        onHide: () => _pollingTimer?.cancel(),
        onResume: () {
          if (_isRunning) {
            _startPolling();
            _checkAndSyncRemoteChanges();
          }
        },
      );
    } catch (_) {
      // Safe fallback when running without a WidgetsBinding (e.g., pure Dart tests).
    }
  }

  /// Debounced push trigger invoked whenever a mutation occurs in the local SQLite database.
  void notifyLocalMutation() {
    if (!_isRunning) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 1500), () async {
      await _runSyncCycle(isLocalPush: true);
    });
  }

  /// Explicit sync trigger.
  Future<void> triggerSync() async {
    await _runSyncCycle();
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(_pollingInterval, (_) async {
      await _checkAndSyncRemoteChanges();
    });
  }

  Future<void> _checkAndSyncRemoteChanges() async {
    if (!_isRunning || _isSyncing) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(DatabaseSafetyService.prefKeyDisconnected) == true) return;
    final providerType = prefs.getString(DatabaseSafetyService.prefKeySyncProvider) ?? 'none';
    if (providerType == 'none' || providerType.isEmpty) return;
    final password = prefs.getString(DatabaseSafetyService.prefKeySyncPassword);
    if (password == null || password.trim().isEmpty) return;

    final provider = await _resolveProvider(prefs);
    if (provider == null) return;

    try {
      final files = await provider.listSyncFiles();
      final mergeEngine = SyncMergeEngine(db: repository.db);
      final myDeviceId = await mergeEngine.getDeviceId();

      bool hasForeignDelta = false;
      for (final f in files) {
        final nameParts = f.name.replaceAll('.enc', '').split('_');
        if (nameParts.length >= 3 && nameParts[0] == 'delta') {
          final fileDeviceId = nameParts[1];
          if (fileDeviceId != myDeviceId) {
            hasForeignDelta = true;
            break;
          }
        }
      }

      if (hasForeignDelta) {
        await _runSyncCycle();
      }
    } catch (_) {}
  }

  Future<void> _runSyncCycle({bool isLocalPush = false}) async {
    if (_isSyncing) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(DatabaseSafetyService.prefKeyDisconnected) == true) return;
    final providerType = prefs.getString(DatabaseSafetyService.prefKeySyncProvider) ?? 'none';
    if (providerType == 'none' || providerType.isEmpty) return;
    final password = prefs.getString(DatabaseSafetyService.prefKeySyncPassword);
    if (password == null || password.trim().isEmpty) return;

    // Never push an empty database over a potentially valid remote snapshot.
    if (isLocalPush) {
      final state = await DatabaseSafetyService.inspectDatabaseState(repository.db);
      if (!state.hasData) return;
    }

    final provider = await _resolveProvider(prefs);
    if (provider == null) return;

    _isSyncing = true;
    try {
      final coordinator = SyncCoordinator(
        mergeEngine: SyncMergeEngine(db: repository.db),
        encryptionService: EncryptionService(),
        provider: provider,
      );

      final res = await coordinator.performSync(password: password.trim());
      if (res.changesApplied > 0) {
        await repository.syncMainCurrencyFromDatabase();
        onDataChanged?.call();
      }
      if (res.changesUploaded > 0 || res.changesApplied > 0) {
        debugPrint('[NativeSync] Uploaded: ${res.changesUploaded}, Applied: ${res.changesApplied}');
      }
    } catch (e) {
      debugPrint('[NativeSync] Sync cycle error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  Future<ICloudSyncProvider?> _resolveProvider(SharedPreferences prefs) async {
    final providerType = prefs.getString(DatabaseSafetyService.prefKeySyncProvider) ?? 'none';

    // Disabled or temporarily hidden providers.
    if (providerType == 'none' ||
        providerType.isEmpty ||
        providerType == 'google_drive' ||
        providerType == 'icloud') {
      return null;
    } else {
      String? path = prefs.getString('sync_local_dir');
      if ((path == null || path.isEmpty) && repository.customDataDir != null) {
        final defaultSqliteSync = Directory('${repository.customDataDir!.path}/sync sqlite db');
        if (defaultSqliteSync.existsSync()) {
          path = defaultSqliteSync.path;
        }
      }

      if (path != null && path.isNotEmpty) {
        if (SafSyncService.isContentUri(path)) {
          return SafFolderSyncProvider(
            treeUri: path,
            displayName: 'Local Folder',
          );
        }
        final syncDir = Directory(path);
        if (!syncDir.existsSync()) {
          try {
            syncDir.createSync(recursive: true);
          } catch (_) {}
        }
        return LocalFolderSyncProvider(
          syncDir: syncDir,
          displayName: 'Local Folder',
          onEnsurePermission: MobileBudgetInit.ensureStoragePermission,
        );
      }
      return null;
    }
  }
}

