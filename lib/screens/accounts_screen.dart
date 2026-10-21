import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/category_refactor_engine.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../widgets/app_icon.dart';
import '../widgets/color_picker_widget.dart';
import '../widgets/icon_picker_dialog.dart';

/// Screen for managing financial accounts: creating, renaming, reordering, and deleting.
class AccountsScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String? currentMonthId;

  const AccountsScreen({
    super.key,
    required this.repository,
    this.currentMonthId,
  });

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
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
    if (account.color != null && account.color!.isNotEmpty) {
      return ColorCatalog.fromHex(account.color);
    }
    return const Color(0xFF6366F1);
  }

  Future<void> _showAddAccountDialog() async {
    final nameController = TextEditingController();
    final balanceController = TextEditingController();
    String selectedCurrency = 'EUR';
    String selectedIcon = 'wallet';
    String selectedColor = '#6366F1';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Новий рахунок'),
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
                  decoration: const InputDecoration(
                    labelText: 'Назва рахунку',
                    hintText: 'наприклад: Revolut, Monobank, Готівка...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Іконка та колір рахунку:',
                  style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    InkWell(
                      onTap: () async {
                        final picked = await showIconPickerDialog(
                          context,
                          selectedIconName: selectedIcon,
                          selectedColorHex: selectedColor,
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
                          color: ColorCatalog.fromHex(selectedColor).withOpacity(0.18),
                          shape: BoxShape.circle,
                          border: Border.all(color: ColorCatalog.fromHex(selectedColor), width: 2),
                        ),
                        child: Center(
                          child: AppIcon(
                            iconId: selectedIcon,
                            color: ColorCatalog.fromHex(selectedColor),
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
                              side: const BorderSide(color: Color(0xFF6366F1), width: 0.8),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            ),
                            icon: const Icon(Icons.palette_outlined, size: 14, color: Color(0xFF818CF8)),
                            label: const Text('Обрати іншу іконку', style: TextStyle(fontSize: 12, color: Color(0xFF818CF8))),
                            onPressed: () async {
                              final picked = await showIconPickerDialog(
                                context,
                                selectedIconName: selectedIcon,
                                selectedColorHex: selectedColor,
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
                const SizedBox(height: 14),
                ColorPickerWidget(
                  label: 'Палітра кольору:',
                  selectedHex: selectedColor,
                  onColorSelected: (hex) => setDialogState(() => selectedColor = hex),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Валюта рахунку:',
                  style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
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
                        ? 'Початковий баланс на $_effectiveMonthId (необов\'язково)'
                        : 'Початковий баланс (необов\'язково)',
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
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;

                if (_accounts.any((a) => a.name.toLowerCase() == name.toLowerCase())) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Рахунок з такою назвою вже існує')),
                  );
                  return;
                }

                try {
                  await widget.repository.addAccount(
                    AccountModel(
                      name: name,
                      currency: selectedCurrency,
                      icon: selectedIcon,
                      color: selectedColor,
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
                      const SnackBar(
                        backgroundColor: Color(0xFF10B981),
                        content: Text('Рахунок успішно створено'),
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: Colors.redAccent,
                        content: Text('Помилка створення рахунку: $e'),
                      ),
                    );
                  }
                }
              },
              child: const Text('Створити', style: TextStyle(color: Colors.white)),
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
    String selectedColor = account.color ?? '#6366F1';
    bool updateHistory = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Редагувати рахунок'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Поточний рахунок: ${account.name} (${account.currency})',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Нова назва рахунку',
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Введіть назву';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Іконка та колір рахунку:',
                    style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedIcon,
                            selectedColorHex: selectedColor,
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
                            color: ColorCatalog.fromHex(selectedColor).withOpacity(0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: ColorCatalog.fromHex(selectedColor), width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedIcon,
                              color: ColorCatalog.fromHex(selectedColor),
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
                                side: const BorderSide(color: Color(0xFF6366F1), width: 0.8),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              icon: const Icon(Icons.palette_outlined, size: 14, color: Color(0xFF818CF8)),
                              label: const Text('Обрати іншу іконку', style: TextStyle(fontSize: 12, color: Color(0xFF818CF8))),
                              onPressed: () async {
                                final picked = await showIconPickerDialog(
                                  context,
                                  selectedIconName: selectedIcon,
                                  selectedColorHex: selectedColor,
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
                  const SizedBox(height: 14),
                  ColorPickerWidget(
                    label: 'Палітра кольору:',
                    selectedHex: selectedColor,
                    onColorSelected: (hex) => setDialogState(() => selectedColor = hex),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Валюта рахунку:',
                    style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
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
                          ? 'Початковий баланс на $_effectiveMonthId'
                          : 'Початковий баланс',
                      hintText: '0.00',
                      suffixText: selectedCurrency == 'USD' ? '\$' : '€',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (val) {
                      if (val != null && val.trim().isNotEmpty) {
                        final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
                        if (parsed == null) return 'Введіть коректне число';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  CheckboxListTile(
                    value: updateHistory,
                    onChanged: (val) => setDialogState(() => updateHistory = val ?? true),
                    title: const Text(
                      'Оновити назву рахунку також у всіх записах файлів (.md)',
                      style: TextStyle(fontSize: 13, color: Colors.white),
                    ),
                    subtitle: const Text(
                      'Оновлює баланси, трансфери та транзакції по всій історії.',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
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
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.amber, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Зміни автоматично збережуться в accounts.json та .md файлах.',
                            style: TextStyle(fontSize: 12, color: Colors.amberAccent),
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
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Зберегти зміни', style: TextStyle(color: Colors.white)),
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
        final colorChanged = selectedColor != account.color;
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
            color: selectedColor,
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
          String msg = 'Рахунок успішно збережено';
          if (nameChanged && refactorResult != null && updateHistory) {
            msg = 'Рахунок оновлено: змінено ${refactorResult.totalRecordsUpdated} записів у ${refactorResult.totalFilesUpdated} файлах.';
          } else if (balanceChanged) {
            msg = 'Баланс рахунку оновлено в файлі $_effectiveMonthId.md';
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
              content: Text('Помилка збереження рахунку: $e'),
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
        title: const Text('Видалити рахунок?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ви дійсно бажаєте видалити рахунок «${account.name}» зі списку?',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blueGrey.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Рахунок буде видалено зі списку вибору для нових транзакцій. У старих записах файлів (.md) він залишиться без змін і не буде видалений.',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Скасувати'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Видалити', style: TextStyle(color: Colors.white)),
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
            content: Text('Рахунок «${account.name}» видалено зі списку.'),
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

  Future<void> _moveAccount(int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= _accounts.length) return;
    setState(() {
      final item = _accounts.removeAt(index);
      _accounts.insert(target, item);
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
                          'Баланс: ${_currentMonthBalances[account.name]!.toStringAsFixed(2)} ${account.currency == 'USD' ? '\$' : '€'}',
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
              tooltip: 'Редагувати рахунок',
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(),
              onPressed: () => _showEditAccountDialog(account),
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
              tooltip: 'Видалити рахунок',
              padding: const EdgeInsets.all(6),
              constraints: const BoxConstraints(),
              onPressed: () => _confirmDeleteAccount(account),
            ),
            if (isReorderable) ...[
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up, size: 20, color: Colors.white70),
                tooltip: 'Підняти вище',
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(),
                onPressed: index > 0 ? () => _moveAccount(index, -1) : null,
              ),
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down, size: 20, color: Colors.white70),
                tooltip: 'Опустити нижче',
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(),
                onPressed: index < _accounts.length - 1 ? () => _moveAccount(index, 1) : null,
              ),
              const SizedBox(width: 4),
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.0),
                  child: Icon(Icons.drag_indicator, color: Colors.white38),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSearching = _searchQuery.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Керування рахунками'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Додати рахунок',
            onPressed: _showAddAccountDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'Пошук рахунку чи валюти...',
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
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 14, color: Colors.white54),
                  SizedBox(width: 6),
                  Text(
                    'Тягніть за ручку ⋮⋮ або стрілки для зміни порядку рахунків',
                    style: TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredAccounts.isEmpty
                    ? const Center(
                        child: Text(
                          'Рахунків не знайдено',
                          style: TextStyle(color: Colors.white54),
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
                            itemBuilder: (context, index) {
                              final acc = _accounts[index];
                              return _buildAccountCard(acc, index, isReorderable: true);
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
