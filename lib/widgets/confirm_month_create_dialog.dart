import 'package:flutter/material.dart';
import '../services/localization_service.dart';
import 'app_dialog.dart';

/// Modal dialog confirming whether to create a new previous or next month.
/// Prevents accidental creation of empty month records when tapping the plus icon.
class ConfirmMonthCreateDialog {
  static Future<bool?> show(
    BuildContext context, {
    required bool isNext,
  }) {
    final title = isNext
        ? 'create_next_month_confirm'.tr()
        : 'create_prev_month_confirm'.tr();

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
            text: 'cancel'.tr(),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppDialog.primaryButton(
            text: 'create'.tr(),
            backgroundColor: AppDialog.saveColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
  }
}

