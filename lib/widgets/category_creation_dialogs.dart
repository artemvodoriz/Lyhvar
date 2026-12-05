import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_dialog.dart';
import 'dialog_editable_icon.dart';
import 'icon_picker_dialog.dart';
import 'sentence_capitalization_formatter.dart';

/// Shows a modal dialog to create a new category and registers it in [repository].
/// Returns the created category name, or `null` if cancelled.
Future<String?> showCreateCategoryDialog({
  required BuildContext context,
  required IBudgetRepository repository,
  bool isIncome = false,
  bool isTransfer = false,
}) async {
  final catController = TextEditingController();
  String selectedIcon = isTransfer ? 'arrows-exchange' : (isIncome ? 'cash' : 'tag');
  final formKey = GlobalKey<FormState>();
  final currentColor = isTransfer
      ? const Color(0xFF38BDF8)
      : (isIncome ? const Color(0xFF10B981) : const Color(0xFFEF4444));

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            actionsAlignment: MainAxisAlignment.center,
            title: Center(
              child: Text(
                isTransfer
                    ? 'new_transfer_category'.tr()
                    : (isIncome ? 'new_income_category'.tr() : 'new_expense_category'.tr()),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DialogEditableIcon(
                      iconId: selectedIcon,
                      color: currentColor,
                      fallback: Icons.category,
                      onTap: () async {
                        final picked = await showIconPickerDialog(
                          context,
                          selectedIconName: selectedIcon,
                          previewColor: currentColor,
                          repository: repository,
                        );
                        if (picked != null) {
                          setDialogState(() => selectedIcon = picked);
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: catController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: const [SentenceCapitalizationFormatter()],
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      onChanged: (text) {
                        if (selectedIcon == 'tag' ||
                            selectedIcon == 'cash' ||
                            selectedIcon == 'arrows-exchange') {
                          final suggested = IconCatalog.suggestIconForName(text);
                          if (suggested != 'tag' &&
                              suggested != 'cash' &&
                              suggested != 'arrows-exchange') {
                            setDialogState(() => selectedIcon = suggested);
                          }
                        }
                      },
                      decoration: InputDecoration(
                        hintText: 'category_name'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        filled: true,
                        fillColor: const Color(0xFF0F172A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: currentColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'enter_name'.tr();
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              AppDialog.cancelButton(
                text: 'cancel'.tr(),
                onPressed: () => Navigator.pop(dialogCtx, false),
              ),
              AppDialog.primaryButton(
                text: 'create'.tr(),
                backgroundColor: currentColor,
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(dialogCtx, true);
                  }
                },
              ),
            ],
          );
        },
      );
    },
  );

  final trimmedName = catController.text.trim();

  if (confirmed == true && trimmedName.isNotEmpty) {
    final standardHex = ColorCatalog.hexForCategory(
      isIncome: isIncome,
      isTransfer: isTransfer,
    );
    await repository.registerCategory(
      category: trimmedName,
      subcategory: null,
      icon: selectedIcon,
      color: standardHex,
      isIncome: isIncome,
      isTransfer: isTransfer,
    );
    return trimmedName;
  }
  return null;
}

/// Shows a modal dialog to create a new subcategory under [category] and registers it in [repository].
/// Returns `true` if a subcategory was created.
Future<bool> showCreateSubcategoryDialog({
  required BuildContext context,
  required IBudgetRepository repository,
  required CategoryModel category,
  ValueChanged<String>? onCreated,
}) async {
  final controller = TextEditingController();
  String? selectedSubIcon;
  final formKey = GlobalKey<FormState>();
  final parentColor = category.isTransfer
      ? const Color(0xFF38BDF8)
      : (category.isIncome ? const Color(0xFF10B981) : const Color(0xFFEF4444));

  controller.addListener(() {
    final text = controller.text.trim();
    if (text.isNotEmpty && selectedSubIcon == null) {
      selectedSubIcon = IconCatalog.suggestIconForName(text);
    }
  });

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            actionsAlignment: MainAxisAlignment.center,
            title: Center(
              child: Text(
                'new_subcategory'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${'category_prefix'.tr()}: ${category.name}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: parentColor, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 16),
                    DialogEditableIcon(
                      iconId: selectedSubIcon,
                      color: parentColor,
                      fallback: Icons.subdirectory_arrow_right,
                      onTap: () async {
                        final picked = await showIconPickerDialog(
                          context,
                          selectedIconName: selectedSubIcon,
                          previewColor: parentColor,
                          repository: repository,
                        );
                        if (picked != null) {
                          setDialogState(() => selectedSubIcon = picked);
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: controller,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: const [SentenceCapitalizationFormatter()],
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'subcategory_name'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        filled: true,
                        fillColor: const Color(0xFF0F172A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: parentColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'enter_name'.tr();
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              AppDialog.cancelButton(
                text: 'cancel'.tr(),
                onPressed: () => Navigator.pop(dialogCtx, false),
              ),
              AppDialog.primaryButton(
                text: 'create'.tr(),
                backgroundColor: parentColor,
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(dialogCtx, true);
                  }
                },
              ),
            ],
          );
        },
      );
    },
  );

  final newSub = controller.text.trim();

  if (confirmed == true && newSub.isNotEmpty) {
    await repository.registerCategory(
      category: category.name,
      subcategory: newSub,
      subcategoryIcon: selectedSubIcon,
      subcategoryColor: ColorCatalog.hexForCategory(
        isIncome: category.isIncome,
        isTransfer: category.isTransfer,
      ),
      isIncome: category.isIncome,
      isTransfer: category.isTransfer,
    );
    onCreated?.call(newSub);
    return true;
  }
  return false;
}
