import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/transfer_item.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../widgets/app_icon.dart';
import '../widgets/numpad_widget.dart';
import '../widgets/vfd_display.dart';

/// Screen for adding and editing account-to-account fund transfers or debt settlements.
class AddTransferScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String currentMonthId;
  final TransferItem? initialTransfer;
  final int? transferIndex;

  const AddTransferScreen({
    super.key,
    required this.repository,
    required this.currentMonthId,
    this.initialTransfer,
    this.transferIndex,
  });

  @override
  State<AddTransferScreen> createState() => _AddTransferScreenState();
}

class _AddTransferScreenState extends State<AddTransferScreen> {
  bool get _isEditing => widget.initialTransfer != null;

  String _amountString = '';
  String _fromAccount = 'DB Business';
  String _toAccount = 'DB Euro';
  String _selectedCurrency = 'EUR';
  final TextEditingController _descriptionController = TextEditingController(text: 'Трансфер коштів');
  DateTime _selectedDate = DateTime.now();

  List<AccountModel> _accounts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final tr = widget.initialTransfer!;
      final absAmount = tr.amount.abs();
      _amountString = absAmount % 1 == 0
          ? absAmount.toInt().toString()
          : absAmount.toStringAsFixed(2);
      _fromAccount = tr.fromAccount.isNotEmpty ? tr.fromAccount : 'DB Business';
      _toAccount = tr.toAccount.isNotEmpty ? tr.toAccount : '-';
      _selectedCurrency = tr.currency;
      _descriptionController.text = tr.description;
      final parsedDate = DateTime.tryParse(tr.date);
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
    }
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    final accs = await widget.repository.loadAccounts();
    setState(() {
      _accounts = accs;
      if (!_isEditing && _accounts.isNotEmpty) {
        if (!_accounts.any((a) => a.name == _fromAccount)) {
          _fromAccount = _accounts.first.name;
        }
        if (_accounts.length > 1 && !_accounts.any((a) => a.name == _toAccount)) {
          _toAccount = _accounts[1].name;
        }
      }
      _updateCurrencyFromAccount();
      _isLoading = false;
    });
  }

  void _updateCurrencyFromAccount() {
    final acc = _accounts.firstWhere(
      (a) => a.name == _fromAccount,
      orElse: () => AccountModel(name: _fromAccount, currency: 'EUR'),
    );
    setState(() {
      _selectedCurrency = acc.currency;
    });
  }

  String _getAccountIconId(String accountName) {
    final acc = _accounts.firstWhere(
      (a) => a.name == accountName,
      orElse: () => AccountModel(name: accountName, currency: 'EUR'),
    );
    if (acc.icon != null && acc.icon!.isNotEmpty) {
      return acc.icon!;
    }
    return IconCatalog.suggestIconForName(accountName);
  }

  Color _getAccountColor(String accountName) {
    final acc = _accounts.firstWhere(
      (a) => a.name == accountName,
      orElse: () => AccountModel(name: accountName, currency: 'EUR'),
    );
    if (acc.color != null && acc.color!.isNotEmpty) {
      return ColorCatalog.fromHex(acc.color);
    }
    return const Color(0xFF3B82F6);
  }

  void _onNumpadPress(String key) {
    if (key == '.' && _amountString.contains('.')) return;
    if (_amountString.contains('.')) {
      final parts = _amountString.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return;
    }
    if (_amountString.length >= 10) return;

    setState(() {
      if (_amountString == '0' && key != '.') {
        _amountString = key;
      } else {
        _amountString += key;
      }
    });
  }

  void _onNumpadDelete() {
    if (_amountString.isEmpty) return;
    setState(() {
      _amountString = _amountString.substring(0, _amountString.length - 1);
    });
  }

  void _onNumpadClear() {
    setState(() {
      _amountString = '';
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF3B82F6),
              onPrimary: Colors.white,
              surface: Color(0xFF1E293B),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _showAccountPicker({required bool isFrom}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isFrom ? 'Оберіть рахунок (Звідки)' : 'Оберіть рахунок (Куди)',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // For destination account, allow selecting "No destination" (-)
                if (!isFrom) ...[
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: _toAccount == '-' ? const Color(0xFF3B82F6) : Colors.white12,
                        width: _toAccount == '-' ? 2 : 1,
                      ),
                    ),
                    tileColor: _toAccount == '-' ? const Color(0xFF3B82F6).withOpacity(0.18) : const Color(0xFF0F172A),
                    leading: const Icon(Icons.block, color: Colors.amberAccent),
                    title: const Text('Без рахунку (-)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                    subtitle: const Text(
                      'Кошти списуються з рахунку «Звідки» без зарахування на інший рахунок',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                    onTap: () {
                      setState(() => _toAccount = '-');
                      Navigator.pop(ctx);
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                // Grid of active accounts (3 columns)
                Flexible(
                  child: GridView.builder(
                    shrinkWrap: true,
                    itemCount: _accounts.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 2.1,
                    ),
                    itemBuilder: (context, index) {
                      final acc = _accounts[index];
                      final isSelected = isFrom ? (_fromAccount == acc.name) : (_toAccount == acc.name);
                      final accColor = _getAccountColor(acc.name);
                      final accIconId = _getAccountIconId(acc.name);

                      return InkWell(
                        onTap: () {
                          setState(() {
                            if (isFrom) {
                              _fromAccount = acc.name;
                              _updateCurrencyFromAccount();
                            } else {
                              _toAccount = acc.name;
                            }
                          });
                          Navigator.pop(ctx);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? accColor.withOpacity(0.25) : const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected ? accColor : accColor.withOpacity(0.3),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AppIcon(iconId: accIconId, size: 13, color: isSelected ? Colors.white : accColor),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  acc.name,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 12.0,
                                    color: isSelected ? Colors.white : Colors.white70,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDescriptionDialog() {
    final presets = [
      'Трансфер коштів',
      'Трансфер - повернення боргу',
      'Обмін валюти',
      'Зняття готівки',
      'Поповнення рахунку',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16.0,
            right: 16.0,
            top: 16.0,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Опис / Примітка трансферу', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: presets.map((p) {
                  return ActionChip(
                    backgroundColor: const Color(0xFF0F172A),
                    side: const BorderSide(color: Colors.white12),
                    label: Text(p, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                    onPressed: () {
                      _descriptionController.text = p;
                      setState(() {});
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descriptionController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Введіть власний опис...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF0F172A),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF3B82F6)),
                  onPressed: () {
                    setState(() {});
                    Navigator.pop(ctx);
                  },
                  child: const Text('Готово', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveTransfer() async {
    final amount = double.tryParse(_amountString);
    if (amount == null || amount <= 0) {
      return;
    }

    if (_fromAccount == _toAccount && _toAccount != '-') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFEF4444),
          content: Text('Рахунки «Звідки» та «Куди» не можуть бути однаковими'),
        ),
      );
      return;
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final desc = _descriptionController.text.trim().isEmpty ? 'Трансфер коштів' : _descriptionController.text.trim();

    // If destination is empty/'-', store as negative amount to reflect outbound fund flow
    final finalAmount = (_toAccount == '-') ? -amount.abs() : amount.abs();

    final transfer = TransferItem(
      date: dateStr,
      description: desc,
      fromAccount: _fromAccount,
      toAccount: _toAccount,
      amount: finalAmount,
      currency: _selectedCurrency,
    );

    if (_isEditing) {
      await widget.repository.updateTransfer(
        monthId: widget.currentMonthId,
        transferIndex: widget.transferIndex ?? 0,
        oldTransfer: widget.initialTransfer!,
        newTransfer: transfer,
      );
    } else {
      await widget.repository.addTransfer(
        monthId: widget.currentMonthId,
        transfer: transfer,
      );
    }

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Видалити трансфер?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Цей запис трансферу буде видалено з файлу цього місяця. Залишки рахунків перерахуються відповідно.',
          style: TextStyle(color: Colors.white70),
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
      await widget.repository.deleteTransfer(
        monthId: widget.currentMonthId,
        transferIndex: widget.transferIndex ?? 0,
        transfer: widget.initialTransfer!,
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final currSymbol = _selectedCurrency == 'USD' ? '\$' : '€';
    final displayAmount = _amountString.isEmpty ? '0.00' : _amountString;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Редагувати трансфер' : 'Новий трансфер',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: 'Видалити трансфер',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Column(
                  children: [
                    // Date & Currency selectors row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_today_outlined, size: 16, color: Color(0xFF60A5FA)),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormat('yyyy-MM-dd').format(_selectedDate),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Currency chip selector
                        Row(
                          children: [
                            ChoiceChip(
                              label: const Text('EUR (€)'),
                              selected: _selectedCurrency == 'EUR',
                              selectedColor: const Color(0xFF3B82F6),
                              onSelected: (val) {
                                if (val) setState(() => _selectedCurrency = 'EUR');
                              },
                            ),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              label: const Text('USD (\$)'),
                              selected: _selectedCurrency == 'USD',
                              selectedColor: const Color(0xFF3B82F6),
                              onSelected: (val) {
                                if (val) setState(() => _selectedCurrency = 'USD');
                              },
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Big Amount Display (Blue Theme)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF3B82F6).withOpacity(0.4),
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: VfdDisplay.fixed(
                            value: _amountString,
                            fontSize: 72,
                            fontWeight: FontWeight.normal,
                            letterSpacing: 2.0,
                            alignment: Alignment.center,
                            color: const Color(0xFF60A5FA),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Quick Configuration: "Звідки", "Куди", and "Опис"
                    Row(
                      children: [
                        // From Account
                        Expanded(
                          child: InkWell(
                            onTap: () => _showAccountPicker(isFrom: true),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _getAccountColor(_fromAccount).withOpacity(0.3)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Звідки:', style: TextStyle(fontSize: 10.5, color: Colors.white54)),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      AppIcon(iconId: _getAccountIconId(_fromAccount), size: 14, color: _getAccountColor(_fromAccount)),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          _fromAccount,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward, color: Color(0xFF60A5FA), size: 20),
                        const SizedBox(width: 8),
                        // To Account
                        Expanded(
                          child: InkWell(
                            onTap: () => _showAccountPicker(isFrom: false),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _toAccount == '-'
                                      ? Colors.amber.withOpacity(0.3)
                                      : _getAccountColor(_toAccount).withOpacity(0.3),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Куди:', style: TextStyle(fontSize: 10.5, color: Colors.white54)),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      if (_toAccount == '-')
                                        const Icon(Icons.block, size: 14, color: Colors.amberAccent)
                                      else
                                        AppIcon(iconId: _getAccountIconId(_toAccount), size: 14, color: _getAccountColor(_toAccount)),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          _toAccount == '-' ? '(без рахунку)' : _toAccount,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: _toAccount == '-' ? Colors.amberAccent : Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Description / Note bar
                    InkWell(
                      onTap: _showDescriptionDialog,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withOpacity(0.08)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.notes_outlined, size: 18, color: Colors.white60),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _descriptionController.text.isEmpty ? 'Додати опис/примітку...' : _descriptionController.text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _descriptionController.text.isEmpty ? Colors.white38 : Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const Icon(Icons.edit_outlined, size: 16, color: Colors.white38),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Numpad & Save button at the bottom
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
              decoration: const BoxDecoration(
                color: Color(0xFF0F172A),
                border: Border(top: BorderSide(color: Color(0xFF1E293B), width: 1.5)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NumpadWidget(
                    onKeyPress: _onNumpadPress,
                    onDelete: _onNumpadDelete,
                    onClear: _onNumpadClear,
                  ),
                  const SizedBox(height: 8),
                  Builder(
                    builder: (context) {
                      final amount = double.tryParse(_amountString);
                      final bool canSubmit = amount != null && amount > 0;

                      return SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFF334155),
                            disabledForegroundColor: Colors.white38,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                            elevation: canSubmit ? 3 : 0,
                          ),
                          onPressed: canSubmit ? _saveTransfer : null,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.sync_alt,
                                size: 22,
                                color: canSubmit ? Colors.white : Colors.white38,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isEditing ? 'Оновити трансфер' : 'Зберегти трансфер',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.bold,
                                  color: canSubmit ? Colors.white : Colors.white38,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
