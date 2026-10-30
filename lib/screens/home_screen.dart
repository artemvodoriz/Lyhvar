import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import '../services/budget_repository_interface.dart';
import '../services/icon_catalog.dart';
import '../services/color_catalog.dart';
import '../widgets/icon_picker_dialog.dart';
import '../widgets/app_icon.dart';
import '../widgets/transaction_input_panel.dart';
import '../widgets/transfer_input_panel.dart';
import '../widgets/transfer_icon.dart';
import '../widgets/lyhvar_logo.dart';
import '../widgets/metal_background.dart';
import '../widgets/app_dialog.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/dialog_editable_icon.dart';
import '../widgets/vfd_display.dart';
import '../widgets/button_dot_grid.dart';
import '../widgets/sentence_capitalization_formatter.dart';
import '../widgets/fading_edges_wrapper.dart';
import 'accounts_screen.dart';
import 'business_hub_screen.dart';
import 'categories_screen.dart';
import 'charts_screen.dart';
import 'export_screen.dart';
import 'settings_dialog.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/localization_service.dart';
import '../services/app_haptics.dart';

/// App shell operational modes.
enum AppShellMode {
  home,
  addExpense,
  addIncome,
  editTransaction,
  transferStep1,
  transferStep2,
  accounts,
  categories,
  fullTransactions,
}

class _AccountDisplayItem {
  final String name;
  final double balance;
  final String currency;
  final String? icon;
  final String? color;
  final bool isCredit;
  final bool isCash;
  final bool isPaymentSystem;
  final double? remainingDebt;

  _AccountDisplayItem({
    required this.name,
    required this.balance,
    required this.currency,
    this.icon,
    this.color,
    this.isCredit = false,
    this.isCash = false,
    this.isPaymentSystem = false,
    this.remainingDebt,
  });
}

abstract class _FeedItem {
  String get date;
}

class _TransactionFeedItem extends _FeedItem {
  final TransactionItem transaction;
  final int index;
  _TransactionFeedItem(this.transaction, this.index);
  @override
  String get date => transaction.date;
}

class _TransferFeedItem extends _FeedItem {
  final TransferItem transfer;
  final int index;
  _TransferFeedItem(this.transfer, this.index);
  @override
  String get date => transfer.date;
}

/// Main Dashboard screen with persistent VFD display and date selector.
/// Supports seamless in-place transitions between dashboard, transactions, and transfers.
class HomeScreen extends StatefulWidget {
  final IBudgetRepository repository;

  const HomeScreen({super.key, required this.repository});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  AppShellMode _shellMode = AppShellMode.home;
  AppShellMode _returnShellMode = AppShellMode.home;
  final GlobalKey<AccountsScreenState> _accountsScreenKey = GlobalKey<AccountsScreenState>();
  final GlobalKey<CategoriesScreenState> _categoriesScreenKey = GlobalKey<CategoriesScreenState>();
  bool _categoriesIsIncome = false;

  List<String> _availableMonths = [];
  String _selectedMonthId = '2026-10';
  MonthlyBudget? _currentBudget;
  List<AccountModel> _userAccounts = [];
  List<CategoryModel> _userCategories = [];
  bool _isLoading = true;
  String? _initErrorMessage;

  DateTime _selectedDate = DateTime.now();

  // Transaction entry state
  bool _txIsExpense = true;
  String _txAmountString = '0.00';
  String _txAccount = '';
  String _paymentSourceAccount = '';
  Map<String, double> _creditPaidAmounts = {};
  String _txCategory = '';
  String _txSubcategory = '';
  final TextEditingController _txNoteController = TextEditingController();
  bool _txIsBusiness = false;
  int _txBusinessPercent = 100;
  TransactionItem? _editingTx;
  int? _editingTxIndex;

  // Transfer entry state
  String _fromAccount = '';
  String _toAccount = '';
  String _fromAmountString = '0.00';
  String _toAmountString = '0.00';
  String _transferType = 'Трансфер коштів';
  final TextEditingController _transferNoteController = TextEditingController();
  TransferItem? _editingTransfer;
  int? _editingTransferIndex;

  // Animation controller for blinking missing fields
  late final AnimationController _blinkController;
  late final Animation<double> _blinkAnimation;
  bool _highlightAccount = false;
  bool _highlightCategory = false;
  bool _highlightType = false;
  bool _animateVfdRoll = true;
  bool _showTotalBalanceOnVfd = false;

  String _selectedFilter = 'all';
  int? _hoveredTabIndex;
  /// Optional account name filter for full screen transactions list.
  /// When non-null, shows all income, expense, and transfers related to this account.
  String? _selectedAccountFilter;
  bool _isAccountsExpanded = false;
  late final ScrollController _feedScrollController;
  late final ScrollController _fullFeedScrollController;
  final PageStorageBucket _feedPageStorageBucket = PageStorageBucket();
  double _savedFeedScrollOffset = 0.0;
  double _savedFullFeedScrollOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _feedScrollController = ScrollController();
    _fullFeedScrollController = ScrollController();

    _feedScrollController.addListener(() {
      if (_feedScrollController.hasClients && _feedScrollController.position.haveDimensions) {
        _savedFeedScrollOffset = _feedScrollController.offset;
      }
    });
    _fullFeedScrollController.addListener(() {
      if (_fullFeedScrollController.hasClients && _fullFeedScrollController.position.haveDimensions) {
        _savedFullFeedScrollOffset = _fullFeedScrollController.offset;
      }
    });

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
            _highlightCategory = false;
            _highlightType = false;
          });
        }
      }
    });

    _initData();
    LocalizationService.instance.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LocalizationService.instance.removeListener(_onLocaleChanged);
    _feedScrollController.dispose();
    _fullFeedScrollController.dispose();
    _blinkController.dispose();
    _txNoteController.dispose();
    _transferNoteController.dispose();
    super.dispose();
  }

  void _triggerMissingHighlight({bool account = false, bool category = false, bool type = false}) {
    setState(() {
      _highlightAccount = account;
      _highlightCategory = category;
      _highlightType = type;
    });
    _blinkController.forward(from: 0.0);
  }

  String _formatMonthDisplay(String monthId) {
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    final year = parts[0];
    final monthNum = int.tryParse(parts[1]) ?? 0;
    if (monthNum >= 1 && monthNum <= 12) {
      return '${'month_$monthNum'.tr()} $year';
    }
    return monthId;
  }

  String _formatDateDisplay(DateTime dt) {
    return '${dt.day} ${'month_gen_${dt.month}'.tr()} ${dt.year}';
  }

  Future<void> _initData() async {
    setState(() {
      _isLoading = true;
      _initErrorMessage = null;
    });

    try {
      final months = await widget.repository.listAvailableMonths();
      final accounts = await widget.repository.loadAccounts();
      final categories = await widget.repository.loadCategories();
      final customIcons = await widget.repository.loadCustomIcons();
      IconCatalog.registerCustomIcons(customIcons);

      if (mounted) {
        setState(() {
          _availableMonths = months;
          _userAccounts = accounts;
          _userCategories = categories;
          if ((_shellMode == AppShellMode.addExpense || _shellMode == AppShellMode.addIncome) &&
              _txAccount.isEmpty &&
              _userAccounts.isNotEmpty) {
            _txAccount = _userAccounts.first.name;
          }
          if (_availableMonths.isNotEmpty && !_availableMonths.contains(_selectedMonthId)) {
            _selectedMonthId = _availableMonths.first;
          }
        });
      }
      await _loadMonthData(_selectedMonthId);
    } catch (e) {
      if (mounted) {
        setState(() {
          _initErrorMessage = e.toString();
          _isLoading = false;
        });
      }
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadMonthData(String monthId) async {
    if (monthId != _selectedMonthId) {
      _savedFeedScrollOffset = 0.0;
      _savedFullFeedScrollOffset = 0.0;
    }
    if (_currentBudget == null) {
      setState(() => _isLoading = true);
    }
    try {
      final budget = await widget.repository.loadMonth(monthId);
      final accounts = await widget.repository.loadAccounts();
      final categories = await widget.repository.loadCategories();
      final customIcons = await widget.repository.loadCustomIcons();
      IconCatalog.registerCustomIcons(customIcons);

      final Map<String, double> creditPaid = {};
      for (final acc in accounts) {
        if (acc.isCredit) {
          creditPaid[acc.name] = await widget.repository.getCreditPaidAmount(acc.name);
        }
      }

      if (mounted) {
        setState(() {
          _selectedMonthId = monthId;
          _currentBudget = budget;
          _userAccounts = accounts;
          _userCategories = categories;
          _creditPaidAmounts = creditPaid;
          if ((_shellMode == AppShellMode.addExpense || _shellMode == AppShellMode.addIncome) &&
              _txAccount.isEmpty &&
              _userAccounts.isNotEmpty) {
            final firstDebit = _userAccounts.firstWhere(
              (a) => !a.isCredit && !a.isArchived,
              orElse: () => _userAccounts.first,
            );
            _txAccount = firstDebit.name;
          }
          _isLoading = false;
          _animateVfdRoll = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _initErrorMessage = e.toString();
          _isLoading = false;
        });
      }
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildEmptyOrErrorView() {
    final isError = _initErrorMessage != null;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isError ? Colors.redAccent.withOpacity(0.4) : const Color(0xFF334155),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'data_folder_title'.tr(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                isError
                    ? (_initErrorMessage!.contains('Permission') || _initErrorMessage!.contains('errno = 13')
                        ? 'manage_files_permission_needed'.tr()
                        : _initErrorMessage!)
                    : 'select_or_create_folder_desc'.tr(),
                style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.4),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (isError && (_initErrorMessage!.contains('Permission') || _initErrorMessage!.contains('errno = 13'))) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  icon: const Icon(Icons.security, color: Colors.white),
                  label: Text('folder_storage_settings'.tr(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  onPressed: () async {
                    await openAppSettings();
                  },
                ),
                const SizedBox(height: 12),
              ],
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.create_new_folder_outlined, color: Colors.white, size: 20),
                label: Text(
                  'create_default_folder'.tr(),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                onPressed: () async {
                  setState(() => _isLoading = true);
                  final success = await widget.repository.createDefaultDirectory();
                  if (success) {
                    await _initData();
                  } else {
                    setState(() => _isLoading = false);
                  }
                },
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.folder_open_rounded, color: Colors.white, size: 20),
                label: Text(
                  'pick_folder_on_device'.tr(),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                onPressed: () async {
                  setState(() => _isLoading = true);
                  final success = await widget.repository.pickDirectoryOnDevice();
                  if (success) {
                    await _initData();
                  } else {
                    setState(() => _isLoading = false);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _nextMonth() {
    final idx = _availableMonths.indexOf(_selectedMonthId);
    if (idx > 0) {
      setState(() => _animateVfdRoll = true);
      _loadMonthData(_availableMonths[idx - 1]);
    }
  }

  void _prevMonth() {
    final idx = _availableMonths.indexOf(_selectedMonthId);
    if (idx != -1 && idx < _availableMonths.length - 1) {
      setState(() => _animateVfdRoll = true);
      _loadMonthData(_availableMonths[idx + 1]);
    }
  }

  void _showMonthPicker() {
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
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  'select_month'.tr(),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _availableMonths.length,
                    itemBuilder: (context, index) {
                      final m = _availableMonths[index];
                      final isSelected = m == _selectedMonthId;
                      return ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        tileColor: isSelected ? const Color(0xFF3B82F6).withOpacity(0.2) : null,
                        title: Text(
                          _formatMonthDisplay(m),
                          style: TextStyle(
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? const Color(0xFF60A5FA) : Colors.white,
                          ),
                        ),
                        trailing: isSelected ? const Icon(Icons.check, color: Color(0xFF60A5FA)) : null,
                        onTap: () {
                          Navigator.pop(ctx);
                          if (!isSelected) {
                            setState(() => _animateVfdRoll = true);
                            _loadMonthData(m);
                          }
                        },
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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF3B82F6),
              surface: Color(0xFF1E293B),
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

  // Navigation handlers within persistent shell
  void _saveFeedOffsets() {
    if (_feedScrollController.hasClients && _feedScrollController.position.haveDimensions) {
      _savedFeedScrollOffset = _feedScrollController.offset;
    }
    if (_fullFeedScrollController.hasClients && _fullFeedScrollController.position.haveDimensions) {
      _savedFullFeedScrollOffset = _fullFeedScrollController.offset;
    }
  }

  void _restoreScrollPositions() {
    void applyOffset() {
      if (!mounted) return;
      if (_shellMode == AppShellMode.home && _savedFeedScrollOffset > 0) {
        if (_feedScrollController.hasClients) {
          final maxExtent = _feedScrollController.position.maxScrollExtent;
          _feedScrollController.jumpTo(_savedFeedScrollOffset.clamp(0.0, maxExtent));
        }
      } else if (_shellMode == AppShellMode.fullTransactions && _savedFullFeedScrollOffset > 0) {
        if (_fullFeedScrollController.hasClients) {
          final maxExtent = _fullFeedScrollController.position.maxScrollExtent;
          _fullFeedScrollController.jumpTo(_savedFullFeedScrollOffset.clamp(0.0, maxExtent));
        }
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => applyOffset());
    Future.delayed(const Duration(milliseconds: 270), applyOffset);
  }

  void _startAddTransaction({required bool isExpense}) {
    _saveFeedOffsets();
    setState(() {
      _returnShellMode = _shellMode;
      _shellMode = isExpense ? AppShellMode.addExpense : AppShellMode.addIncome;
      _txIsExpense = isExpense;
      _txAmountString = '0.00';
      final defaultDebit = _userAccounts.firstWhere(
        (a) => !a.isCredit && !a.isArchived,
        orElse: () => _userAccounts.isNotEmpty ? _userAccounts.first : AccountModel(name: '', currency: 'EUR'),
      );
      _txAccount = defaultDebit.name;
      _paymentSourceAccount = '';
      _txCategory = '';
      _txSubcategory = '';
      _txIsBusiness = defaultDebit.isBusiness;
      _txBusinessPercent = 100;
      _txNoteController.clear();
      _editingTx = null;
      _editingTxIndex = null;
      _highlightAccount = false;
      _highlightCategory = false;
      _highlightType = false;
      _animateVfdRoll = true;
      _selectedDate = DateTime.now();
    });
  }

  void _startEditTransaction(TransactionItem tx, int index) {
    _saveFeedOffsets();
    AccountModel? creditAcc;
    for (final acc in _userAccounts) {
      if (acc.isCredit) {
        final target = acc.name.trim().toLowerCase();
        final cat = tx.category.trim().toLowerCase();
        final sub = tx.subcategory.trim().toLowerCase();
        final accName = tx.account.trim().toLowerCase();
        if (accName == target ||
            (sub.isNotEmpty && sub == target) ||
            cat == 'виплата за $target' ||
            cat == 'payment for $target' ||
            ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
            (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
            (cat.startsWith('payment for ') && cat.endsWith(target))) {
          creditAcc = acc;
          break;
        }
      }
    }

    setState(() {
      _returnShellMode = _shellMode;
      _shellMode = AppShellMode.editTransaction;
      _txIsExpense = tx.isExpense;
      final absAmount = tx.amount.abs();
      _txAmountString = absAmount % 1 == 0
          ? absAmount.toInt().toString()
          : absAmount.toStringAsFixed(2);

      if (creditAcc != null) {
        _txAccount = creditAcc.name;
        _paymentSourceAccount = tx.account;
        _txCategory = 'Виплата за';
        _txSubcategory = creditAcc.name;
      } else {
        _txAccount = tx.account;
        _paymentSourceAccount = '';
        _txCategory = tx.category;
        _txSubcategory = tx.subcategory;
      }

      _txNoteController.text = tx.note;
      final currentAcc = _userAccounts.firstWhere(
        (a) => a.name == tx.account,
        orElse: () => AccountModel(name: tx.account),
      );
      if (tx.businessPercent != null) {
        _txIsBusiness = tx.businessPercent! > 0;
        _txBusinessPercent = tx.businessPercent! > 0 ? tx.businessPercent! : 100;
      } else {
        _txIsBusiness = currentAcc.isBusiness;
        _txBusinessPercent = 100;
      }
      _editingTx = tx;
      _editingTxIndex = index;
      _highlightAccount = false;
      _highlightCategory = false;
      _highlightType = false;
      _animateVfdRoll = true;
      final parsedDate = DateTime.tryParse(tx.date);
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
    });
  }

  void _startAddTransfer() {
    _saveFeedOffsets();
    setState(() {
      _returnShellMode = _shellMode;
      _shellMode = AppShellMode.transferStep1;
      _fromAccount = '';
      _toAccount = '';
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _transferType = 'Трансфер коштів';
      _transferNoteController.clear();
      _editingTransfer = null;
      _editingTransferIndex = null;
      _highlightAccount = false;
      _highlightCategory = false;
      _highlightType = false;
      _animateVfdRoll = true;
      _selectedDate = DateTime.now();
    });
  }

  void _startEditTransfer(TransferItem tr, int index) {
    _saveFeedOffsets();
    setState(() {
      _returnShellMode = _shellMode;
      _shellMode = AppShellMode.transferStep1;
      final absAmount = tr.amount.abs();
      _fromAmountString = absAmount % 1 == 0
          ? absAmount.toInt().toString()
          : absAmount.toStringAsFixed(2);
      _toAmountString = tr.toAccount == '-' ? '0' : _fromAmountString;
      _fromAccount = tr.fromAccount;
      _toAccount = tr.toAccount;

      // Extract transfer type and note from description
      final parts = tr.description.split(': ');
      if (parts.length > 1) {
        _transferType = parts[0];
        _transferNoteController.text = parts.sublist(1).join(': ');
      } else {
        _transferType = tr.description.isNotEmpty ? tr.description : 'Трансфер коштів';
        _transferNoteController.clear();
      }

      _editingTransfer = tr;
      _editingTransferIndex = index;
      _highlightAccount = false;
      _highlightCategory = false;
      _highlightType = false;
      _animateVfdRoll = true;
      final parsedDate = DateTime.tryParse(tr.date);
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
    });
  }

  void _cancelToHome() {
    final wasAccountsOrCategories =
        _shellMode == AppShellMode.accounts || _shellMode == AppShellMode.categories;
    final targetMode = (_editingTx != null || _editingTransfer != null)
        ? _returnShellMode
        : AppShellMode.home;
    setState(() {
      _shellMode = targetMode;
      _returnShellMode = AppShellMode.home;
      _categoriesIsIncome = false;
      _txAmountString = '0.00';
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _editingTx = null;
      _editingTxIndex = null;
      _editingTransfer = null;
      _editingTransferIndex = null;
      _animateVfdRoll = true;
      if (targetMode == AppShellMode.home) {
        _selectedAccountFilter = null;
      }
    });
    if (wasAccountsOrCategories) {
      _loadMonthData(_selectedMonthId);
    }
    _restoreScrollPositions();
  }

  Future<void> _saveTransaction() async {
    final amount = double.tryParse(_txAmountString);
    if (amount == null || amount <= 0 || _txAccount.isEmpty || _txCategory.isEmpty) {
      if (_txAccount.isEmpty || _txCategory.isEmpty) {
        _triggerMissingHighlight(account: _txAccount.isEmpty, category: _txCategory.isEmpty);
      }
      return;
    }

    final selectedAccModel = _userAccounts.firstWhere(
      (a) => a.name == _txAccount,
      orElse: () => AccountModel(name: _txAccount, currency: 'EUR'),
    );
    final isCredit = selectedAccModel.isCredit;

    final actualAccount = isCredit
        ? (_paymentSourceAccount.isNotEmpty
            ? _paymentSourceAccount
            : _userAccounts.firstWhere((a) => !a.isCredit && !a.isArchived, orElse: () => _userAccounts.first).name)
        : _txAccount;

    final actualCategory = isCredit
        ? 'Виплата за'
        : _txCategory;

    final actualSubcategory = isCredit
        ? selectedAccModel.name
        : _txSubcategory;

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';

    final actualAccModel = _userAccounts.firstWhere(
      (a) => a.name == actualAccount,
      orElse: () => selectedAccModel,
    );

    final int? finalBusinessPercent;
    if (_txIsBusiness) {
      finalBusinessPercent = _txBusinessPercent > 0 ? _txBusinessPercent : 100;
    } else if (actualAccModel.isBusiness ||
        selectedAccModel.isBusiness ||
        isCredit ||
        (_editingTx != null &&
            ((_editingTx!.businessPercent != null && _editingTx!.businessPercent! > 0) ||
                _userAccounts.any((a) => a.name == _editingTx!.account && a.isBusiness)))) {
      finalBusinessPercent = 0;
    } else {
      finalBusinessPercent = null;
    }

    final tx = TransactionItem(
      date: dateStr,
      category: actualCategory,
      subcategory: actualSubcategory,
      account: actualAccount,
      amount: _txIsExpense ? -amount.abs() : amount.abs(),
      note: _txNoteController.text.trim(),
      currency: actualAccModel.currency,
      businessPercent: finalBusinessPercent,
    );

    if (_editingTx != null && _editingTxIndex != null) {
      await widget.repository.updateTransaction(
        monthId: targetMonthId,
        transactionIndex: _editingTxIndex!,
        oldTransaction: _editingTx!,
        newTransaction: tx,
      );
    } else {
      await widget.repository.addTransaction(
        monthId: targetMonthId,
        transaction: tx,
      );
    }

    if (isCredit && !selectedAccModel.isArchived) {
      final currentPaid = (selectedAccModel.initialPaidAmount ?? 0.0) +
          (_creditPaidAmounts[selectedAccModel.name] ?? 0.0);
      final newTotalPaid = currentPaid + amount;
      final totalCredit = selectedAccModel.totalCreditAmount ?? 0.0;
      if (totalCredit > 0 && newTotalPaid >= totalCredit) {
        final updatedAccounts = _userAccounts.map((a) {
          if (a.name == selectedAccModel.name) {
            return a.copyWith(isArchived: true);
          }
          return a;
        }).toList();
        await widget.repository.saveAccounts(updatedAccounts);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('credit_paid_congrats'.tr(params: {'name': selectedAccModel.name})),
              backgroundColor: const Color(0xFF10B981),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }

    final targetMode = _returnShellMode;
    await _loadMonthData(_selectedMonthId);
    setState(() {
      _shellMode = targetMode;
      _returnShellMode = AppShellMode.home;
      _txAmountString = '0.00';
      _paymentSourceAccount = '';
      _editingTx = null;
      _editingTxIndex = null;
      _animateVfdRoll = true;
    });
    _restoreScrollPositions();
  }

  Future<void> _deleteCurrentTransaction() async {
    if (_editingTx == null || _editingTxIndex == null) return;
    final confirm = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_tx_confirm'.tr(),
    );
    if (confirm == true) {
      final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
      await widget.repository.deleteTransaction(
        monthId: targetMonthId,
        transactionIndex: _editingTxIndex!,
        transaction: _editingTx!,
      );
      final targetMode = _returnShellMode;
      await _loadMonthData(_selectedMonthId);
      setState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _txAmountString = '0.00';
        _editingTx = null;
        _editingTxIndex = null;
        _animateVfdRoll = true;
      });
      _restoreScrollPositions();
    }
  }

  Future<void> _saveTransfer() async {
    final fromAmount = double.tryParse(_fromAmountString);
    if (fromAmount == null || fromAmount <= 0) return;

    if (_fromAccount.isEmpty) {
      _triggerMissingHighlight(account: true);
      return;
    }

    if (_toAccount.isEmpty) {
      _triggerMissingHighlight(account: true);
      return;
    }

    if (_transferType.isEmpty) {
      _triggerMissingHighlight(type: true);
      return;
    }

    if (_fromAccount == _toAccount && _toAccount != '-') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text('same_account_error'.tr()),
        ),
      );
      return;
    }

    final toAmount = double.tryParse(_toAmountString) ?? 0.0;
    if (_toAccount != '-' && toAmount <= 0) {
      return;
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    final note = _transferNoteController.text.trim();
    final description = note.isNotEmpty ? '$_transferType: $note' : _transferType;
    final finalAmount = (_toAccount == '-') ? -fromAmount.abs() : (toAmount > 0 ? toAmount.abs() : fromAmount.abs());

    final fromAcc = _userAccounts.firstWhere(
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

    if (_editingTransfer != null && _editingTransferIndex != null) {
      await widget.repository.updateTransfer(
        monthId: targetMonthId,
        transferIndex: _editingTransferIndex!,
        oldTransfer: _editingTransfer!,
        newTransfer: transfer,
      );
    } else {
      await widget.repository.addTransfer(
        monthId: targetMonthId,
        transfer: transfer,
      );
    }

    final targetMode = _returnShellMode;
    await _loadMonthData(_selectedMonthId);
    setState(() {
      _shellMode = targetMode;
      _returnShellMode = AppShellMode.home;
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _editingTransfer = null;
      _editingTransferIndex = null;
      _animateVfdRoll = true;
    });
    _restoreScrollPositions();
  }

  Future<void> _deleteCurrentTransfer() async {
    if (_editingTransfer == null || _editingTransferIndex == null) return;
    final confirm = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_transfer_confirm'.tr(),
    );
    if (confirm == true) {
      final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
      await widget.repository.deleteTransfer(
        monthId: targetMonthId,
        transferIndex: _editingTransferIndex!,
        transfer: _editingTransfer!,
      );
      final targetMode = _returnShellMode;
      await _loadMonthData(_selectedMonthId);
      setState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _fromAmountString = '0.00';
        _toAmountString = '0.00';
        _editingTransfer = null;
        _editingTransferIndex = null;
        _animateVfdRoll = true;
      });
      _restoreScrollPositions();
    }
  }

  // Numpad key handlers
  void _onTxNumpadPress(String key) {
    final isInitialZero = _txAmountString == '0.00' || _txAmountString == '0' || _txAmountString.isEmpty;
    if (key == '.' && _txAmountString.contains('.') && !isInitialZero) return;
    if (!isInitialZero && _txAmountString.contains('.')) {
      final parts = _txAmountString.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return;
    }
    if (!isInitialZero && _txAmountString.length >= 10) return;

    setState(() {
      _animateVfdRoll = false;
      if (isInitialZero) {
        if (key == '.') {
          _txAmountString = '0.';
        } else if (key == '0') {
          _txAmountString = '0.00';
        } else {
          _txAmountString = key;
        }
      } else {
        _txAmountString = _txAmountString + key;
      }
    });
  }

  void _onTxNumpadDelete() {
    if (_txAmountString.isEmpty || _txAmountString == '0.00') return;
    setState(() {
      _animateVfdRoll = false;
      if (_txAmountString.length <= 1) {
        _txAmountString = '0.00';
      } else {
        final newStr = _txAmountString.substring(0, _txAmountString.length - 1);
        _txAmountString = (newStr.isEmpty || newStr == '0') ? '0.00' : newStr;
      }
    });
  }

  void _onTxNumpadClear() {
    setState(() {
      _animateVfdRoll = true;
      _txAmountString = '0.00';
    });
  }

  void _onTransferNumpadPress(String key) {
    final currentStr = _shellMode == AppShellMode.transferStep1 ? _fromAmountString : _toAmountString;
    final isInitialZero = currentStr == '0.00' || currentStr == '0' || currentStr.isEmpty;
    if (key == '.' && currentStr.contains('.') && !isInitialZero) return;
    if (!isInitialZero && currentStr.contains('.')) {
      final parts = currentStr.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return;
    }
    if (!isInitialZero && currentStr.length >= 10) return;

    setState(() {
      _animateVfdRoll = false;
      final String newStr;
      if (isInitialZero) {
        if (key == '.') {
          newStr = '0.';
        } else if (key == '0') {
          newStr = '0.00';
        } else {
          newStr = key;
        }
      } else {
        newStr = currentStr + key;
      }
      if (_shellMode == AppShellMode.transferStep1) {
        _fromAmountString = newStr;
      } else {
        _toAmountString = newStr;
      }
    });
  }

  void _onTransferNumpadDelete() {
    final currentStr = _shellMode == AppShellMode.transferStep1 ? _fromAmountString : _toAmountString;
    if (currentStr.isEmpty || currentStr == '0.00') return;
    setState(() {
      _animateVfdRoll = false;
      final String newStr;
      if (currentStr.length <= 1) {
        newStr = '0.00';
      } else {
        final sub = currentStr.substring(0, currentStr.length - 1);
        newStr = (sub.isEmpty || sub == '0') ? '0.00' : sub;
      }
      if (_shellMode == AppShellMode.transferStep1) {
        _fromAmountString = newStr;
      } else {
        _toAmountString = newStr;
      }
    });
  }

  void _onTransferNumpadClear() {
    setState(() {
      _animateVfdRoll = true;
      if (_shellMode == AppShellMode.transferStep1) {
        _fromAmountString = '0.00';
      } else {
        _toAmountString = '0.00';
      }
    });
  }

  // Pickers for transaction entry
  void _showTxAccountPicker() {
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
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Center(
                      child: Text('select_account'.tr(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(ctx)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Builder(
                    builder: (context) {
                      final availableAccounts = _userAccounts.where((a) => !a.isArchived).toList();
                      return GridView.builder(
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
                          final isSelected = _txAccount == acc.name;
                          final isCredit = acc.isCredit;
                          final accColor = isCredit
                              ? const Color(0xFFF59E0B)
                              : (acc.isPaymentSystem
                                  ? const Color(0xFFA78BFA)
                                  : (acc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
                          final accIconId = acc.icon != null && acc.icon!.isNotEmpty
                              ? acc.icon!
                              : IconCatalog.suggestIconForName(acc.name);

                          return InkWell(
                            onTap: () {
                              _onSelectTxAccount(acc);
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
                                  AppIcon(iconId: accIconId, size: 14, color: isSelected ? Colors.white : accColor),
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

  void _onSelectTxAccount(AccountModel acc) {
    setState(() {
      _txAccount = acc.name;
      if (_editingTx == null) {
        _txIsBusiness = acc.isBusiness;
        if (acc.isBusiness) {
          _txBusinessPercent = 100;
        }
      }
      if (acc.isCredit) {
        _txIsExpense = true;
        if (acc.monthlyPayment != null && acc.monthlyPayment! > 0) {
          _txAmountString = acc.monthlyPayment!.toStringAsFixed(2);
        }
        _txCategory = 'Виплата за';
        _txSubcategory = acc.name;
        if (_paymentSourceAccount.isEmpty || _paymentSourceAccount == acc.name) {
          final firstDebit = _userAccounts.firstWhere(
            (a) => !a.isCredit && !a.isArchived,
            orElse: () => _userAccounts.first,
          );
          _paymentSourceAccount = firstDebit.name;
        }
        if (_editingTx == null) {
          final sourceAcc = _userAccounts.firstWhere(
            (a) => a.name == _paymentSourceAccount,
            orElse: () => AccountModel(name: _paymentSourceAccount),
          );
          _txIsBusiness = sourceAcc.isBusiness || acc.isBusiness;
          if (_txIsBusiness) {
            _txBusinessPercent = 100;
          }
        }
      } else {
        if (_txCategory == 'Виплата за' ||
            _txCategory.startsWith('Виплата за ') ||
            _txCategory == 'Payment for' ||
            _txCategory.startsWith('Payment for ')) {
          _txCategory = '';
          _txSubcategory = '';
        }
        _paymentSourceAccount = '';
      }
    });
  }

  void _showPaymentSourceAccountPicker() {
    final debitAccounts = _userAccounts.where((a) => !a.isCredit && !a.isArchived).toList();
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
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Center(
                      child: Text('source_account'.tr(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(ctx)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: GridView.builder(
                    shrinkWrap: true,
                    itemCount: debitAccounts.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 2.1,
                    ),
                    itemBuilder: (context, index) {
                      final acc = debitAccounts[index];
                      final isSelected = _paymentSourceAccount == acc.name;
                      final accColor = acc.isPaymentSystem
                          ? const Color(0xFFA78BFA)
                          : (acc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8));
                      final accIconId = acc.icon != null && acc.icon!.isNotEmpty
                          ? acc.icon!
                          : IconCatalog.suggestIconForName(acc.name);

                      return InkWell(
                        onTap: () {
                          setState(() {
                            _paymentSourceAccount = acc.name;
                            if (_editingTx == null) {
                              _txIsBusiness = acc.isBusiness;
                              if (_txIsBusiness) {
                                _txBusinessPercent = 100;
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
                              AppIcon(iconId: accIconId, size: 14, color: isSelected ? Colors.white : accColor),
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

  Future<void> _reloadCategoriesOnly() async {
    try {
      final categories = await widget.repository.loadCategories();
      final customIcons = await widget.repository.loadCustomIcons();
      IconCatalog.registerCustomIcons(customIcons);
      if (mounted) {
        setState(() {
          _userCategories = categories;
        });
      }
    } catch (_) {}
  }

  Future<CategoryModel?> _showCreateCategoryDialog({required bool isIncome}) async {
    final catController = TextEditingController();
    final bool selectedIsIncome = isIncome;
    String selectedIcon = isIncome ? 'cash' : 'tag';
    final formKey = GlobalKey<FormState>();
    final currentColor = selectedIsIncome ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              actionsAlignment: MainAxisAlignment.center,
              title: Center(
                child: Text(
                  selectedIsIncome ? 'new_income_category'.tr() : 'new_expense_category'.tr(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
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
                        color: currentColor,
                        fallback: Icons.category,
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedIcon,
                            previewColor: currentColor,
                            repository: widget.repository,
                          );
                          if (picked != null) {
                            setDialogState(() => selectedIcon = picked);
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: catController,
                        autofocus: true,
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: const [SentenceCapitalizationFormatter()],
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        onChanged: (text) {
                          if (selectedIcon == 'tag' || selectedIcon == 'cash') {
                            final suggested = IconCatalog.suggestIconForName(text);
                            if (suggested != 'tag' && suggested != 'cash') {
                              setDialogState(() => selectedIcon = suggested);
                            }
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'category_name'.tr(),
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
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: currentColor, width: 1.5),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'enter_name'.tr();
                          }
                          return null;
                        },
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
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: Text(
                    'cancel'.tr(),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: currentColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    minimumSize: const Size(110, 42),
                  ),
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.pop(dialogCtx, true);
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
        );
      },
    );

    if (confirmed == true && mounted) {
      final cat = catController.text.trim();
      final standardHex = ColorCatalog.hexForCategory(isIncome: selectedIsIncome);
      await widget.repository.registerCategory(
        category: cat,
        subcategory: null,
        icon: selectedIcon,
        color: standardHex,
        isIncome: selectedIsIncome,
      );
      await _reloadCategoriesOnly();
      if (_userCategories.any((c) => c.name == cat)) {
        return _userCategories.firstWhere((c) => c.name == cat);
      }
    }
    return null;
  }

  Future<CategoryModel?> _showCreateSubcategoryDialog({required CategoryModel category}) async {
    final controller = TextEditingController();
    String? selectedSubIcon;
    final formKey = GlobalKey<FormState>();
    final parentColor = category.isIncome ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    controller.addListener(() {
      final text = controller.text.trim();
      if (text.isNotEmpty) {
        final suggested = IconCatalog.suggestIconForName(text);
        if (selectedSubIcon == null) {
          selectedSubIcon = suggested;
        }
      }
    });

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              actionsAlignment: MainAxisAlignment.center,
              title: Center(
                child: Text(
                  'new_subcategory'.tr(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${'category_prefix'.tr()}: ${category.name}',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: parentColor, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 16),
                      DialogEditableIcon(
                        iconId: selectedSubIcon,
                        color: parentColor,
                        fallback: Icons.subdirectory_arrow_right,
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedSubIcon,
                            previewColor: parentColor,
                            repository: widget.repository,
                          );
                          if (picked != null) {
                            setDialogState(() => selectedSubIcon = picked);
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: controller,
                        autofocus: true,
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: const [SentenceCapitalizationFormatter()],
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'subcategory_name'.tr(),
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
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: parentColor, width: 1.5),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'enter_name'.tr();
                          }
                          return null;
                        },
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
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: Text(
                    'cancel'.tr(),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: parentColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    minimumSize: const Size(110, 42),
                  ),
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.pop(dialogCtx, true);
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
        );
      },
    );

    if (confirmed == true && mounted) {
      final newSub = controller.text.trim();
      await widget.repository.registerCategory(
        category: category.name,
        subcategory: newSub,
        subcategoryIcon: selectedSubIcon,
        subcategoryColor: ColorCatalog.hexForCategory(isIncome: category.isIncome),
        isIncome: category.isIncome,
      );
      await _reloadCategoriesOnly();
      if (_userCategories.any((c) => c.name == category.name)) {
        return _userCategories.firstWhere((c) => c.name == category.name);
      }
    }
    return null;
  }

  void _showTxCategoryPicker({CategoryModel? initialCategory}) {
    if (_userAccounts.any((a) => a.name == _txAccount && a.isCredit)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('credit_auto_category_hint'.tr()),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        CategoryModel? selectedCategoryForSub = initialCategory;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            final availableCategories = _userCategories.where((c) => c.isIncome == !_txIsExpense).toList();
            final themeColor = _txIsExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);

            return PopScope(
              canPop: selectedCategoryForSub == null,
              onPopInvokedWithResult: (didPop, result) {
                if (!didPop && selectedCategoryForSub != null) {
                  setSheetState(() {
                    selectedCategoryForSub = null;
                  });
                }
              },
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.85,
                ),
                child: SafeArea(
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
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            if (selectedCategoryForSub != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: IconButton(
                                  key: const ValueKey('subcategory_picker_back_button'),
                                  icon: const Icon(Icons.arrow_back, color: Colors.white70),
                                  onPressed: () {
                                    setSheetState(() {
                                      selectedCategoryForSub = null;
                                    });
                                  },
                                ),
                              ),
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 48.0),
                                child: Text(
                                  selectedCategoryForSub == null
                                      ? (_txIsExpense ? 'select_expense_category'.tr() : 'select_income_category'.tr())
                                      : '${'subcategory_prefix'.tr()}: ${selectedCategoryForSub!.name}',
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                icon: const Icon(Icons.close, color: Colors.white70),
                                onPressed: () => Navigator.pop(ctx),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (selectedCategoryForSub == null)
                          Flexible(
                            child: GridView.builder(
                              shrinkWrap: true,
                              itemCount: availableCategories.length + 1,
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 1.0,
                              ),
                              itemBuilder: (context, index) {
                                if (index == availableCategories.length) {
                                  return InkWell(
                                    key: const ValueKey('add_category_grid_tile'),
                                    onTap: () async {
                                      final newCat = await _showCreateCategoryDialog(isIncome: !_txIsExpense);
                                      if (newCat != null) {
                                        setSheetState(() {});
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0F172A),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: themeColor.withOpacity(0.5),
                                          width: 1,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.add_rounded, size: 24, color: themeColor),
                                            const SizedBox(height: 4),
                                            Text(
                                              'add_category_tile'.tr(),
                                              textAlign: TextAlign.center,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 10.5,
                                                color: Colors.white70,
                                                height: 1.1,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                final cat = availableCategories[index];
                                final isSelected = _txCategory == cat.name;
                                final catIconId = cat.icon != null && cat.icon!.isNotEmpty
                                    ? cat.icon!
                                    : (_txIsExpense ? 'arrow-down' : 'arrow-up');

                                return InkWell(
                                  onTap: () {
                                    if (cat.subcategories.isNotEmpty) {
                                      setSheetState(() {
                                        selectedCategoryForSub = cat;
                                      });
                                    } else {
                                      setState(() {
                                        _txCategory = cat.name;
                                        _txSubcategory = '';
                                      });
                                      Navigator.pop(ctx);
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected ? themeColor.withOpacity(0.25) : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? themeColor : themeColor.withOpacity(0.3),
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Stack(
                                      children: [
                                        Center(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                AppIcon(iconId: catIconId, size: 22, color: themeColor),
                                                const SizedBox(height: 4),
                                                Text(
                                                  cat.name,
                                                  textAlign: TextAlign.center,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                                    fontSize: 11.0,
                                                    color: isSelected ? Colors.white : Colors.white70,
                                                    height: 1.1,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (cat.subcategories.isNotEmpty)
                                          Positioned(
                                            right: 0,
                                            bottom: -2,
                                            child: Icon(
                                              Icons.keyboard_arrow_down_rounded,
                                              key: ValueKey('category_has_subcategories_${cat.name}'),
                                              size: 26,
                                              color: isSelected ? themeColor : themeColor.withOpacity(0.3),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        else ...[
                          Flexible(
                            child: GridView.builder(
                              shrinkWrap: true,
                              itemCount: selectedCategoryForSub!.subcategoryItems.length + 2,
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 1.0,
                              ),
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  final isSelected = _txCategory == selectedCategoryForSub!.name && _txSubcategory.isEmpty;
                                  return InkWell(
                                    onTap: () {
                                      setState(() {
                                        _txCategory = selectedCategoryForSub!.name;
                                        _txSubcategory = '';
                                      });
                                      Navigator.pop(ctx);
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: isSelected ? themeColor.withOpacity(0.25) : const Color(0xFF0F172A),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isSelected ? themeColor : Colors.white24,
                                          width: isSelected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.remove_circle_outline, size: 22, color: isSelected ? themeColor : Colors.white60),
                                          const SizedBox(height: 4),
                                          Text(
                                            'without_subcat'.tr(),
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                              fontSize: 10.5,
                                              color: isSelected ? Colors.white : Colors.white70,
                                              height: 1.1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }

                                if (index == selectedCategoryForSub!.subcategoryItems.length + 1) {
                                  return InkWell(
                                    key: const ValueKey('add_subcategory_grid_tile'),
                                    onTap: () async {
                                      final updatedCat = await _showCreateSubcategoryDialog(category: selectedCategoryForSub!);
                                      if (updatedCat != null) {
                                        setSheetState(() {
                                          selectedCategoryForSub = updatedCat;
                                        });
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0F172A),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: themeColor.withOpacity(0.5),
                                          width: 1,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.add_rounded, size: 24, color: themeColor),
                                            const SizedBox(height: 4),
                                            Text(
                                              'add_subcategory_tile'.tr(),
                                              textAlign: TextAlign.center,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 10.0,
                                                color: Colors.white70,
                                                height: 1.1,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                final sub = selectedCategoryForSub!.subcategoryItems[index - 1];
                                final isSelected = _txCategory == selectedCategoryForSub!.name && _txSubcategory == sub.name;
                                final subIconId = sub.icon != null && sub.icon!.isNotEmpty
                                    ? sub.icon!
                                    : (selectedCategoryForSub!.icon ?? (_txIsExpense ? 'arrow-down' : 'arrow-up'));

                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _txCategory = selectedCategoryForSub!.name;
                                      _txSubcategory = sub.name;
                                    });
                                    Navigator.pop(ctx);
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected ? themeColor.withOpacity(0.25) : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? themeColor : themeColor.withOpacity(0.3),
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        AppIcon(iconId: subIconId, size: 22, color: themeColor),
                                        const SizedBox(height: 4),
                                        Text(
                                          sub.name,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                            fontSize: 11.0,
                                            color: isSelected ? Colors.white : Colors.white70,
                                            height: 1.1,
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
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }


  Future<void> _showTxNoteDialog() async {
    final noteCtrl = TextEditingController(text: _txNoteController.text);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        title: Center(
          child: Text(
            'comment'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: noteCtrl,
            autofocus: true,
            minLines: 5,
            maxLines: 5,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: const [SentenceCapitalizationFormatter()],
            style: const TextStyle(color: Colors.white, fontSize: 15),
            buildCounter: (context, {required currentLength, required isFocused, maxLength}) => Text(
              '$currentLength / $maxLength',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            decoration: AppDialog.inputDecoration(
              hintText: 'enter_comment'.tr(),
              focusedBorderColor: const Color(0xFF818CF8),
            ),
          ),
        ),
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx),
          ),
          AppDialog.primaryButton(
            text: 'done'.tr(),
            backgroundColor: const Color(0xFF818CF8),
            onPressed: () {
              final cleanText = noteCtrl.text.replaceAll('\r', '').replaceAll('\n', ' ').trim();
              _txNoteController.text = cleanText;
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  // Pickers for transfer entry
  void _showTransferAccountPicker({required bool isFrom}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final availableAccounts = isFrom
            ? _userAccounts.where((a) => !a.isCredit && !a.isArchived).toList()
            : _userAccounts.where((a) => a.name != _fromAccount && !a.isCredit && !a.isArchived).toList();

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
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Center(
                      child: Text(
                        isFrom ? 'select_account_from'.tr() : 'select_account_to'.tr(),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(ctx)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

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
                    title: Text('without_account_card'.tr(), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                    subtitle: Text(
                      'without_account_desc'.tr(),
                      style: const TextStyle(fontSize: 11, color: Colors.white54),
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
                      final accColor = acc.isPaymentSystem
                          ? const Color(0xFFA78BFA)
                          : (acc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8));
                      final accIconId = acc.icon != null && acc.icon!.isNotEmpty
                          ? acc.icon!
                          : IconCatalog.suggestIconForName(acc.name);

                      return InkWell(
                        onTap: () {
                          setState(() {
                            if (isFrom) {
                              _fromAccount = acc.name;
                              if (_toAccount == _fromAccount) {
                                _toAccount = '';
                              }
                            } else {
                              _toAccount = acc.name;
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
                              AppIcon(iconId: accIconId, size: 14, color: isSelected ? Colors.white : accColor),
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
    final typeMap = {
      'Трансфер коштів': 'transfer_type_funds'.tr(),
      'Продаж валюти': 'transfer_type_exchange'.tr(),
      'Отримання готівки': 'transfer_type_withdrawal'.tr(),
      'Поповнення рахунку': 'transfer_type_topup'.tr(),
    };
    final types = typeMap.keys.toList();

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
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Center(
                      child: Text('select_transfer_type'.tr(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(ctx)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final t in types)
                  ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    tileColor: _transferType == t ? const Color(0xFF3B82F6).withOpacity(0.2) : null,
                    leading: const TransferIcon(size: 22, color: Color(0xFF60A5FA)),
                    title: Text(typeMap[t] ?? t, style: TextStyle(fontWeight: _transferType == t ? FontWeight.bold : FontWeight.normal, color: Colors.white)),
                    trailing: _transferType == t ? const Icon(Icons.check, color: Color(0xFF60A5FA)) : null,
                    onTap: () {
                      setState(() => _transferType = t);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showTransferNoteDialog() async {
    final noteCtrl = TextEditingController(text: _transferNoteController.text);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        title: Center(
          child: Text(
            'comment_transfer'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: noteCtrl,
            autofocus: true,
            minLines: 5,
            maxLines: 5,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: const [SentenceCapitalizationFormatter()],
            style: const TextStyle(color: Colors.white, fontSize: 15),
            buildCounter: (context, {required currentLength, required isFocused, maxLength}) => Text(
              '$currentLength / $maxLength',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            decoration: AppDialog.inputDecoration(
              hintText: 'enter_comment'.tr(),
              focusedBorderColor: const Color(0xFF818CF8),
            ),
          ),
        ),
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx),
          ),
          AppDialog.primaryButton(
            text: 'done'.tr(),
            backgroundColor: const Color(0xFF818CF8),
            onPressed: () {
              final cleanText = noteCtrl.text.replaceAll('\r', '').replaceAll('\n', ' ').trim();
              _transferNoteController.text = cleanText;
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  // Subline calculation widgets
  Widget _buildHomeSubline(MonthlyBudget? budget) {
    if (budget == null) return const SizedBox();
    const incomeColor = Color(0xFF10B981);
    const expenseColor = Color(0xFFEF4444);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.north_east,
              size: 20,
              color: incomeColor,
              shadows: VfdDisplay.createSublineGlow(incomeColor),
            ),
            const SizedBox(width: 4),
            Text(
              '${budget.totalIncomeEur.abs().toStringAsFixed(2)} €',
              style: TextStyle(
                color: incomeColor,
                fontWeight: FontWeight.w700,
                fontSize: 20,
                shadows: VfdDisplay.createSublineGlow(incomeColor),
              ),
            ),
          ],
        ),
        const SizedBox(width: 24),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.south_east,
              size: 20,
              color: expenseColor,
              shadows: VfdDisplay.createSublineGlow(expenseColor),
            ),
            const SizedBox(width: 4),
            Text(
              '${budget.totalExpenseEur.abs().toStringAsFixed(2)} €',
              style: TextStyle(
                color: expenseColor,
                fontWeight: FontWeight.w700,
                fontSize: 20,
                shadows: VfdDisplay.createSublineGlow(expenseColor),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTxBalanceSubline({required bool isExpense}) {
    if (_txAccount.isEmpty) {
      return InkWell(
        onTap: _showTxAccountPicker,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
          child: Text(
            'account_not_selected'.tr(),
            style: const TextStyle(color: Colors.white54, fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    final double entered = double.tryParse(_txAmountString) ?? 0.0;
    final double closing = _currentBudget?.closingBalances[_txAccount] ?? 0.0;
    final double projected = isExpense ? (closing - entered) : (closing + entered);

    final accModel = _userAccounts.firstWhere(
      (a) => a.name == _txAccount,
      orElse: () => AccountModel(name: _txAccount, currency: 'EUR'),
    );
    final curr = accModel.currency == 'USD' ? '\$' : '€';
    final sign = projected >= 0 ? '' : '-';
    final color = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          isExpense ? Icons.south_west : Icons.north_east,
          size: 20,
          color: color,
          shadows: VfdDisplay.createSublineGlow(color),
        ),
        const SizedBox(width: 4),
        Text(
          '$sign${projected.abs().toStringAsFixed(2)} $curr',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            shadows: VfdDisplay.createSublineGlow(color),
          ),
        ),
      ],
    );
  }

  Widget _buildTransferStep1Subline() {
    if (_fromAccount.isEmpty) {
      return InkWell(
        onTap: () => _showTransferAccountPicker(isFrom: true),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
          child: Text(
            'account_not_selected'.tr(),
            style: const TextStyle(color: Colors.white54, fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    final double entered = double.tryParse(_fromAmountString) ?? 0.0;
    final double closing = _currentBudget?.closingBalances[_fromAccount] ?? 0.0;
    final double projected = closing - entered;

    final accModel = _userAccounts.firstWhere(
      (a) => a.name == _fromAccount,
      orElse: () => AccountModel(name: _fromAccount, currency: 'EUR'),
    );
    final curr = accModel.currency == 'USD' ? '\$' : '€';
    final sign = projected >= 0 ? '' : '-';
    const color = Color(0xFF3B82F6);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.south_west,
          size: 20,
          color: color,
          shadows: VfdDisplay.createSublineGlow(color),
        ),
        const SizedBox(width: 4),
        Text(
          '$sign${projected.abs().toStringAsFixed(2)} $curr',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            shadows: VfdDisplay.createSublineGlow(color),
          ),
        ),
      ],
    );
  }

  Widget _buildTransferStep2Subline() {
    if (_toAccount.isEmpty) {
      return InkWell(
        onTap: () => _showTransferAccountPicker(isFrom: false),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
          child: Text(
            'account_not_selected'.tr(),
            style: const TextStyle(color: Colors.white54, fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    if (_toAccount == '-') {
      return Text(
        'without_crediting'.tr(),
        style: const TextStyle(color: Colors.amberAccent, fontSize: 17, fontWeight: FontWeight.w600),
      );
    }

    final double entered = double.tryParse(_toAmountString) ?? 0.0;
    final double closing = _currentBudget?.closingBalances[_toAccount] ?? 0.0;
    final double projected = closing + entered;

    final accModel = _userAccounts.firstWhere(
      (a) => a.name == _toAccount,
      orElse: () => AccountModel(name: _toAccount, currency: 'EUR'),
    );
    final curr = accModel.currency == 'USD' ? '\$' : '€';
    final sign = projected >= 0 ? '' : '-';
    const color = Color(0xFF3B82F6);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.north_east,
          size: 20,
          color: color,
          shadows: VfdDisplay.createSublineGlow(color),
        ),
        const SizedBox(width: 4),
        Text(
          '$sign${projected.abs().toStringAsFixed(2)} $curr',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            shadows: VfdDisplay.createSublineGlow(color),
          ),
        ),
      ],
    );
  }

  // Persistent header: Date Selector Bar (Always at top, text only)
  Widget _buildPersistentDateBar() {
    final bool isHome = _shellMode == AppShellMode.home;
    final String dateText = isHome
        ? _formatMonthDisplay(_selectedMonthId)
        : _formatDateDisplay(_selectedDate);

    final bool canPrev = isHome
        ? _availableMonths.indexOf(_selectedMonthId) < _availableMonths.length - 1
        : true;
    final bool canNext = isHome
        ? _availableMonths.indexOf(_selectedMonthId) > 0
        : true;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: isHome ? 'previous_month'.tr() : 'previous_day'.tr(),
            onPressed: canPrev
                ? () {
                    if (isHome) {
                      _prevMonth();
                    } else {
                      setState(() {
                        _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                      });
                    }
                  }
                : null,
          ),
          InkWell(
            onTap: () {
              if (isHome) {
                _showMonthPicker();
              } else {
                _pickDate();
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                dateText,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: isHome ? 'next_month'.tr() : 'next_day'.tr(),
            onPressed: canNext
                ? () {
                    if (isHome) {
                      _nextMonth();
                    } else {
                      setState(() {
                        _selectedDate = _selectedDate.add(const Duration(days: 1));
                      });
                    }
                  }
                : null,
          ),
        ],
      ),
    );
  }

  double _calculateTotalEur(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    final accountBalances = _getOrderedAccountBalances(budget);
    double totalEur = 0.0;
    for (final acc in accountBalances) {
      if (acc.isCredit) continue;
      if (acc.currency != 'USD') {
        totalEur += acc.balance;
      }
    }
    return totalEur;
  }

  // Persistent header: VFD Card (Always at the exact same location)
  Widget _buildPersistentVfdCard(MonthlyBudget? budget) {
    final Color currentAccentColor;
    final dynamic currentVfdValue;
    final Widget sublineWidget;

    switch (_shellMode) {
      case AppShellMode.home:
        final net = budget?.netResultEur ?? 0.0;
        final totalEur = _calculateTotalEur(budget);
        final displayVal = _showTotalBalanceOnVfd ? totalEur : net;
        currentAccentColor = displayVal >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444);
        currentVfdValue = displayVal;
        sublineWidget = _buildHomeSubline(budget);
        break;

      case AppShellMode.addExpense:
        currentAccentColor = const Color(0xFFEF4444);
        currentVfdValue = (_txAmountString.isEmpty || _txAmountString == '0.00') ? '0.00' : _txAmountString;
        sublineWidget = _buildTxBalanceSubline(isExpense: true);
        break;

      case AppShellMode.addIncome:
        currentAccentColor = const Color(0xFF10B981);
        currentVfdValue = (_txAmountString.isEmpty || _txAmountString == '0.00') ? '0.00' : _txAmountString;
        sublineWidget = _buildTxBalanceSubline(isExpense: false);
        break;

      case AppShellMode.editTransaction:
        currentAccentColor = _txIsExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);
        currentVfdValue = (_txAmountString.isEmpty || _txAmountString == '0.00') ? '0.00' : _txAmountString;
        sublineWidget = _buildTxBalanceSubline(isExpense: _txIsExpense);
        break;

      case AppShellMode.transferStep1:
        currentAccentColor = const Color(0xFF3B82F6);
        currentVfdValue = (_fromAmountString.isEmpty || _fromAmountString == '0.00') ? '0.00' : _fromAmountString;
        sublineWidget = _buildTransferStep1Subline();
        break;

      case AppShellMode.transferStep2:
        currentAccentColor = const Color(0xFF3B82F6);
        currentVfdValue = (_toAmountString.isEmpty || _toAmountString == '0.00') ? '0.00' : _toAmountString;
        sublineWidget = _buildTransferStep2Subline();
        break;

      case AppShellMode.accounts:
      case AppShellMode.categories:
      case AppShellMode.fullTransactions:
        currentAccentColor = const Color(0xFF6366F1);
        currentVfdValue = 0.0;
        sublineWidget = const SizedBox.shrink();
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: const Color(0xFF090D16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: currentAccentColor.withOpacity(0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: currentAccentColor.withOpacity(0.12),
              blurRadius: 24,
              spreadRadius: 1,
            ),
            const BoxShadow(
              color: Colors.black54,
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('persistent_vfd_card_touch_area'),
            borderRadius: BorderRadius.circular(16),
            splashColor: currentAccentColor.withOpacity(0.12),
            highlightColor: currentAccentColor.withOpacity(0.06),
            onTap: _shellMode == AppShellMode.home
                ? () {
                    setState(() {
                      _animateVfdRoll = true;
                      _showTotalBalanceOnVfd = !_showTotalBalanceOnVfd;
                    });
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 30.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: currentAccentColor),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    builder: (context, animatedColor, child) {
                      return RollingVfdDisplay(
                        value: currentVfdValue,
                        fontSize: 72,
                        color: animatedColor ?? currentAccentColor,
                        letterSpacing: 2.0,
                        rollOnChange: _animateVfdRoll,
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 28,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: sublineWidget,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onTransferStep1Next() {
    if (_fromAccount.isEmpty) {
      _triggerMissingHighlight(account: true);
      return;
    }
    setState(() {
      if (_toAccount == _fromAccount) {
        _toAccount = '';
      }
      if (_toAccount != '-' && (_toAmountString.isEmpty || _toAmountString == '0.00')) {
        _toAmountString = _fromAmountString;
      }
      _shellMode = AppShellMode.transferStep2;
    });
  }

  // Bottom views depending on active shell mode
  Widget _buildCurrentBottomView(MonthlyBudget? budget) {
    switch (_shellMode) {
      case AppShellMode.home:
        return _buildHomeDashboardView(budget!);

      case AppShellMode.addExpense:
      case AppShellMode.addIncome:
      case AppShellMode.editTransaction:
        final isCreditAcc = _userAccounts.any((a) => a.name == _txAccount && a.isCredit);
        return TransactionInputPanel(
          key: const ValueKey('tx_input_panel'),
          isExpense: _txIsExpense,
          isEditing: _editingTx != null,
          selectedAccount: _txAccount,
          selectedCategory: _txCategory,
          selectedSubcategory: _txSubcategory,
          note: _txNoteController.text,
          amountString: _txAmountString,
          highlightAccount: _highlightAccount,
          highlightCategory: _highlightCategory,
          blinkAnimation: _blinkAnimation,
          accounts: _userAccounts,
          categories: _userCategories,
          isCreditAccount: isCreditAcc,
          paymentSourceAccount: _paymentSourceAccount,
          onPickPaymentSourceAccount: _showPaymentSourceAccountPicker,
          onPickAccount: _showTxAccountPicker,
          onPickCategory: _showTxCategoryPicker,
          onAddNote: _showTxNoteDialog,
          onClearNote: () => setState(() => _txNoteController.clear()),
          onKeyPress: _onTxNumpadPress,
          onDelete: _onTxNumpadDelete,
          onClear: _onTxNumpadClear,
          onSubmit: _saveTransaction,
          showSubmitButton: false,
          isBusiness: _txIsBusiness,
          businessPercent: _txBusinessPercent,
          onToggleBusiness: (val) {
            setState(() {
              _txIsBusiness = val;
              if (val && _txBusinessPercent == 0) _txBusinessPercent = 100;
            });
          },
          onChangeBusinessPercent: (pct) {
            setState(() => _txBusinessPercent = pct);
          },
        );

      case AppShellMode.transferStep1:
        return TransferInputPanel(
          key: const ValueKey('transfer_step1_panel'),
          step: 1,
          isEditing: _editingTransfer != null,
          fromAccount: _fromAccount,
          toAccount: _toAccount,
          fromAmountString: _fromAmountString,
          toAmountString: _toAmountString,
          selectedType: _transferType,
          note: _transferNoteController.text,
          accounts: _userAccounts,
          highlightAccount: _highlightAccount,
          highlightType: _highlightType,
          blinkAnimation: _blinkAnimation,
          onPickAccount: () => _showTransferAccountPicker(isFrom: true),
          onAddNote: _showTransferNoteDialog,
          onClearNote: () => setState(() => _transferNoteController.clear()),
          onKeyPress: _onTransferNumpadPress,
          onDelete: _onTransferNumpadDelete,
          onClear: _onTransferNumpadClear,
          onNext: _onTransferStep1Next,
          showActionButton: false,
        );

      case AppShellMode.transferStep2:
        return TransferInputPanel(
          key: const ValueKey('transfer_step2_panel'),
          step: 2,
          isEditing: _editingTransfer != null,
          fromAccount: _fromAccount,
          toAccount: _toAccount,
          fromAmountString: _fromAmountString,
          toAmountString: _toAmountString,
          selectedType: _transferType,
          note: _transferNoteController.text,
          accounts: _userAccounts,
          highlightAccount: _highlightAccount,
          highlightType: _highlightType,
          blinkAnimation: _blinkAnimation,
          onPickAccount: () => _showTransferAccountPicker(isFrom: false),
          onPickType: _showTransferTypePicker,
          onAddNote: _showTransferNoteDialog,
          onClearNote: () => setState(() => _transferNoteController.clear()),
          onKeyPress: _onTransferNumpadPress,
          onDelete: _onTransferNumpadDelete,
          onClear: _onTransferNumpadClear,
          onSubmit: _saveTransfer,
          showActionButton: false,
        );

      case AppShellMode.accounts:
      case AppShellMode.categories:
      case AppShellMode.fullTransactions:
        return const SizedBox.shrink();
    }
  }

  // Normal Home Dashboard View (Accounts chips, filters, feed)
  Widget _buildHomeDashboardView(MonthlyBudget budget) {
    final accountBalances = _getOrderedAccountBalances(budget);
    final feedItems = _buildFeedItems(budget);

    double totalEur = 0.0;
    double totalUsd = 0.0;
    bool hasUsd = false;

    for (final acc in accountBalances) {
      if (acc.isCredit) continue;
      if (acc.currency == 'USD') {
        totalUsd += acc.balance;
        hasUsd = true;
      } else {
        totalEur += acc.balance;
      }
    }
    final bool showUsd = hasUsd && totalUsd.abs() > 0.0001;

    return Column(
      key: const ValueKey('home_dashboard_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 12px top spacing from persistent VFD display
        const SizedBox(height: 12),

        // Account Balances Section (Grid of account buttons + centered totals below)
        Padding(
          key: const ValueKey('accounts_summary_section'),
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final hasMoreThanThree = accountBalances.length > 3;
                    final displayedAccounts = (hasMoreThanThree && !_isAccountsExpanded)
                        ? accountBalances.sublist(0, 3)
                        : accountBalances;

                    final cardWidth = (constraints.maxWidth - 16) / 3;
                    const cardHeight = 52.0;
                    final aspectRatio = (cardWidth / cardHeight).clamp(1.2, 6.0);

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: displayedAccounts.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: aspectRatio,
                      ),
                      itemBuilder: (context, index) {
                        final acc = displayedAccounts[index];
                        final isCredit = acc.isCredit;
                        final accColor = isCredit
                            ? const Color(0xFFF59E0B)
                            : (acc.isPaymentSystem
                                ? const Color(0xFFA78BFA)
                                : (acc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
                        final accIconId = acc.icon != null && acc.icon!.isNotEmpty
                            ? acc.icon!
                            : IconCatalog.suggestIconForName(acc.name);
                        final curr = acc.currency == 'USD' ? '\$' : '€';

                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedAccountFilter = acc.name;
                                _shellMode = AppShellMode.fullTransactions;
                              });
                              if (_fullFeedScrollController.hasClients) {
                                _fullFeedScrollController.jumpTo(0.0);
                              }
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: accColor.withOpacity(0.35)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Opacity(
                                    opacity: 0.85,
                                    child: AppIcon(
                                      iconId: accIconId,
                                      size: 24,
                                      color: accColor,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          acc.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                            height: 1.15,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            isCredit
                                                ? '${(acc.remainingDebt ?? acc.balance).toStringAsFixed(2)} $curr'
                                                : '${acc.balance.toStringAsFixed(2)} $curr',
                                            maxLines: 1,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: accColor,
                                              height: 1.15,
                                              shadows: [
                                                Shadow(color: accColor.withOpacity(0.6), blurRadius: 4.0),
                                                Shadow(color: accColor.withOpacity(0.25), blurRadius: 8.0),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              // Totals on the left, flat arrow toggle on the right
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${totalEur.toStringAsFixed(2)} €',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                      if (showUsd) ...[
                        const SizedBox(width: 16),
                        Text(
                          '${totalUsd.toStringAsFixed(2)} \$',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF38BDF8),
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (accountBalances.length > 3)
                    InkWell(
                      key: const ValueKey('toggle_accounts_expansion_button'),
                      onTap: () {
                        setState(() {
                          _isAccountsExpanded = !_isAccountsExpanded;
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Icon(
                          _isAccountsExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                          color: const Color(0xFF38BDF8),
                          size: 26,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        // 12px bottom spacing before filter tabs
        const SizedBox(height: 12),

        // Universal folder tabs bar and feed with 2px overlap into tabs baseline & bottom bar
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Transactions & transfers feed flush with tabs baseline,
              // extending 2px up under the tabs and 2px down under the bottom buttons bar
              Positioned(
                top: 42.0 - 2.0,
                left: 0,
                right: 0,
                bottom: -2.0,
                child: feedItems.isEmpty
                    ? Center(child: Text('no_transactions_filter'.tr(), style: const TextStyle(color: Colors.white54)))
                    : _FeedWithFadingEdges(
                        scrollController: _feedScrollController,
                        minHeight: 20.0,
                        maxHeight: 64.0,
                        child: ListView.builder(
                          key: const PageStorageKey('home_feed_list_key'),
                          controller: _feedScrollController,
                          padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 14.0),
                          itemCount: feedItems.length,
                          itemBuilder: (context, index) {
                            final item = feedItems[index];
                            if (item is _TransactionFeedItem) {
                              return _buildTransactionCard(item.transaction, item.index);
                            } else if (item is _TransferFeedItem) {
                              return _buildTransferCard(item.transfer, item.index);
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ),
              ),

              // Universal folder tabs bar (All, Expense, Income, Transfer) rendered on top
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 42.0,
                child: Container(
                  color: const Color(0xFF171A24),
                  child: _buildFilterTabBar(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Full screen transaction feed view displayed when tapping on the active filter tab.
  Widget _buildFullTransactionsView(MonthlyBudget budget) {
    final feedItems = _buildFeedItems(budget);

    return Container(
      key: const ValueKey('full_transactions_view'),
      color: const Color(0xFF171A24),
      child: feedItems.isEmpty
          ? Center(
              child: Text(
                'no_transactions_filter'.tr(),
                style: const TextStyle(color: Colors.white54, fontSize: 15),
              ),
            )
          : Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: -2.0,
                  left: 0,
                  right: 0,
                  bottom: -2.0,
                  child: _FeedWithFadingEdges(
                    scrollController: _fullFeedScrollController,
                    minHeight: 20.0,
                    maxHeight: 64.0,
                    child: ListView.builder(
                      key: const PageStorageKey('full_feed_list_key'),
                      controller: _fullFeedScrollController,
                      padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 16.0),
                      itemCount: feedItems.length,
                      itemBuilder: (context, index) {
                        final item = feedItems[index];
                        if (item is _TransactionFeedItem) {
                          return _buildTransactionCard(item.transaction, item.index);
                        } else if (item is _TransferFeedItem) {
                          return _buildTransferCard(item.transfer, item.index);
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterTabBar() {
    final tabs = [
      _FilterTabItem(
        key: 'all',
        icon: Icons.format_list_bulleted_rounded,
        color: const Color(0x40FFFFFF),
        tooltip: 'all'.tr(),
      ),
      _FilterTabItem(
        key: 'expense',
        icon: Icons.south_east,
        color: const Color(0xFFEF4444),
        tooltip: 'expenses'.tr(),
      ),
      _FilterTabItem(
        key: 'income',
        icon: Icons.north_east,
        color: const Color(0xFF10B981),
        tooltip: 'income'.tr(),
      ),
      _FilterTabItem(
        key: 'transfer',
        icon: Icons.swap_horiz,
        color: const Color(0xFF3B82F6),
        tooltip: 'transfers'.tr(),
      ),
    ];

    final selectedIndex = tabs.indexWhere((t) => t.key == _selectedFilter).clamp(0, tabs.length - 1);
    const double tabHeight = 42.0;
    const double gap = 8.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalWidth = constraints.maxWidth;
          return SizedBox(
            height: tabHeight,
            width: totalWidth,
            child: Stack(
              children: [
                // 1. Custom painter drawing the folder tab contours and branching baseline
                Positioned.fill(
                  child: CustomPaint(
                    painter: _FolderTabsPainter(
                      selectedIndex: selectedIndex,
                      hoveredIndex: _hoveredTabIndex,
                      tabColors: tabs.map((t) => t.color).toList(),
                      gap: gap,
                      radius: 10.0,
                    ),
                  ),
                ),

                // 2. Interactive Row of icons and tap handlers
                Row(
                  children: [
                    for (int i = 0; i < tabs.length; i++) ...[
                      if (i > 0) const SizedBox(width: gap),
                      Expanded(
                        child: Tooltip(
                          message: tabs[i].tooltip,
                          child: Material(
                            color: Colors.transparent,
                            child: Builder(
                              builder: (context) {
                                final tabAccentColor = tabs[i].key == 'all' ? Colors.white : tabs[i].color;
                                final isSelected = i == selectedIndex;
                                final isHovered = i == _hoveredTabIndex;
                                final isLit = isSelected || isHovered;

                                final iconColor = isLit
                                    ? tabAccentColor
                                    : (tabs[i].key == 'all'
                                        ? Colors.white38
                                        : tabs[i].color.withOpacity(0.35));

                                final iconShadows = isLit
                                    ? VfdDisplay.createSublineGlow(tabAccentColor)
                                    : null;

                                return InkWell(
                                  key: ValueKey('filter_${tabs[i].key}'),
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                  hoverColor: tabAccentColor.withOpacity(0.12),
                                  splashColor: tabAccentColor.withOpacity(0.24),
                                  highlightColor: tabAccentColor.withOpacity(0.12),
                                  onHover: (hovering) {
                                    if ((_hoveredTabIndex == i) != hovering) {
                                      setState(() {
                                        _hoveredTabIndex = hovering ? i : null;
                                      });
                                    }
                                  },
                                  onTap: () {
                                    if (_selectedFilter != tabs[i].key) {
                                      setState(() => _selectedFilter = tabs[i].key);
                                      if (_feedScrollController.hasClients) {
                                        _feedScrollController.jumpTo(0.0);
                                      }
                                    } else {
                                      setState(() {
                                        _selectedAccountFilter = null;
                                        _shellMode = AppShellMode.fullTransactions;
                                      });
                                      if (_fullFeedScrollController.hasClients) {
                                        _fullFeedScrollController.jumpTo(0.0);
                                      }
                                    }
                                  },
                                  child: SizedBox(
                                    height: tabHeight,
                                    child: Center(
                                      child: tabs[i].key == 'transfer'
                                          ? TransferIcon(
                                              size: 20,
                                              color: iconColor,
                                              shadows: iconShadows,
                                            )
                                          : Icon(
                                              tabs[i].icon,
                                              size: 20,
                                              color: iconColor,
                                              shadows: iconShadows,
                                            ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<_AccountDisplayItem> _getOrderedAccountBalances(MonthlyBudget budget) {
    final closing = budget.closingBalances;
    final list = <_AccountDisplayItem>[];
    final addedNames = <String>{};

    for (final acc in _userAccounts) {
      if (acc.isArchived) continue;
      if (acc.isCredit) {
        final paidFromMonths = _creditPaidAmounts[acc.name] ?? 0.0;
        final totalPaid = (acc.initialPaidAmount ?? 0.0) + paidFromMonths;
        final remainingDebt = (acc.totalCreditAmount ?? 0.0) - totalPaid;
        list.add(_AccountDisplayItem(
          name: acc.name,
          balance: remainingDebt,
          currency: acc.currency,
          icon: acc.icon,
          color: acc.color,
          isCredit: true,
          remainingDebt: remainingDebt > 0 ? remainingDebt : 0.0,
        ));
      } else {
        final bal = closing[acc.name] ?? 0.0;
        list.add(_AccountDisplayItem(
          name: acc.name,
          balance: bal,
          currency: acc.currency,
          icon: acc.icon,
          color: acc.color,
          isCredit: false,
          isCash: acc.isCash,
          isPaymentSystem: acc.isPaymentSystem,
        ));
      }
      addedNames.add(acc.name);
    }

    for (final entry in closing.entries) {
      if (!addedNames.contains(entry.key)) {
        final lower = entry.key.toLowerCase();
        final isPayment = lower.contains('paypal') ||
            lower.contains('klarna') ||
            lower.contains('payoneer') ||
            lower.contains('пейпел') ||
            lower.contains('пайонір');
        final isCash = !isPayment && (lower.contains('готівка') || lower == 'гаманець' || lower.contains('cash'));
        list.add(_AccountDisplayItem(
          name: entry.key,
          balance: entry.value,
          currency: entry.key.contains('USD') ? 'USD' : 'EUR',
          isCredit: false,
          isCash: isCash,
          isPaymentSystem: isPayment,
        ));
      }
    }
    return list;
  }

  List<_FeedItem> _buildFeedItems(MonthlyBudget budget) {
    final items = <_FeedItem>[];

    if (_selectedAccountFilter != null) {
      final isCreditFilter = _userAccounts.any((a) => a.name == _selectedAccountFilter && a.isCredit);
      for (int i = budget.transactions.length - 1; i >= 0; i--) {
        final tx = budget.transactions[i];
        final target = _selectedAccountFilter!.trim().toLowerCase();
        final cat = tx.category.trim().toLowerCase();
        final sub = tx.subcategory.trim().toLowerCase();
        final matchesCredit = isCreditFilter &&
            (sub == target ||
             ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
             cat == 'виплата за $target' ||
             cat == 'payment for $target' ||
             (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
             (cat.startsWith('payment for ') && cat.endsWith(target)));
        if (tx.account == _selectedAccountFilter || matchesCredit) {
          items.add(_TransactionFeedItem(tx, i));
        }
      }
      for (int i = budget.transfers.length - 1; i >= 0; i--) {
        final tr = budget.transfers[i];
        if (tr.fromAccount == _selectedAccountFilter || tr.toAccount == _selectedAccountFilter) {
          items.add(_TransferFeedItem(tr, i));
        }
      }
    } else {
      for (int i = budget.transactions.length - 1; i >= 0; i--) {
        final tx = budget.transactions[i];
        if (_selectedFilter == 'all') {
          items.add(_TransactionFeedItem(tx, i));
        } else if (_selectedFilter == 'expense' && tx.isExpense) {
          items.add(_TransactionFeedItem(tx, i));
        } else if (_selectedFilter == 'income' && !tx.isExpense) {
          items.add(_TransactionFeedItem(tx, i));
        }
      }

      if (_selectedFilter == 'all' || _selectedFilter == 'transfer') {
        for (int i = budget.transfers.length - 1; i >= 0; i--) {
          items.add(_TransferFeedItem(budget.transfers[i], i));
        }
      }
    }

    final indexed = items.asMap().entries.toList();
    indexed.sort((a, b) {
      final dateA = a.value.date.length >= 10 ? a.value.date.substring(0, 10) : a.value.date;
      final dateB = b.value.date.length >= 10 ? b.value.date.substring(0, 10) : b.value.date;
      final cmp = dateB.compareTo(dateA);
      if (cmp != 0) return cmp;
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  Widget _buildTransactionCard(TransactionItem tx, int index) {
    final isExpense = tx.isExpense;

    CategoryModel? category;
    try {
      category = _userCategories.firstWhere((c) => c.name == tx.category);
    } catch (_) {}

    SubcategoryModel? subcategory;
    if (category != null && tx.subcategory.isNotEmpty) {
      try {
        subcategory = category.subcategoryItems.firstWhere((s) => s.name == tx.subcategory);
      } catch (_) {}
    }
    if (subcategory == null && tx.subcategory.isNotEmpty) {
      try {
        final matchCat = _userCategories.firstWhere((c) => c.name == tx.subcategory);
        subcategory = SubcategoryModel(
          name: matchCat.name,
          icon: matchCat.icon,
          color: matchCat.color,
        );
      } catch (_) {}
    }

    AccountModel? account;
    try {
      account = _userAccounts.firstWhere((a) => a.name == tx.account);
    } catch (_) {}

    final isBiz = tx.businessPercent != null
        ? tx.businessPercent! > 0
        : (account?.isBusiness ?? false);

    AccountModel? creditAcc;
    for (final acc in _userAccounts) {
      if (acc.isCredit) {
        final target = acc.name.trim().toLowerCase();
        final cat = tx.category.trim().toLowerCase();
        final sub = tx.subcategory.trim().toLowerCase();
        final accName = tx.account.trim().toLowerCase();
        if (accName == target ||
            (sub.isNotEmpty && sub == target) ||
            cat == 'виплата за $target' ||
            cat == 'payment for $target' ||
            ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
            (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
            (cat.startsWith('payment for ') && cat.endsWith(target))) {
          creditAcc = acc;
          break;
        }
      }
    }
    final isCreditTx = creditAcc != null;
    const creditColor = Color(0xFFF59E0B);

    final curr = (account?.currency == 'USD' || creditAcc?.currency == 'USD')
        ? '\$'
        : ((account?.currency == 'UAH' || creditAcc?.currency == 'UAH') ? '₴' : '€');

    final hasSubcategory = tx.subcategory.isNotEmpty;
    final subIcon = subcategory?.icon;
    final iconColor = isCreditTx
        ? creditColor
        : (isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981));

    final txIconId = isCreditTx
        ? ((creditAcc.icon != null && creditAcc.icon!.isNotEmpty) ? creditAcc.icon! : 'credit-card')
        : ((hasSubcategory && subIcon != null && subIcon.isNotEmpty)
            ? subIcon
            : (category != null && category.icon != null && category.icon!.isNotEmpty
                ? category.icon!
                : (isExpense ? 'arrow-down' : 'arrow-up')));

    final accIconId = account != null && account.icon != null && account.icon!.isNotEmpty
        ? account.icon!
        : IconCatalog.suggestIconForName(tx.account);

    final isLegacyCreditFormat = hasSubcategory &&
        (tx.category.toLowerCase() == 'виплата за ${tx.subcategory.toLowerCase()}' ||
         tx.category.toLowerCase() == 'payment for ${tx.subcategory.toLowerCase()}');
    final displayCategory = isLegacyCreditFormat
        ? (tx.category.toLowerCase().startsWith('payment') ? 'Payment for' : 'Виплата за')
        : tx.category;

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      shape: isCreditTx
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: creditColor.withOpacity(0.35),
                width: 1,
              ),
            )
          : null,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        onTap: () => _startEditTransaction(tx, index),
        minLeadingWidth: 36,
        leading: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: AppIcon(
              iconId: txIconId,
              color: iconColor,
              size: 30,
              fallback: (isExpense ? Icons.arrow_downward : Icons.arrow_upward),
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(fontSize: 14, color: Colors.white),
                  children: [
                    TextSpan(
                      text: displayCategory,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (hasSubcategory) ...[
                      const TextSpan(
                        text: ' - ',
                        style: TextStyle(
                          fontWeight: FontWeight.w300,
                          color: Colors.white54,
                        ),
                      ),
                      TextSpan(
                        text: tx.subcategory,
                        style: const TextStyle(
                          fontWeight: FontWeight.w300,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isExpense ? '' : '+'}${tx.amount.toStringAsFixed(2)} $curr',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isCreditTx
                    ? creditColor
                    : (isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981)),
              ),
            ),
          ],
        ),
        subtitle: Row(
          children: [
            Text(tx.displayDate, style: const TextStyle(fontSize: 12, color: Colors.white54)),
            if (tx.note.isNotEmpty) ...[
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '• ${tx.note}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
            ] else ...[
              const Spacer(),
            ],
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white.withOpacity(0.18)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(iconId: accIconId, size: 11, color: Colors.white70),
                  const SizedBox(width: 4),
                  Text(
                    tx.account,
                    style: const TextStyle(fontSize: 10.5, color: Colors.white70, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            if (isBiz) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.4)),
                ),
                child: Text(
                  '💼 ${tx.businessPercent ?? 100}%',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF38BDF8),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTransferCard(TransferItem tr, int index) {
    final curr = tr.currency == 'USD' ? '\$' : '€';

    final fromAcc = _userAccounts.firstWhere(
      (a) => a.name == tr.fromAccount,
      orElse: () => AccountModel(name: tr.fromAccount, currency: tr.currency),
    );
    final toAcc = _userAccounts.firstWhere(
      (a) => a.name == tr.toAccount,
      orElse: () => AccountModel(name: tr.toAccount, currency: tr.currency),
    );

    final fromColor = fromAcc.isCredit
        ? const Color(0xFFF59E0B)
        : (fromAcc.isPaymentSystem
            ? const Color(0xFFA78BFA)
            : (fromAcc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
    final fromIconId = fromAcc.icon != null && fromAcc.icon!.isNotEmpty
        ? fromAcc.icon!
        : IconCatalog.suggestIconForName(fromAcc.name);

    final toColor = toAcc.isCredit
        ? const Color(0xFFF59E0B)
        : (toAcc.isPaymentSystem
            ? const Color(0xFFA78BFA)
            : (toAcc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
    final toIconId = toAcc.icon != null && toAcc.icon!.isNotEmpty
        ? toAcc.icon!
        : IconCatalog.suggestIconForName(toAcc.name);

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: const Color(0xFF3B82F6).withOpacity(0.35),
          width: 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        onTap: () => _startEditTransfer(tr, index),
        minLeadingWidth: 36,
        leading: const SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: TransferIcon(
              size: 24,
              color: Color(0xFF60A5FA),
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  AppIcon(iconId: fromIconId, size: 13, color: fromColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      tr.fromAccount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.white),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5.0),
                    child: Icon(Icons.arrow_forward, size: 14, color: Color(0xFF60A5FA)),
                  ),
                  if (tr.toAccount == '-')
                    const Icon(Icons.block, size: 13, color: Colors.amberAccent)
                  else
                    AppIcon(iconId: toIconId, size: 13, color: toColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      tr.toAccount == '-' ? 'without_account'.tr() : tr.toAccount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: tr.toAccount == '-' ? Colors.amberAccent : Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${tr.amount < 0 ? '-' : ''}${tr.amount.abs().toStringAsFixed(2)} $curr',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Color(0xFF60A5FA),
              ),
            ),
          ],
        ),
        subtitle: Row(
          children: [
            Text(tr.displayDate, style: const TextStyle(fontSize: 12, color: Colors.white54)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    switch (_shellMode) {
      case AppShellMode.home:
        return AppBar(
          centerTitle: true,
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu),
              tooltip: 'menu_tooltip'.tr(),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LyhvarLogo(size: 24),
              const SizedBox(width: 10),
              Text('app_name'.tr(), style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
            ],
          ),
          actions: const [],
        );

      case AppShellMode.addExpense:
      case AppShellMode.addIncome:
      case AppShellMode.editTransaction:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text(
            _editingTx != null
                ? (_txIsExpense ? 'edit_expense'.tr() : 'edit_income'.tr())
                : (_txIsExpense ? 'new_expense'.tr() : 'new_income'.tr()),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_editingTx != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'delete_record_tooltip'.tr(),
                onPressed: _deleteCurrentTransaction,
              ),
          ],
        );

      case AppShellMode.transferStep1:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text(
            _editingTransfer != null
                ? 'transfer_step1_edit'.tr()
                : 'transfer_step1_title'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_editingTransfer != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'delete_transfer_tooltip'.tr(),
                onPressed: _deleteCurrentTransfer,
              ),
          ],
        );

      case AppShellMode.transferStep2:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => setState(() => _shellMode = AppShellMode.transferStep1),
          ),
          title: Text(
            _editingTransfer != null
                ? 'transfer_step2_edit'.tr()
                : 'transfer_step2_title'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_editingTransfer != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'delete_transfer_tooltip'.tr(),
                onPressed: _deleteCurrentTransfer,
              ),
          ],
        );

      case AppShellMode.accounts:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text('accounts_management'.tr()),
          actions: [
            IconButton(
              icon: const Icon(Icons.inventory_2_outlined),
              tooltip: 'archived_accounts'.tr(),
              onPressed: () => _accountsScreenKey.currentState?.showArchivedAccountsDialog(),
            ),
          ],
        );

      case AppShellMode.categories:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text('categories_management'.tr()),
        );

      case AppShellMode.fullTransactions:
        final feedItems = _currentBudget != null ? _buildFeedItems(_currentBudget!) : <_FeedItem>[];
        final Widget titleWidget;

        if (_selectedAccountFilter != null) {
          AccountModel? accModel;
          try {
            accModel = _userAccounts.firstWhere((a) => a.name == _selectedAccountFilter);
          } catch (_) {}
          final accIconId = accModel?.icon != null && accModel!.icon!.isNotEmpty
              ? accModel.icon!
              : IconCatalog.suggestIconForName(_selectedAccountFilter!);
          final accColor = (accModel?.isCredit ?? false)
              ? const Color(0xFFF59E0B)
              : ((accModel?.isPaymentSystem ?? false)
                  ? const Color(0xFFA78BFA)
                  : ((accModel?.isCash ?? false) ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));

          titleWidget = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(iconId: accIconId, size: 20, color: accColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _selectedAccountFilter!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              if (_currentBudget != null) ...[
                const SizedBox(width: 8),
                Text(
                  '• ${_currentBudget!.title}',
                  style: const TextStyle(fontSize: 13, color: Colors.white54, fontWeight: FontWeight.normal),
                ),
              ],
            ],
          );
        } else {
          final IconData tabIcon;
          final Color tabColor;
          final String tabTitle;

          switch (_selectedFilter) {
            case 'expense':
              tabIcon = Icons.south_east;
              tabColor = const Color(0xFFEF4444);
              tabTitle = 'expenses'.tr();
              break;
            case 'income':
              tabIcon = Icons.north_east;
              tabColor = const Color(0xFF10B981);
              tabTitle = 'income'.tr();
              break;
            case 'transfer':
              tabIcon = Icons.swap_horiz;
              tabColor = const Color(0xFF3B82F6);
              tabTitle = 'transfers'.tr();
              break;
            case 'all':
            default:
              tabIcon = Icons.format_list_bulleted_rounded;
              tabColor = Colors.white70;
              tabTitle = 'all_operations'.tr();
              break;
          }

          titleWidget = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_selectedFilter == 'transfer')
                TransferIcon(size: 20, color: tabColor)
              else
                Icon(tabIcon, color: tabColor, size: 20),
              const SizedBox(width: 8),
              Text(tabTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (_currentBudget != null) ...[
                const SizedBox(width: 8),
                Text(
                  '• ${_currentBudget!.title}',
                  style: const TextStyle(fontSize: 13, color: Colors.white54, fontWeight: FontWeight.normal),
                ),
              ],
            ],
          );
        }

        return AppBar(
          centerTitle: true,
          scrolledUnderElevation: 0,
          leading: IconButton(
            key: const ValueKey('full_transactions_back_button'),
            icon: const Icon(Icons.arrow_back),
            tooltip: 'back'.tr(),
            onPressed: _cancelToHome,
          ),
          title: titleWidget,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Center(
                child: Text(
                  '${feedItems.length}',
                  style: const TextStyle(fontSize: 14, color: Colors.white54, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildMainBody(MonthlyBudget budget) {
    switch (_shellMode) {
      case AppShellMode.accounts:
        return AccountsScreen(
          key: _accountsScreenKey,
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          isEmbedded: true,
        );

      case AppShellMode.categories:
        return CategoriesScreen(
          key: _categoriesScreenKey,
          repository: widget.repository,
          isEmbedded: true,
          onCategoriesChanged: _reloadCategoriesOnly,
          onTabChanged: (isIncome) {
            if (_categoriesIsIncome != isIncome && mounted) {
              setState(() {
                _categoriesIsIncome = isIncome;
              });
            }
          },
        );

      case AppShellMode.fullTransactions:
        return _buildFullTransactionsView(budget);

      case AppShellMode.home:
      case AppShellMode.addExpense:
      case AppShellMode.addIncome:
      case AppShellMode.editTransaction:
      case AppShellMode.transferStep1:
      case AppShellMode.transferStep2:
        return Column(
          key: const ValueKey('home_core_flow'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Fixed Top Section (Date Bar & Big VFD Card)
            _buildPersistentDateBar(),
            const SizedBox(height: 6),
            _buildPersistentVfdCard(budget),
            const SizedBox(height: 6),

            // Swappable Bottom Section (Feed vs Input Panel)
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _buildCurrentBottomView(budget),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildDrawer() {
    final currentLanguage = LocalizationService.instance.currentLanguage;

    return Drawer(
      backgroundColor: const Color(0xFF0F172A),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drawer Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF10B981).withOpacity(0.4), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF10B981).withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: LyhvarLogo(size: 26),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'app_name'.tr(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'app_subtitle'.tr(),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(color: Colors.white10, height: 1, thickness: 1),

            // Scrollable Menu List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                children: [
                  // SECTION 1: ГОЛОВНЕ
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Text(
                      'section_main'.tr().toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Color(0xFF818CF8),
                      ),
                    ),
                  ),
                  _buildDrawerItem(
                    icon: Icons.account_balance_outlined,
                    iconColor: const Color(0xFF38BDF8),
                    title: 'menu_accounts'.tr(),
                    onTap: () {
                      _saveFeedOffsets();
                      Navigator.pop(context);
                      setState(() {
                        _returnShellMode = _shellMode;
                        _shellMode = AppShellMode.accounts;
                      });
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.category_outlined,
                    iconColor: const Color(0xFF10B981),
                    title: 'menu_categories'.tr(),
                    onTap: () {
                      _saveFeedOffsets();
                      Navigator.pop(context);
                      setState(() {
                        _returnShellMode = _shellMode;
                        _categoriesIsIncome = false;
                        _shellMode = AppShellMode.categories;
                      });
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.show_chart,
                    iconColor: const Color(0xFF38BDF8),
                    title: 'menu_charts'.tr(),
                    onTap: () async {
                      Navigator.pop(context);
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => ChartsScreen(
                            repository: widget.repository,
                            currentMonthId: _selectedMonthId,
                          ),
                        ),
                      );
                      _loadMonthData(_selectedMonthId);
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.table_view_outlined,
                    iconColor: const Color(0xFF10B981),
                    title: 'menu_export'.tr(),
                    onTap: () async {
                      Navigator.pop(context);
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => ExportScreen(
                            repository: widget.repository,
                            currentMonthId: _selectedMonthId,
                          ),
                        ),
                      );
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.work_outline,
                    iconColor: const Color(0xFF38BDF8),
                    title: 'menu_business_tax'.tr(),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFF59E0B), width: 1),
                      ),
                      child: const Text(
                        'PRO',
                        style: TextStyle(
                          color: Color(0xFFF59E0B),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    onTap: () async {
                      Navigator.pop(context);
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => BusinessHubScreen(
                            repository: widget.repository,
                            initialMonthId: _selectedMonthId,
                          ),
                        ),
                      );
                      _loadMonthData(_selectedMonthId);
                    },
                  ),

                  const SizedBox(height: 12),
                  const Divider(color: Colors.white10, height: 1, thickness: 1),
                  const SizedBox(height: 12),

                  // SECTION 2: НАЛАШТУВАННЯ
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Text(
                      'section_settings'.tr().toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Colors.white38,
                      ),
                    ),
                  ),
                  _buildDrawerItem(
                    icon: Icons.folder_open_outlined,
                    iconColor: const Color(0xFFA855F7),
                    title: 'menu_select_folder'.tr(),
                    onTap: () async {
                      Navigator.pop(context);
                      final changed = await SettingsDialog.show(context, repository: widget.repository);
                      if (changed == true) {
                        await _initData();
                      }
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.refresh,
                    iconColor: const Color(0xFF34D399),
                    title: 'menu_refresh_data'.tr(),
                    onTap: () async {
                      Navigator.pop(context);
                      await _loadMonthData(_selectedMonthId);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('data_refreshed'.tr()),
                            duration: const Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.language,
                    iconColor: const Color(0xFF6366F1),
                    title: 'menu_select_language'.tr(),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Text(
                        currentLanguage.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF818CF8),
                        ),
                      ),
                    ),
                    onTap: () {
                      _showLanguageDialog();
                    },
                  ),
                ],
              ),
            ),

            // Footer
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                '${'app_name'.tr()} v1.0',
                style: const TextStyle(fontSize: 11, color: Colors.white24),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: iconColor, size: 19),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }

  void _showLanguageDialog() {
    final availableLanguages = LocalizationService.instance.availableLanguages;
    final currentLanguage = LocalizationService.instance.currentLanguage;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppDialog.backgroundColor,
          shape: AppDialog.shape,
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          actionsAlignment: MainAxisAlignment.center,
          title: Center(
            child: Text(
              'select_language_title'.tr(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: availableLanguages.map((code) {
              final isSelected = code == currentLanguage;
              final displayName = LocalizationService.instance.getLanguageDisplayName(code);

              return ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                tileColor: isSelected ? const Color(0xFF10B981).withOpacity(0.15) : null,
                leading: Icon(
                  isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: isSelected ? const Color(0xFF10B981) : Colors.white38,
                ),
                title: Text(
                  displayName,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white70,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                trailing: Text(
                  code.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    color: isSelected ? const Color(0xFF10B981) : Colors.white30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () async {
                  await LocalizationService.instance.setLanguage(code);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              );
            }).toList(),
          ),
          actions: [
            AppDialog.cancelButton(
              text: 'close'.tr(),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final budget = _currentBudget;

    return PopScope(
      canPop: _shellMode == AppShellMode.home,
      onPopInvoked: (didPop) {
        if (!didPop) {
          if (_shellMode == AppShellMode.transferStep2) {
            setState(() => _shellMode = AppShellMode.transferStep1);
          } else {
            _cancelToHome();
          }
        }
      },
      child: MetalBackground(
        child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(),
        drawer: _shellMode == AppShellMode.home ? _buildDrawer() : null,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : (_initErrorMessage != null || budget == null)
                ? _buildEmptyOrErrorView()
                : PageStorage(
                    bucket: _feedPageStorageBucket,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _buildMainBody(budget),
                    ),
                  ),
        bottomNavigationBar: (_isLoading || _initErrorMessage != null || budget == null)
            ? null
            : Container(
                color: const Color(0xFF171A24),
                child: SafeArea(
                  top: false,
                  child: Container(
                    height: 76,
                    padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                    child: _buildPersistentBottomBar(),
                  ),
                ),
              ),
        ),
      ),
    );
  }

  /// Persistent bottom action bar with fluid expanding and contracting button animation across all shell modes.
  Widget _buildPersistentBottomBar() {
    final parsedTx = double.tryParse(_txAmountString);
    final canSubmitTx = parsedTx != null && parsedTx > 0;
    final isEditingTx = _editingTx != null;

    final parsedFrom = double.tryParse(_fromAmountString);
    final canProceedTransfer = parsedFrom != null && parsedFrom > 0;

    final parsedTo = double.tryParse(_toAmountString);
    final canSaveTransfer = canProceedTransfer &&
        _toAccount.isNotEmpty &&
        (_toAccount == '-' || (parsedTo != null && parsedTo > 0));
    final isEditingTransfer = _editingTransfer != null;

    return _PersistentAnimatedBottomBar(
      shellMode: _shellMode,
      txIsExpense: _txIsExpense,
      canSubmitTx: canSubmitTx,
      isEditingTx: isEditingTx,
      onAddExpense: () => _startAddTransaction(isExpense: true),
      onSaveExpense: canSubmitTx ? _saveTransaction : null,
      onAddIncome: () => _startAddTransaction(isExpense: false),
      onSaveIncome: canSubmitTx ? _saveTransaction : null,
      onAddTransfer: _startAddTransfer,
      canProceedTransfer: canProceedTransfer,
      onTransferStep1Next: canProceedTransfer ? _onTransferStep1Next : null,
      canSaveTransfer: canSaveTransfer,
      isEditingTransfer: isEditingTransfer,
      onSaveTransfer: canSaveTransfer ? _saveTransfer : null,
      onAddAccount: () => _accountsScreenKey.currentState?.showAddAccountDialog(),
      onAddCategory: () => _categoriesScreenKey.currentState?.showAddCategoryDialog(
        isIncomeDefault: _categoriesIsIncome,
      ),
      categoriesIsIncome: _categoriesIsIncome,
    );
  }
}

enum _BarTarget {
  home,
  expense,
  income,
  transfer,
  accounts,
  categories,
}

class _PersistentAnimatedBottomBar extends StatefulWidget {
  final AppShellMode shellMode;
  final bool txIsExpense;
  final bool canSubmitTx;
  final bool isEditingTx;
  final VoidCallback onAddExpense;
  final VoidCallback? onSaveExpense;
  final VoidCallback onAddIncome;
  final VoidCallback? onSaveIncome;
  final VoidCallback onAddTransfer;
  final bool canProceedTransfer;
  final VoidCallback? onTransferStep1Next;
  final bool canSaveTransfer;
  final bool isEditingTransfer;
  final VoidCallback? onSaveTransfer;
  final VoidCallback? onAddAccount;
  final VoidCallback? onAddCategory;
  final bool categoriesIsIncome;

  const _PersistentAnimatedBottomBar({
    Key? key,
    required this.shellMode,
    required this.txIsExpense,
    required this.canSubmitTx,
    required this.isEditingTx,
    required this.onAddExpense,
    required this.onSaveExpense,
    required this.onAddIncome,
    required this.onSaveIncome,
    required this.onAddTransfer,
    required this.canProceedTransfer,
    required this.onTransferStep1Next,
    required this.canSaveTransfer,
    required this.isEditingTransfer,
    required this.onSaveTransfer,
    this.onAddAccount,
    this.onAddCategory,
    this.categoriesIsIncome = false,
  }) : super(key: key);

  @override
  State<_PersistentAnimatedBottomBar> createState() => _PersistentAnimatedBottomBarState();
}

class _PersistentAnimatedBottomBarState extends State<_PersistentAnimatedBottomBar>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _categoryTabController;
  _BarTarget _currentTarget = _BarTarget.home;
  _BarTarget _animatingTarget = _BarTarget.home;

  static _BarTarget _resolveTarget(AppShellMode mode, bool txIsExpense) {
    switch (mode) {
      case AppShellMode.home:
      case AppShellMode.fullTransactions:
        return _BarTarget.home;
      case AppShellMode.addExpense:
        return _BarTarget.expense;
      case AppShellMode.addIncome:
        return _BarTarget.income;
      case AppShellMode.editTransaction:
        return txIsExpense ? _BarTarget.expense : _BarTarget.income;
      case AppShellMode.transferStep1:
      case AppShellMode.transferStep2:
        return _BarTarget.transfer;
      case AppShellMode.accounts:
        return _BarTarget.accounts;
      case AppShellMode.categories:
        return _BarTarget.categories;
    }
  }

  @override
  void initState() {
    super.initState();
    _currentTarget = _resolveTarget(widget.shellMode, widget.txIsExpense);
    _animatingTarget = _currentTarget;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    if (_currentTarget != _BarTarget.home) {
      _controller.value = 1.0;
    }
    _controller.addListener(() {
      setState(() {});
    });

    _categoryTabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: widget.categoriesIsIncome ? 1.0 : 0.0,
    );
    _categoryTabController.addListener(() {
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant _PersistentAnimatedBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newTarget = _resolveTarget(widget.shellMode, widget.txIsExpense);
    if (newTarget != _currentTarget) {
      final oldTarget = _currentTarget;
      _currentTarget = newTarget;

      if (oldTarget == _BarTarget.home && newTarget != _BarTarget.home) {
        _animatingTarget = newTarget;
        _controller.forward(from: 0.0);
      } else if (oldTarget != _BarTarget.home && newTarget == _BarTarget.home) {
        _animatingTarget = oldTarget;
        _controller.reverse().then((_) {
          if (mounted && _currentTarget == _BarTarget.home) {
            setState(() {
              _animatingTarget = _BarTarget.home;
            });
          }
        });
      } else if (newTarget != _BarTarget.home && oldTarget != _BarTarget.home) {
        _animatingTarget = newTarget;
        _controller.value = 1.0;
        setState(() {});
      }

      if (newTarget == _BarTarget.categories && oldTarget != _BarTarget.categories) {
        _categoryTabController.value = widget.categoriesIsIncome ? 1.0 : 0.0;
      }
    }

    if (widget.categoriesIsIncome != oldWidget.categoriesIsIncome) {
      if (widget.categoriesIsIncome) {
        _categoryTabController.forward();
      } else {
        _categoryTabController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _categoryTabController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _buildButtonContent({
    required bool isActive,
    required double textProgress,
    required IconData icon,
    required String label,
    required Color iconColor,
    required Color textColor,
    bool hasGlow = true,
    IconData? trailingIcon,
    bool crossfadeStep1 = false,
    bool animateContentChanges = false,
    Widget Function(double size, Color color, List<Shadow>? shadows)? customIconBuilder,
  }) {
    final iconShadows = hasGlow
        ? VfdDisplay.createButtonGlow(iconColor, 22.0)
        : null;

    final textShadows = hasGlow
        ? VfdDisplay.createButtonGlow(textColor, 17.5)
        : null;

    Widget renderIcon(double size) {
      if (customIconBuilder != null) {
        return customIconBuilder(size, iconColor, iconShadows);
      }
      return Icon(icon, size: size, color: iconColor, shadows: iconShadows);
    }

    if (!isActive || textProgress <= 0.0) {
      return renderIcon(isActive ? 22 : 28);
    }

    if (crossfadeStep1) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: (1.0 - textProgress).clamp(0.0, 1.0),
            child: renderIcon(22),
          ),
          Opacity(
            opacity: textProgress.clamp(0.0, 1.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.0,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                      color: textColor,
                      shadows: textShadows,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, size: 20, color: textColor, shadows: iconShadows),
                ],
              ],
            ),
          ),
        ],
      );
    }

    final content = Row(
      key: ValueKey('$icon-$label'),
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        renderIcon(22),
        SizedBox(width: 8.0 * textProgress),
        ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: textProgress,
            child: Opacity(
              opacity: textProgress,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.3,
                  color: textColor,
                  shadows: textShadows,
                ),
              ),
            ),
          ),
        ),
        if (trailingIcon != null) ...[
          SizedBox(width: 8.0 * textProgress),
          Opacity(
            opacity: textProgress,
            child: Icon(trailingIcon, size: 20, color: textColor, shadows: iconShadows),
          ),
        ],
      ],
    );

    if (animateContentChanges && textProgress >= 0.95) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(opacity: animation, child: child);
        },
        child: content,
      );
    }

    return content;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        const gapSize = 8.0;
        final availableW = totalW - (gapSize * 2);

        final homeExpenseW = availableW * 0.5;
        final homeIncomeW = availableW * 0.25;
        final homeTransferW = availableW * 0.25;

        final t = _controller.value;

        // 1. Width progress: 0.0 -> 0.75
        double widthProgress;
        if (t <= 0.0) {
          widthProgress = 0.0;
        } else if (t >= 0.75) {
          widthProgress = 1.0;
        } else {
          widthProgress = Curves.easeInOutCubic.transform(t / 0.75);
        }

        // 2. Corner radius progress: 0.65 -> 1.0 (smoothly rounds into pill only near end of expansion)
        double radiusProgress;
        if (t <= 0.65) {
          radiusProgress = 0.0;
        } else if (t >= 1.0) {
          radiusProgress = 1.0;
        } else {
          radiusProgress = Curves.easeOutCubic.transform((t - 0.65) / 0.35);
        }

        // 3. Text label progress: 0.75 -> 1.0 (text reveals ONLY after button has expanded)
        double textProgress;
        if (t <= 0.75) {
          textProgress = 0.0;
        } else if (t >= 1.0) {
          textProgress = 1.0;
        } else {
          textProgress = Curves.easeOut.transform((t - 0.75) / 0.25);
        }

        // 4. Color transition progress for active button: smoothly blends during expansion
        double colorProgress;
        if (t <= 0.0) {
          colorProgress = 0.0;
        } else if (t >= 0.85) {
          colorProgress = 1.0;
        } else {
          colorProgress = Curves.easeInOut.transform(t / 0.85);
        }

        // 5. Inactive buttons opacity (fades out smoothly)
        final inactiveOpacity = (1.0 - (t / 0.5)).clamp(0.0, 1.0);

        // Compute current widths and gaps based on _animatingTarget
        double expenseW;
        double incomeW;
        double transferW;
        double gap1;
        double gap2;

        switch (_animatingTarget) {
          case _BarTarget.home:
            expenseW = homeExpenseW;
            incomeW = homeIncomeW;
            transferW = homeTransferW;
            gap1 = gapSize;
            gap2 = gapSize;
            break;
          case _BarTarget.expense:
          case _BarTarget.accounts:
          case _BarTarget.categories:
            expenseW = ui.lerpDouble(homeExpenseW, totalW, widthProgress)!;
            incomeW = ui.lerpDouble(homeIncomeW, 0.0, widthProgress)!;
            transferW = ui.lerpDouble(homeTransferW, 0.0, widthProgress)!;
            gap1 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            gap2 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            break;
          case _BarTarget.income:
            expenseW = ui.lerpDouble(homeExpenseW, 0.0, widthProgress)!;
            incomeW = ui.lerpDouble(homeIncomeW, totalW, widthProgress)!;
            transferW = ui.lerpDouble(homeTransferW, 0.0, widthProgress)!;
            gap1 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            gap2 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            break;
          case _BarTarget.transfer:
            expenseW = ui.lerpDouble(homeExpenseW, 0.0, widthProgress)!;
            incomeW = ui.lerpDouble(homeIncomeW, 0.0, widthProgress)!;
            transferW = ui.lerpDouble(homeTransferW, totalW, widthProgress)!;
            gap1 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            gap2 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            break;
        }

        // Border radii: morphs from docked composite bar shape to full-pill (28)
        const expenseDockedRadius = BorderRadius.only(
          topLeft: Radius.circular(28),
          bottomLeft: Radius.circular(28),
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        );
        final incomeDockedRadius = BorderRadius.circular(8);
        const transferDockedRadius = BorderRadius.only(
          topLeft: Radius.circular(8),
          bottomLeft: Radius.circular(8),
          topRight: Radius.circular(28),
          bottomRight: Radius.circular(28),
        );
        final fullPillRadius = BorderRadius.circular(28);

        final isHome = _currentTarget == _BarTarget.home && _animatingTarget == _BarTarget.home;
        final isExpenseActive = _animatingTarget == _BarTarget.expense;
        final isIncomeActive = _animatingTarget == _BarTarget.income;
        final isTransferActive = _animatingTarget == _BarTarget.transfer;
        final isAccountsActive = _animatingTarget == _BarTarget.accounts;
        final isCategoriesActive = _animatingTarget == _BarTarget.categories;
        final isLeftActive = isExpenseActive || isAccountsActive || isCategoriesActive;

        final expenseRadius = isLeftActive
            ? BorderRadius.lerp(expenseDockedRadius, fullPillRadius, radiusProgress)!
            : expenseDockedRadius;

        final incomeRadius = _animatingTarget == _BarTarget.income
            ? BorderRadius.lerp(incomeDockedRadius, fullPillRadius, radiusProgress)!
            : incomeDockedRadius;

        final transferRadius = _animatingTarget == _BarTarget.transfer
            ? BorderRadius.lerp(transferDockedRadius, fullPillRadius, radiusProgress)!
            : transferDockedRadius;

        const expenseBaseColor = Color(0xFFEF4444);
        const incomeBaseColor = Color(0xFF10B981);
        const transferBaseColor = Color(0xFF2563EB);
        const disabledColor = Color(0xFF334155);
        const buttonDarkBg = Color(0xFF090D16);

        // Dynamic contour border colors & glow for each button:
        // Inactive buttons always retain their full base contour color.
        // Active button smoothly interpolates its contour color during expansion if disabled.
        final Color expenseTargetBorder;
        final Color expenseTargetFg;

        if (isAccountsActive) {
          expenseTargetBorder = const Color(0xFF38BDF8);
          expenseTargetFg = const Color(0xFF38BDF8);
        } else if (isCategoriesActive) {
          final categoryTabProgress = Curves.easeInOutCubic.transform(_categoryTabController.value);
          expenseTargetBorder = Color.lerp(
            const Color(0xFFEF4444),
            const Color(0xFF10B981),
            categoryTabProgress,
          )!;
          expenseTargetFg = expenseTargetBorder;
        } else if (isExpenseActive) {
          expenseTargetBorder = widget.canSubmitTx ? expenseBaseColor : disabledColor;
          expenseTargetFg = widget.canSubmitTx ? expenseBaseColor : const Color(0xFF64748B);
        } else {
          expenseTargetBorder = expenseBaseColor;
          expenseTargetFg = expenseBaseColor;
        }

        final expenseBorderColor = isLeftActive
            ? Color.lerp(expenseBaseColor, expenseTargetBorder, colorProgress)!
            : expenseBaseColor;
        final expenseFgColor = isLeftActive
            ? Color.lerp(expenseBaseColor, expenseTargetFg, colorProgress)!
            : expenseBaseColor;
        final expenseHasGlow = isLeftActive
            ? (widget.canSubmitTx || isAccountsActive || isCategoriesActive)
            : true;

        final incomeTargetBorder = widget.canSubmitTx ? incomeBaseColor : disabledColor;
        final incomeTargetFg = widget.canSubmitTx ? incomeBaseColor : const Color(0xFF64748B);
        final incomeBorderColor = isIncomeActive
            ? Color.lerp(incomeBaseColor, incomeTargetBorder, colorProgress)!
            : incomeBaseColor;
        final incomeFgColor = isIncomeActive
            ? Color.lerp(incomeBaseColor, incomeTargetFg, colorProgress)!
            : incomeBaseColor;
        final incomeHasGlow = isIncomeActive ? widget.canSubmitTx : true;

        final isStep1 = widget.shellMode == AppShellMode.transferStep1;
        final canProceedTransfer = isStep1 ? widget.canProceedTransfer : widget.canSaveTransfer;
        final transferLabel = isStep1
            ? 'transfer_step1_next'.tr()
            : (widget.isEditingTransfer ? 'save_changes'.tr() : 'record_transfer'.tr());

        final transferTargetBorder = canProceedTransfer ? transferBaseColor : disabledColor;
        final transferTargetFg = canProceedTransfer ? transferBaseColor : const Color(0xFF64748B);
        final transferBorderColor = isTransferActive
            ? Color.lerp(transferBaseColor, transferTargetBorder, colorProgress)!
            : transferBaseColor;
        final transferFgColor = isTransferActive
            ? Color.lerp(transferBaseColor, transferTargetFg, colorProgress)!
            : transferBaseColor;
        final transferHasGlow = isTransferActive ? canProceedTransfer : true;

        final IconData leftIcon;
        final String leftLabel;

        if (isAccountsActive) {
          leftIcon = Icons.add_circle_outline;
          leftLabel = 'add_account'.tr();
        } else if (isCategoriesActive) {
          leftIcon = widget.categoriesIsIncome
              ? Icons.north_east
              : Icons.south_east;
          leftLabel = widget.categoriesIsIncome ? 'create_income_category'.tr() : 'create_expense_category'.tr();
        } else {
          leftIcon = Icons.south_east;
          leftLabel = widget.isEditingTx ? 'save_changes'.tr() : 'record_expense'.tr();
        }

        final VoidCallback? leftOnPressed;
        if (isHome) {
          leftOnPressed = widget.onAddExpense;
        } else if (isAccountsActive) {
          leftOnPressed = widget.onAddAccount;
        } else if (isCategoriesActive) {
          leftOnPressed = widget.onAddCategory;
        } else if (isExpenseActive) {
          leftOnPressed = widget.onSaveExpense;
        } else {
          leftOnPressed = null;
        }

        return Row(
          key: const ValueKey('persistent_bottom_bar_row'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. EXPENSE / LEFT BUTTON
            SizedBox(
              width: expenseW,
              child: expenseW < 1.0
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: isLeftActive ? 1.0 : inactiveOpacity,
                      child: IgnorePointer(
                        ignoring: !isHome && !isLeftActive,
                        child: Tooltip(
                          message: isHome ? 'add_expense_tooltip'.tr() : '',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: expenseRadius,
                              boxShadow: [
                                if (expenseHasGlow) ...[
                                  BoxShadow(
                                    color: expenseBorderColor.withOpacity(0.22),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: expenseFgColor,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: expenseFgColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: expenseRadius,
                                  side: BorderSide(
                                    color: expenseBorderColor,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: leftOnPressed != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      leftOnPressed?.call();
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: expenseBorderColor,
                                    maxAlpha: expenseHasGlow ? 0.28 : 0.12,
                                  ),
                                  ClipRect(
                                    child: OverflowBox(
                                      minWidth: 0,
                                      maxWidth: totalW,
                                      minHeight: 56,
                                      maxHeight: 56,
                                      alignment: Alignment.center,
                                      child: _buildButtonContent(
                                        isActive: isLeftActive,
                                        textProgress: textProgress,
                                        icon: leftIcon,
                                        label: leftLabel,
                                        iconColor: expenseFgColor,
                                        textColor: expenseFgColor,
                                        hasGlow: expenseHasGlow,
                                        animateContentChanges: isCategoriesActive,
                                      ),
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

            // GAP 1
            SizedBox(width: gap1),

            // 2. INCOME BUTTON
            SizedBox(
              width: incomeW,
              child: incomeW < 1.0
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: isIncomeActive ? 1.0 : inactiveOpacity,
                      child: IgnorePointer(
                        ignoring: !isHome && !isIncomeActive,
                        child: Tooltip(
                          message: isHome ? 'add_income_tooltip'.tr() : '',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: incomeRadius,
                              boxShadow: [
                                if (incomeHasGlow) ...[
                                  BoxShadow(
                                    color: incomeBorderColor.withOpacity(0.22),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: incomeFgColor,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: incomeFgColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: incomeRadius,
                                  side: BorderSide(
                                    color: incomeBorderColor,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: (isHome ? widget.onAddIncome : (isIncomeActive ? widget.onSaveIncome : null)) != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      if (isHome) {
                                        widget.onAddIncome();
                                      } else if (isIncomeActive) {
                                        widget.onSaveIncome?.call();
                                      }
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: incomeBorderColor,
                                    maxAlpha: incomeHasGlow ? 0.28 : 0.12,
                                  ),
                                  ClipRect(
                                    child: OverflowBox(
                                      minWidth: 0,
                                      maxWidth: totalW,
                                      minHeight: 56,
                                      maxHeight: 56,
                                      alignment: Alignment.center,
                                      child: _buildButtonContent(
                                        isActive: isIncomeActive,
                                        textProgress: textProgress,
                                        icon: Icons.north_east,
                                        label: widget.isEditingTx ? 'save_changes'.tr() : 'record_income'.tr(),
                                        iconColor: incomeFgColor,
                                        textColor: incomeFgColor,
                                        hasGlow: incomeHasGlow,
                                      ),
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

            // GAP 2
            SizedBox(width: gap2),

            // 3. TRANSFER BUTTON
            SizedBox(
              width: transferW,
              child: transferW < 1.0
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: isTransferActive ? 1.0 : inactiveOpacity,
                      child: IgnorePointer(
                        ignoring: !isHome && !isTransferActive,
                        child: Tooltip(
                          message: isHome ? 'add_transfer_tooltip'.tr() : '',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: transferRadius,
                              boxShadow: [
                                if (transferHasGlow) ...[
                                  BoxShadow(
                                    color: transferBorderColor.withOpacity(0.22),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: transferFgColor,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: transferFgColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: transferRadius,
                                  side: BorderSide(
                                    color: transferBorderColor,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: (isHome
                                      ? widget.onAddTransfer
                                      : (isTransferActive
                                          ? (isStep1 ? widget.onTransferStep1Next : widget.onSaveTransfer)
                                          : null)) != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      if (isHome) {
                                        widget.onAddTransfer();
                                      } else if (isTransferActive) {
                                        if (isStep1) {
                                          widget.onTransferStep1Next?.call();
                                        } else {
                                          widget.onSaveTransfer?.call();
                                        }
                                      }
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: transferBorderColor,
                                    maxAlpha: transferHasGlow ? 0.28 : 0.12,
                                  ),
                                  ClipRect(
                                    child: OverflowBox(
                                      minWidth: 0,
                                      maxWidth: totalW,
                                      minHeight: 56,
                                      maxHeight: 56,
                                      alignment: Alignment.center,
                                      child: _buildButtonContent(
                                        isActive: isTransferActive,
                                        textProgress: textProgress,
                                        icon: Icons.swap_horiz,
                                        label: transferLabel,
                                        iconColor: transferFgColor,
                                        textColor: transferFgColor,
                                        hasGlow: transferHasGlow,
                                        trailingIcon: isStep1 ? Icons.arrow_forward : null,
                                        crossfadeStep1: isStep1,
                                        customIconBuilder: (size, color, shadows) => TransferIcon(
                                          size: size,
                                          color: color,
                                          shadows: shadows,
                                        ),
                                      ),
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
          ],
        );
      },
    );
  }
}

class _FilterTabItem {
  final String key;
  final IconData icon;
  final Color color;
  final String tooltip;

  const _FilterTabItem({
    required this.key,
    required this.icon,
    required this.color,
    required this.tooltip,
  });
}

class _FolderTabsPainter extends CustomPainter {
  final int selectedIndex;
  final int? hoveredIndex;
  final List<Color> tabColors;
  final double gap;
  final double radius;

  _FolderTabsPainter({
    required this.selectedIndex,
    this.hoveredIndex,
    required this.tabColors,
    required this.gap,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final int count = tabColors.length;
    final double tabWidth = (w - (count - 1) * gap) / count;

    // 1. Draw unselected tabs outlines (dimmer contour, open at bottom)
    for (int i = 0; i < count; i++) {
      if (i == selectedIndex) continue;
      final double left = i * (tabWidth + gap);
      final double right = left + tabWidth;

      final isHovered = i == hoveredIndex;
      final tabColor = tabColors[i];
      final baseAccent = tabColor.alpha < 255 ? Colors.white : tabColor;

      final path = Path()
        ..moveTo(left, h)
        ..lineTo(left, radius)
        ..arcToPoint(Offset(left + radius, 0), radius: Radius.circular(radius))
        ..lineTo(right - radius, 0)
        ..arcToPoint(Offset(right, radius), radius: Radius.circular(radius))
        ..lineTo(right, h);

      if (isHovered) {
        // Soft ambient fill on hover
        final fillPaint = Paint()
          ..color = baseAccent.withOpacity(0.06)
          ..style = PaintingStyle.fill;
        canvas.drawPath(path, fillPaint);

        // Neon contour glow on hover
        final glowPaint = Paint()
          ..color = baseAccent.withOpacity(0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
        canvas.drawPath(path, glowPaint);
      }

      final unselectedColor = isHovered
          ? (tabColor.alpha < 255 ? Colors.white.withOpacity(0.65) : tabColor.withOpacity(0.80))
          : (tabColor.alpha < 255 ? tabColor.withOpacity(0.12) : tabColor.withOpacity(0.35));

      final paint = Paint()
        ..color = unselectedColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isHovered ? 1.0 : 0.65
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(path, paint);
    }

    // 2. Draw active tab and baseline branching outwards
    final activeColor = tabColors[selectedIndex];
    final double selLeft = selectedIndex * (tabWidth + gap);
    final double selRight = selLeft + tabWidth;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final glowPaint = Paint()
      ..color = activeColor.alpha < 255
          ? activeColor.withOpacity(0.12)
          : activeColor.withOpacity(0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);

    final baselinePath = Path();

    // Baseline line to the left of active tab
    if (selectedIndex > 0) {
      baselinePath.moveTo(0, h);
      baselinePath.lineTo(selLeft, h);
      baselinePath.lineTo(selLeft, radius);
    } else {
      baselinePath.moveTo(selLeft, h);
      baselinePath.lineTo(selLeft, radius);
    }

    // Active tab top contour (curved top-left, top horizontal line, curved top-right, right vertical line)
    baselinePath.arcToPoint(
      Offset(selLeft + radius, 0),
      radius: Radius.circular(radius),
    );
    baselinePath.lineTo(selRight - radius, 0);
    baselinePath.arcToPoint(
      Offset(selRight, radius),
      radius: Radius.circular(radius),
    );
    baselinePath.lineTo(selRight, h);

    // Baseline line to the right of active tab
    if (selectedIndex < count - 1) {
      baselinePath.lineTo(w, h);
    }

    // Draw neon glow under active contour and baseline
    canvas.drawPath(baselinePath, glowPaint);
    // Draw sharp vibrant contour and baseline
    canvas.drawPath(baselinePath, activePaint);
  }

  @override
  bool shouldRepaint(covariant _FolderTabsPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.tabColors != tabColors ||
        oldDelegate.gap != gap ||
        oldDelegate.radius != radius;
  }
}

/// Backward-compatible alias for the shared [FadingEdgesWrapper].
typedef _FeedWithFadingEdges = FadingEdgesWrapper;


