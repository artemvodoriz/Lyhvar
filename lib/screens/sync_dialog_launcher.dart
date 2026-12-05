import 'package:flutter/material.dart';
import '../services/budget_repository_interface.dart';
import '../services/sqlite_budget_repository.dart';
import 'sync_settings_dialog.dart';

Future<bool?> showCloudSyncDialog(
  BuildContext context, {
  required IBudgetRepository repository,
  VoidCallback? onSyncCompleted,
  bool autoCloseOnSuccess = false,
}) async {
  if (repository is SqliteBudgetRepository) {
    return SyncSettingsDialog.show(
      context,
      repository: repository,
      onSyncCompleted: onSyncCompleted,
      autoCloseOnSuccess: autoCloseOnSuccess,
    );
  }
  return null;
}

bool isCloudSyncSupported(IBudgetRepository repository) => repository is SqliteBudgetRepository;
