import 'package:flutter/foundation.dart';
import 'budget_repository_interface.dart';
import 'sqlite_budget_repository.dart';
import 'native_sync_manager.dart';

/// Platform-specific background sync runner for native platforms (Android & macOS).
abstract class SyncRunner {
  void start();
  void stop();

  static SyncRunner? create({
    required IBudgetRepository repository,
    required VoidCallback onDataChanged,
  }) {
    if (repository is SqliteBudgetRepository) {
      return _IoSyncRunner(
        repository: repository,
        onDataChanged: onDataChanged,
      );
    }
    return null;
  }
}

class _IoSyncRunner implements SyncRunner {
  final NativeSyncManager _manager;

  _IoSyncRunner({
    required SqliteBudgetRepository repository,
    required VoidCallback onDataChanged,
  }) : _manager = NativeSyncManager(
          repository: repository,
          onDataChanged: onDataChanged,
        );

  @override
  void start() => _manager.start();

  @override
  void stop() => _manager.stop();
}
