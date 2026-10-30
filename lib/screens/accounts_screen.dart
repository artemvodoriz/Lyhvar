import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/category_refactor_engine.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/icon_picker_dialog.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/dialog_editable_icon.dart';
import '../widgets/vfd_display.dart';
import '../widgets/button_dot_grid.dart';
import '../widgets/sentence_capitalization_formatter.dart';
import '../widgets/fading_edges_wrapper.dart';
import '../services/app_haptics.dart';

const List<Map<String, String>> _kMajorCurrencies = [
  {'code': 'EUR', 'symbol': '€', 'label': 'EUR (€)'},
  {'code': 'USD', 'symbol': '\$', 'label': 'USD (\$)'},
  {'code': 'UAH', 'symbol': '₴', 'label': 'UAH (₴)'},
  {'code': 'GBP', 'symbol': '£', 'label': 'GBP (£)'},
  {'code': 'PLN', 'symbol': 'zł', 'label': 'PLN (zł)'},
  {'code': 'CHF', 'symbol': 'Fr', 'label': 'CHF (Fr)'},
  {'code': 'JPY', 'symbol': '¥', 'label': 'JPY (¥)'},
  {'code': 'CAD', 'symbol': 'C\$', 'label': 'CAD (C\$)'},
  {'code': 'AUD', 'symbol': 'A\$', 'label': 'AUD (A\$)'},
  {'code': 'CZK', 'symbol': 'Kč', 'label': 'CZK (Kč)'},
];

String _getCurrencySymbol(String code) {
  for (final c in _kMajorCurrencies) {
    if (c['code'] == code) return c['symbol']!;
  }
  return code;
}

/// Screen for managing financial accounts: creating, renaming, reordering, and deleting.
class AccountsScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String? currentMonthId;
  final bool isEmbedded;

  const AccountsScreen({
    super.key,
    required this.repository,
    this.currentMonthId,
    this.isEmbedded = false,
  });

  @override
  State<AccountsScreen> createState() => AccountsScreenState();
}

class AccountsScreenState extends State<AccountsScreen> {
  late final ScrollController _scrollController;
  List<AccountModel> _accounts = [];
  Map<String, double> _currentMonthBalances = {};
  Map<String, double> _openingBalances = {};
  Map<String, double> _creditPaidAmounts = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _loadAccounts();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadAccounts() async {
    setState(() => _isLoading = true);
    final accs = await widget.repository.loadAccounts();
    String? mId = widget.currentMonthId;
    if (mId == null || mId.isEmpty) {
      final months = await widget.repository.listAvailableMonths();
      if (months.isNotEmpty) mId = months.first;
    }
    _effectiveMonthId = mId;
    Map<String, double> currentBalances = {};
    Map<String, double> openingBalances = {};
    Map<String, double> creditPaid = {};
    if (mId != null && mId.isNotEmpty) {
      final budget = await widget.repository.loadMonth(mId);
      if (budget != null) {
        currentBalances = Map<String, double>.from(budget.closingBalances);
        openingBalances = Map<String, double>.from(budget.openingBalances);
      }
    }
    for (final acc in accs) {
      if (acc.isCredit) {
        creditPaid[acc.name] = await widget.repository.getCreditPaidAmount(acc.name);
      }
    }
    if (mounted) {
      setState(() {
        _accounts = accs;
        _currentMonthBalances = currentBalances;
        _openingBalances = openingBalances;
        _creditPaidAmounts = creditPaid;
        _isLoading = false;
      });
    }
  }

  String? _effectiveMonthId;

  String _getAccountIconId(AccountModel account) {
    if (account.icon != null && account.icon!.isNotEmpty) {
      return account.icon!;
    }
    return IconCatalog.suggestIconForName(account.name);
  }

  Color _getAccountColor(AccountModel account) {
    if (account.isCredit) return const Color(0xFFF59E0B);
    if (account.isPaymentSystem) return const Color(0xFFA78BFA);
    if (account.isCash) return const Color(0xFF10B981);
    return const Color(0xFF38BDF8);
  }

  Future<void> _showAddAccountDialog() async {
    final nameController = TextEditingController();
    final balanceController = TextEditingController();
    final totalCreditController = TextEditingController();
    final monthlyPaymentController = TextEditingController();
    final initialPaidController = TextEditingController();
    bool isCredit = false;
    bool isBusiness = false;
    String selectedSubtype = 'card';
    String selectedCurrency = 'EUR';
    String selectedIcon = 'credit-card';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final accountColor = isCredit
              ? const Color(0xFFF59E0B)
              : (selectedSubtype == 'payment_system'
                  ? const Color(0xFFA78BFA)
                  : (selectedSubtype == 'cash' ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
          final currencies = List<Map<String, String>>.from(_kMajorCurrencies);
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
                  onPressed: () => _showAccountTypesHelpDialog(context),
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
                  // Account Type Selector
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setDialogState(() {
                              isCredit = false;
                              if (selectedSubtype == 'cash') {
                                if (selectedIcon == 'credit-card') selectedIcon = 'wallet';
                              } else {
                                if (selectedIcon == 'wallet') selectedIcon = 'credit-card';
                              }
                            }),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: !isCredit ? accountColor.withOpacity(0.2) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: !isCredit ? Border.all(color: accountColor, width: 1.5) : null,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'standard_account'.tr(),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: !isCredit ? FontWeight.bold : FontWeight.w500,
                                  color: !isCredit ? Colors.white : Colors.white60,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () => setDialogState(() {
                              isCredit = true;
                              if (selectedIcon == 'wallet') selectedIcon = 'credit-card';
                            }),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isCredit ? const Color(0xFFF59E0B).withOpacity(0.2) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: isCredit ? Border.all(color: const Color(0xFFF59E0B), width: 1.5) : null,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'credit_installment'.tr(),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isCredit ? FontWeight.bold : FontWeight.w500,
                                  color: isCredit ? Colors.white : Colors.white60,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  DialogEditableIcon(
                    iconId: selectedIcon,
                    color: accountColor,
                    fallback: Icons.account_balance_wallet,
                    onTap: () async {
                      final picked = await showIconPickerDialog(
                        context,
                        selectedIconName: selectedIcon,
                        previewColor: accountColor,
                        repository: widget.repository,
                      );
                      if (picked != null) {
                        setDialogState(() => selectedIcon = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: const [SentenceCapitalizationFormatter()],
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    onChanged: (text) {
                      if (selectedIcon == 'wallet' || selectedIcon == 'credit-card') {
                        final suggested = IconCatalog.suggestIconForName(text);
                        if (suggested != 'tag') {
                          setDialogState(() => selectedIcon = suggested);
                        }
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'account_name'.tr(),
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
                        borderRadius: const BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: accountColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedCurrency,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                    decoration: InputDecoration(
                      hintText: 'account_currency'.tr(),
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
                        borderRadius: const BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: accountColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    items: currencies.map((c) {
                      return DropdownMenuItem<String>(
                        value: c['code'],
                        child: Text(
                          c['label']!,
                          style: const TextStyle(color: Colors.white),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedCurrency = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  if (!isCredit) ...[
                    DropdownButtonFormField<String>(
                      value: selectedSubtype,
                      dropdownColor: const Color(0xFF1E293B),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                      decoration: InputDecoration(
                        hintText: 'account_subtype'.tr(),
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
                          borderRadius: const BorderRadius.all(Radius.circular(12)),
                          borderSide: BorderSide(color: accountColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      items: [
                        DropdownMenuItem<String>(
                          value: 'card',
                          child: Row(
                            children: [
                              const Icon(Icons.account_balance, size: 18, color: Color(0xFF38BDF8)),
                              const SizedBox(width: 8),
                              Text('account_type_bank'.tr(), style: const TextStyle(color: Colors.white)),
                            ],
                          ),
                        ),
                        DropdownMenuItem<String>(
                          value: 'cash',
                          child: Row(
                            children: [
                              const Icon(Icons.account_balance_wallet, size: 18, color: Color(0xFF10B981)),
                              const SizedBox(width: 8),
                              Text('account_type_cash'.tr(), style: const TextStyle(color: Colors.white)),
                            ],
                          ),
                        ),
                        DropdownMenuItem<String>(
                          value: 'payment_system',
                          child: Row(
                            children: [
                              const Icon(Icons.payments_outlined, size: 18, color: Color(0xFFA78BFA)),
                              const SizedBox(width: 8),
                              Text('account_type_payment_system'.tr(), style: const TextStyle(color: Colors.white)),
                            ],
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedSubtype = val;
                            if (val == 'cash' && (selectedIcon == 'credit-card' || selectedIcon == 'payments')) {
                              selectedIcon = 'wallet';
                            } else if (val == 'card' && (selectedIcon == 'wallet' || selectedIcon == 'payments')) {
                              selectedIcon = 'credit-card';
                            } else if (val == 'payment_system' && (selectedIcon == 'wallet' || selectedIcon == 'credit-card')) {
                              selectedIcon = 'payments';
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: balanceController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'initial_balance'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        suffixText: _getCurrencySymbol(selectedCurrency),
                        suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      value: isBusiness,
                      activeColor: const Color(0xFF38BDF8),
                      checkColor: Colors.black,
                      contentPadding: EdgeInsets.zero,
                      title: const Row(
                        children: [
                          Icon(Icons.work_outline, size: 18, color: Color(0xFF38BDF8)),
                          SizedBox(width: 8),
                          Text('Бізнес-рахунок', style: TextStyle(color: Colors.white, fontSize: 14)),
                        ],
                      ),
                      subtitle: const Text('Використовується для доходів та витрат бізнесу', style: TextStyle(color: Colors.white38, fontSize: 11)),
                      onChanged: (val) => setDialogState(() => isBusiness = val ?? false),
                    ),
                  ] else ...[
                    TextField(
                      controller: totalCreditController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'total_credit_amount'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        suffixText: _getCurrencySymbol(selectedCurrency),
                        suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: monthlyPaymentController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'monthly_payment_hint'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        suffixText: _getCurrencySymbol(selectedCurrency),
                        suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: initialPaidController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'initial_paid_amount'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        suffixText: _getCurrencySymbol(selectedCurrency),
                        suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ],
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

                  if (_accounts.any((a) => a.name.toLowerCase() == name.toLowerCase())) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('account_exists'.tr())),
                    );
                    return;
                  }

                  try {
                    final totalCredit = double.tryParse(totalCreditController.text.trim().replaceAll(',', '.'));
                    final monthlyPay = double.tryParse(monthlyPaymentController.text.trim().replaceAll(',', '.'));
                    final initialPaid = double.tryParse(initialPaidController.text.trim().replaceAll(',', '.'));

                    final isPaymentSystem = !isCredit && selectedSubtype == 'payment_system';
                    final isCash = !isCredit && selectedSubtype == 'cash';
                    final chosenColor = isCredit
                        ? '#F59E0B'
                        : (isPaymentSystem
                            ? '#A78BFA'
                            : (isCash ? '#10B981' : '#38BDF8'));

                    await widget.repository.addAccount(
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
                        initialPaidAmount: isCredit ? initialPaid : null,
                        isArchived: false,
                      ),
                    );
                    if (!isCredit) {
                      final initialBal = double.tryParse(balanceController.text.trim().replaceAll(',', '.'));
                      if (_effectiveMonthId != null && initialBal != null) {
                        await widget.repository.updateAccountOpeningBalance(
                          monthId: _effectiveMonthId!,
                          accountName: name,
                          openingBalance: initialBal,
                        );
                      }
                    }
                    await _loadAccounts();
                    if (mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF10B981),
                          content: Text('account_created'.tr()),
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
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

  Future<void> _showEditAccountDialog(AccountModel account) async {
    final nameController = TextEditingController(text: account.name);
    final currentBalance = _currentMonthBalances[account.name];
    final balanceController = TextEditingController(
      text: currentBalance != null ? currentBalance.toStringAsFixed(2) : '',
    );
    final totalCreditController = TextEditingController(
      text: account.totalCreditAmount != null ? account.totalCreditAmount!.toStringAsFixed(2) : '',
    );
    final monthlyPaymentController = TextEditingController(
      text: account.monthlyPayment != null ? account.monthlyPayment!.toStringAsFixed(2) : '',
    );
    final initialPaidController = TextEditingController(
      text: account.initialPaidAmount != null ? account.initialPaidAmount!.toStringAsFixed(2) : '',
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
          final currencies = List<Map<String, String>>.from(_kMajorCurrencies);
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
                  onPressed: () => _showAccountTypesHelpDialog(context),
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
                    // Account Type Selector
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setDialogState(() {
                                isCredit = false;
                                if (selectedSubtype == 'cash') {
                                  if (selectedIcon == 'credit-card') selectedIcon = 'wallet';
                                } else {
                                  if (selectedIcon == 'wallet') selectedIcon = 'credit-card';
                                }
                              }),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: !isCredit ? accountColor.withOpacity(0.2) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: !isCredit ? Border.all(color: accountColor, width: 1.5) : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'standard_account'.tr(),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: !isCredit ? FontWeight.bold : FontWeight.w500,
                                    color: !isCredit ? Colors.white : Colors.white60,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => setDialogState(() {
                                isCredit = true;
                                if (selectedIcon == 'wallet') selectedIcon = 'credit-card';
                              }),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: isCredit ? const Color(0xFFF59E0B).withOpacity(0.2) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: isCredit ? Border.all(color: const Color(0xFFF59E0B), width: 1.5) : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'credit_installment'.tr(),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isCredit ? FontWeight.bold : FontWeight.w500,
                                    color: isCredit ? Colors.white : Colors.white60,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    DialogEditableIcon(
                      iconId: selectedIcon,
                      color: accountColor,
                      fallback: Icons.account_balance_wallet,
                      onTap: () async {
                        final picked = await showIconPickerDialog(
                          context,
                          selectedIconName: selectedIcon,
                          previewColor: accountColor,
                          repository: widget.repository,
                        );
                        if (picked != null) {
                          setDialogState(() => selectedIcon = picked);
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: const [SentenceCapitalizationFormatter()],
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'account_name'.tr(),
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
                          borderRadius: const BorderRadius.all(Radius.circular(12)),
                          borderSide: BorderSide(color: accountColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedCurrency,
                      dropdownColor: const Color(0xFF1E293B),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                      decoration: InputDecoration(
                        hintText: 'account_currency'.tr(),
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
                          borderRadius: const BorderRadius.all(Radius.circular(12)),
                          borderSide: BorderSide(color: accountColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      items: currencies.map((c) {
                        return DropdownMenuItem<String>(
                          value: c['code'],
                          child: Text(
                            c['label']!,
                            style: const TextStyle(color: Colors.white),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedCurrency = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    if (!isCredit) ...[
                      DropdownButtonFormField<String>(
                        value: selectedSubtype,
                        dropdownColor: const Color(0xFF1E293B),
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                        decoration: InputDecoration(
                          hintText: 'account_subtype'.tr(),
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
                            borderRadius: const BorderRadius.all(Radius.circular(12)),
                            borderSide: BorderSide(color: accountColor, width: 1.5),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        items: [
                          DropdownMenuItem<String>(
                            value: 'card',
                            child: Row(
                              children: [
                                const Icon(Icons.account_balance, size: 18, color: Color(0xFF38BDF8)),
                                const SizedBox(width: 8),
                                Text('account_type_bank'.tr(), style: const TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                          DropdownMenuItem<String>(
                            value: 'cash',
                            child: Row(
                              children: [
                                const Icon(Icons.account_balance_wallet, size: 18, color: Color(0xFF10B981)),
                                const SizedBox(width: 8),
                                Text('account_type_cash'.tr(), style: const TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                          DropdownMenuItem<String>(
                            value: 'payment_system',
                            child: Row(
                              children: [
                                const Icon(Icons.payments_outlined, size: 18, color: Color(0xFFA78BFA)),
                                const SizedBox(width: 8),
                                Text('account_type_payment_system'.tr(), style: const TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedSubtype = val;
                              if (val == 'cash' && (selectedIcon == 'credit-card' || selectedIcon == 'payments')) {
                                selectedIcon = 'wallet';
                              } else if (val == 'card' && (selectedIcon == 'wallet' || selectedIcon == 'payments')) {
                                selectedIcon = 'credit-card';
                              } else if (val == 'payment_system' && (selectedIcon == 'wallet' || selectedIcon == 'credit-card')) {
                                selectedIcon = 'payments';
                              }
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: balanceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'balance'.tr(),
                          hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                          suffixText: _getCurrencySymbol(selectedCurrency),
                          suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        validator: (val) {
                          if (val != null && val.trim().isNotEmpty) {
                            final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
                            if (parsed == null) return 'enter_valid_number'.tr();
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      CheckboxListTile(
                        value: isBusiness,
                        activeColor: const Color(0xFF38BDF8),
                        checkColor: Colors.black,
                        contentPadding: EdgeInsets.zero,
                        title: const Row(
                          children: [
                            Icon(Icons.work_outline, size: 18, color: Color(0xFF38BDF8)),
                            SizedBox(width: 8),
                            Text('Бізнес-рахунок', style: TextStyle(color: Colors.white, fontSize: 14)),
                          ],
                        ),
                        subtitle: const Text('Використовується для доходів та витрат бізнесу', style: TextStyle(color: Colors.white38, fontSize: 11)),
                        onChanged: (val) => setDialogState(() => isBusiness = val ?? false),
                      ),
                    ] else ...[
                      TextFormField(
                        controller: totalCreditController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'total_credit_amount'.tr(),
                          hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                          suffixText: _getCurrencySymbol(selectedCurrency),
                          suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        validator: (val) {
                          if (val != null && val.trim().isNotEmpty) {
                            final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
                            if (parsed == null) return 'enter_valid_number'.tr();
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: monthlyPaymentController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'monthly_payment_hint'.tr(),
                          hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                          suffixText: _getCurrencySymbol(selectedCurrency),
                          suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: initialPaidController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'initial_paid_amount'.tr(),
                          hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                          suffixText: _getCurrencySymbol(selectedCurrency),
                          suffixStyle: const TextStyle(color: Colors.white54, fontSize: 14),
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        value: isArchived,
                        onChanged: (val) => setDialogState(() => isArchived = val ?? false),
                        title: Text(
                          'archive_credit_account'.tr(),
                          style: const TextStyle(fontSize: 13, color: Colors.white),
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: accountColor,
                      ),
                    ],
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: updateHistory,
                      onChanged: (val) => setDialogState(() => updateHistory = val ?? true),
                      title: Text(
                        'update_account_name_in_history'.tr(),
                        style: const TextStyle(fontSize: 13, color: Colors.white),
                      ),
                      subtitle: Text(
                        'update_account_history_desc'.tr(),
                        style: const TextStyle(fontSize: 11, color: Colors.white54),
                      ),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: accountColor,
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

    if (confirmed == true && mounted) {
      final newName = nameController.text.trim();
      final parsedBalance = balanceController.text.trim().isNotEmpty
          ? double.tryParse(balanceController.text.trim().replaceAll(',', '.'))
          : null;

      setState(() => _isLoading = true);
      try {
        final nameChanged = newName != account.name;
        final balanceChanged = parsedBalance != null &&
            (currentBalance == null || (parsedBalance - currentBalance).abs() > 0.001);

        RefactoringResult? refactorResult;

        // 1. Rename if needed
        if (nameChanged) {
          refactorResult = await widget.repository.refactorAccount(
            oldAccount: account.name,
            newAccount: newName,
            updateHistory: updateHistory,
          );
        }

        // 2. Update currency, icon, color in accounts.json
        final currentAccounts = await widget.repository.loadAccounts();
        final targetName = nameChanged ? newName : account.name;
        final idx = currentAccounts.indexWhere((a) => a.name == targetName);
        if (idx != -1) {
          final totalCredit = double.tryParse(totalCreditController.text.trim().replaceAll(',', '.'));
          final monthlyPay = double.tryParse(monthlyPaymentController.text.trim().replaceAll(',', '.'));
          final initialPaid = double.tryParse(initialPaidController.text.trim().replaceAll(',', '.'));

          final isPaymentSystem = !isCredit && selectedSubtype == 'payment_system';
          final isCash = !isCredit && selectedSubtype == 'cash';
          final targetColor = isCredit
              ? '#F59E0B'
              : (isPaymentSystem
                  ? '#A78BFA'
                  : (isCash ? '#10B981' : '#38BDF8'));

          currentAccounts[idx] = currentAccounts[idx].copyWith(
            currency: selectedCurrency,
            icon: selectedIcon,
            color: targetColor,
            isCredit: isCredit,
            isCash: isCash,
            isPaymentSystem: isPaymentSystem,
            isBusiness: isBusiness,
            totalCreditAmount: isCredit ? totalCredit : null,
            monthlyPayment: isCredit ? monthlyPay : null,
            initialPaidAmount: isCredit ? initialPaid : null,
            isArchived: isArchived,
          );
          await widget.repository.saveAccounts(currentAccounts);
        }

        // 3. Update opening balance in the month's markdown file to match new current balance
        if (!isCredit && _effectiveMonthId != null && parsedBalance != null && balanceChanged) {
          final oldOpening = _openingBalances[account.name] ?? 0.0;
          final diff = parsedBalance - (currentBalance ?? 0.0);
          final newOpening = oldOpening + diff;
          await widget.repository.updateAccountOpeningBalance(
            monthId: _effectiveMonthId!,
            accountName: targetName,
            openingBalance: newOpening,
          );
        }

        await _loadAccounts();

        if (mounted) {
          String msg = 'account_saved'.tr();
          if (nameChanged && refactorResult != null && updateHistory) {
            msg = 'account_updated_records'.tr(params: {
              'records': '${refactorResult.totalRecordsUpdated}',
              'files': '${refactorResult.totalFilesUpdated}',
            });
          } else if (balanceChanged) {
            msg = 'account_balance_updated'.tr(params: {'file': _effectiveMonthId ?? ''});
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF10B981),
              content: Text(msg),
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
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

  void _showAccountTypesHelpDialog(BuildContext context) {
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
                color: const Color(0xFF38BDF8).withOpacity(0.15),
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
                          color: Colors.white.withOpacity(0.55),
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
                        color: item.badgeColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: item.badgeColor.withOpacity(0.5)),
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
                        color: Colors.white.withOpacity(0.92),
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
              color: accentColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: accentColor.withOpacity(0.2)),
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
                      color: Colors.white.withOpacity(0.9),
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

  Future<void> _confirmArchiveAccount(AccountModel account) async {
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'archive_account_confirm'.tr(),
      confirmLabel: 'archive_account'.tr(),
      confirmColor: const Color(0xFFF59E0B),
    );

    if (confirmed == true && mounted) {
      final updatedAccounts = _accounts.map((a) {
        if (a.name == account.name) {
          return a.copyWith(isArchived: true);
        }
        return a;
      }).toList();

      await widget.repository.saveAccounts(updatedAccounts);
      await _loadAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFF59E0B),
            content: Text('account_archived'.tr(params: {'name': account.name})),
          ),
        );
      }
    }
  }

  Future<void> _confirmUnarchiveAccount(AccountModel account, [StateSetter? dialogSetState]) async {
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'unarchive_account_confirm'.tr(),
      confirmLabel: 'unarchive_account'.tr(),
      confirmColor: const Color(0xFF38BDF8),
    );

    if (confirmed == true && mounted) {
      final updatedAccounts = _accounts.map((a) {
        if (a.name == account.name) {
          return a.copyWith(isArchived: false);
        }
        return a;
      }).toList();

      await widget.repository.saveAccounts(updatedAccounts);
      await _loadAccounts();
      if (dialogSetState != null) {
        dialogSetState(() {});
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF38BDF8),
            content: Text('account_unarchived'.tr(params: {'name': account.name})),
          ),
        );
      }
    }
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final active = _accounts.where((a) => !a.isArchived).toList();
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    final item = active.removeAt(oldIndex);
    active.insert(newIndex, item);

    final archived = _accounts.where((a) => a.isArchived).toList();
    final newAll = <AccountModel>[...active, ...archived];
    setState(() {
      _accounts = newAll;
    });
    await widget.repository.saveAccounts(newAll);
  }

  Widget _proxyDecorator(Widget child, int index, Animation<double> animation) {
    return Material(
      color: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      child: child,
    );
  }

  Widget _buildAccountCard(
    AccountModel account,
    int index, {
    bool isReorderable = true,
    bool isArchivedView = false,
    StateSetter? setDialogState,
  }) {
    final accColor = _getAccountColor(account);
    final accIconId = _getAccountIconId(account);
    final isCredit = account.isCredit;
    final isArchived = account.isArchived;

    final paidFromMonths = _creditPaidAmounts[account.name] ?? 0.0;
    final totalPaid = (account.initialPaidAmount ?? 0.0) + paidFromMonths;
    final remaining = isCredit
        ? ((account.totalCreditAmount ?? 0.0) - totalPaid).clamp(0.0, double.infinity)
        : 0.0;

    return Card(
      key: ValueKey(account.name),
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accColor.withOpacity(0.35), width: 1),
      ),
      color: isArchivedView ? const Color(0xFF0F172A) : const Color(0xFF1E293B),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: accColor.withOpacity(0.18),
              radius: 19,
              child: AppIcon(
                iconId: accIconId,
                size: 20,
                color: accColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          account.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: account.currency == 'USD'
                              ? const Color(0xFF047857).withOpacity(0.3)
                              : const Color(0xFF4338CA).withOpacity(0.3),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: account.currency == 'USD'
                                ? const Color(0xFF10B981).withOpacity(0.4)
                                : const Color(0xFF818CF8).withOpacity(0.4),
                          ),
                        ),
                        child: Text(
                          '${account.currency} (${_getCurrencySymbol(account.currency)})',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: account.currency == 'USD'
                                ? const Color(0xFF34D399)
                                : const Color(0xFFA5B4FC),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (isCredit)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
                          ),
                          child: Text(
                            'credit_badge'.tr(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFF59E0B),
                            ),
                          ),
                        ),
                      if (account.isCard)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF38BDF8).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.5)),
                          ),
                          child: Text(
                            'account_type_bank'.tr(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF38BDF8),
                            ),
                          ),
                        ),
                      if (account.isCash)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF10B981).withOpacity(0.5)),
                          ),
                          child: Text(
                            'account_type_cash'.tr(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ),
                      if (account.isPaymentSystem)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFA78BFA).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFA78BFA).withOpacity(0.5)),
                          ),
                          child: Text(
                            'account_type_payment_system'.tr(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFA78BFA),
                            ),
                          ),
                        ),
                      if (account.isBusiness)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF38BDF8).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.5)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.work_outline, size: 10, color: Color(0xFF38BDF8)),
                              SizedBox(width: 3),
                              Text(
                                'Бізнес',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF38BDF8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (isArchived)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Text(
                            'archived_badge'.tr(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      if (isCredit)
                        Text(
                          '${'remaining_short'.tr()}: ${remaining.toStringAsFixed(2)} ${_getCurrencySymbol(account.currency)}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFFF59E0B), fontWeight: FontWeight.w600),
                        )
                      else if (_currentMonthBalances.containsKey(account.name))
                        Text(
                          '${'balance'.tr()}: ${_currentMonthBalances[account.name]!.toStringAsFixed(2)} ${_getCurrencySymbol(account.currency)}',
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20, color: Color(0xFF818CF8)),
              tooltip: 'edit_account'.tr(),
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(),
              onPressed: () async {
                await _showEditAccountDialog(account);
                if (setDialogState != null) {
                  setDialogState(() {});
                }
              },
            ),
            const SizedBox(width: 4),
            if (isArchivedView)
              IconButton(
                icon: const Icon(Icons.unarchive_outlined, size: 20, color: Color(0xFF38BDF8)),
                tooltip: 'unarchive_account'.tr(),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onPressed: () => _confirmUnarchiveAccount(account, setDialogState),
              )
            else
              IconButton(
                icon: const Icon(Icons.archive_outlined, size: 20, color: Color(0xFFF59E0B)),
                tooltip: 'archive_account'.tr(),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onPressed: () => _confirmArchiveAccount(account),
              ),
            if (isReorderable) ...[
              const SizedBox(width: 4),
              ReorderableDragStartListener(
                index: index,
                child: const MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
                    child: Icon(Icons.drag_indicator, color: Colors.white38, size: 22),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void showAddAccountDialog() => _showAddAccountDialog();

  Future<void> showArchivedAccountsDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final archivedList = _accounts.where((a) => a.isArchived).toList();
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
                          return _buildAccountCard(
                            acc,
                            index,
                            isReorderable: false,
                            isArchivedView: true,
                            setDialogState: setDialogState,
                          );
                        },
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final activeAccounts = _accounts.where((a) => !a.isArchived).toList();

    if (activeAccounts.isEmpty) {
      return Center(
        child: Text(
          'no_accounts_found'.tr(),
          style: const TextStyle(color: Colors.white54),
        ),
      );
    }

    return FadingEdgesWrapper(
      scrollController: _scrollController,
      minHeight: 20.0,
      maxHeight: 64.0,
      child: ReorderableListView.builder(
        scrollController: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        itemCount: activeAccounts.length,
        onReorder: _onReorder,
        buildDefaultDragHandles: false,
        proxyDecorator: _proxyDecorator,
        itemBuilder: (context, index) {
          final acc = activeAccounts[index];
          return _buildAccountCard(acc, index, isReorderable: true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        if (widget.isEmbedded) {
          return Material(
            color: const Color(0xFF171A24),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: -2.0,
                  left: 0,
                  right: 0,
                  bottom: -2.0,
                  child: _buildBody(),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF171A24),
          appBar: AppBar(
            title: Text('accounts_management'.tr()),
            centerTitle: true,
            backgroundColor: const Color(0xFF171A24),
            scrolledUnderElevation: 0,
            actions: [
              IconButton(
                icon: const Icon(Icons.inventory_2_outlined),
                tooltip: 'archived_accounts'.tr(),
                onPressed: showArchivedAccountsDialog,
              ),
            ],
          ),
          body: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: -2.0,
                left: 0,
                right: 0,
                bottom: -2.0,
                child: _buildBody(),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            color: const Color(0xFF171A24),
            child: SafeArea(
              top: false,
              child: Container(
                height: 76,
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                child: SizedBox(
                width: double.infinity,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF38BDF8).withOpacity(0.22),
                        blurRadius: 18,
                        spreadRadius: 0.8,
                      ),
                      const BoxShadow(
                        color: Colors.black54,
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF090D16),
                      foregroundColor: const Color(0xFF38BDF8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                        side: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                      ),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: () {
                      AppHaptics.buttonClick();
                      _showAddAccountDialog();
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const ButtonDotGrid(
                          color: Color(0xFF38BDF8),
                          maxAlpha: 0.28,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_circle_outline,
                              size: 22,
                              color: const Color(0xFF38BDF8),
                              shadows: VfdDisplay.createButtonGlow(const Color(0xFF38BDF8), 22.0),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'add_account'.tr(),
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                                color: const Color(0xFF38BDF8),
                                shadows: VfdDisplay.createButtonGlow(const Color(0xFF38BDF8), 17.5),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    );
  }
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
