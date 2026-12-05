import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/business_asset.dart';
import '../models/monthly_budget.dart';
import '../models/tax_allowance_item.dart';
import '../services/currency_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../services/budget_repository_interface.dart';
import '../widgets/dialog_editable_icon.dart';
import '../widgets/icon_picker_dialog.dart';
import '../widgets/sentence_capitalization_formatter.dart';

const List<Map<String, String>> _kMajorCurrencies = [
  {'code': 'EUR', 'symbol': '€', 'label': 'EUR (€)'},
  {'code': 'USD', 'symbol': '\$', 'label': 'USD (\$)'},
  {'code': 'UAH', 'symbol': '₴', 'label': 'UAH (₴)'},
  {'code': 'GBP', 'symbol': '£', 'label': 'GBP (£)'},
  {'code': 'PLN', 'symbol': 'zł', 'label': 'PLN (zł)'},
  {'code': 'CHF', 'symbol': '₣', 'label': 'CHF (₣)'},
];

/// Displays floating dialog for adding or editing a Tax Allowance (Норма).
Future<void> showTaxAllowanceDialog({
  required BuildContext context,
  required IBudgetRepository repository,
  required String monthId,
  TaxAllowanceItem? initialItem,
  int? editIndex,
  VoidCallback? onDataChanged,
}) async {
  final isEditing = initialItem != null;
  final titleController = TextEditingController(text: initialItem?.title ?? '');
  String selectedUnitType = initialItem?.unitType ?? 'days';
  String unitLabel = initialItem?.unitLabel ?? 'unit_days_short'.tr();
  final isInitialFlat = selectedUnitType == 'flat';
  final quantityController = TextEditingController(
    text: isInitialFlat
        ? ''
        : (initialItem != null
            ? (initialItem.quantity % 1 == 0
                ? initialItem.quantity.toInt().toString()
                : initialItem.quantity.toString())
            : '18'),
  );
  final rateController = TextEditingController(
    text: initialItem != null
        ? (initialItem.ratePerUnit > 0
            ? initialItem.ratePerUnit.toStringAsFixed(2)
            : initialItem.amount.abs().toStringAsFixed(2))
        : '6.00',
  );
  final notesController = TextEditingController(text: initialItem?.notes ?? '');

  String selectedCurrency = initialItem?.currency ?? 'EUR';
  String selectedIcon = initialItem?.icon ??
      (initialItem != null
          ? IconCatalog.suggestIconForName(initialItem.title)
          : 'home_work');

  const accentColor = Color(0xFF38BDF8);
  const fieldFillColor = Color(0xFF0F172A);

  await showDialog(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final currencies = List<Map<String, String>>.from(_kMajorCurrencies);
        if (!currencies.any((c) => c['code'] == selectedCurrency)) {
          currencies.add({
            'code': selectedCurrency,
            'symbol': selectedCurrency,
            'label': selectedCurrency,
          });
        }
        final isFlat = selectedUnitType == 'flat';

        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actionsAlignment: MainAxisAlignment.center,
          title: Center(
            child: Text(
              isEditing ? 'edit_allowance'.tr() : 'add_allowance'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ROW 1: Icon on left half, Unit dropdown on right half
                  SizedBox(
                    height: 68,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Center(
                            child: DialogEditableIcon(
                              iconId: selectedIcon,
                              color: accentColor,
                              size: 68,
                              iconSize: 34,
                              fallback: Icons.home_work_outlined,
                              onTap: () async {
                                final picked = await showIconPickerDialog(
                                  context,
                                  selectedIconName: selectedIcon,
                                  previewColor: accentColor,
                                  repository: repository,
                                );
                                if (picked != null) {
                                  setDialogState(() => selectedIcon = picked);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedUnitType,
                            dropdownColor: const Color(0xFF1E293B),
                            isExpanded: true,
                            style: const TextStyle(color: Colors.white, fontSize: 13.5),
                            icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                            decoration: InputDecoration(
                              labelText: 'unit_type_label'.tr(),
                              labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                              hintText: 'unit_type_label'.tr(),
                              hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                              filled: true,
                              fillColor: fieldFillColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.white12),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.white12),
                              ),
                              focusedBorder: const OutlineInputBorder(
                                borderRadius: BorderRadius.all(Radius.circular(12)),
                                borderSide: BorderSide(color: accentColor, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: 'days',
                                child: Text('unit_days'.tr(), style: const TextStyle(color: Colors.white, fontSize: 13)),
                              ),
                              DropdownMenuItem<String>(
                                value: 'distance',
                                child: Text('unit_distance'.tr(), style: const TextStyle(color: Colors.white, fontSize: 13)),
                              ),
                              DropdownMenuItem<String>(
                                value: 'hours',
                                child: Text('unit_hours'.tr(), style: const TextStyle(color: Colors.white, fontSize: 13)),
                              ),
                              DropdownMenuItem<String>(
                                value: 'flat',
                                child: Text('unit_flat'.tr(), style: const TextStyle(color: Colors.white, fontSize: 13)),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() {
                                  selectedUnitType = val;
                                  if (val == 'days') {
                                    unitLabel = 'unit_days_short'.tr();
                                    if (quantityController.text.isEmpty) quantityController.text = '18';
                                    if (rateController.text.trim().isEmpty || rateController.text == '0.00') {
                                      rateController.text = '6.00';
                                    }
                                  } else if (val == 'distance') {
                                    unitLabel = 'unit_km_short'.tr();
                                    if (quantityController.text.isEmpty) quantityController.text = '100';
                                    if (rateController.text.trim().isEmpty || rateController.text == '6.00') {
                                      rateController.text = '0.30';
                                    }
                                  } else if (val == 'hours') {
                                    unitLabel = 'unit_hours_short'.tr();
                                    if (quantityController.text.isEmpty) quantityController.text = '10';
                                  } else if (val == 'flat') {
                                    unitLabel = 'unit_flat_short'.tr();
                                    quantityController.text = '';
                                  }
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ROW 2: Name input field
                  TextField(
                    controller: titleController,
                    autofocus: !isEditing,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: const [SentenceCapitalizationFormatter()],
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    onChanged: (text) {
                      if (selectedIcon == 'home_work' || selectedIcon == 'tag') {
                        final suggested = IconCatalog.suggestIconForName(text);
                        if (suggested != 'tag') {
                          setDialogState(() => selectedIcon = suggested);
                        }
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'allowance_name_hint'.tr(),
                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                      filled: true,
                      fillColor: fieldFillColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: accentColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ROW 3: Three fields in one row (Quantity, Rate, Currency) - 1/3 each
                  Row(
                    children: [
                      // Quantity (1/3) - disabled & empty when flat
                          Expanded(
                            child: TextField(
                              controller: quantityController,
                              enabled: !isFlat,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'^\d*[\.,]?\d*')),
                              ],
                              style: TextStyle(
                                color: !isFlat ? Colors.white : Colors.white38,
                                fontSize: 13.5,
                              ),
                              decoration: InputDecoration(
                                hintText: !isFlat ? 'quantity_label'.tr() : '—',
                                hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                                suffixText: !isFlat ? unitLabel : null,
                                suffixStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                                filled: true,
                                fillColor: !isFlat ? fieldFillColor : const Color(0xFF0F172A).withValues(alpha: 0.4),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                disabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white10),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                focusedBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(12)),
                                  borderSide: BorderSide(color: accentColor, width: 1.5),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Rate / Amount (1/3)
                          Expanded(
                            child: TextField(
                              controller: rateController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'^\d*[\.,]?\d*')),
                              ],
                              style: const TextStyle(color: Colors.white, fontSize: 13.5),
                              decoration: InputDecoration(
                                hintText: isFlat ? 'amount_label'.tr() : 'rate_label'.tr(),
                                hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                                suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                                suffixStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                                filled: true,
                                fillColor: fieldFillColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                focusedBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(12)),
                                  borderSide: BorderSide(color: accentColor, width: 1.5),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                      // Currency (1/3)
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedCurrency,
                          dropdownColor: const Color(0xFF1E293B),
                          isExpanded: true,
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                          decoration: InputDecoration(
                            labelText: 'currency_label'.tr(),
                            labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                            hintText: 'currency_label'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                            filled: true,
                            fillColor: fieldFillColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            focusedBorder: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accentColor, width: 1.5),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                          items: currencies.map((c) {
                            return DropdownMenuItem<String>(
                              value: c['code'],
                              child: Text(
                                c['label']!,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedCurrency = val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ROW 4: Notes
                  TextField(
                    controller: notesController,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: 'notes_label'.tr(),
                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                      filled: true,
                      fillColor: fieldFillColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: accentColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (isEditing)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444), size: 22),
                tooltip: 'delete'.tr(),
                splashRadius: 20,
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (delCtx) => AlertDialog(
                      backgroundColor: const Color(0xFF1E293B),
                      title: Text('delete_allowance_confirm'.tr(), style: const TextStyle(color: Colors.white)),
                      content: Text(
                        'delete_allowance_body'.tr(params: {'name': initialItem.title}),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(delCtx, false),
                          child: Text('cancel'.tr(), style: const TextStyle(color: Colors.white60)),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                          onPressed: () => Navigator.pop(delCtx, true),
                          child: Text('delete'.tr(), style: const TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && ctx.mounted) {
                    final budget = await repository.loadMonth(monthId);
                    if (budget != null) {
                      final updated = List<TaxAllowanceItem>.from(budget.taxAllowances);
                      if (editIndex != null && editIndex >= 0 && editIndex < updated.length) {
                        updated.removeAt(editIndex);
                      } else {
                        updated.removeWhere((it) => it.id == initialItem.id);
                      }
                      await repository.saveMonth(budget.copyWith(taxAllowances: updated));
                      onDataChanged?.call();
                    }
                    if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  }
                },
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(
                'cancel'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () async {
                final title = titleController.text.trim();
                if (title.isEmpty) return;

                final qty = (selectedUnitType == 'flat')
                    ? 1.0
                    : (double.tryParse(quantityController.text.trim().replaceAll(',', '.')) ?? 1.0);
                final rate = double.tryParse(rateController.text.trim().replaceAll(',', '.')) ?? 0.0;
                final notes = notesController.text.trim();

                final budget = await repository.loadMonth(monthId) ??
                    MonthlyBudget(
                      monthId: monthId,
                      title: monthId,
                      openingBalances: {},
                      transfers: [],
                      transactions: [],
                      taxAllowances: [],
                    );

                final updatedList = List<TaxAllowanceItem>.from(budget.taxAllowances);
                final itemToSave = TaxAllowanceItem.calculate(
                  id: isEditing ? initialItem.id : null,
                  monthId: monthId,
                  title: title,
                  unitType: selectedUnitType,
                  unitLabel: unitLabel,
                  quantity: qty,
                  ratePerUnit: rate,
                  currency: selectedCurrency,
                  notes: notes,
                  icon: selectedIcon,
                );

                if (isEditing) {
                  if (editIndex != null && editIndex >= 0 && editIndex < updatedList.length) {
                    updatedList[editIndex] = itemToSave;
                  } else {
                    final idx = updatedList.indexWhere((it) => it.id == initialItem.id);
                    if (idx != -1) {
                      updatedList[idx] = itemToSave;
                    } else {
                      updatedList.add(itemToSave);
                    }
                  }
                } else {
                  updatedList.add(itemToSave);
                }

                await repository.saveMonth(budget.copyWith(taxAllowances: updatedList));
                onDataChanged?.call();
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              },
              child: Text(
                'save'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Displays floating dialog for adding or editing a Business Asset (Актив).
Future<void> showBusinessAssetDialog({
  required BuildContext context,
  required IBudgetRepository repository,
  String? monthId,
  BusinessAsset? initialAsset,
  VoidCallback? onDataChanged,
}) async {
  final isEditing = initialAsset != null;
  final nameController = TextEditingController(text: initialAsset?.name ?? '');
  final now = DateTime.now();
  final nowMonthId = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  final defaultDate = initialAsset?.purchaseDate.isNotEmpty == true
      ? initialAsset!.purchaseDate
      : ((monthId != null && monthId != nowMonthId)
          ? '$monthId-01'
          : '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}');
  final dateController = TextEditingController(text: defaultDate);
  final costController = TextEditingController(
    text: initialAsset != null ? initialAsset.initialCost.toStringAsFixed(2) : '',
  );
  final monthsController = TextEditingController(
    text: initialAsset != null ? initialAsset.usefulLifeMonths.toString() : '36',
  );
  final percentController = TextEditingController(
    text: initialAsset != null ? initialAsset.businessPercent.toString() : '100',
  );
  final notesController = TextEditingController(text: initialAsset?.notes ?? '');

  String selectedCurrency = initialAsset?.currency ?? 'EUR';
  String selectedIcon = initialAsset?.icon ??
      (initialAsset != null
          ? IconCatalog.suggestIconForName(initialAsset.name)
          : 'laptop');

  const accentColor = Color(0xFFF59E0B);
  const fieldFillColor = Color(0xFF0F172A);

  await showDialog(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final currencies = List<Map<String, String>>.from(_kMajorCurrencies);
        if (!currencies.any((c) => c['code'] == selectedCurrency)) {
          currencies.add({
            'code': selectedCurrency,
            'symbol': selectedCurrency,
            'label': selectedCurrency,
          });
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actionsAlignment: MainAxisAlignment.center,
          title: Center(
            child: Text(
              isEditing ? 'dialog_edit_asset'.tr() : 'dialog_new_asset'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ROW 1: Icon on left half, Date and Currency on right half (stacked)
                  SizedBox(
                    height: 68,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Center(
                            child: DialogEditableIcon(
                              iconId: selectedIcon,
                              color: accentColor,
                              size: 68,
                              iconSize: 34,
                              fallback: Icons.precision_manufacturing_outlined,
                              onTap: () async {
                                final picked = await showIconPickerDialog(
                                  context,
                                  selectedIconName: selectedIcon,
                                  previewColor: accentColor,
                                  repository: repository,
                                );
                                if (picked != null) {
                                  setDialogState(() => selectedIcon = picked);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Date Picker
                              InkWell(
                                onTap: () async {
                                  DateTime initDate =
                                      DateTime.tryParse(dateController.text.trim()) ??
                                      (monthId != null ? (DateTime.tryParse('$monthId-01') ?? DateTime.now()) : DateTime.now());
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: initDate,
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100),
                                    builder: (context, child) => Theme(
                                      data: Theme.of(context).copyWith(
                                        colorScheme: const ColorScheme.dark(
                                          primary: accentColor,
                                          surface: Color(0xFF1E293B),
                                        ),
                                      ),
                                      child: child!,
                                    ),
                                  );
                                  if (picked != null) {
                                    final y = picked.year.toString();
                                    final m = picked.month.toString().padLeft(2, '0');
                                    final d = picked.day.toString().padLeft(2, '0');
                                    setDialogState(() => dateController.text = '$y-$m-$d');
                                  }
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: IgnorePointer(
                                  child: SizedBox(
                                    height: 32,
                                    child: TextField(
                                      controller: dateController,
                                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                      decoration: InputDecoration(
                                        hintText: 'YYYY-MM-DD',
                                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                                        suffixIcon: const Icon(Icons.calendar_today, size: 14, color: accentColor),
                                        filled: true,
                                        fillColor: fieldFillColor,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: const BorderSide(color: Colors.white12),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: const BorderSide(color: Colors.white12),
                                        ),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              // Currency Dropdown
                              SizedBox(
                                height: 32,
                                child: DropdownButtonFormField<String>(
                                  initialValue: selectedCurrency,
                                  dropdownColor: const Color(0xFF1E293B),
                                  isExpanded: true,
                                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                  icon: const Icon(Icons.arrow_drop_down, color: Colors.white70, size: 18),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: fieldFillColor,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: Colors.white12),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: Colors.white12),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  ),
                                  items: currencies.map((c) {
                                    return DropdownMenuItem<String>(
                                      value: c['code'],
                                      child: Text(
                                        c['label']!,
                                        style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setDialogState(() => selectedCurrency = val);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ROW 2: Name (left) and Cost (right)
                  Row(
                    children: [
                      // Name
                      Expanded(
                        child: TextField(
                          controller: nameController,
                          autofocus: !isEditing,
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: const [SentenceCapitalizationFormatter()],
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          onChanged: (text) {
                            if (selectedIcon == 'laptop' || selectedIcon == 'tag') {
                              final suggested = IconCatalog.suggestIconForName(text);
                              if (suggested != 'tag') {
                                setDialogState(() => selectedIcon = suggested);
                              }
                            }
                          },
                          decoration: InputDecoration(
                            hintText: 'asset_name_label'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                            filled: true,
                            fillColor: fieldFillColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            focusedBorder: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accentColor, width: 1.5),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Cost
                      Expanded(
                        child: TextField(
                          controller: costController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d*[\.,]?\d*')),
                          ],
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'cost_label'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                            suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                            suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
                            filled: true,
                            fillColor: fieldFillColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            focusedBorder: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accentColor, width: 1.5),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ROW 3: Useful life (left) and Percentage (right) - manual input only
                  Row(
                    children: [
                      // Useful life
                      Expanded(
                        child: TextField(
                          controller: monthsController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'term_months_short'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                            suffixText: 'months_short'.tr(),
                            suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
                            filled: true,
                            fillColor: fieldFillColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            focusedBorder: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accentColor, width: 1.5),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Percentage
                      Expanded(
                        child: TextField(
                          controller: percentController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'asset_business_share_hint'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                            suffixText: '%',
                            suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
                            filled: true,
                            fillColor: fieldFillColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white12),
                            ),
                            focusedBorder: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accentColor, width: 1.5),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ROW 4: Notes
                  TextField(
                    controller: notesController,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: 'notes_label'.tr(),
                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                      filled: true,
                      fillColor: fieldFillColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: accentColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (isEditing)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444), size: 22),
                tooltip: 'delete'.tr(),
                splashRadius: 20,
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (delCtx) => AlertDialog(
                      backgroundColor: const Color(0xFF1E293B),
                      title: Text('delete_asset_confirm'.tr(), style: const TextStyle(color: Colors.white)),
                      content: Text(
                        'delete_asset_body'.tr(params: {'name': initialAsset.name}),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(delCtx, false),
                          child: Text('cancel'.tr(), style: const TextStyle(color: Colors.white60)),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                          onPressed: () => Navigator.pop(delCtx, true),
                          child: Text('delete'.tr(), style: const TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && ctx.mounted) {
                    await repository.deleteAsset(initialAsset.id);
                    onDataChanged?.call();
                    if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  }
                },
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(
                'cancel'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;

                final cost = double.tryParse(costController.text.trim().replaceAll(',', '.')) ?? 0.0;
                final months = int.tryParse(monthsController.text.trim()) ?? 36;
                final percent = int.tryParse(percentController.text.trim()) ?? 100;
                final notes = notesController.text.trim();
                final purchaseDate = dateController.text.trim();

                final assetToSave = BusinessAsset(
                  id: isEditing
                      ? initialAsset.id
                      : 'asset_${name.hashCode.abs()}_${purchaseDate.replaceAll('-', '')}',
                  name: name,
                  purchaseDate: purchaseDate,
                  initialCost: cost,
                  currency: selectedCurrency,
                  usefulLifeMonths: months,
                  businessPercent: percent,
                  notes: notes,
                  isActive: isEditing ? initialAsset.isActive : true,
                  icon: selectedIcon,
                );

                await repository.addAsset(assetToSave);
                onDataChanged?.call();
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              },
              child: Text(
                'save'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    ),
  );
}
