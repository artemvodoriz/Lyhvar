import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/business_feature_service.dart';
import '../services/category_refactor_engine.dart';
import '../services/currency_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';
import 'confirm_delete_dialog.dart';
import 'dialog_editable_icon.dart';
import 'icon_picker_dialog.dart';
import 'sentence_capitalization_formatter.dart';

Future<void> showAddAccountDialogModal({
  required BuildContext context,
  required IBudgetRepository repository,
  required String? effectiveMonthId,
  required List<AccountModel> accounts,
  required int effectiveTabIndex,
  required Future<void> Function() onReload,
  required void Function(int targetTab) onSwitchTab,
}) async {
  final nameController = TextEditingController();
  final balanceController = TextEditingController();
  final totalCreditController = TextEditingController();
  final monthlyPaymentController = TextEditingController();
  final now = DateTime.now();
  final nowMonthId = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  final initialDateStr = (effectiveMonthId != null && effectiveMonthId != nowMonthId)
      ? '$effectiveMonthId-01'
      : '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  final creditStartDateController = TextEditingController(text: initialDateStr);
  bool isCredit = effectiveTabIndex == 3;
  bool isBusiness = false;
  String selectedSubtype = effectiveTabIndex == 1
      ? 'cash'
      : (effectiveTabIndex == 2 ? 'payment_system' : 'card');
  String selectedCurrency = 'EUR';
  String selectedIcon = effectiveTabIndex == 1
      ? 'wallet'
      : (effectiveTabIndex == 2 ? 'payments' : 'credit_card');

  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final accountColor = isCredit
            ? const Color(0xFFF59E0B)
            : (selectedSubtype == 'payment_system'
                ? const Color(0xFFA78BFA)
                : (selectedSubtype == 'cash' ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
        final currencies = List<Map<String, String>>.from(CurrencyCatalog.majorCurrencies);
        if (!currencies.any((c) => c['code'] == selectedCurrency)) {
          currencies.add({'code': selectedCurrency, 'symbol': selectedCurrency, 'label': selectedCurrency});
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actionsAlignment: MainAxisAlignment.center,
          title: Row(
            children: [
              const SizedBox(width: 28),
              Expanded(
                child: Center(
                  child: Text(
                    'new_account'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.help_outline, size: 20, color: Colors.white70),
                tooltip: 'account_types_info_title'.tr(),
                splashRadius: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: () => showAccountTypesHelpDialog(context),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ROW 1: Icon on left half, Standard/Credit switcher stacked vertically on right half
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Center(
                          child: DialogEditableIcon(
                            iconId: selectedIcon,
                            color: accountColor,
                            size: 68,
                            iconSize: 34,
                            fallback: Icons.account_balance_wallet,
                            onTap: () async {
                              final picked = await showIconPickerDialog(
                                context,
                                selectedIconName: selectedIcon,
                                previewColor: accountColor,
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
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              InkWell(
                                onTap: () => setDialogState(() {
                                  isCredit = false;
                                  if (selectedSubtype == 'cash') {
                                    if (selectedIcon == 'credit_card' || selectedIcon == 'credit-card') selectedIcon = 'wallet';
                                  } else {
                                    if (selectedIcon == 'wallet') selectedIcon = 'credit_card';
                                  }
                                }),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: !isCredit ? accountColor.withValues(alpha: 0.2) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    border: !isCredit ? Border.all(color: accountColor, width: 1.5) : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'standard_account'.tr(),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: !isCredit ? FontWeight.bold : FontWeight.w500,
                                      color: !isCredit ? Colors.white : Colors.white60,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              InkWell(
                                onTap: () => setDialogState(() {
                                  isCredit = true;
                                  if (selectedIcon == 'wallet') selectedIcon = 'credit_card';
                                }),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isCredit ? const Color(0xFFF59E0B).withValues(alpha: 0.2) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    border: isCredit ? Border.all(color: const Color(0xFFF59E0B), width: 1.5) : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'credit_installment'.tr(),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isCredit ? FontWeight.bold : FontWeight.w500,
                                      color: isCredit ? Colors.white : Colors.white60,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // ROW 2: Name (left) + Balance / Credit Amount (right)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nameController,
                          autofocus: true,
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: const [SentenceCapitalizationFormatter()],
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          onChanged: (text) {
                            if (selectedIcon == 'wallet' || selectedIcon == 'credit_card' || selectedIcon == 'credit-card') {
                              final suggested = IconCatalog.suggestIconForName(text);
                              if (suggested != 'tag') {
                                setDialogState(() => selectedIcon = suggested);
                              }
                            }
                          },
                          decoration: InputDecoration(
                            hintText: 'account_name'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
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
                              borderRadius: const BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accountColor, width: 1.5),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: !isCredit
                            ? TextField(
                                controller: balanceController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                decoration: InputDecoration(
                                  hintText: 'balance'.tr(),
                                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                                  suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                                  suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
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
                                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                                    borderSide: BorderSide(color: accountColor, width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                ),
                              )
                            : TextField(
                                controller: totalCreditController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                decoration: InputDecoration(
                                  hintText: 'credit_amount_short'.tr(),
                                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                                  suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                                  suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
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
                                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                                    borderSide: BorderSide(color: accountColor, width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                ),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // ROW 3: Subtype/Date (left) + Currency (right)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: !isCredit
                            ? DropdownButtonFormField<String>(
                                initialValue: selectedSubtype,
                                dropdownColor: const Color(0xFF1E293B),
                                isExpanded: true,
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                                decoration: InputDecoration(
                                  labelText: 'account_subtype'.tr(),
                                  labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                                  hintText: 'account_subtype'.tr(),
                                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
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
                                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                                    borderSide: BorderSide(color: accountColor, width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                ),
                                items: [
                                  DropdownMenuItem<String>(
                                    value: 'card',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.account_balance, size: 16, color: Color(0xFF38BDF8)),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'account_type_bank'.tr(),
                                            style: const TextStyle(color: Colors.white, fontSize: 13),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  DropdownMenuItem<String>(
                                    value: 'cash',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.account_balance_wallet, size: 16, color: Color(0xFF10B981)),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'account_type_cash'.tr(),
                                            style: const TextStyle(color: Colors.white, fontSize: 13),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  DropdownMenuItem<String>(
                                    value: 'payment_system',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.payments_outlined, size: 16, color: Color(0xFFA78BFA)),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'account_type_payment_system'.tr(),
                                            style: const TextStyle(color: Colors.white, fontSize: 13),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    setDialogState(() {
                                      selectedSubtype = val;
                                      if (val == 'cash' && (selectedIcon == 'credit_card' || selectedIcon == 'credit-card' || selectedIcon == 'payments')) {
                                        selectedIcon = 'wallet';
                                      } else if (val == 'card' && (selectedIcon == 'wallet' || selectedIcon == 'payments')) {
                                        selectedIcon = 'credit_card';
                                      } else if (val == 'payment_system' && (selectedIcon == 'wallet' || selectedIcon == 'credit_card' || selectedIcon == 'credit-card')) {
                                        selectedIcon = 'payments';
                                      }
                                    });
                                  }
                                },
                              )
                            : InkWell(
                                onTap: () async {
                                  DateTime initDate = DateTime.tryParse(creditStartDateController.text.trim()) ?? DateTime.now();
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: initDate,
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100),
                                    builder: (context, child) {
                                      return Theme(
                                        data: Theme.of(context).copyWith(
                                          colorScheme: const ColorScheme.dark(
                                            primary: Color(0xFFF59E0B),
                                            surface: Color(0xFF1E293B),
                                          ),
                                        ),
                                        child: child!,
                                      );
                                    },
                                  );
                                  if (picked != null) {
                                    final y = picked.year.toString();
                                    final m = picked.month.toString().padLeft(2, '0');
                                    final d = picked.day.toString().padLeft(2, '0');
                                    setDialogState(() {
                                      creditStartDateController.text = '$y-$m-$d';
                                    });
                                  }
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: IgnorePointer(
                                  child: TextField(
                                    controller: creditStartDateController,
                                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                    decoration: InputDecoration(
                                      labelText: 'credit_start_date'.tr(),
                                      labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                                      hintText: 'YYYY-MM-DD',
                                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                                      suffixIcon: const Icon(Icons.calendar_today, size: 16, color: Color(0xFFF59E0B)),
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
                                      focusedBorder: const OutlineInputBorder(
                                        borderRadius: BorderRadius.all(Radius.circular(12)),
                                        borderSide: BorderSide(color: Color(0xFFF59E0B), width: 1.5),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedCurrency,
                          dropdownColor: const Color(0xFF1E293B),
                          isExpanded: true,
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                          decoration: InputDecoration(
                            labelText: 'account_currency'.tr(),
                            labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                            hintText: 'account_currency'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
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
                              borderRadius: const BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accountColor, width: 1.5),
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
                  // ROW 4: Business account toggle (Standard) OR Monthly payment (Credit)
                  if (!isCredit && BusinessFeatureService.isEnabled.value)
                    SizedBox(
                      height: 48,
                      child: InkWell(
                        onTap: () => setDialogState(() => isBusiness = !isBusiness),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isBusiness ? const Color(0xFF38BDF8) : Colors.white12,
                              width: isBusiness ? 1.5 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.work_outline, size: 18, color: Color(0xFF38BDF8)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'business_account'.tr(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Checkbox(
                                value: isBusiness,
                                activeColor: const Color(0xFF38BDF8),
                                checkColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                onChanged: (val) => setDialogState(() => isBusiness = val ?? false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (isCredit)
                    SizedBox(
                      height: 48,
                      child: TextField(
                        controller: monthlyPaymentController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(color: Colors.white, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText: 'monthly_payment_hint'.tr(),
                              hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                              suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                              suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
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
                                borderRadius: const BorderRadius.all(Radius.circular(12)),
                                borderSide: BorderSide(color: accountColor, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                            ),
                          ),
                        ),
                ],
            ),
          ),
        ),
        actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'cancel'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accountColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;

                if (accounts.any((a) => a.name.toLowerCase() == name.toLowerCase())) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('account_exists'.tr())),
                  );
                  return;
                }

                // Reverse detection: check if there are historical operations for this account name
                try {
                  final audit = await repository.auditAccountUsage(name);
                  if (audit.totalRecords > 0 && context.mounted) {
                    final proceed = await showDialog<bool>(
                      context: context,
                      builder: (alertCtx) => Dialog(
                        backgroundColor: const Color(0xFF1E293B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFF334155)),
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.history_edu, size: 36, color: Color(0xFF818CF8)),
                                const SizedBox(height: 12),
                                Text(
                                  'account_history_found_title'.tr(),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'account_history_found_desc'.tr(params: {'count': '${audit.totalRecords}', 'name': name}),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.4),
                                ),
                                const SizedBox(height: 20),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                          side: const BorderSide(color: Color(0xFF475569)),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        onPressed: () => Navigator.of(alertCtx).pop(false),
                                        child: Text('cancel'.tr(), style: const TextStyle(color: Colors.white70)),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF818CF8),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        onPressed: () => Navigator.of(alertCtx).pop(true),
                                        child: Text('link_and_create'.tr(), style: const TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                    if (proceed != true) return;
                  }
                } catch (_) {}

                try {
                  final totalCredit = double.tryParse(totalCreditController.text.trim().replaceAll(',', '.'));
                  final monthlyPay = double.tryParse(monthlyPaymentController.text.trim().replaceAll(',', '.'));

                  final isPaymentSystem = !isCredit && selectedSubtype == 'payment_system';
                  final isCash = !isCredit && selectedSubtype == 'cash';
                  final chosenColor = isCredit
                      ? '#F59E0B'
                      : (isPaymentSystem
                          ? '#A78BFA'
                          : (isCash ? '#10B981' : '#38BDF8'));

                  await repository.addAccount(
                    AccountModel(
                      name: name,
                      currency: selectedCurrency,
                      icon: selectedIcon,
                      color: chosenColor,
                      isCredit: isCredit,
                      isCash: isCash,
                      isPaymentSystem: isPaymentSystem,
                      isBusiness: isBusiness,
                      totalCreditAmount: isCredit ? totalCredit : null,
                      monthlyPayment: isCredit ? monthlyPay : null,
                      creditStartDate: isCredit && creditStartDateController.text.trim().isNotEmpty
                          ? creditStartDateController.text.trim()
                          : null,
                      isArchived: false,
                    ),
                  );
                  if (!isCredit) {
                    final initialBal = double.tryParse(balanceController.text.trim().replaceAll(',', '.'));
                    if (effectiveMonthId != null && initialBal != null) {
                      await repository.updateAccountOpeningBalance(
                        monthId: effectiveMonthId,
                        accountName: name,
                        openingBalance: initialBal,
                      );
                    }
                  }
                  await onReload();
                  final targetTab = isCredit ? 3 : (isPaymentSystem ? 2 : (isCash ? 1 : 0));
                  onSwitchTab(targetTab);
                  if (context.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF10B981),
                        content: Text('account_created'.tr()),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: Colors.redAccent,
                        content: Text('${'error_creating_account'.tr()}: $e'),
                      ),
                    );
                  }
                }
              },
              child: Text(
                'create'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    ),
  );
}


Future<void> showEditAccountDialogModal({
required BuildContext context,
required IBudgetRepository repository,
required AccountModel account,
required String? effectiveMonthId,
required Map<String, double> currentMonthBalances,
required Map<String, double> openingBalances,
required VoidCallback onSetLoadingStart,
required VoidCallback onSetLoadingEnd,
required Future<void> Function() onReload,
required void Function(int targetTab) onSwitchTab,
required Future<void> Function(AccountModel) onArchive,
required Future<void> Function(AccountModel) onUnarchive,
required Future<void> Function(AccountModel) onDelete,
}) async {
  final nameController = TextEditingController(text: account.name);
  final currentBalance = currentMonthBalances[account.name];
  final balanceController = TextEditingController(
    text: currentBalance != null ? currentBalance.toStringAsFixed(2) : '',
  );
  final totalCreditController = TextEditingController(
    text: account.totalCreditAmount != null ? account.totalCreditAmount!.toStringAsFixed(2) : '',
  );
  final monthlyPaymentController = TextEditingController(
    text: account.monthlyPayment != null ? account.monthlyPayment!.toStringAsFixed(2) : '',
  );
  final creditStartDateController = TextEditingController(
    text: account.creditStartDate ?? '',
  );
  bool isCredit = account.isCredit;
  bool isBusiness = account.isBusiness;
  String selectedSubtype = account.isPaymentSystem
      ? 'payment_system'
      : (account.isCash ? 'cash' : 'card');
  bool isArchived = account.isArchived;
  final formKey = GlobalKey<FormState>();
  String selectedCurrency = account.currency;
  String selectedIcon = account.icon ?? IconCatalog.suggestIconForName(account.name);
  bool updateHistory = true;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final accountColor = isCredit
            ? const Color(0xFFF59E0B)
            : (selectedSubtype == 'payment_system'
                ? const Color(0xFFA78BFA)
                : (selectedSubtype == 'cash' ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
        final currencies = List<Map<String, String>>.from(CurrencyCatalog.majorCurrencies);
        if (!currencies.any((c) => c['code'] == selectedCurrency)) {
          currencies.add({'code': selectedCurrency, 'symbol': selectedCurrency, 'label': selectedCurrency});
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actionsAlignment: MainAxisAlignment.center,
          title: Row(
            children: [
              const SizedBox(width: 28),
              Expanded(
                child: Center(
                  child: Text(
                    'edit_account'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.help_outline, size: 20, color: Colors.white70),
                tooltip: 'account_types_info_title'.tr(),
                splashRadius: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: () => showAccountTypesHelpDialog(context),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ROW 1: Icon on left half, Standard/Credit switcher stacked vertically on right half
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Center(
                          child: DialogEditableIcon(
                            iconId: selectedIcon,
                            color: accountColor,
                            size: 68,
                            iconSize: 34,
                            fallback: Icons.account_balance_wallet,
                            onTap: () async {
                              final picked = await showIconPickerDialog(
                                context,
                                selectedIconName: selectedIcon,
                                previewColor: accountColor,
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
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              InkWell(
                                onTap: () => setDialogState(() {
                                  isCredit = false;
                                  if (selectedSubtype == 'cash') {
                                    if (selectedIcon == 'credit_card' || selectedIcon == 'credit-card') selectedIcon = 'wallet';
                                  } else {
                                    if (selectedIcon == 'wallet') selectedIcon = 'credit_card';
                                  }
                                }),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: !isCredit ? accountColor.withValues(alpha: 0.2) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    border: !isCredit ? Border.all(color: accountColor, width: 1.5) : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'standard_account'.tr(),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: !isCredit ? FontWeight.bold : FontWeight.w500,
                                      color: !isCredit ? Colors.white : Colors.white60,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              InkWell(
                                onTap: () => setDialogState(() {
                                  isCredit = true;
                                  if (selectedIcon == 'wallet') selectedIcon = 'credit_card';
                                }),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isCredit ? const Color(0xFFF59E0B).withValues(alpha: 0.2) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    border: isCredit ? Border.all(color: const Color(0xFFF59E0B), width: 1.5) : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'credit_installment'.tr(),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isCredit ? FontWeight.bold : FontWeight.w500,
                                      color: isCredit ? Colors.white : Colors.white60,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // ROW 2: Name (left) + Balance / Credit Amount (right)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: nameController,
                          autofocus: true,
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: const [SentenceCapitalizationFormatter()],
                          style: const TextStyle(color: Colors.white, fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'account_name'.tr(),
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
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
                              borderRadius: const BorderRadius.all(Radius.circular(12)),
                              borderSide: BorderSide(color: accountColor, width: 1.5),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: !isCredit
                            ? TextFormField(
                                controller: balanceController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                decoration: InputDecoration(
                                  hintText: 'balance'.tr(),
                                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                                  suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                                  suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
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
                                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                                    borderSide: BorderSide(color: accountColor, width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                ),
                                validator: (val) {
                                  if (val != null && val.trim().isNotEmpty) {
                                    final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
                                    if (parsed == null) return 'enter_valid_number'.tr();
                                  }
                                  return null;
                                },
                              )
                            : TextFormField(
                                controller: totalCreditController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                decoration: InputDecoration(
                                  hintText: 'credit_amount_short'.tr(),
                                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                                  suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                                  suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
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
                                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                                    borderSide: BorderSide(color: accountColor, width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                ),
                                validator: (val) {
                                  if (val != null && val.trim().isNotEmpty) {
                                    final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
                                    if (parsed == null) return 'enter_valid_number'.tr();
                                  }
                                  return null;
                                },
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!isCredit) ...[
                    // ROW 3: Subtype (left) + Currency (right)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedSubtype,
                            dropdownColor: const Color(0xFF1E293B),
                            isExpanded: true,
                            style: const TextStyle(color: Colors.white, fontSize: 13.5),
                            icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                            decoration: InputDecoration(
                              labelText: 'account_subtype'.tr(),
                              labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                              hintText: 'account_subtype'.tr(),
                              hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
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
                                borderRadius: const BorderRadius.all(Radius.circular(12)),
                                borderSide: BorderSide(color: accountColor, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: 'card',
                                child: Row(
                                  children: [
                                    const Icon(Icons.account_balance, size: 16, color: Color(0xFF38BDF8)),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'account_type_bank'.tr(),
                                        style: const TextStyle(color: Colors.white, fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DropdownMenuItem<String>(
                                value: 'cash',
                                child: Row(
                                  children: [
                                    const Icon(Icons.account_balance_wallet, size: 16, color: Color(0xFF10B981)),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'account_type_cash'.tr(),
                                        style: const TextStyle(color: Colors.white, fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DropdownMenuItem<String>(
                                value: 'payment_system',
                                child: Row(
                                  children: [
                                    const Icon(Icons.payments_outlined, size: 16, color: Color(0xFFA78BFA)),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'account_type_payment_system'.tr(),
                                        style: const TextStyle(color: Colors.white, fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setDialogState(() {
                                  selectedSubtype = val;
                                  if (val == 'cash' && (selectedIcon == 'credit_card' || selectedIcon == 'credit-card' || selectedIcon == 'payments')) {
                                    selectedIcon = 'wallet';
                                  } else if (val == 'card' && (selectedIcon == 'wallet' || selectedIcon == 'payments')) {
                                    selectedIcon = 'credit_card';
                                  } else if (val == 'payment_system' && (selectedIcon == 'wallet' || selectedIcon == 'credit_card' || selectedIcon == 'credit-card')) {
                                    selectedIcon = 'payments';
                                  }
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Tooltip(
                            message: 'account_currency_locked_hint'.tr(),
                            child: TextFormField(
                              initialValue: '${account.currency} (${CurrencyCatalog.getSymbol(account.currency)})',
                              readOnly: true,
                              enabled: false,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                labelText: 'account_currency'.tr(),
                                labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                                helperText: 'account_currency_locked_hint'.tr(),
                                helperStyle: const TextStyle(color: Colors.white38, fontSize: 10),
                                prefixIcon: const Icon(Icons.lock_outline, size: 16, color: Colors.white38),
                                filled: true,
                                fillColor: const Color(0xFF0F172A).withValues(alpha: 0.6),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                disabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (BusinessFeatureService.isEnabled.value) ...[
                      const SizedBox(height: 12),
                      // ROW 4: Aligned Business account container
                      SizedBox(
                        height: 48,
                        child: InkWell(
                          onTap: () => setDialogState(() => isBusiness = !isBusiness),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isBusiness ? const Color(0xFF38BDF8) : Colors.white12,
                                width: isBusiness ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.work_outline, size: 18, color: Color(0xFF38BDF8)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'business_account'.tr(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Checkbox(
                                  value: isBusiness,
                                  activeColor: const Color(0xFF38BDF8),
                                  checkColor: Colors.black,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  onChanged: (val) => setDialogState(() => isBusiness = val ?? false),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ] else ...[
                    // ROW 3: Date (left) + Currency (right)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              DateTime initDate = DateTime.tryParse(creditStartDateController.text.trim()) ?? DateTime.now();
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: initDate,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: const ColorScheme.dark(
                                        primary: Color(0xFFF59E0B),
                                        surface: Color(0xFF1E293B),
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null) {
                                final y = picked.year.toString();
                                final m = picked.month.toString().padLeft(2, '0');
                                final d = picked.day.toString().padLeft(2, '0');
                                setDialogState(() {
                                  creditStartDateController.text = '$y-$m-$d';
                                });
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: IgnorePointer(
                              child: TextFormField(
                                controller: creditStartDateController,
                                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                decoration: InputDecoration(
                                  labelText: 'credit_start_date'.tr(),
                                  labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                                  hintText: 'YYYY-MM-DD',
                                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                                  suffixIcon: const Icon(Icons.calendar_today, size: 16, color: Color(0xFFF59E0B)),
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
                                  focusedBorder: const OutlineInputBorder(
                                    borderRadius: BorderRadius.all(Radius.circular(12)),
                                    borderSide: BorderSide(color: Color(0xFFF59E0B), width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Tooltip(
                            message: 'account_currency_locked_hint'.tr(),
                            child: TextFormField(
                              initialValue: '${account.currency} (${CurrencyCatalog.getSymbol(account.currency)})',
                              readOnly: true,
                              enabled: false,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                labelText: 'account_currency'.tr(),
                                labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                                helperText: 'account_currency_locked_hint'.tr(),
                                helperStyle: const TextStyle(color: Colors.white38, fontSize: 10),
                                prefixIcon: const Icon(Icons.lock_outline, size: 16, color: Colors.white38),
                                filled: true,
                                fillColor: const Color(0xFF0F172A).withValues(alpha: 0.6),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                disabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Colors.white12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // ROW 4: Monthly payment (full width)
                    TextFormField(
                      controller: monthlyPaymentController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'monthly_payment_hint'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
                        suffixText: CurrencyCatalog.getSymbol(selectedCurrency),
                        suffixStyle: const TextStyle(color: Colors.white54, fontSize: 13),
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
                          borderRadius: const BorderRadius.all(Radius.circular(12)),
                          borderSide: BorderSide(color: accountColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      ),
                    ),
                  ],
                  // Archive toggle (available for all account types during edit)
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => setDialogState(() => isArchived = !isArchived),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isArchived ? accountColor : Colors.white12,
                          width: isArchived ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
                            size: 20,
                            color: accountColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isCredit
                                  ? 'archive_credit_account'.tr()
                                  : (isArchived ? 'unarchive_account'.tr() : 'archive_account'.tr()),
                              style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w500),
                            ),
                          ),
                          Checkbox(
                            value: isArchived,
                            activeColor: accountColor,
                            checkColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            onChanged: (val) => setDialogState(() => isArchived = val ?? false),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => setDialogState(() => updateHistory = !updateHistory),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: updateHistory ? accountColor : Colors.white12,
                          width: updateHistory ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.history, size: 20, color: accountColor),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'update_account_name_in_history'.tr(),
                                  style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'update_account_history_desc'.tr(),
                                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                                ),
                              ],
                            ),
                          ),
                          Checkbox(
                            value: updateHistory,
                            activeColor: accountColor,
                            checkColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            onChanged: (val) => setDialogState(() => updateHistory = val ?? false),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'cancel'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accountColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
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

  if (confirmed == true && context.mounted) {
    final newName = nameController.text.trim();
    final parsedBalance = balanceController.text.trim().isNotEmpty
        ? double.tryParse(balanceController.text.trim().replaceAll(',', '.'))
        : null;

    onSetLoadingStart();
    try {
      final nameChanged = newName != account.name;
      final balanceChanged = parsedBalance != null &&
          (currentBalance == null || (parsedBalance - currentBalance).abs() > 0.001);

      RefactoringResult? refactorResult;

      // 1. Rename if needed
      if (nameChanged) {
        refactorResult = await repository.refactorAccount(
          oldAccount: account.name,
          newAccount: newName,
          updateHistory: updateHistory,
        );
      }

      // 2. Update currency, icon, color in accounts.json
      final currentAccounts = await repository.loadAccounts();
      final targetName = nameChanged ? newName : account.name;
      final idx = currentAccounts.indexWhere((a) => a.name == targetName);
      if (idx != -1) {
        final totalCredit = double.tryParse(totalCreditController.text.trim().replaceAll(',', '.'));
        final monthlyPay = double.tryParse(monthlyPaymentController.text.trim().replaceAll(',', '.'));

        final isPaymentSystem = !isCredit && selectedSubtype == 'payment_system';
        final isCash = !isCredit && selectedSubtype == 'cash';
        final targetColor = isCredit
            ? '#F59E0B'
            : (isPaymentSystem
                ? '#A78BFA'
                : (isCash ? '#10B981' : '#38BDF8'));

        currentAccounts[idx] = AccountModel(
          name: targetName,
          currency: account.currency, // Preserved unconditionally to prevent breaking historical records
          icon: selectedIcon,
          color: targetColor,
          isCredit: isCredit,
          isCash: isCash,
          isPaymentSystem: isPaymentSystem,
          isBusiness: isBusiness,
          totalCreditAmount: isCredit ? totalCredit : null,
          monthlyPayment: isCredit ? monthlyPay : null,
          creditStartDate: isCredit && creditStartDateController.text.trim().isNotEmpty
              ? creditStartDateController.text.trim()
              : null,
          isArchived: isArchived,
        );
        await repository.saveAccounts(currentAccounts);
      }

      // 3. Update opening balance in the month's markdown file to match new current balance
      if (!isCredit && effectiveMonthId != null && parsedBalance != null && balanceChanged) {
        final oldOpening = openingBalances[account.name] ?? 0.0;
        final diff = parsedBalance - (currentBalance ?? 0.0);
        final newOpening = oldOpening + diff;
        await repository.updateAccountOpeningBalance(
          monthId: effectiveMonthId,
          accountName: targetName,
          openingBalance: newOpening,
        );
      }

      await onReload();
      final targetTab = isCredit
          ? 3
          : (selectedSubtype == 'payment_system'
              ? 2
              : (selectedSubtype == 'cash' ? 1 : 0));
      onSwitchTab(targetTab);

      if (context.mounted) {
        String msg = 'account_saved'.tr();
        if (nameChanged && refactorResult != null && updateHistory) {
          msg = 'account_updated_records'.tr(params: {
            'records': '${refactorResult.totalRecordsUpdated}',
            'files': '${refactorResult.totalFilesUpdated}',
          });
        } else if (balanceChanged) {
          msg = 'account_balance_updated'.tr(params: {'file': effectiveMonthId ?? ''});
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: Text(msg),
          ),
        );
      }
    } catch (e) {
      onSetLoadingEnd();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text('${'error_saving_account'.tr()}: $e'),
          ),
        );
      }
    }
  }
}


void showAccountTypesHelpDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      actionsAlignment: MainAxisAlignment.center,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.help_outline, color: Color(0xFF38BDF8), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'account_types_info_title'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20, color: Colors.white60),
            splashRadius: 18,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHelpGroupCard(
                title: 'account_types_standard_group'.tr(),
                subtitle: 'account_types_standard_subtitle'.tr(),
                icon: Icons.account_balance_wallet_outlined,
                accentColor: const Color(0xFF38BDF8),
                items: [
                  _AccountTypeHelpItem(
                    badgeLabel: 'account_type_bank'.tr(),
                    badgeColor: const Color(0xFF38BDF8),
                    description: 'account_type_bank_desc'.tr(),
                  ),
                  _AccountTypeHelpItem(
                    badgeLabel: 'account_type_cash'.tr(),
                    badgeColor: const Color(0xFF10B981),
                    description: 'account_type_cash_desc'.tr(),
                  ),
                  _AccountTypeHelpItem(
                    badgeLabel: 'account_type_payment_system'.tr(),
                    badgeColor: const Color(0xFFA78BFA),
                    description: 'account_type_payment_system_desc'.tr(),
                  ),
                ],
                note: 'account_types_standard_note'.tr(),
              ),
              const SizedBox(height: 12),
              _buildHelpGroupCard(
                title: 'account_types_credit_group'.tr(),
                subtitle: 'account_types_credit_subtitle'.tr(),
                icon: Icons.credit_score_outlined,
                accentColor: const Color(0xFFF59E0B),
                items: [
                  _AccountTypeHelpItem(
                    badgeLabel: 'credit_badge'.tr(),
                    badgeColor: const Color(0xFFF59E0B),
                    description: 'account_type_credit_desc'.tr(),
                  ),
                ],
                note: 'account_types_credit_note'.tr(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF334155),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            minimumSize: const Size(130, 44),
          ),
          onPressed: () => Navigator.pop(ctx),
          child: Text(
            'got_it'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
      ],
    ),
  );
}

Widget _buildHelpGroupCard({
  required String title,
  required String subtitle,
  required IconData icon,
  required Color accentColor,
  required List<_AccountTypeHelpItem> items,
  required String note,
}) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF0F172A),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: accentColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  children: [
                    TextSpan(
                      text: '  ($subtitle)',
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.normal,
                        color: Colors.white.withValues(alpha: 0.55),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: item.badgeColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: item.badgeColor.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      item.badgeLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: item.badgeColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.description,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: Colors.white.withValues(alpha: 0.92),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accentColor.withValues(alpha: 0.2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('💡 ', style: TextStyle(fontSize: 14, color: accentColor)),
              Expanded(
                child: Text(
                  note,
                  style: TextStyle(
                    fontSize: 13.0,
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}


Future<void> showConfirmArchiveAccountDialog({
required BuildContext context,
required IBudgetRepository repository,
required AccountModel account,
required List<AccountModel> accounts,
required Future<void> Function() onReload,
}) async {
  final confirmed = await ConfirmDeleteDialog.show(
    context,
    title: 'archive_account_confirm'.tr(),
    confirmLabel: 'archive_account'.tr(),
    confirmColor: const Color(0xFFF59E0B),
  );

  if (confirmed == true && context.mounted) {
    final updatedAccounts = accounts.map((a) {
      if (a.name == account.name) {
        return a.copyWith(isArchived: true);
      }
      return a;
    }).toList();

    await repository.saveAccounts(updatedAccounts);
    await onReload();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFF59E0B),
          content: Text('account_archived'.tr(params: {'name': account.name})),
        ),
      );
    }
  }
}


Future<void> showConfirmUnarchiveAccountDialog({
required BuildContext context,
required IBudgetRepository repository,
required AccountModel account,
required List<AccountModel> accounts,
required Future<void> Function() onReload,
StateSetter? dialogSetState,
}) async {
  final confirmed = await ConfirmDeleteDialog.show(
    context,
    title: 'unarchive_account_confirm'.tr(),
    confirmLabel: 'unarchive_account'.tr(),
    confirmColor: const Color(0xFF38BDF8),
  );

  if (confirmed == true && context.mounted) {
    final updatedAccounts = accounts.map((a) {
      if (a.name == account.name) {
        return a.copyWith(isArchived: false);
      }
      return a;
    }).toList();

    await repository.saveAccounts(updatedAccounts);
    await onReload();
    if (dialogSetState != null) {
      dialogSetState(() {});
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF38BDF8),
          content: Text('account_unarchived'.tr(params: {'name': account.name})),
        ),
      );
    }
  }
}


Future<void> showConfirmDeleteAccountDialog({
  required BuildContext context,
  required IBudgetRepository repository,
  required AccountModel account,
  required List<AccountModel> accounts,
  required Future<void> Function() onReload,
  required Color Function(AccountModel) getAccountColor,
  required String Function(AccountModel) getAccountIconId,
  ValueChanged<String>? onViewAccountFeed,
  StateSetter? setOuterDialogState,
}) async {
  final accColor = getAccountColor(account);
  final accIconId = getAccountIconId(account);

  AccountUsageAudit? audit;
  bool isLoadingAudit = true;
  AccountDeleteMode selectedMode = AccountDeleteMode.safeDecouple;
  String? selectedTargetAccount;
  bool isDeleting = false;

  // Filter compatible accounts for migration (same currency, non-archived, matching credit type)
  final compatibleAccounts = accounts.where((a) =>
      a.name != account.name &&
      a.currency == account.currency &&
      !a.isArchived &&
      a.isCredit == account.isCredit).toList();
  if (compatibleAccounts.isNotEmpty) {
    selectedTargetAccount = compatibleAccounts.first.name;
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: !isDeleting,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          // Trigger audit fetch on first build
          if (isLoadingAudit && audit == null) {
            repository.auditAccountUsage(account.name).then((res) {
              if (dialogCtx.mounted) {
                setDialogState(() {
                  audit = res;
                  isLoadingAudit = false;
                  if (res.isEmpty) {
                    selectedMode = AccountDeleteMode.cleanOnly;
                  }
                });
              }
            }).catchError((_) {
              if (dialogCtx.mounted) {
                setDialogState(() {
                  isLoadingAudit = false;
                  audit = AccountUsageAudit(
                    accountName: account.name,
                    transactionCount: 0,
                    transferCount: 0,
                    monthsCount: 0,
                    affectedMonths: [],
                  );
                  selectedMode = AccountDeleteMode.cleanOnly;
                });
              }
            });
          }

          return Dialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFF334155), width: 1),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header: Account Icon & Title
                    Center(
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: accColor.withValues(alpha: 0.18),
                        child: AppIcon(
                          iconId: accIconId,
                          size: 26,
                          color: accColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Text(
                        'delete_account_audit_title'.tr(params: {'name': account.name}),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Content State: Loading vs Audit Results
                    if (isLoadingAudit)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 32,
                              height: 32,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Color(0xFF818CF8),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'delete_account_audit_loading'.tr(),
                              style: const TextStyle(fontSize: 13, color: Colors.white60),
                            ),
                          ],
                        ),
                      )
                    else if (audit != null) ...[
                      // Audit Summary Banner
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: audit!.isEmpty ? const Color(0xFF10B981).withValues(alpha: 0.4) : const Color(0xFF334155),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              audit!.isEmpty ? Icons.check_circle_outline : Icons.analytics_outlined,
                              size: 20,
                              color: audit!.isEmpty ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                audit!.isEmpty
                                    ? 'delete_account_clean_desc'.tr()
                                    : 'delete_account_audit_stats'.tr(params: {
                                        'tx': '${audit!.transactionCount}',
                                        'tr': '${audit!.transferCount}',
                                        'months': '${audit!.monthsCount}',
                                      }),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: audit!.isEmpty ? const Color(0xFF10B981) : Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // If records exist, display the 3 action strategies
                      if (!audit!.isEmpty) ...[
                        // Strategy 1: Migrate
                        _buildDeleteModeCard(
                          mode: AccountDeleteMode.migrate,
                          currentMode: selectedMode,
                          title: 'delete_account_migrate_title'.tr(),
                          description: 'delete_account_migrate_desc'.tr(),
                          accentColor: const Color(0xFF818CF8),
                          onTap: isDeleting ? null : () => setDialogState(() => selectedMode = AccountDeleteMode.migrate),
                          child: selectedMode == AccountDeleteMode.migrate
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: compatibleAccounts.isEmpty
                                      ? Text(
                                          'delete_account_no_compatible'.tr(),
                                          style: const TextStyle(fontSize: 12, color: Color(0xFFEF4444)),
                                        )
                                      : DropdownButtonFormField<String>(
                                          initialValue: selectedTargetAccount,
                                          dropdownColor: const Color(0xFF1E293B),
                                          decoration: InputDecoration(
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: const BorderSide(color: Color(0xFF334155)),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: const BorderSide(color: Color(0xFF818CF8)),
                                            ),
                                          ),
                                          style: const TextStyle(fontSize: 13, color: Colors.white),
                                          items: compatibleAccounts.map((acc) {
                                            return DropdownMenuItem<String>(
                                              value: acc.name,
                                              child: Text(acc.name),
                                            );
                                          }).toList(),
                                          onChanged: isDeleting
                                              ? null
                                              : (val) {
                                                  if (val != null) {
                                                    setDialogState(() => selectedTargetAccount = val);
                                                  }
                                                },
                                        ),
                                )
                              : null,
                        ),
                        const SizedBox(height: 8),

                        // Strategy 2: Safe Decouple (Recommended)
                        _buildDeleteModeCard(
                          mode: AccountDeleteMode.safeDecouple,
                          currentMode: selectedMode,
                          title: 'delete_account_decouple_title'.tr(),
                          description: 'delete_account_decouple_desc'.tr(),
                          accentColor: const Color(0xFFF59E0B),
                          onTap: isDeleting ? null : () => setDialogState(() => selectedMode = AccountDeleteMode.safeDecouple),
                        ),
                        const SizedBox(height: 8),

                        // Strategy 3: Hard Purge
                        _buildDeleteModeCard(
                          mode: AccountDeleteMode.hardPurge,
                          currentMode: selectedMode,
                          title: 'delete_account_purge_title'.tr(),
                          description: 'delete_account_purge_desc'.tr(),
                          accentColor: const Color(0xFFEF4444),
                          onTap: isDeleting ? null : () => setDialogState(() => selectedMode = AccountDeleteMode.hardPurge),
                        ),
                        const SizedBox(height: 10),

                        // Feed View Link (if callback available)
                        if (onViewAccountFeed != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              icon: const Icon(Icons.search, size: 16, color: Color(0xFF818CF8)),
                              label: Text(
                                'delete_account_view_records'.tr(),
                                style: const TextStyle(fontSize: 12, color: Color(0xFF818CF8)),
                              ),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                Navigator.of(dialogCtx).pop();
                                if (setOuterDialogState != null && Navigator.of(context).canPop()) {
                                  Navigator.of(context).pop();
                                }
                                onViewAccountFeed.call(account.name);
                              },
                            ),
                          ),
                      ],
                    ],
                    const SizedBox(height: 20),

                    // Symmetrical Bottom Actions
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(color: Color(0xFF475569)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: isDeleting ? null : () => Navigator.of(dialogCtx).pop(),
                            child: Text(
                              'delete_account_keep_archived'.tr(),
                              style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: selectedMode == AccountDeleteMode.hardPurge
                                  ? const Color(0xFFEF4444)
                                  : (selectedMode == AccountDeleteMode.safeDecouple
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF818CF8)),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: (isDeleting || (selectedMode == AccountDeleteMode.migrate && compatibleAccounts.isEmpty))
                                ? null
                                : () async {
                                    setDialogState(() => isDeleting = true);
                                    try {
                                      await repository.deleteAccount(
                                        account.name,
                                        mode: selectedMode,
                                        targetAccount: selectedTargetAccount,
                                      );
                                      await onReload();
                                      if (setOuterDialogState != null) {
                                        setOuterDialogState(() {});
                                      }
                                      if (dialogCtx.mounted) {
                                        Navigator.of(dialogCtx).pop();
                                      }
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            backgroundColor: const Color(0xFF10B981),
                                            content: Text('account_deleted_success'.tr(params: {'name': account.name})),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (dialogCtx.mounted) {
                                        setDialogState(() => isDeleting = false);
                                        ScaffoldMessenger.of(dialogCtx).showSnackBar(
                                          SnackBar(
                                            backgroundColor: const Color(0xFFEF4444),
                                            content: Text('Error: $e'),
                                          ),
                                        );
                                      }
                                    }
                                  },
                            child: isDeleting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Text(
                                    'delete_account_confirm_action'.tr(),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildDeleteModeCard({
  required AccountDeleteMode mode,
  required AccountDeleteMode currentMode,
  required String title,
  required String description,
  required Color accentColor,
  required VoidCallback? onTap,
  Widget? child,
}) {
  final isSelected = mode == currentMode;
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? accentColor.withValues(alpha: 0.08) : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? accentColor : const Color(0xFF334155),
          width: isSelected ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: isSelected ? accentColor : Colors.white38,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? Colors.white : Colors.white70,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 4),
            child: Text(
              description,
              style: const TextStyle(fontSize: 11.5, color: Colors.white54, height: 1.3),
            ),
          ),
          if (child != null)
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: child,
            ),
        ],
      ),
    ),
  );
}


Future<void> showArchivedAccountsDialogModal({
  required BuildContext context,
  required List<AccountModel> accounts,
  required Widget Function(AccountModel, int, StateSetter) buildArchivedCard,
}) async {
  await showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final archivedList = accounts.where((a) => a.isArchived).toList();
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
          contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Row(
            children: [
              const Icon(Icons.inventory_2_outlined, color: Color(0xFFF59E0B), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'archived_accounts'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white70),
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: archivedList.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 48, color: Colors.white24),
                          const SizedBox(height: 12),
                          Text(
                            'no_archived_accounts'.tr(),
                            style: const TextStyle(color: Colors.white54, fontSize: 15),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: archivedList.length,
                      itemBuilder: (context, index) {
                        final acc = archivedList[index];
                        return buildArchivedCard(acc, index, setDialogState);
                      },
                    ),
            ),
          ),
        );
      },
    ),
  );
}


class _AccountTypeHelpItem {
  final String badgeLabel;
  final Color badgeColor;
  final String description;

  const _AccountTypeHelpItem({
    required this.badgeLabel,
    required this.badgeColor,
    required this.description,
  });
}
