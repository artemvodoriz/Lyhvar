part of 'account_dialogs.dart';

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
