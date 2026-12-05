import 'dart:async';
import 'dart:math' as math;
import '../models/sync_delta.dart';
import 'cloud_sync_provider.dart';
import 'encryption_service.dart';
import 'sync_merge_engine.dart';

typedef SyncListener = void Function();

enum SyncStateStatus {
  idle,
  syncing,
  success,
  error,
  unauthorized,
}

class SyncState {
  final SyncStateStatus status;
  final String? errorMessage;
  final DateTime? lastSyncTime;
  final int changesApplied;
  final int changesUploaded;

  const SyncState({
    this.status = SyncStateStatus.idle,
    this.errorMessage,
    this.lastSyncTime,
    this.changesApplied = 0,
    this.changesUploaded = 0,
  });

  SyncState copyWith({
    SyncStateStatus? status,
    String? errorMessage,
    DateTime? lastSyncTime,
    int? changesApplied,
    int? changesUploaded,
  }) {
    return SyncState(
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      changesApplied: changesApplied ?? this.changesApplied,
      changesUploaded: changesUploaded ?? this.changesUploaded,
    );
  }
}

/// Orchestrates end-to-end cloud synchronization: delta exchange, encryption, and LWW merging.
class SyncCoordinator {
  final SyncMergeEngine mergeEngine;
  final EncryptionService encryptionService;
  ICloudSyncProvider? provider;

  final List<SyncListener> _listeners = [];
  void addListener(SyncListener listener) => _listeners.add(listener);
  void removeListener(SyncListener listener) => _listeners.remove(listener);
  void notifyListeners() {
    for (final l in List.of(_listeners)) {
      l();
    }
  }

  SyncState _state = const SyncState();
  SyncState get state => _state;

  SyncCoordinator({
    required this.mergeEngine,
    required this.encryptionService,
    this.provider,
  });

  void updateProvider(ICloudSyncProvider? newProvider) {
    provider = newProvider;
    notifyListeners();
  }

  void _setState(SyncState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Resets sync state to idle with no errors or results.
  void resetState() {
    _state = const SyncState();
    notifyListeners();
  }

  /// Explicitly sets an error message on the coordinator state.
  void setError(String message) {
    _state = _state.copyWith(
      status: SyncStateStatus.error,
      errorMessage: message,
    );
    notifyListeners();
  }

  /// Checks whether the remote storage contains any synchronization files.
  Future<bool> hasRemoteData() async {
    if (provider == null) return false;
    try {
      final files = await provider!.listSyncFiles();
      return files.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Executes a full bidirectional synchronization.
  Future<SyncState> performSync({required String password}) async {
    if (provider == null) {
      final s = _state.copyWith(
        status: SyncStateStatus.error,
        errorMessage: 'Хмарний провайдер не налаштований',
      );
      _setState(s);
      return s;
    }

    final isSignedIn = await provider!.isSignedIn();
    if (!isSignedIn) {
      final s = _state.copyWith(
        status: SyncStateStatus.unauthorized,
        errorMessage: 'Потрібно увійти в обліковий запис',
      );
      _setState(s);
      return s;
    }

    _setState(_state.copyWith(status: SyncStateStatus.syncing, errorMessage: null));

    try {
      final deviceId = await mergeEngine.getDeviceId();
      final lastSyncTime = await mergeEngine.getLastSyncTimestamp();
      final now = DateTime.now().millisecondsSinceEpoch;

      // 1. Fetch remote sync files
      final remoteFiles = await provider!.listSyncFiles();
      int totalApplied = 0;
      int maxRemoteTimestamp = 0;

      // 2. Baseline snapshot check for clean activations or initial sync
      final snapshotFile = remoteFiles.where((f) => f.name == 'snapshot.enc').firstOrNull;
      final isCleanActivation = lastSyncTime == 0 && snapshotFile != null;

      // 3. Generate local changes made on this device since last sync (BEFORE merging remote changes)
      // On clean activation against an existing snapshot, placeholder starter records are not uploaded.
      final localDelta = isCleanActivation
          ? SyncDelta.empty()
          : await mergeEngine.generateDelta(
              sinceTimestamp: lastSyncTime,
              deviceId: deviceId,
            );

      // 2.1 Baseline snapshot restoration for clean activations or initial sync
      if (isCleanActivation) {
        try {
          final rawEncrypted = await provider!.downloadSyncFile(snapshotFile.id);
          final payload = EncryptedPayload.fromJsonString(rawEncrypted);
          final decryptedJson = await encryptionService.decryptString(
            payload: payload,
            password: password,
          );

          final snapshotDelta = SyncDelta.fromJsonString(decryptedJson);
          final snapshotResult = await mergeEngine.mergeDelta(snapshotDelta, isBaseline: true);
          totalApplied += snapshotResult.appliedChanges;
          if (snapshotResult.highestTimestamp > maxRemoteTimestamp) {
            maxRemoteTimestamp = snapshotResult.highestTimestamp;
          }
        } catch (e) {
          if (e is DecryptionException) {
            rethrow;
          }
        }
      }

      // 3. Process and merge remote deltas
      for (final file in remoteFiles) {
        if (file.name == 'snapshot.enc') continue;

        // Skip own files if timestamp is before or equal to last sync
        final nameParts = file.name.replaceAll('.enc', '').split('_');
        String? fileDeviceId;
        int fileTimestamp = 0;
        // Format: delta_<deviceId>_<timestamp>
        if (nameParts.length >= 3 && nameParts[0] == 'delta') {
          fileDeviceId = nameParts[1];
          fileTimestamp = int.tryParse(nameParts[2]) ?? 0;
          if (fileDeviceId == deviceId && fileTimestamp <= lastSyncTime) {
            continue;
          }
        }

        try {
          final rawEncrypted = await provider!.downloadSyncFile(file.id);
          final payload = EncryptedPayload.fromJsonString(rawEncrypted);
          final decryptedJson = await encryptionService.decryptString(
            payload: payload,
            password: password,
          );

          final remoteDelta = SyncDelta.fromJsonString(decryptedJson);
          final mergeResult = await mergeEngine.mergeDelta(remoteDelta);
          totalApplied += mergeResult.appliedChanges;
          if (mergeResult.highestTimestamp > maxRemoteTimestamp) {
            maxRemoteTimestamp = mergeResult.highestTimestamp;
          }

          // Delete foreign delta after successful merge so sync folder stays clean
          if (fileDeviceId != null && fileDeviceId != deviceId) {
            try {
              await provider!.deleteSyncFile(file.id);
            } catch (_) {}
          }
        } catch (e) {
          if (e is DecryptionException) {
            rethrow;
          }
          // Continue with other files if one fails
        }
      }

      // 4. Upload local changes if any were made locally
      int uploadedCount = 0;
      if (!localDelta.isEmpty) {
        final localJson = localDelta.toJsonString();
        final encryptedPayload = await encryptionService.encryptString(
          plaintext: localJson,
          password: password,
        );

        final fileName = 'delta_${deviceId}_$now.enc';
        await provider!.uploadSyncFile(
          fileName: fileName,
          content: encryptedPayload.toJsonString(),
        );
        uploadedCount = localDelta.accounts.length +
            localDelta.categories.length +
            localDelta.subcategories.length +
            localDelta.months.length +
            localDelta.monthOpeningBalances.length +
            localDelta.transactions.length +
            localDelta.transfers.length +
            localDelta.taxAllowances.length +
            localDelta.businessAssets.length +
            localDelta.customSvgIcons.length;
      }

      // 5. Update or create consolidated snapshot if needed
      // (If snapshot is missing in cloud, or if local changes were made or remote deltas applied)
      final shouldUpdateSnapshot = snapshotFile == null || !localDelta.isEmpty || (totalApplied > 0 && !isCleanActivation);
      if (shouldUpdateSnapshot) {
        final fullSnapshotDelta = await mergeEngine.generateDelta(
          sinceTimestamp: 0,
          deviceId: deviceId,
        );
        if (!fullSnapshotDelta.isEmpty) {
          final fullJson = fullSnapshotDelta.toJsonString();
          final encryptedSnapshot = await encryptionService.encryptString(
            plaintext: fullJson,
            password: password,
          );
          await provider!.uploadSyncFile(
            fileName: 'snapshot.enc',
            content: encryptedSnapshot.toJsonString(),
          );
        }
      }

      // 6. Update sync timestamp and persist state
      final finalSyncTimestamp = math.max(now, maxRemoteTimestamp);
      await mergeEngine.setLastSyncTimestamp(finalSyncTimestamp);

      final successState = SyncState(
        status: SyncStateStatus.success,
        lastSyncTime: DateTime.fromMillisecondsSinceEpoch(now),
        changesApplied: totalApplied,
        changesUploaded: uploadedCount,
      );
      _setState(successState);
      return successState;
    } on DecryptionException catch (e) {
      final s = _state.copyWith(
        status: SyncStateStatus.error,
        errorMessage: 'Невірний пароль синхронізації або пошкоджені дані: ${e.message}',
      );
      _setState(s);
      return s;
    } catch (e) {
      final str = e.toString();
      final isPermError = str.contains('Operation not permitted') || str.contains('errno = 1');
      final msg = isPermError
          ? 'Помилка доступу до файлів Android (Operation not permitted). Надайте додатку дозвіл «Доступ до всіх файлів» у налаштуваннях Android.'
          : 'Помилка синхронізації: $e';
      final s = _state.copyWith(
        status: SyncStateStatus.error,
        errorMessage: msg,
      );
      _setState(s);
      return s;
    }
  }
}

