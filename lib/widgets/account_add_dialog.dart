part of 'account_dialogs.dart';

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
