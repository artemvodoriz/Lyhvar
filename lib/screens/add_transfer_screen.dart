import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/monthly_budget.dart';
import '../models/transfer_item.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/metal_background.dart';
import '../widgets/numpad_widget.dart';
import '../widgets/vfd_display.dart';

/// Screen for adding and editing account-to-account fund transfers, currency exchanges,
/// and withdrawals in a clean two-step workflow adhering to the unified design language.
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

class _AddTransferScreenState extends State<AddTransferScreen>
    with SingleTickerProviderStateMixin {
  bool get _isEditing => widget.initialTransfer != null;

  int _currentStep = 1; // 1: Source account & sent amount, 2: Destination account, received amount & transfer type

  String _fromAmountString = '';
  String _toAmountString = '';
  String _fromAccount = '';
  String _toAccount = '';
  String _selectedType = 'Трансфер коштів';
  final TextEditingController _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();

  List<AccountModel> _accounts = [];
  MonthlyBudget? _monthlyBudget;
  bool _isLoading = true;

  late final AnimationController _blinkController;
  late final Animation<double> _blinkAnimation;
  bool _highlightAccount = false;
  bool _highlightType = false;

  static const List<String> transferTypes = [
    'Трансфер коштів',
    'Продаж валюти',
    'Отримання готівки',
    'Поповнення рахунку',
  ];

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final tr = widget.initialTransfer!;
      final absAmount = tr.amount.abs();
      _fromAmountString = absAmount % 1 == 0
          ? absAmount.toInt().toString()
          : absAmount.toStringAsFixed(2);
      _toAmountString = tr.toAccount == '-' ? '0' : _fromAmountString;
      _fromAccount = tr.fromAccount;
      _toAccount = tr.toAccount;

      // Extract transfer type and note from description
      String matchedType = 'Трансфер коштів';
      for (final type in transferTypes) {
        if (tr.description.startsWith(type)) {
          matchedType = type;
          break;
        }
      }
      _selectedType = matchedType;
      if (tr.description.length > matchedType.length) {
        final remainder = tr.description.substring(matchedType.length).trim();
        _noteController.text = remainder.startsWith(':') || remainder.startsWith('-')
            ? remainder.substring(1).trim()
            : remainder;
      }

      final parsedDate = DateTime.tryParse(tr.date);
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
    }

    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _blinkAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.2).chain(CurveTween(curve: Curves.easeInOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 0.2, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeIn)), weight: 25),
    ]).animate(_blinkController);
    _blinkController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            _highlightAccount = false;
            _highlightType = false;
          });
        }
      }
    });

    _loadData();
  }

  @override
  void dispose() {
    _blinkController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _triggerMissingHighlight({bool account = false, bool type = false}) {
    setState(() {
      _highlightAccount = account;
      _highlightType = type;
    });
    _blinkController.forward(from: 0.0);
  }

  Future<void> _loadData() async {
    final accs = await widget.repository.loadAccounts();
    final monthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    MonthlyBudget? budget;
    try {
      budget = await widget.repository.loadMonth(monthId);
    } catch (_) {
      budget = null;
    }
    if (mounted) {
      setState(() {
        _accounts = accs;
        _monthlyBudget = budget;
        _isLoading = false;
      });
    }
  }

  void _onDateChanged(DateTime newDate) {
    final oldMonth = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    final newMonth = '${newDate.year}-${newDate.month.toString().padLeft(2, '0')}';
    setState(() {
      _selectedDate = newDate;
    });
    if (oldMonth != newMonth) {
      widget.repository.loadMonth(newMonth).then((b) {
        if (mounted) {
          setState(() => _monthlyBudget = b);
        }
      }).catchError((_) {});
    }
  }

  String _formatDate(DateTime dt) {
    const months = [
      '', 'січня', 'лютого', 'березня', 'квітня', 'травня', 'червня',
      'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня'
    ];
    const weekdays = [
      '', 'Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'
    ];
    final now = DateTime.now();
    final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final isYesterday = dt.year == now.year && dt.month == now.month && dt.day == now.day - 1;

    final prefix = isToday ? 'Сьогодні' : (isYesterday ? 'Вчора' : weekdays[dt.weekday]);
    return '$prefix, ${dt.day} ${months[dt.month]} ${dt.year}';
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
    return const Color(0xFFFB923C);
  }

  void _onNumpadPress(String key) {
    final currentStr = _currentStep == 1 ? _fromAmountString : _toAmountString;
    if (key == '.' && currentStr.contains('.')) return;
    if (currentStr.contains('.')) {
      final parts = currentStr.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return;
    }
    if (currentStr.length >= 10) return;

    setState(() {
      String newStr;
      if (currentStr == '0' && key != '.') {
        newStr = key;
      } else {
        newStr = currentStr + key;
      }
      if (_currentStep == 1) {
        _fromAmountString = newStr;
      } else {
        _toAmountString = newStr;
      }
    });
  }

  void _onNumpadDelete() {
    final currentStr = _currentStep == 1 ? _fromAmountString : _toAmountString;
    if (currentStr.isEmpty) return;
    setState(() {
      final newStr = currentStr.substring(0, currentStr.length - 1);
      if (_currentStep == 1) {
        _fromAmountString = newStr;
      } else {
        _toAmountString = newStr;
      }
    });
  }

  void _onNumpadClear() {
    setState(() {
      if (_currentStep == 1) {
        _fromAmountString = '';
      } else {
        _toAmountString = '';
      }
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
      _onDateChanged(picked);
    }
  }

  double _getProjectedFromBalance() {
    if (_fromAccount.isEmpty) return 0.0;
    final balances = _monthlyBudget?.closingBalances ?? {};
    double baseBalance = balances[_fromAccount] ?? 0.0;

    if (_isEditing && widget.initialTransfer != null) {
      if (widget.initialTransfer!.fromAccount == _fromAccount) {
        baseBalance += widget.initialTransfer!.amount.abs();
      }
    }

    final double amt = double.tryParse(_fromAmountString) ?? 0.0;
    return baseBalance - amt;
  }

  double _getProjectedToBalance() {
    if (_toAccount.isEmpty || _toAccount == '-') return 0.0;
    final balances = _monthlyBudget?.closingBalances ?? {};
    double baseBalance = balances[_toAccount] ?? 0.0;

    if (_isEditing && widget.initialTransfer != null) {
      if (widget.initialTransfer!.toAccount == _toAccount) {
        baseBalance -= widget.initialTransfer!.amount.abs();
      }
    }

    final double amt = double.tryParse(_toAmountString) ?? 0.0;
    return baseBalance + amt;
  }

  String _getCurrencySymbolForAccount(String accountName) {
    if (accountName.isEmpty || accountName == '-') return '€';
    final acc = _accounts.firstWhere(
      (a) => a.name == accountName,
      orElse: () => AccountModel(name: accountName, currency: accountName.contains('USD') ? 'USD' : 'EUR'),
    );
    return acc.currency == 'USD' ? '\$' : '€';
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'Продаж валюти':
        return Icons.currency_exchange_rounded;
      case 'Отримання готівки':
        return Icons.payments_outlined;
      case 'Поповнення рахунку':
        return Icons.account_balance_outlined;
      case 'Трансфер коштів':
      default:
        return Icons.swap_horiz_rounded;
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
        final availableAccounts = isFrom
            ? _accounts
            : _accounts.where((a) => a.name != _fromAccount).toList();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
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
                      setState(() {
                        _toAccount = '-';
                        _toAmountString = '0';
                      });
                      Navigator.pop(ctx);
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                // Grid of active accounts (3 columns)
                // In Step 2 (Куди), do not allow selecting the same account as Step 1 (Звідки)
                Flexible(
                  child: GridView.builder(
                        shrinkWrap: true,
                        itemCount: availableAccounts.length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 2.1,
                        ),
                        itemBuilder: (context, index) {
                          final acc = availableAccounts[index];
                          final isSelected = isFrom ? (_fromAccount == acc.name) : (_toAccount == acc.name);
                          final accColor = _getAccountColor(acc.name);
                          final accIconId = _getAccountIconId(acc.name);

                          return InkWell(
                            onTap: () {
                              setState(() {
                                if (isFrom) {
                                  _fromAccount = acc.name;
                                  // If new fromAccount matches existing toAccount, reset toAccount
                                  if (_toAccount == _fromAccount) {
                                    _toAccount = '';
                                  }
                                } else {
                                  _toAccount = acc.name;
                                  // If "no account" was previously chosen (or amount zeroed), restore Step 1 amount
                                  final toAmt = double.tryParse(_toAmountString) ?? 0.0;
                                  if (toAmt == 0.0 || _toAmountString.isEmpty) {
                                    _toAmountString = _fromAmountString;
                                  }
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

  void _showTransferTypePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Оберіть тип переказу',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...transferTypes.map((type) {
                  final isSelected = _selectedType == type;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Material(
                      color: isSelected
                          ? const Color(0xFF3B82F6).withOpacity(0.18)
                          : const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          setState(() => _selectedType = type);
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? const Color(0xFF3B82F6) : Colors.white12,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _getTypeIcon(type),
                                color: isSelected ? const Color(0xFF60A5FA) : Colors.white70,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  type,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    color: isSelected ? Colors.white : Colors.white70,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check_circle, color: Color(0xFF3B82F6), size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showNoteDialog() {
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
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Text(
                'Коментар / примітка',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Додайте примітку до трансферу...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF0F172A),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF334155)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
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
    final fromAmount = double.tryParse(_fromAmountString);
    if (fromAmount == null || fromAmount <= 0 || _fromAccount.isEmpty) {
      _triggerMissingHighlight(account: _fromAccount.isEmpty);
      return;
    }

    if (_toAccount.isEmpty) {
      _triggerMissingHighlight(account: true);
      return;
    }

    if (_selectedType.isEmpty) {
      _triggerMissingHighlight(type: true);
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

    final toAmount = double.tryParse(_toAmountString) ?? 0.0;
    if (_toAccount != '-' && toAmount <= 0) {
      return;
    }

    String dateStr;
    if (_isEditing && widget.initialTransfer != null) {
      final oldDateOnly = widget.initialTransfer!.date.length >= 10
          ? widget.initialTransfer!.date.substring(0, 10)
          : widget.initialTransfer!.date;
      final selectedDateOnly = DateFormat('yyyy-MM-dd').format(_selectedDate);
      if (selectedDateOnly == oldDateOnly) {
        dateStr = widget.initialTransfer!.date;
      } else {
        final now = DateTime.now();
        final dt = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
          now.hour,
          now.minute,
          now.second,
        );
        dateStr = DateFormat('yyyy-MM-dd HH:mm:ss').format(dt);
      }
    } else {
      final now = DateTime.now();
      final dt = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        now.hour,
        now.minute,
        now.second,
      );
      dateStr = DateFormat('yyyy-MM-dd HH:mm:ss').format(dt);
    }
    final note = _noteController.text.trim();
    final description = note.isNotEmpty ? '$_selectedType: $note' : _selectedType;

    // If destination is empty/'-', store as negative amount to reflect outbound fund flow
    final finalAmount = (_toAccount == '-') ? -fromAmount.abs() : (toAmount > 0 ? toAmount.abs() : fromAmount.abs());

    // Currency of the transfer: fromAccount currency
    final fromAcc = _accounts.firstWhere(
      (a) => a.name == _fromAccount,
      orElse: () => AccountModel(name: _fromAccount, currency: 'EUR'),
    );

    final transfer = TransferItem(
      date: dateStr,
      description: description,
      fromAccount: _fromAccount,
      toAccount: _toAccount,
      amount: finalAmount,
      currency: fromAcc.currency,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        actionsAlignment: MainAxisAlignment.center,
        title: Center(
          child: Text(
            'delete_transfer_confirm'.tr(),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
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
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              minimumSize: const Size(110, 42),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'delete'.tr(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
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

    final double fromAmountVal = double.tryParse(_fromAmountString) ?? 0.0;
    final double toAmountVal = double.tryParse(_toAmountString) ?? 0.0;

    final double projectedFromBalance = _getProjectedFromBalance();
    final double projectedToBalance = _getProjectedToBalance();

    final String fromCurrSymbol = _getCurrencySymbolForAccount(_fromAccount);
    final String toCurrSymbol = _getCurrencySymbolForAccount(_toAccount);

    final bool canProceedToStep2 = fromAmountVal > 0 && _fromAccount.isNotEmpty;

    final bool canSaveTransfer = fromAmountVal > 0 &&
        _fromAccount.isNotEmpty &&
        _toAccount.isNotEmpty &&
        (_fromAccount != _toAccount || _toAccount == '-') &&
        (_toAccount == '-' || toAmountVal > 0);

    return PopScope(
      canPop: _currentStep == 1,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentStep == 2) {
          setState(() => _currentStep = 1);
        }
      },
      child: MetalBackground(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          centerTitle: true,
          title: Text(
            _isEditing
                ? (_currentStep == 1 ? 'Редагувати трансфер (1/2)' : 'Редагувати трансфер (2/2)')
                : (_currentStep == 1 ? 'Трансфер (Крок 1: Звідки)' : 'Трансфер (Крок 2: Куди)'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              if (_currentStep == 2) {
                setState(() => _currentStep = 1);
              } else {
                Navigator.pop(context);
              }
            },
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 12.0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Shared Top Date Selector Bar with Day Step Buttons
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left),
                                tooltip: 'Попередній день',
                                onPressed: () {
                                  _onDateChanged(_selectedDate.subtract(const Duration(days: 1)));
                                },
                              ),
                              InkWell(
                                onTap: _pickDate,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.calendar_today_outlined, size: 18, color: Color(0xFF60A5FA)),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatDate(_selectedDate),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right),
                                tooltip: 'Наступний день',
                                onPressed: () {
                                  _onDateChanged(_selectedDate.add(const Duration(days: 1)));
                                },
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          // Step 1: Big Number Card with Source Projected Balance (Arrow pointing left away from digits)
                          if (_currentStep == 1) ...[
                            Card(
                              elevation: 0,
                              color: const Color(0xFF090D16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: const Color(0xFF3B82F6).withOpacity(0.35),
                                  width: 1.5,
                                ),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF3B82F6).withOpacity(0.12),
                                      blurRadius: 24,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 30.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.center,
                                      child: VfdDisplay.fixed(
                                        value: _fromAmountString,
                                        fontSize: 72,
                                        fontWeight: FontWeight.normal,
                                        letterSpacing: 2.0,
                                        alignment: Alignment.center,
                                        color: const Color(0xFF3B82F6),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    SizedBox(
                                      height: 28,
                                      child: Center(
                                        child: _fromAccount.isEmpty
                                            ? InkWell(
                                                onTap: () => _showAccountPicker(isFrom: true),
                                                borderRadius: BorderRadius.circular(6),
                                                child: const Padding(
                                                  padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                                                  child: Text(
                                                    'Рахунок не обрано',
                                                    style: TextStyle(
                                                      color: Colors.white54,
                                                      fontSize: 17,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : Row(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment: CrossAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.south_west,
                                                    size: 20,
                                                    color: const Color(0xFF3B82F6),
                                                    shadows: VfdDisplay.createSublineGlow(const Color(0xFF3B82F6)),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '${projectedFromBalance.toStringAsFixed(2)} $fromCurrSymbol',
                                                    style: TextStyle(
                                                      color: const Color(0xFF3B82F6),
                                                      fontWeight: FontWeight.w700,
                                                      fontSize: 20,
                                                      shadows: VfdDisplay.createSublineGlow(const Color(0xFF3B82F6)),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 8),

                            // Summary Card under Big Number: From Account
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF334155), width: 1),
                              ),
                              child: AnimatedBuilder(
                                animation: _blinkAnimation,
                                builder: (context, child) {
                                  final t = _highlightAccount ? _blinkAnimation.value : 0.0;
                                  final rowBg = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                                      : Colors.transparent;
                                  final borderColor = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                                      : Colors.transparent;
                                  return Container(
                                    decoration: BoxDecoration(
                                      color: rowBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: borderColor, width: 1.5),
                                    ),
                                    child: child,
                                  );
                                },
                                child: InkWell(
                                  onTap: () => _showAccountPicker(isFrom: true),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                    child: Row(
                                      children: [
                                        AppIcon(
                                          iconId: _fromAccount.isNotEmpty ? _getAccountIconId(_fromAccount) : null,
                                          fallback: Icons.account_balance_wallet_outlined,
                                          size: 24,
                                          color: _fromAccount.isNotEmpty ? _getAccountColor(_fromAccount) : const Color(0xFFFB923C),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('Звідки:', style: TextStyle(fontSize: 11, color: Colors.white54)),
                                              Text(
                                                _fromAccount.isNotEmpty ? _fromAccount : 'Оберіть рахунок',
                                                style: TextStyle(
                                                  fontSize: 16.5,
                                                  fontWeight: _fromAccount.isNotEmpty ? FontWeight.w600 : FontWeight.bold,
                                                  color: _fromAccount.isNotEmpty ? Colors.white : const Color(0xFF60A5FA),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (_fromAccount.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: _getAccountColor(_fromAccount).withOpacity(0.18),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              _getCurrencySymbolForAccount(_fromAccount),
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: _getAccountColor(_fromAccount),
                                              ),
                                            ),
                                          )
                                        else
                                          const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            const Spacer(),

                            // Single Action Button above Numpad (Step 1)
                            Material(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _showAccountPicker(isFrom: true),
                                child: Container(
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _fromAccount.isNotEmpty ? _getAccountColor(_fromAccount).withOpacity(0.5) : const Color(0xFF334155),
                                      width: _fromAccount.isNotEmpty ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AppIcon(
                                        iconId: _fromAccount.isNotEmpty ? _getAccountIconId(_fromAccount) : null,
                                        fallback: Icons.account_balance_wallet_outlined,
                                        size: 22,
                                        color: _fromAccount.isNotEmpty ? _getAccountColor(_fromAccount) : Colors.white70,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _fromAccount.isNotEmpty ? _fromAccount : 'Оберіть рахунок',
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: Colors.white),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 12),

                            // Numpad Widget
                            NumpadWidget(
                              onKeyPress: _onNumpadPress,
                              onDelete: _onNumpadDelete,
                              onClear: _onNumpadClear,
                            ),

                            const SizedBox(height: 8),

                            // Next Button (Step 1 -> Step 2)
                            Builder(
                              builder: (context) {
                                const buttonColor = Color(0xFF2563EB);
                                final activeColor = canProceedToStep2 ? buttonColor : const Color(0xFF64748B);
                                final borderColor = canProceedToStep2 ? buttonColor : const Color(0xFF334155);

                                return SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(28),
                                      boxShadow: [
                                        if (canProceedToStep2)
                                          BoxShadow(
                                            color: buttonColor.withOpacity(0.35),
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
                                        foregroundColor: activeColor,
                                        disabledBackgroundColor: const Color(0xFF090D16),
                                        disabledForegroundColor: activeColor,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(28),
                                          side: BorderSide(
                                            color: borderColor,
                                            width: 1.5,
                                          ),
                                        ),
                                        elevation: 0,
                                        shadowColor: Colors.transparent,
                                      ),
                                      onPressed: canProceedToStep2
                                          ? () {
                                              if (_toAccount == _fromAccount) {
                                                _toAccount = '';
                                              }
                                              if (_toAmountString.isEmpty) {
                                                _toAmountString = _fromAmountString;
                                              }
                                              setState(() => _currentStep = 2);
                                            }
                                          : null,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            'Далі - Обрати рахунок отримувач',
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.bold,
                                              color: activeColor,
                                              shadows: canProceedToStep2
                                                  ? [
                                                      Shadow(color: buttonColor.withOpacity(0.70), blurRadius: 4.0),
                                                      Shadow(color: buttonColor.withOpacity(0.25), blurRadius: 8.0),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(
                                            Icons.arrow_forward,
                                            size: 20,
                                            color: activeColor,
                                            shadows: canProceedToStep2
                                                ? [
                                                    Shadow(color: buttonColor.withOpacity(0.85), blurRadius: 4.0),
                                                    Shadow(color: buttonColor.withOpacity(0.35), blurRadius: 10.0),
                                                  ]
                                                : null,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],

                          // Step 2: Big Number Card with Destination Projected Balance (Arrow pointing towards digits)
                          if (_currentStep == 2) ...[
                            Card(
                              elevation: 0,
                              color: const Color(0xFF090D16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: const Color(0xFF3B82F6).withOpacity(0.35),
                                  width: 1.5,
                                ),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF3B82F6).withOpacity(0.12),
                                      blurRadius: 24,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 30.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.center,
                                      child: VfdDisplay.fixed(
                                        value: _toAmountString,
                                        fontSize: 72,
                                        fontWeight: FontWeight.normal,
                                        letterSpacing: 2.0,
                                        alignment: Alignment.center,
                                        color: const Color(0xFF3B82F6),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    SizedBox(
                                      height: 28,
                                      child: Center(
                                        child: _toAccount == '-'
                                            ? const Text(
                                                'Без зарахування (-)',
                                                style: TextStyle(
                                                  color: Colors.amberAccent,
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              )
                                            : _toAccount.isEmpty
                                                ? InkWell(
                                                    onTap: () => _showAccountPicker(isFrom: false),
                                                    borderRadius: BorderRadius.circular(6),
                                                    child: const Padding(
                                                      padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                                                      child: Text(
                                                        'Рахунок не обрано',
                                                        style: TextStyle(
                                                          color: Colors.white54,
                                                          fontSize: 17,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                : Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    crossAxisAlignment: CrossAxisAlignment.center,
                                                    children: [
                                                      Icon(
                                                        Icons.north_east,
                                                        size: 20,
                                                        color: const Color(0xFF3B82F6),
                                                        shadows: VfdDisplay.createSublineGlow(const Color(0xFF3B82F6)),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        '${projectedToBalance.toStringAsFixed(2)} $toCurrSymbol',
                                                        style: TextStyle(
                                                          color: const Color(0xFF3B82F6),
                                                          fontWeight: FontWeight.w700,
                                                          fontSize: 20,
                                                          shadows: VfdDisplay.createSublineGlow(const Color(0xFF3B82F6)),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 8),

                            // Summary Card under Big Number: Destination Account, Type, Optional Note
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF334155), width: 1),
                              ),
                              child: Column(
                                children: [
                                  // Row 1: Destination Account
                                  AnimatedBuilder(
                                    animation: _blinkAnimation,
                                    builder: (context, child) {
                                      final t = _highlightAccount ? _blinkAnimation.value : 0.0;
                                      final rowBg = t > 0
                                          ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                                          : Colors.transparent;
                                      final borderColor = t > 0
                                          ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                                          : Colors.transparent;
                                      return Container(
                                        decoration: BoxDecoration(
                                          color: rowBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: borderColor, width: 1.5),
                                        ),
                                        child: child,
                                      );
                                    },
                                    child: InkWell(
                                      onTap: () => _showAccountPicker(isFrom: false),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                                        child: Row(
                                          children: [
                                            if (_toAccount == '-')
                                              const Icon(Icons.block, size: 24, color: Colors.amberAccent)
                                            else
                                              AppIcon(
                                                iconId: _toAccount.isNotEmpty ? _getAccountIconId(_toAccount) : null,
                                                fallback: Icons.account_balance_wallet_outlined,
                                                size: 24,
                                                color: _toAccount.isNotEmpty ? _getAccountColor(_toAccount) : const Color(0xFFFB923C),
                                              ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  const Text('Куди:', style: TextStyle(fontSize: 11, color: Colors.white54)),
                                                  Text(
                                                    _toAccount == '-'
                                                        ? '(без рахунку)'
                                                        : (_toAccount.isNotEmpty ? _toAccount : 'Оберіть рахунок'),
                                                    style: TextStyle(
                                                      fontSize: 16.5,
                                                      fontWeight: _toAccount.isNotEmpty ? FontWeight.w600 : FontWeight.bold,
                                                      color: _toAccount == '-'
                                                          ? Colors.amberAccent
                                                          : (_toAccount.isNotEmpty ? Colors.white : const Color(0xFF60A5FA)),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (_toAccount.isNotEmpty && _toAccount != '-')
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: _getAccountColor(_toAccount).withOpacity(0.18),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  _getCurrencySymbolForAccount(_toAccount),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: _getAccountColor(_toAccount),
                                                  ),
                                                ),
                                              )
                                            else
                                              const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  const Divider(color: Color(0xFF334155), height: 12),

                                  // Row 2: Transfer Type
                                  AnimatedBuilder(
                                    animation: _blinkAnimation,
                                    builder: (context, child) {
                                      final t = _highlightType ? _blinkAnimation.value : 0.0;
                                      final rowBg = t > 0
                                          ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                                          : Colors.transparent;
                                      final borderColor = t > 0
                                          ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                                          : Colors.transparent;
                                      return Container(
                                        decoration: BoxDecoration(
                                          color: rowBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: borderColor, width: 1.5),
                                        ),
                                        child: child,
                                      );
                                    },
                                    child: InkWell(
                                      onTap: _showTransferTypePicker,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                                        child: Row(
                                          children: [
                                            Icon(
                                              _getTypeIcon(_selectedType),
                                              size: 24,
                                              color: const Color(0xFF60A5FA),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  const Text('Тип переказу:', style: TextStyle(fontSize: 11, color: Colors.white54)),
                                                  Text(
                                                    _selectedType.isNotEmpty ? _selectedType : 'Оберіть тип переказу',
                                                    style: TextStyle(
                                                      fontSize: 16.5,
                                                      fontWeight: _selectedType.isNotEmpty ? FontWeight.w600 : FontWeight.bold,
                                                      color: _selectedType.isNotEmpty ? Colors.white : const Color(0xFF60A5FA),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Row 3: Optional Comment
                                  if (_noteController.text.trim().isNotEmpty) ...[
                                    const Divider(color: Color(0xFF334155), height: 12),
                                    InkWell(
                                      onTap: _showNoteDialog,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.chat_bubble_outline, size: 20, color: Color(0xFF60A5FA)),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                _noteController.text.trim(),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 14.5, color: Colors.white70, fontWeight: FontWeight.w500),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.close, size: 18, color: Colors.white38),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                              onPressed: () => setState(() => _noteController.clear()),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            const Spacer(),

                            // Three Action Buttons above Numpad (Step 2: Account, Type, Comment)
                            Row(
                              children: [
                                // Account Icon Button
                                Expanded(
                                  child: Material(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _showAccountPicker(isFrom: false),
                                      child: Container(
                                        height: 52,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: _toAccount == '-'
                                                ? Colors.amber.withOpacity(0.5)
                                                : (_toAccount.isNotEmpty ? _getAccountColor(_toAccount).withOpacity(0.5) : const Color(0xFF334155)),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Center(
                                          child: _toAccount == '-'
                                              ? const Icon(Icons.block, size: 22, color: Colors.amberAccent)
                                              : AppIcon(
                                                  iconId: _toAccount.isNotEmpty ? _getAccountIconId(_toAccount) : null,
                                                  fallback: Icons.account_balance_wallet_outlined,
                                                  size: 22,
                                                  color: _toAccount.isNotEmpty ? _getAccountColor(_toAccount) : Colors.white70,
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Transfer Type Icon Button
                                Expanded(
                                  child: Material(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: _showTransferTypePicker,
                                      child: Container(
                                        height: 52,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color(0xFF60A5FA).withOpacity(0.5),
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Center(
                                          child: Icon(
                                            _getTypeIcon(_selectedType),
                                            size: 22,
                                            color: const Color(0xFF60A5FA),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Comment Icon Button
                                Expanded(
                                  child: Material(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: _showNoteDialog,
                                      child: Container(
                                        height: 52,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: _noteController.text.trim().isNotEmpty
                                                ? const Color(0xFF60A5FA).withOpacity(0.5)
                                                : const Color(0xFF334155),
                                            width: _noteController.text.trim().isNotEmpty ? 1.5 : 1,
                                          ),
                                        ),
                                        child: Center(
                                          child: Icon(
                                            Icons.chat_bubble_outline,
                                            size: 22,
                                            color: _noteController.text.trim().isNotEmpty ? const Color(0xFF60A5FA) : Colors.white70,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // Numpad Widget
                            NumpadWidget(
                              onKeyPress: _onNumpadPress,
                              onDelete: _onNumpadDelete,
                              onClear: _onNumpadClear,
                            ),

                            const SizedBox(height: 8),

                            // Save Button (Step 2)
                            Builder(
                              builder: (context) {
                                const buttonColor = Color(0xFF2563EB);
                                final activeColor = canSaveTransfer ? buttonColor : const Color(0xFF64748B);
                                final borderColor = canSaveTransfer ? buttonColor : const Color(0xFF334155);

                                return SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(28),
                                      boxShadow: [
                                        if (canSaveTransfer)
                                          BoxShadow(
                                            color: buttonColor.withOpacity(0.35),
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
                                        foregroundColor: activeColor,
                                        disabledBackgroundColor: const Color(0xFF090D16),
                                        disabledForegroundColor: activeColor,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(28),
                                          side: BorderSide(
                                            color: borderColor,
                                            width: 1.5,
                                          ),
                                        ),
                                        elevation: 0,
                                        shadowColor: Colors.transparent,
                                      ),
                                      onPressed: canSaveTransfer ? _saveTransfer : null,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.sync_alt,
                                            size: 22,
                                            color: activeColor,
                                            shadows: canSaveTransfer
                                                ? [
                                                    Shadow(color: buttonColor.withOpacity(0.85), blurRadius: 4.0),
                                                    Shadow(color: buttonColor.withOpacity(0.35), blurRadius: 10.0),
                                                  ]
                                                : null,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            _isEditing ? 'Оновити трансфер' : 'Зберегти трансфер',
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.bold,
                                              color: activeColor,
                                              shadows: canSaveTransfer
                                                  ? [
                                                      Shadow(color: buttonColor.withOpacity(0.70), blurRadius: 4.0),
                                                      Shadow(color: buttonColor.withOpacity(0.25), blurRadius: 8.0),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
}
