import 'package:flutter/material.dart';
import '../services/localization_service.dart';
import 'app_dialog.dart';

/// Standard confirmation dialog for destructive actions (e.g., deleting a record,
/// account, category, or subcategory) across the entire application.
/// Ensures consistent geometry, colors, typography, and centered symmetrical action buttons.
class ConfirmDeleteDialog {
  static Future<bool?> show(
    BuildContext context, {
    required String title,
    String? cancelLabel,
    String? confirmLabel,
    Color? confirmColor,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        actionsAlignment: MainAxisAlignment.center,
        title: Center(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        actions: [
          AppDialog.cancelButton(
            text: cancelLabel,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppDialog.primaryButton(
            text: confirmLabel ?? 'delete'.tr(),
            backgroundColor: confirmColor ?? AppDialog.dangerColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
  }
}
