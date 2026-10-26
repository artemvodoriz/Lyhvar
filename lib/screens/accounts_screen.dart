import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/category_refactor_engine.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/color_picker_widget.dart';
import '../widgets/icon_picker_dialog.dart';
import '../widgets/metal_background.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/dialog_editable_icon.dart';
import '../widgets/vfd_display.dart';
import '../widgets/button_dot_grid.dart';
import '../widgets/sentence_capitalization_formatter.dart';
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
  List<AccountModel> _accounts = [];
  Map<String, double> _currentMonthBalances = {};
  Map<String, double> _openingBalances = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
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
    if (mId != null && mId.isNotEmpty) {
      final budget = await widget.repository.loadMonth(mId);
      if (budget != null) {
        currentBalances = Map<String, double>.from(budget.closingBalances);
        openingBalances = Map<String, double>.from(budget.openingBalances);
      }
    }
    if (mounted) {
      setState(() {
        _accounts = accs;
        _currentMonthBalances = currentBalances;
        _openingBalances = openingBalances;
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
    return ColorCatalog.accountColor;
  }

  Future<void> _showAddAccountDialog() async {
    final nameController = TextEditingController();
    final balanceController = TextEditingController();
    String selectedCurrency = 'EUR';
    String selectedIcon = 'wallet';
    const accountColor = ColorCatalog.accountColor;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currencies = List<Map<String, String>>.from(_kMajorCurrencies);
          if (!currencies.any((c) => c['code'] == selectedCurrency)) {
            currencies.add({'code': selectedCurrency, 'symbol': selectedCurrency, 'label': selectedCurrency});
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            actionsAlignment: MainAxisAlignment.center,
            title: Center(
              child: Text(
                'new_account'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                      if (selectedIcon == 'wallet') {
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
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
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
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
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
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide: BorderSide(color: accountColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ],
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
                    await widget.repository.addAccount(
                      AccountModel(
                        name: name,
                        currency: selectedCurrency,
                        icon: selectedIcon,
                        color: ColorCatalog.accountHex,
                      ),
                    );
                    final initialBal = double.tryParse(balanceController.text.trim().replaceAll(',', '.'));
                    if (_effectiveMonthId != null && initialBal != null) {
                      await widget.repository.updateAccountOpeningBalance(
                        monthId: _effectiveMonthId!,
                        accountName: name,
                        openingBalance: initialBal,
                      );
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
    final formKey = GlobalKey<FormState>();
    String selectedCurrency = account.currency;
    String selectedIcon = account.icon ?? IconCatalog.suggestIconForName(account.name);
    const accountColor = ColorCatalog.accountColor;
    bool updateHistory = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currencies = List<Map<String, String>>.from(_kMajorCurrencies);
          if (!currencies.any((c) => c['code'] == selectedCurrency)) {
            currencies.add({'code': selectedCurrency, 'symbol': selectedCurrency, 'label': selectedCurrency});
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            actionsAlignment: MainAxisAlignment.center,
            title: Center(
              child: Text(
                'edit_account'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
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
                        focusedBorder: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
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
                        focusedBorder: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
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
                        focusedBorder: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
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
        final currencyChanged = selectedCurrency != account.currency;
        final iconChanged = selectedIcon != account.icon;
        final colorChanged = account.color != ColorCatalog.accountHex;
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
          currentAccounts[idx] = currentAccounts[idx].copyWith(
            currency: selectedCurrency,
            icon: selectedIcon,
            color: ColorCatalog.accountHex,
          );
          await widget.repository.saveAccounts(currentAccounts);
        }

        // 3. Update opening balance in the month's markdown file to match new current balance
        if (_effectiveMonthId != null && parsedBalance != null && balanceChanged) {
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

  Future<void> _confirmDeleteAccount(AccountModel account) async {
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_account_confirm'.tr(),
    );

    if (confirmed == true && mounted) {
      await widget.repository.deleteAccount(account.name);
      await _loadAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text('account_deleted'.tr(params: {'name': account.name})),
          ),
        );
      }
    }
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final item = _accounts.removeAt(oldIndex);
      _accounts.insert(newIndex, item);
    });
    await widget.repository.saveAccounts(_accounts);
  }

  Widget _proxyDecorator(Widget child, int index, Animation<double> animation) {
    return Material(
      color: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      child: child,
    );
  }

  Widget _buildAccountCard(AccountModel account, int index, {bool isReorderable = true}) {
    final accColor = _getAccountColor(account);
    final accIconId = _getAccountIconId(account);

    return Card(
      key: ValueKey(account.name),
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accColor.withOpacity(0.35), width: 1),
      ),
      color: const Color(0xFF1E293B),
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
                  Text(
                    account.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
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
                      if (_currentMonthBalances.containsKey(account.name)) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${'balance'.tr()}: ${_currentMonthBalances[account.name]!.toStringAsFixed(2)} ${_getCurrencySymbol(account.currency)}',
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                      ],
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
              onPressed: () => _showEditAccountDialog(account),
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
              tooltip: 'delete_account'.tr(),
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(),
              onPressed: () => _confirmDeleteAccount(account),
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

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_accounts.isEmpty) {
      return Center(
        child: Text(
          'no_accounts_found'.tr(),
          style: const TextStyle(color: Colors.white54),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _accounts.length,
      onReorder: _onReorder,
      buildDefaultDragHandles: false,
      proxyDecorator: _proxyDecorator,
      itemBuilder: (context, index) {
        final acc = _accounts[index];
        return _buildAccountCard(acc, index, isReorderable: true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        if (widget.isEmbedded) {
          return Material(
            color: Colors.transparent,
            child: _buildBody(),
          );
        }

        return MetalBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text('accounts_management'.tr()),
              centerTitle: true,
            ),
            body: _buildBody(),
          bottomNavigationBar: SafeArea(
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
