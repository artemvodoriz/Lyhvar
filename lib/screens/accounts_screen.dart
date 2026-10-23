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
  String? _effectiveMonthId;
  String _searchQuery = '';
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
    Map<String, double> balances = {};
    if (mId != null && mId.isNotEmpty) {
      final budget = await widget.repository.loadMonth(mId);
      if (budget != null) {
        balances = Map<String, double>.from(budget.openingBalances);
      }
    }
    if (mounted) {
      setState(() {
        _accounts = accs;
        _currentMonthBalances = balances;
        _isLoading = false;
      });
    }
  }

  List<AccountModel> get _filteredAccounts {
    if (_searchQuery.trim().isEmpty) return _accounts;
    final q = _searchQuery.toLowerCase();
    return _accounts.where((a) {
      return a.name.toLowerCase().contains(q) || a.currency.toLowerCase().contains(q);
    }).toList();
  }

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
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Center(child: Text('new_account'.tr())),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  onChanged: (text) {
                    // Automatically suggest an icon if user hasn't changed it
                    if (selectedIcon == 'wallet') {
                      final suggested = IconCatalog.suggestIconForName(text);
                      if (suggested != 'tag') {
                        setDialogState(() => selectedIcon = suggested);
                      }
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'account_name'.tr(),
                    hintText: 'account_hint'.tr(),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'account_icon'.tr(),
                  style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    InkWell(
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
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: accountColor.withOpacity(0.18),
                          shape: BoxShape.circle,
                          border: Border.all(color: accountColor, width: 2),
                        ),
                        child: Center(
                          child: AppIcon(
                            iconId: selectedIcon,
                            color: accountColor,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            IconCatalog.find(selectedIcon)?.name ?? selectedIcon,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const SizedBox(height: 2),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              side: BorderSide(color: accountColor.withOpacity(0.6), width: 0.8),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            ),
                            icon: const Icon(Icons.apps_outlined, size: 14, color: accountColor),
                            label: Text('choose_other_icon'.tr(), style: const TextStyle(fontSize: 12, color: accountColor)),
                            onPressed: () async {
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
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'account_currency'.tr(),
                  style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('EUR (€)'),
                      selected: selectedCurrency == 'EUR',
                      selectedColor: const Color(0xFF6366F1),
                      onSelected: (val) {
                        if (val) setDialogState(() => selectedCurrency = 'EUR');
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('USD (\$)'),
                      selected: selectedCurrency == 'USD',
                      selectedColor: const Color(0xFF6366F1),
                      onSelected: (val) {
                        if (val) setDialogState(() => selectedCurrency = 'USD');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: balanceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: InputDecoration(
                    labelText: _effectiveMonthId != null
                        ? '${'initial_balance_on'.tr(params: {'month': _effectiveMonthId!})} (${'optional'.tr()})'
                        : 'initial_balance_optional'.tr(),
                    hintText: '0.00',
                    suffixText: selectedCurrency == 'USD' ? '\$' : '€',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel'.tr()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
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
              child: Text('create'.tr(), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditAccountDialog(AccountModel account) async {
    final nameController = TextEditingController(text: account.name);
    final initialBalance = _currentMonthBalances[account.name];
    final balanceController = TextEditingController(
      text: initialBalance != null ? initialBalance.toStringAsFixed(2) : '',
    );
    final formKey = GlobalKey<FormState>();
    String selectedCurrency = account.currency;
    String selectedIcon = account.icon ?? IconCatalog.suggestIconForName(account.name);
    const accountColor = ColorCatalog.accountColor;
    bool updateHistory = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Center(child: Text('edit_account'.tr())),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${'current_account_label'.tr()}: ${account.name} (${account.currency})',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameController,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'new_account_name'.tr(),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'account_icon'.tr(),
                    style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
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
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: accountColor.withOpacity(0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: accountColor, width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedIcon,
                              color: accountColor,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              IconCatalog.find(selectedIcon)?.name ?? selectedIcon,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                side: BorderSide(color: accountColor.withOpacity(0.6), width: 0.8),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              icon: const Icon(Icons.apps_outlined, size: 14, color: accountColor),
                              label: Text('choose_other_icon'.tr(), style: const TextStyle(fontSize: 12, color: accountColor)),
                              onPressed: () async {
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
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'account_currency'.tr(),
                    style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('EUR (€)'),
                        selected: selectedCurrency == 'EUR',
                        selectedColor: const Color(0xFF6366F1),
                        onSelected: (val) {
                          if (val) setDialogState(() => selectedCurrency = 'EUR');
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('USD (\$)'),
                        selected: selectedCurrency == 'USD',
                        selectedColor: const Color(0xFF6366F1),
                        onSelected: (val) {
                          if (val) setDialogState(() => selectedCurrency = 'USD');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: balanceController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: InputDecoration(
                      labelText: _effectiveMonthId != null
                          ? 'initial_balance_on'.tr(params: {'month': _effectiveMonthId!})
                          : 'initial_balance'.tr(),
                      hintText: '0.00',
                      suffixText: selectedCurrency == 'USD' ? '\$' : '€',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (val) {
                      if (val != null && val.trim().isNotEmpty) {
                        final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
                        if (parsed == null) return 'enter_valid_number'.tr();
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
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
                    activeColor: const Color(0xFF6366F1),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.amber, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'auto_saved_hint'.tr(),
                            style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.tr()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text('save_changes'.tr(), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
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
            parsedBalance != (_currentMonthBalances[account.name] ?? 0.0);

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

        // 3. Update opening balance in the month's markdown file
        if (_effectiveMonthId != null && parsedBalance != null) {
          await widget.repository.updateAccountOpeningBalance(
            monthId: _effectiveMonthId!,
            accountName: targetName,
            openingBalance: parsedBalance,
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Center(child: Text('delete_account_confirm'.tr())),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'delete_account_question'.tr(params: {'name': account.name}),
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blueGrey.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'delete_account_desc'.tr(),
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.tr()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('delete'.tr(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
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

  Widget _buildAccountCard(AccountModel account, int index, {required bool isReorderable}) {
    final accColor = _getAccountColor(account);
    final accIconId = _getAccountIconId(account);

    return Card(
      key: ValueKey(account.name),
      margin: const EdgeInsets.only(bottom: 8),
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
                          account.currency == 'USD' ? 'USD (\$)' : 'EUR (€)',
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
                          '${'balance'.tr()}: ${_currentMonthBalances[account.name]!.toStringAsFixed(2)} ${account.currency == 'USD' ? '\$' : '€'}',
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

  Widget _buildBody(bool isSearching) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: 'search_account'.tr(),
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: const Color(0xFF1E293B),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ),
        if (!isSearching && _accounts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 14, color: Colors.white54),
                const SizedBox(width: 6),
                Text(
                  'drag_reorder_accounts'.tr(),
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredAccounts.isEmpty
                  ? Center(
                      child: Text(
                        'no_accounts_found'.tr(),
                        style: const TextStyle(color: Colors.white54),
                      ),
                    )
                  : isSearching
                      ? ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: _filteredAccounts.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final acc = _filteredAccounts[index];
                            return _buildAccountCard(acc, index, isReorderable: false);
                          },
                        )
                      : ReorderableListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: _accounts.length,
                          onReorder: _onReorder,
                          buildDefaultDragHandles: false,
                          itemBuilder: (context, index) {
                            final acc = _accounts[index];
                            return _buildAccountCard(acc, index, isReorderable: true);
                          },
                        ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        final isSearching = _searchQuery.trim().isNotEmpty;

        if (widget.isEmbedded) {
          return Material(
            color: Colors.transparent,
            child: _buildBody(isSearching),
          );
        }

        return MetalBackground(
          child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text('accounts_management'.tr()),
            centerTitle: true,
          ),
          body: _buildBody(isSearching),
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
                        color: const Color(0xFFF97316).withOpacity(0.35),
                        blurRadius: 10,
                        spreadRadius: 0.5,
                      ),
                      const BoxShadow(
                        color: Colors.black45,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF090D16),
                      foregroundColor: const Color(0xFFF97316),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                        side: const BorderSide(color: Color(0xFFF97316), width: 1.5),
                      ),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: _showAddAccountDialog,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_circle_outline,
                          size: 22,
                          color: const Color(0xFFF97316),
                          shadows: [
                            Shadow(color: const Color(0xFFF97316).withOpacity(0.85), blurRadius: 4.0),
                            Shadow(color: const Color(0xFFF97316).withOpacity(0.35), blurRadius: 10.0),
                          ],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'add_account'.tr(),
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.3,
                            color: const Color(0xFFF97316),
                            shadows: [
                              Shadow(color: const Color(0xFFF97316).withOpacity(0.70), blurRadius: 4.0),
                              Shadow(color: const Color(0xFFF97316).withOpacity(0.25), blurRadius: 8.0),
                            ],
                          ),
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
