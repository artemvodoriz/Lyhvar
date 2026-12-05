import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import '../models/business_asset.dart';
import '../models/custom_svg_icon.dart';
import '../services/budget_repository_interface.dart';
import '../services/business_report_service.dart';
import '../services/icon_catalog.dart';
import '../services/theme_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/transaction_input_panel.dart';
import '../widgets/transfer_input_panel.dart';
import '../widgets/transfer_vfd_display.dart';
import '../widgets/transfer_icon.dart';
import '../widgets/lyhvar_logo.dart';
import '../widgets/metal_background.dart';
import '../widgets/app_dialog.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/confirm_month_create_dialog.dart';
import '../widgets/vfd_display.dart';
import '../widgets/sentence_capitalization_formatter.dart';
import '../widgets/fading_edges_wrapper.dart';
import '../widgets/business_hub_view.dart';
import '../widgets/add_tax_allowance_view.dart';
import '../widgets/add_business_asset_view.dart';
import '../widgets/folder_tabs_bar.dart';
import '../widgets/business_dialogs.dart';
import '../widgets/transaction_card.dart';
import '../widgets/transfer_card.dart';
import '../widgets/category_creation_dialogs.dart';
import '../widgets/home_drawer.dart';
import '../models/tax_allowance_item.dart';
import '../services/currency_catalog.dart';
import '../services/currency_rate_service.dart';
import '../services/record_id.dart';
import '../services/business_feature_service.dart';
import '../services/month_helper.dart';
import 'accounts_screen.dart';
import 'business_hub_screen.dart';
import 'categories_screen.dart';
import 'charts_screen.dart';
import 'export_screen.dart';
import 'settings_dialog.dart';
import '../services/sync_runner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/localization_service.dart';
import '../services/app_haptics.dart';
import '../models/app_shell_mode.dart';
import '../widgets/persistent_bottom_bar.dart';
import 'welcome_screen.dart';

export '../models/app_shell_mode.dart';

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
  String? get monthId;
  String get id;
}

class _TransactionFeedItem extends _FeedItem {
  final TransactionItem transaction;
  final int index;
  @override
  final String? monthId;
  _TransactionFeedItem(this.transaction, this.index, [this.monthId]);
  @override
  String get date => transaction.date;
  @override
  String get id => transaction.id;
}

class _TransferFeedItem extends _FeedItem {
  final TransferItem transfer;
  final int index;
  @override
  final String? monthId;
  _TransferFeedItem(this.transfer, this.index, [this.monthId]);
  @override
  String get date => transfer.date;
  @override
  String get id => transfer.id;
}

/// Main Dashboard screen with persistent VFD display and date selector.
/// Supports seamless in-place transitions between dashboard, transactions, and transfers.
class HomeScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final AppShellMode initialShellMode;
  final String? initialMonthId;

  /// Debug drawer section visibility flag. Set to false for production release builds.
  static const bool showDebugSection = false;

  const HomeScreen({
    super.key,
    required this.repository,
    this.initialShellMode = AppShellMode.home,
    this.initialMonthId,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late AppShellMode _shellMode;
  late AppShellMode _returnShellMode;
  final GlobalKey<AccountsScreenState> _accountsScreenKey = GlobalKey<AccountsScreenState>();
  final GlobalKey<CategoriesScreenState> _categoriesScreenKey = GlobalKey<CategoriesScreenState>();
  bool _categoriesIsIncome = false;
  int _categoriesTabIndex = 0;
  int _accountsTabIndex = 0;

  static String get _currentCalendarMonthId {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  List<String> _availableMonths = [];
  String _selectedMonthId = _currentCalendarMonthId;
  MonthlyBudget? _currentBudget;
  List<AccountModel> _userAccounts = [];
  List<CategoryModel> _userCategories = [];
  List<BusinessAsset> _userAssets = [];

  // Pre-indexed lookup tables rebuilt when accounts/categories change (O(1) card builds)
  Map<String, AccountModel> _accountByName = const {};
  List<({AccountModel account, String lowerName})> _creditAccountsLower = const [];
  Map<String, CategoryModel> _categoryByName = const {};
  Map<String, CategoryModel> _expenseCategoryByName = const {};
  Map<String, CategoryModel> _incomeCategoryByName = const {};
  Map<String, CategoryModel> _categoryByLowerName = const {};
  List<CategoryModel> _sortedTransferCategories = const [];

  void _rebuildLookupIndexes() {
    _accountByName = {for (final a in _userAccounts) a.name: a};
    _creditAccountsLower = [
      for (final a in _userAccounts)
        if (a.isCredit) (account: a, lowerName: a.name.trim().toLowerCase()),
    ];
    final byName = <String, CategoryModel>{};
    final expByName = <String, CategoryModel>{};
    final incByName = <String, CategoryModel>{};
    final byLower = <String, CategoryModel>{};
    final transferCats = <CategoryModel>[];
    for (final c in _userCategories) {
      byName.putIfAbsent(c.name, () => c);
      byLower.putIfAbsent(c.name.toLowerCase(), () => c);
      if (c.isTransfer) {
        transferCats.add(c);
      } else if (c.isIncome) {
        incByName.putIfAbsent(c.name, () => c);
      } else {
        expByName.putIfAbsent(c.name, () => c);
      }
    }
    transferCats.sort((a, b) => b.name.length.compareTo(a.name.length));
    _categoryByName = byName;
    _expenseCategoryByName = expByName;
    _incomeCategoryByName = incByName;
    _categoryByLowerName = byLower;
    _sortedTransferCategories = transferCats;
  }
  bool _isLoading = true;
  String? _initErrorMessage;
  bool _showWelcome = false;

  DateTime _selectedDate = DateTime.now();

  // Transaction entry state
  bool _txIsExpense = true;
  String _txAmountString = '0.00';
  bool _txIsCentsInputMode = false;
  String _txAccount = '';
  String _paymentSourceAccount = '';
  Map<String, double> _creditPaidAmounts = {};
  Map<String, double> _creditAllTimePaidAmounts = {};
  Map<String, String> _creditFirstBusinessMonths = {};
  Map<String, String> _creditFirstPaymentMonths = {};
  Map<String, String> _creditLastPaymentMonths = {};
  String _txCategory = '';
  String _txSubcategory = '';
  final TextEditingController _txNoteController = TextEditingController();
  bool _txIsBusiness = false;
  int _txBusinessPercent = 100;
  bool _txIsTaxDeduction = false;
  TransactionItem? _editingTx;
  int? _editingTxIndex;

  // Transfer entry state
  String _fromAccount = '';
  String _toAccount = '';
  String _fromAmountString = '0.00';
  String _toAmountString = '0.00';
  bool _fromIsCentsInputMode = false;
  bool _toIsCentsInputMode = false;
  String _transferType = 'Трансфер коштів';
  final TextEditingController _transferNoteController = TextEditingController();
  TransferItem? _editingTransfer;
  int? _editingTransferIndex;

  // Tax Allowance entry state
  final TextEditingController _allowanceTitleController = TextEditingController();
  final TextEditingController _allowanceQtyController = TextEditingController(text: '18');
  final TextEditingController _allowanceRateController = TextEditingController(text: '6.00');
  final TextEditingController _allowanceNoteController = TextEditingController();
  String _allowanceUnitType = 'days';
  String _allowanceUnitLabel = 'дні';
  String _allowanceCurrency = 'EUR';
  TaxAllowanceItem? _editingAllowance;
  int? _editingAllowanceIndex;

  // Business Asset entry state
  final TextEditingController _assetNameController = TextEditingController();
  final TextEditingController _assetDateController = TextEditingController();
  final TextEditingController _assetCostController = TextEditingController();
  final TextEditingController _assetMonthsController = TextEditingController(text: '36');
  final TextEditingController _assetPercentController = TextEditingController(text: '100');
  final TextEditingController _assetNoteController = TextEditingController();
  String _assetCurrency = 'EUR';
  BusinessAsset? _editingAsset;

  // Animation controller for blinking missing fields
  late final AnimationController _blinkController;
  late final Animation<double> _blinkAnimation;
  late final AnimationController _vfdInputBlinkController;
  late final Animation<double> _vfdInputBlinkAnimation;
  bool _highlightAccount = false;
  bool _highlightToAccount = false;
  bool _highlightToAmount = false;
  bool _highlightCategory = false;
  bool _animateVfdRoll = true;
  bool _showTotalBalanceOnVfd = false;
  int _activeTransferRow = 0; // 0: From Amount, 1: To Amount
  bool _hasUserEditedToAmount = false;

  String _selectedFilter = 'all';
  int _selectedHomeTabIndex = 0;
  late final TabController _homeTabController;
  int _businessTabIndex = 0;
  /// Optional account name filter for full screen transactions list.
  /// When non-null, shows all income, expense, and transfers related to this account.
  String? _selectedAccountFilter;
  bool _isAllPeriodsAccountFilter = false;
  String? _pendingDeleteAccountModalName;
  List<_FeedItem>? _creditAllFeedItems;
  bool _isLoadingCreditFeed = false;
  String? _editingTxMonthId;
  String? _editingTransferMonthId;
  bool _isAccountsExpanded = false;
  _AccountReorderSlot? _hoveredAccountReorderSlot;
  _HomeAccountDragData? _activeAccountDragData;
  late final ScrollController _feedScrollController;
  late final ScrollController _expenseFeedScrollController;
  late final ScrollController _incomeFeedScrollController;
  late final ScrollController _transferFeedScrollController;
  late final ScrollController _fullFeedScrollController;
  final PageStorageBucket _feedPageStorageBucket = PageStorageBucket();
  double _savedFeedScrollOffset = 0.0;
  double _savedExpenseFeedScrollOffset = 0.0;
  double _savedIncomeFeedScrollOffset = 0.0;
  double _savedTransferFeedScrollOffset = 0.0;
  double _savedFullFeedScrollOffset = 0.0;
  final ValueNotifier<VfdSlotsData> _vfdSlotsNotifier = ValueNotifier<VfdSlotsData>(VfdSlotsData.empty);
  final ValueNotifier<int> _amountRevision = ValueNotifier<int>(0);
  SyncRunner? _syncRunner;

  void _startSyncPolling() {
    _syncRunner?.stop();
    _syncRunner = SyncRunner.create(
      repository: widget.repository,
      onDataChanged: () {
        if (mounted) {
          _loadMonthData(_selectedMonthId);
        }
      },
    );
    _syncRunner?.start();
  }

  @override
  void initState() {
    super.initState();
    _shellMode = widget.initialShellMode;
    _returnShellMode = AppShellMode.home;
    if (widget.initialMonthId != null) {
      _selectedMonthId = widget.initialMonthId!;
    } else {
      _selectedMonthId = _currentCalendarMonthId;
    }
    _feedScrollController = ScrollController();
    _expenseFeedScrollController = ScrollController();
    _incomeFeedScrollController = ScrollController();
    _transferFeedScrollController = ScrollController();
    _fullFeedScrollController = ScrollController();

    _feedScrollController.addListener(() {
      if (_feedScrollController.hasClients && _feedScrollController.position.haveDimensions) {
        _savedFeedScrollOffset = _feedScrollController.offset;
      }
    });
    _expenseFeedScrollController.addListener(() {
      if (_expenseFeedScrollController.hasClients && _expenseFeedScrollController.position.haveDimensions) {
        _savedExpenseFeedScrollOffset = _expenseFeedScrollController.offset;
      }
    });
    _incomeFeedScrollController.addListener(() {
      if (_incomeFeedScrollController.hasClients && _incomeFeedScrollController.position.haveDimensions) {
        _savedIncomeFeedScrollOffset = _incomeFeedScrollController.offset;
      }
    });
    _transferFeedScrollController.addListener(() {
      if (_transferFeedScrollController.hasClients && _transferFeedScrollController.position.haveDimensions) {
        _savedTransferFeedScrollOffset = _transferFeedScrollController.offset;
      }
    });
    _fullFeedScrollController.addListener(() {
      if (_fullFeedScrollController.hasClients && _fullFeedScrollController.position.haveDimensions) {
        _savedFullFeedScrollOffset = _fullFeedScrollController.offset;
      }
    });

    _selectedHomeTabIndex = 0;
    _homeTabController = TabController(
      length: 4,
      initialIndex: _selectedHomeTabIndex,
      vsync: this,
    );
    _homeTabController.addListener(_handleHomeTabChange);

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
            _highlightToAccount = false;
            _highlightToAmount = false;
            _highlightCategory = false;
          });
        }
      }
    });

    _vfdInputBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _vfdInputBlinkAnimation = VfdInputBlinkHost.createPhosphorBlinkAnimation(
      _vfdInputBlinkController,
    );

    _initData();
    _startSyncPolling();
    LocalizationService.instance.addListener(_onLocaleChanged);
    BusinessFeatureService.isEnabled.addListener(_onLocaleChanged);
    CurrencyRateService.instance.addListener(_onLocaleChanged);
  }

  void _handleHomeTabChange() {
    if (_homeTabController.index != _selectedHomeTabIndex) {
      setState(() {
        _selectedHomeTabIndex = _homeTabController.index;
        switch (_selectedHomeTabIndex) {
          case 1:
            _selectedFilter = 'expense';
            break;
          case 2:
            _selectedFilter = 'income';
            break;
          case 3:
            _selectedFilter = 'transfer';
            break;
          case 0:
          default:
            _selectedFilter = 'all';
            break;
        }
        _animateVfdRoll = true;
      });
    }
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _syncRunner?.stop();
    LocalizationService.instance.removeListener(_onLocaleChanged);
    BusinessFeatureService.isEnabled.removeListener(_onLocaleChanged);
    CurrencyRateService.instance.removeListener(_onLocaleChanged);
    _homeTabController.removeListener(_handleHomeTabChange);
    _homeTabController.dispose();
    _feedScrollController.dispose();
    _expenseFeedScrollController.dispose();
    _incomeFeedScrollController.dispose();
    _transferFeedScrollController.dispose();
    _fullFeedScrollController.dispose();
    _blinkController.dispose();
    _vfdInputBlinkController.dispose();
    _txNoteController.dispose();
    _transferNoteController.dispose();
    _allowanceTitleController.dispose();
    _allowanceQtyController.dispose();
    _allowanceRateController.dispose();
    _allowanceNoteController.dispose();
    _assetNameController.dispose();
    _assetDateController.dispose();
    _assetCostController.dispose();
    _assetMonthsController.dispose();
    _assetPercentController.dispose();
    _assetNoteController.dispose();
    _vfdSlotsNotifier.dispose();
    _amountRevision.dispose();
    super.dispose();
  }

  void _triggerMissingHighlight({
    bool account = false,
    bool toAccount = false,
    bool toAmount = false,
    bool category = false,
    bool type = false,
  }) {
    setState(() {
      _highlightAccount = account;
      _highlightToAccount = toAccount;
      _highlightToAmount = toAmount;
      _highlightCategory = category;
    });
    _blinkController.forward(from: 0.0);
  }

  bool _isDifferentCurrencyTransfer() {
    if (_fromAccount.isEmpty || _toAccount.isEmpty || _toAccount == '-') {
      return false;
    }
    final fromAcc = _userAccounts.where((a) => a.name == _fromAccount).firstOrNull;
    final toAcc = _userAccounts.where((a) => a.name == _toAccount).firstOrNull;
    if (fromAcc == null || toAcc == null) return false;
    return fromAcc.currency != toAcc.currency;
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
      var months = await widget.repository.listAvailableMonths();
      var accounts = await widget.repository.loadAccounts();
      final categories = await widget.repository.loadCategories();
      final customIcons = await widget.repository.loadCustomIcons();
      IconCatalog.registerCustomIcons(customIcons);

      // Onboarding check: prompt user only on fresh unconfigured installs
      if (accounts.isEmpty && months.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final onboardingCompleted = prefs.getBool('lyhvar_onboarding_completed') ?? false;

        if (!onboardingCompleted) {
          if (mounted) {
            setState(() {
              _showWelcome = true;
              _isLoading = false;
            });
          }
          return;
        } else {
          // If onboarding was completed but database is clean/empty (e.g. after reset),
          // ensure clean starter accounts and current month exist so the app shell displays properly.
          await widget.repository.createDefaultDirectory();
          months = await widget.repository.listAvailableMonths();
          accounts = await widget.repository.loadAccounts();
        }
      }

      // Default to current calendar month when no initial month is explicitly set.
      // Automatically create an empty month structure if it does not exist yet.
      final targetMonthId = widget.initialMonthId ?? _currentCalendarMonthId;
      if (!months.contains(targetMonthId)) {
        try {
          await widget.repository.createEmptyMonth(targetMonthId);
          months = await widget.repository.listAvailableMonths();
        } catch (_) {
          // If creation fails (e.g. read-only repository in mock), continue
        }
      }

      if (mounted) {
        setState(() {
          _availableMonths = months;
          _userAccounts = accounts;
          _userCategories = categories;
          _rebuildLookupIndexes();
          if ((_shellMode == AppShellMode.addExpense || _shellMode == AppShellMode.addIncome) &&
              _txAccount.isEmpty &&
              _userAccounts.isNotEmpty) {
            AccountModel target = _userAccounts.firstWhere(
              (a) => !a.isCredit && !a.isArchived,
              orElse: () => _userAccounts.first,
            );
            if (_selectedAccountFilter != null && _selectedAccountFilter!.isNotEmpty) {
              final found = _userAccounts.where((a) => a.name == _selectedAccountFilter).firstOrNull;
              if (found != null && !found.isArchived) {
                target = found;
              }
            }
            _txAccount = target.name;
          }
          if (_availableMonths.contains(targetMonthId)) {
            _selectedMonthId = targetMonthId;
          } else if (_availableMonths.isNotEmpty && !_availableMonths.contains(_selectedMonthId)) {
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

  Future<T> _safeRepoCall<T>(Future<T> Function() fn, T fallback) async {
    try {
      return await fn();
    } catch (_) {
      return fallback;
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
      final budgetFuture = widget.repository.loadMonth(monthId);
      final accountsFuture = widget.repository.loadAccounts();
      final categoriesFuture = widget.repository.loadCategories();
      final customIconsFuture = widget.repository.loadCustomIcons();
      final assetsFuture = _safeRepoCall(() => widget.repository.loadAssets(), <BusinessAsset>[]);

      await Future.wait<void>([
        budgetFuture,
        accountsFuture,
        categoriesFuture,
        customIconsFuture,
        assetsFuture,
      ]);

      var budget = await budgetFuture;
      if (budget == null) {
        try {
          await widget.repository.createEmptyMonth(monthId);
          budget = await widget.repository.loadMonth(monthId);
        } catch (_) {}
      }
      if (!_availableMonths.contains(monthId)) {
        try {
          _availableMonths = await widget.repository.listAvailableMonths();
        } catch (_) {}
      }
      final accounts = await accountsFuture;
      final categories = await categoriesFuture;
      final customIcons = await customIconsFuture;
      final assets = await assetsFuture;
      IconCatalog.registerCustomIcons(customIcons);

      final Map<String, double> creditPaid = {};
      final Map<String, double> creditAllTimePaid = {};
      Map<String, String> creditFirstMonths = {};
      Map<String, String> creditFirstPaymentMonths = {};
      Map<String, String> creditLastPaymentMonths = {};

      final creditAccounts = accounts.where((a) => a.isCredit).toList();
      if (creditAccounts.isNotEmpty) {
        final firstBizFuture = _safeRepoCall(
          () => widget.repository.getCreditFirstBusinessMonths(),
          <String, String>{},
        );
        final firstPayFuture = _safeRepoCall(
          () => widget.repository.getCreditFirstPaymentMonths(),
          <String, String>{},
        );
        final lastPayFuture = _safeRepoCall(
          () => widget.repository.getCreditLastPaymentMonths(),
          <String, String>{},
        );
        final paidFutures = [
          for (final acc in creditAccounts) widget.repository.getCreditPaidAmount(acc.name, monthId),
        ];
        final allTimePaidFutures = [
          for (final acc in creditAccounts) widget.repository.getCreditPaidAmount(acc.name),
        ];

        await Future.wait<void>([
          firstBizFuture,
          firstPayFuture,
          lastPayFuture,
          ...paidFutures,
          ...allTimePaidFutures,
        ]);

        creditFirstMonths = await firstBizFuture;
        creditFirstPaymentMonths = await firstPayFuture;
        creditLastPaymentMonths = await lastPayFuture;
        for (int i = 0; i < creditAccounts.length; i++) {
          final accName = creditAccounts[i].name;
          creditPaid[accName] = await paidFutures[i];
          creditAllTimePaid[accName] = await allTimePaidFutures[i];
        }
      }

      if (mounted) {
        setState(() {
          _selectedMonthId = monthId;
          _currentBudget = budget;
          _userAccounts = accounts;
          _userCategories = categories;
          _userAssets = assets;
          _rebuildLookupIndexes();
          _creditPaidAmounts = creditPaid;
          _creditAllTimePaidAmounts = creditAllTimePaid;
          _creditFirstBusinessMonths = creditFirstMonths;
          _creditFirstPaymentMonths = creditFirstPaymentMonths;
          _creditLastPaymentMonths = creditLastPaymentMonths;
          if ((_shellMode == AppShellMode.addExpense || _shellMode == AppShellMode.addIncome) &&
              _txAccount.isEmpty &&
              _userAccounts.isNotEmpty) {
            AccountModel target = _userAccounts.firstWhere(
              (a) => !a.isCredit && !a.isArchived,
              orElse: () => _userAccounts.first,
            );
            if (_selectedAccountFilter != null && _selectedAccountFilter!.isNotEmpty) {
              final found = _userAccounts.where((a) => a.name == _selectedAccountFilter).firstOrNull;
              if (found != null && !found.isArchived) {
                target = found;
              }
            }
            _txAccount = target.name;
          }
          _isLoading = false;
          _animateVfdRoll = true;
        });
      }

      if (budget != null) {
        try {
          await widget.repository.syncBusinessReport(monthId);
        } catch (_) {}
      }

      if (_shellMode == AppShellMode.fullTransactions &&
          _selectedAccountFilter != null &&
          _isCreditAccount(_selectedAccountFilter!)) {
        _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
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

  bool _isCreditAccount(String name) {
    return _userAccounts.any((a) => a.name == name && a.isCredit);
  }

  Future<void> _loadAccountAllFeedItems(String accountName) async {
    if (!mounted) return;
    setState(() => _isLoadingCreditFeed = true);

    try {
      final isCredit = _isCreditAccount(accountName);
      final items = <_FeedItem>[];
      final target = accountName.trim().toLowerCase();

      if (isCredit) {
        final paid = await widget.repository.getCreditPaidAmount(accountName);
        if (mounted) {
          _creditAllTimePaidAmounts[accountName] = paid;
        }
      }

      final months = List<String>.from(_availableMonths);
      for (final mId in months) {
        final MonthlyBudget? budget = (mId == _selectedMonthId && _currentBudget != null)
            ? _currentBudget
            : await widget.repository.loadMonth(mId);
        if (budget == null) continue;

        for (int i = budget.transactions.length - 1; i >= 0; i--) {
          final tx = budget.transactions[i];
          final cat = tx.category.trim().toLowerCase();
          final sub = tx.subcategory.trim().toLowerCase();
          final matchesCredit = isCredit &&
              (sub == target ||
               ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
               cat == 'виплата за $target' ||
               cat == 'payment for $target' ||
               (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
               (cat.startsWith('payment for ') && cat.endsWith(target)));
          if (tx.account == accountName || matchesCredit) {
            items.add(_TransactionFeedItem(tx, i, mId));
          }
        }

        for (int i = budget.transfers.length - 1; i >= 0; i--) {
          final tr = budget.transfers[i];
          if (tr.fromAccount == accountName || tr.toAccount == accountName) {
            items.add(_TransferFeedItem(tr, i, mId));
          }
        }
      }

      final indexed = items.asMap().entries.toList();
      indexed.sort(_compareFeedItems);

      if (mounted && _selectedAccountFilter == accountName) {
        setState(() {
          _creditAllFeedItems = indexed.map((e) => e.value).toList();
          _isLoadingCreditFeed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingCreditFeed = false);
      }
    }
  }

  Future<void> _loadCreditAccountAllFeedItems(String creditAccountName) =>
      _loadAccountAllFeedItems(creditAccountName);

  Widget _buildEmptyOrErrorView() {
    final isError = _initErrorMessage != null;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isError ? Colors.redAccent.withValues(alpha: 0.4) : const Color(0xFF334155),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'База даних',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isError
                        ? Colors.redAccent.withValues(alpha: 0.12)
                        : const Color(0xFFF59E0B).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isError
                          ? Colors.redAccent.withValues(alpha: 0.35)
                          : const Color(0xFFF59E0B).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
                        color: isError ? Colors.redAccent : const Color(0xFFF59E0B),
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isError ? 'Помилка' : 'База даних відсутня',
                        style: TextStyle(
                          color: isError ? Colors.redAccent : const Color(0xFFFBBF24),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isError
                    ? (_initErrorMessage!.contains('Permission') || _initErrorMessage!.contains('errno = 13')
                        ? 'manage_files_permission_needed'.tr()
                        : _initErrorMessage!)
                    : 'База даних не містить записів. Створіть нову порожню базу або відновіть дані з резервної копії.',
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
                icon: const Icon(Icons.add_box_outlined, color: Colors.white, size: 20),
                label: const Text(
                  'Створити нову базу даних',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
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
                icon: const Icon(Icons.storage_rounded, color: Colors.white, size: 20),
                label: const Text(
                  'База даних',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                onPressed: () async {
                  final changed = await SettingsDialog.show(context, repository: widget.repository);
                  if (changed == true) {
                    await _initData();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createAndNavigateToMonth(String monthId) async {
    setState(() {
      _isLoading = true;
      _animateVfdRoll = true;
    });
    try {
      await widget.repository.createEmptyMonth(monthId);
      final months = await widget.repository.listAvailableMonths();
      if (mounted) {
        setState(() {
          _availableMonths = months;
          _selectedMonthId = monthId;
        });
      }
      await _loadMonthData(monthId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 3),
            content: Text('month_created_msg'.tr(params: {'month': _formatMonthDisplay(monthId)})),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text('Помилка створення місяця: $e'),
          ),
        );
      }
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
                        tileColor: isSelected ? const Color(0xFF3B82F6).withValues(alpha: 0.2) : null,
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
    final firstDate = DateTime(2000, 1, 1);
    final lastDate = DateTime(2100, 12, 31);

    DateTime initialDate = _selectedDate;
    if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    } else if (initialDate.isAfter(lastDate)) {
      initialDate = lastDate;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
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
    if (_expenseFeedScrollController.hasClients && _expenseFeedScrollController.position.haveDimensions) {
      _savedExpenseFeedScrollOffset = _expenseFeedScrollController.offset;
    }
    if (_incomeFeedScrollController.hasClients && _incomeFeedScrollController.position.haveDimensions) {
      _savedIncomeFeedScrollOffset = _incomeFeedScrollController.offset;
    }
    if (_transferFeedScrollController.hasClients && _transferFeedScrollController.position.haveDimensions) {
      _savedTransferFeedScrollOffset = _transferFeedScrollController.offset;
    }
    if (_fullFeedScrollController.hasClients && _fullFeedScrollController.position.haveDimensions) {
      _savedFullFeedScrollOffset = _fullFeedScrollController.offset;
    }
  }

  void _restoreScrollPositions() {
    void applyOffset() {
      if (!mounted) return;
      if (_shellMode == AppShellMode.home) {
        if (_selectedHomeTabIndex == 1 && _savedExpenseFeedScrollOffset > 0 && _expenseFeedScrollController.hasClients) {
          final maxExtent = _expenseFeedScrollController.position.maxScrollExtent;
          _expenseFeedScrollController.jumpTo(_savedExpenseFeedScrollOffset.clamp(0.0, maxExtent));
        } else if (_selectedHomeTabIndex == 2 && _savedIncomeFeedScrollOffset > 0 && _incomeFeedScrollController.hasClients) {
          final maxExtent = _incomeFeedScrollController.position.maxScrollExtent;
          _incomeFeedScrollController.jumpTo(_savedIncomeFeedScrollOffset.clamp(0.0, maxExtent));
        } else if (_selectedHomeTabIndex == 3 && _savedTransferFeedScrollOffset > 0 && _transferFeedScrollController.hasClients) {
          final maxExtent = _transferFeedScrollController.position.maxScrollExtent;
          _transferFeedScrollController.jumpTo(_savedTransferFeedScrollOffset.clamp(0.0, maxExtent));
        } else if (_savedFeedScrollOffset > 0 && _feedScrollController.hasClients) {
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

  DateTime _getDefaultDateForSelectedMonth() {
    final parts = _selectedMonthId.split('-');
    if (parts.length != 2) return DateTime.now();
    final year = int.tryParse(parts[0]) ?? DateTime.now().year;
    final month = int.tryParse(parts[1]) ?? DateTime.now().month;
    final now = DateTime.now();
    if (now.year == year && now.month == month) {
      return now;
    }
    return DateTime(year, month, 1);
  }

  void _startAddTransaction({required bool isExpense}) {
    _saveFeedOffsets();
    setState(() {
      _returnShellMode = _shellMode;
      _shellMode = isExpense ? AppShellMode.addExpense : AppShellMode.addIncome;
      _txIsExpense = isExpense;
      _txAmountString = '0.00';
      _txIsCentsInputMode = false;
      final defaultDebit = _userAccounts.firstWhere(
        (a) => !a.isCredit && !a.isArchived,
        orElse: () => _userAccounts.isNotEmpty ? _userAccounts.first : AccountModel(name: '', currency: 'EUR'),
      );

      // Use the currently opened account filter if present, otherwise fall back to default debit
      AccountModel targetAcc = defaultDebit;
      if (_selectedAccountFilter != null && _selectedAccountFilter!.isNotEmpty) {
        final found = _userAccounts.where((a) => a.name == _selectedAccountFilter).firstOrNull;
        if (found != null && !found.isArchived) {
          targetAcc = found;
        }
      }

      _txAccount = targetAcc.name;
      _paymentSourceAccount = '';
      _txCategory = '';
      _txSubcategory = '';
      _txIsBusiness = targetAcc.isBusiness;
      _txBusinessPercent = 100;
      _txIsTaxDeduction = false;
      _txNoteController.clear();
      _editingTx = null;
      _editingTxIndex = null;
      _editingTxMonthId = null;
      _highlightAccount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      _selectedDate = _getDefaultDateForSelectedMonth();

      if (targetAcc.isCredit) {
        if (isExpense) {
          if (targetAcc.monthlyPayment != null && targetAcc.monthlyPayment! > 0) {
            _txAmountString = targetAcc.monthlyPayment!.toStringAsFixed(2);
          }
          _txCategory = 'Виплата за';
          _txSubcategory = targetAcc.name;
          final firstDebit = _userAccounts.firstWhere(
            (a) => !a.isCredit && !a.isArchived,
            orElse: () => _userAccounts.first,
          );
          _paymentSourceAccount = firstDebit.name;
          final sourceAcc = _userAccounts.firstWhere(
            (a) => a.name == _paymentSourceAccount,
            orElse: () => AccountModel(name: _paymentSourceAccount),
          );
          _txIsBusiness = sourceAcc.isBusiness || targetAcc.isBusiness;
        }
      }
    });
  }

  void _startEditTransaction(TransactionItem tx, int index, [String? sourceMonthId]) {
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
      _txIsCentsInputMode = true;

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
      if (tx.businessPercent != null || tx.isTaxDeduction) {
        _txIsBusiness = (tx.businessPercent ?? 0) > 0;
        _txBusinessPercent = (tx.businessPercent ?? 0) > 0 ? tx.businessPercent! : 100;
        _txIsTaxDeduction = tx.isTaxDeduction;
      } else {
        _txIsBusiness = currentAcc.isBusiness;
        _txBusinessPercent = 100;
        _txIsTaxDeduction = false;
      }
      _editingTx = tx;
      _editingTxIndex = index;
      _editingTxMonthId = sourceMonthId;
      _highlightAccount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      final parsedDate = DateTime.tryParse(tx.date);
      _selectedDate = parsedDate ?? _getDefaultDateForSelectedMonth();
    });
  }

  void _startAddTransfer() {
    _saveFeedOffsets();
    setState(() {
      _returnShellMode = _shellMode;
      _shellMode = AppShellMode.transferStep1;

      // If an account is currently opened, set it as the default transfer source account (if valid)
      String initialFrom = '';
      if (_selectedAccountFilter != null && _selectedAccountFilter!.isNotEmpty) {
        final found = _userAccounts.where((a) => a.name == _selectedAccountFilter).firstOrNull;
        if (found != null && !found.isCredit && !found.isArchived) {
          initialFrom = found.name;
        }
      }

      _fromAccount = initialFrom;
      _toAccount = '';
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _fromIsCentsInputMode = false;
      _toIsCentsInputMode = false;
      _transferType = 'Трансфер коштів';
      _transferNoteController.clear();
      _editingTransfer = null;
      _editingTransferIndex = null;
      _editingTransferMonthId = null;
      _activeTransferRow = 0;
      _hasUserEditedToAmount = false;
      _highlightAccount = false;
      _highlightToAccount = false;
      _highlightToAmount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      _selectedDate = _getDefaultDateForSelectedMonth();
    });
  }

  void _startEditTransfer(TransferItem tr, int index, [String? sourceMonthId]) {
    _saveFeedOffsets();
    setState(() {
      _returnShellMode = _shellMode;
      _shellMode = AppShellMode.transferStep1;
      final absAmount = tr.amount.abs();
      _fromAmountString = absAmount % 1 == 0
          ? absAmount.toInt().toString()
          : absAmount.toStringAsFixed(2);
      final toAmt = tr.effectiveToAmount;
      _toAmountString = tr.toAccount == '-'
          ? '0'
          : (toAmt % 1 == 0 ? toAmt.toInt().toString() : toAmt.toStringAsFixed(2));
      _fromIsCentsInputMode = true;
      _toIsCentsInputMode = tr.toAccount != '-';
      _fromAccount = tr.fromAccount;
      _toAccount = tr.toAccount;

      // Extract transfer type and note from description
      String matchedType = 'Трансфер коштів';
      String notePart = '';
      final transferCats = _userCategories.where((c) => c.isTransfer).toList();
      final sortedCats = List<CategoryModel>.from(transferCats)
        ..sort((a, b) => b.name.length.compareTo(a.name.length));
      bool found = false;
      for (final cat in sortedCats) {
        if (tr.description == cat.name ||
            tr.description.startsWith('${cat.name}:') ||
            tr.description.startsWith('${cat.name} -')) {
          matchedType = cat.name;
          final remainder = tr.description.substring(cat.name.length).trim();
          notePart = remainder.startsWith(':') || remainder.startsWith('-')
              ? remainder.substring(1).trim()
              : remainder;
          found = true;
          break;
        }
      }
      if (!found) {
        final parts = tr.description.split(': ');
        if (parts.length > 1) {
          matchedType = parts[0];
          notePart = parts.sublist(1).join(': ');
        } else {
          matchedType = tr.description.isNotEmpty ? tr.description : 'Трансфер коштів';
          notePart = '';
        }
      }
      _transferType = matchedType;
      _transferNoteController.text = notePart;

      _editingTransfer = tr;
      _editingTransferIndex = index;
      _editingTransferMonthId = sourceMonthId;
      _activeTransferRow = 0;
      _hasUserEditedToAmount = tr.toAccount != '-' && tr.toAmount != null && tr.toAmount != tr.amount.abs();
      _highlightAccount = false;
      _highlightToAccount = false;
      _highlightToAmount = false;
      _highlightCategory = false;
      _animateVfdRoll = true;
      final parsedDate = DateTime.tryParse(tr.date);
      _selectedDate = parsedDate ?? _getDefaultDateForSelectedMonth();
    });
  }

  void _cancelToHome() {
    final wasAccountsOrCategories =
        _shellMode == AppShellMode.accounts || _shellMode == AppShellMode.categories || _shellMode == AppShellMode.businessHub;
    final targetMode = (_editingTx != null || _editingTransfer != null || _returnShellMode != AppShellMode.home)
        ? _returnShellMode
        : AppShellMode.home;
    setState(() {
      _shellMode = targetMode;
      _returnShellMode = AppShellMode.home;
      _categoriesIsIncome = false;
      _categoriesTabIndex = 0;
      _accountsTabIndex = 0;
      _txAmountString = '0.00';
      _fromAmountString = '0.00';
      _toAmountString = '0.00';
      _fromIsCentsInputMode = false;
      _toIsCentsInputMode = false;
      _editingTx = null;
      _editingTxIndex = null;
      _editingTxMonthId = null;
      _editingTransfer = null;
      _editingTransferIndex = null;
      _editingTransferMonthId = null;
      _activeTransferRow = 0;
      _hasUserEditedToAmount = false;
      _highlightAccount = false;
      _highlightToAccount = false;
      _highlightToAmount = false;
      _animateVfdRoll = true;
      if (targetMode == AppShellMode.home) {
        _selectedAccountFilter = null;
        _isAllPeriodsAccountFilter = false;
        _creditAllFeedItems = null;
        _pendingDeleteAccountModalName = null;
      } else if (targetMode == AppShellMode.accounts) {
        _selectedAccountFilter = null;
        _isAllPeriodsAccountFilter = false;
        _creditAllFeedItems = null;
      }
    });
    if (wasAccountsOrCategories || targetMode == AppShellMode.accounts) {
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
      id: _editingTx?.id.isNotEmpty == true ? _editingTx!.id : RecordId.generate('tx'),
      date: dateStr,
      category: actualCategory,
      subcategory: actualSubcategory,
      account: actualAccount,
      amount: _txIsExpense ? -amount.abs() : amount.abs(),
      note: _txNoteController.text.trim(),
      currency: actualAccModel.currency,
      businessPercent: finalBusinessPercent,
      isTaxDeduction: _txIsTaxDeduction,
    );

    final editMonthId = _editingTxMonthId ?? targetMonthId;
    if (_editingTx != null && _editingTxIndex != null) {
      if (_editingTxMonthId != null && _editingTxMonthId != targetMonthId) {
        await widget.repository.deleteTransaction(
          monthId: _editingTxMonthId!,
          transactionIndex: _editingTxIndex!,
          transaction: _editingTx!,
        );
        await widget.repository.addTransaction(
          monthId: targetMonthId,
          transaction: tx,
        );
      } else {
        await widget.repository.updateTransaction(
          monthId: editMonthId,
          transactionIndex: _editingTxIndex!,
          oldTransaction: _editingTx!,
          newTransaction: tx,
        );
      }
    } else {
      await widget.repository.addTransaction(
        monthId: targetMonthId,
        transaction: tx,
      );
    }

    if (isCredit && !selectedAccModel.isArchived) {
      final currentPaid = (_creditAllTimePaidAmounts[selectedAccModel.name] ?? _creditPaidAmounts[selectedAccModel.name] ?? 0.0);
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
    final availableMonths = await widget.repository.listAvailableMonths();
    if (mounted) {
      setState(() {
        _availableMonths = availableMonths;
        _selectedMonthId = targetMonthId;
      });
    }
    await _loadMonthData(targetMonthId);
    if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
      await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
    }
    if (mounted) {
      setState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _txAmountString = '0.00';
        _paymentSourceAccount = '';
        _editingTx = null;
        _editingTxIndex = null;
        _editingTxMonthId = null;
        _animateVfdRoll = true;
      });
    }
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
      final editMonthId = _editingTxMonthId ?? targetMonthId;
      await widget.repository.deleteTransaction(
        monthId: editMonthId,
        transactionIndex: _editingTxIndex!,
        transaction: _editingTx!,
      );
      final targetMode = _returnShellMode;
      final availableMonths = await widget.repository.listAvailableMonths();
      if (mounted) {
        setState(() {
          _availableMonths = availableMonths;
        });
      }
      await _loadMonthData(_selectedMonthId);
      if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
        await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
      }
      setState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _txAmountString = '0.00';
        _editingTx = null;
        _editingTxIndex = null;
        _editingTxMonthId = null;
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
      _triggerMissingHighlight(toAccount: true);
      return;
    }

    if (_transferType.isEmpty) {
      _transferType = 'Трансфер коштів';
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
      setState(() => _activeTransferRow = 1);
      _triggerMissingHighlight(toAmount: true);
      return;
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final targetMonthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    final note = _transferNoteController.text.trim();
    final description = note.isNotEmpty ? '$_transferType: $note' : _transferType;
    final sentAmount = (_toAccount == '-') ? -fromAmount.abs() : fromAmount.abs();

    final fromAcc = _userAccounts.firstWhere(
      (a) => a.name == _fromAccount,
      orElse: () => AccountModel(name: _fromAccount, currency: 'EUR'),
    );
    final toAcc = _userAccounts.firstWhere(
      (a) => a.name == _toAccount,
      orElse: () => AccountModel(name: _toAccount, currency: fromAcc.currency),
    );

    final transfer = TransferItem(
      id: _editingTransfer?.id.isNotEmpty == true ? _editingTransfer!.id : RecordId.generate('tr'),
      date: dateStr,
      description: description,
      fromAccount: _fromAccount,
      toAccount: _toAccount,
      amount: sentAmount,
      currency: fromAcc.currency,
      toAmount: (_toAccount == '-') ? null : toAmount.abs(),
      toCurrency: (_toAccount == '-') ? null : toAcc.currency,
    );

    final editMonthId = _editingTransferMonthId ?? targetMonthId;
    if (_editingTransfer != null && _editingTransferIndex != null) {
      if (_editingTransferMonthId != null && _editingTransferMonthId != targetMonthId) {
        await widget.repository.deleteTransfer(
          monthId: _editingTransferMonthId!,
          transferIndex: _editingTransferIndex!,
          transfer: _editingTransfer!,
        );
        await widget.repository.addTransfer(
          monthId: targetMonthId,
          transfer: transfer,
        );
      } else {
        await widget.repository.updateTransfer(
          monthId: editMonthId,
          transferIndex: _editingTransferIndex!,
          oldTransfer: _editingTransfer!,
          newTransfer: transfer,
        );
      }
    } else {
      await widget.repository.addTransfer(
        monthId: targetMonthId,
        transfer: transfer,
      );
    }

    final targetMode = _returnShellMode;
    final availableMonths = await widget.repository.listAvailableMonths();
    if (mounted) {
      setState(() {
        _availableMonths = availableMonths;
        _selectedMonthId = targetMonthId;
      });
    }
    await _loadMonthData(targetMonthId);
    if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
      await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
    }
    if (mounted) {
      setState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _fromAmountString = '0.00';
        _toAmountString = '0.00';
        _editingTransfer = null;
        _editingTransferIndex = null;
        _editingTransferMonthId = null;
        _activeTransferRow = 0;
        _hasUserEditedToAmount = false;
        _highlightAccount = false;
        _highlightToAccount = false;
        _highlightToAmount = false;
        _animateVfdRoll = true;
      });
    }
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
      final editMonthId = _editingTransferMonthId ?? targetMonthId;
      await widget.repository.deleteTransfer(
        monthId: editMonthId,
        transferIndex: _editingTransferIndex!,
        transfer: _editingTransfer!,
      );
      final targetMode = _returnShellMode;
      final availableMonths = await widget.repository.listAvailableMonths();
      if (mounted) {
        setState(() {
          _availableMonths = availableMonths;
        });
      }
      await _loadMonthData(_selectedMonthId);
      if (_selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!)) {
        await _loadCreditAccountAllFeedItems(_selectedAccountFilter!);
      }
      setState(() {
        _shellMode = targetMode;
        _returnShellMode = AppShellMode.home;
        _fromAmountString = '0.00';
        _toAmountString = '0.00';
        _editingTransfer = null;
        _editingTransferIndex = null;
        _editingTransferMonthId = null;
        _animateVfdRoll = true;
      });
      _restoreScrollPositions();
    }
  }

  void _resetAllowanceForm() {
    _editingAllowance = null;
    _editingAllowanceIndex = null;
    _allowanceTitleController.clear();
    _allowanceQtyController.text = '18';
    _allowanceRateController.text = '6.00';
    _allowanceNoteController.clear();
    _allowanceUnitType = 'days';
    _allowanceUnitLabel = 'дні';
    _allowanceCurrency = 'EUR';
  }

  void _resetAssetForm() {
    _editingAsset = null;
    _assetNameController.clear();
    final now = DateTime.now();
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    _assetDateController.text = '$y-$m-$d';
    _assetCostController.clear();
    _assetMonthsController.text = '36';
    _assetPercentController.text = '100';
    _assetNoteController.clear();
    _assetCurrency = 'EUR';
  }

  bool _canSaveTaxAllowance() {
    final qty = double.tryParse(_allowanceQtyController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final rate = double.tryParse(_allowanceRateController.text.trim().replaceAll(',', '.')) ?? 0.0;
    return _allowanceTitleController.text.trim().isNotEmpty && qty > 0 && rate > 0;
  }

  Future<void> _saveTaxAllowance() async {
    if (!_canSaveTaxAllowance()) return;
    final qty = double.tryParse(_allowanceQtyController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final rate = double.tryParse(_allowanceRateController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final String id = (_editingAllowance != null && _editingAllowance!.id.isNotEmpty)
        ? _editingAllowance!.id
        : RecordId.generate('nm');
    final item = TaxAllowanceItem.calculate(
      id: id,
      monthId: _selectedMonthId,
      title: _allowanceTitleController.text.trim(),
      unitType: _allowanceUnitType,
      unitLabel: _allowanceUnitLabel,
      quantity: qty,
      ratePerUnit: rate,
      currency: _allowanceCurrency,
      notes: _allowanceNoteController.text.trim(),
    );

    final current = _currentBudget;
    if (current != null) {
      final updatedList = List<TaxAllowanceItem>.from(current.taxAllowances);
      if (_editingAllowanceIndex != null &&
          _editingAllowanceIndex! >= 0 &&
          _editingAllowanceIndex! < updatedList.length) {
        updatedList[_editingAllowanceIndex!] = item;
      } else {
        final idxById = updatedList.indexWhere((x) => x.id == id);
        if (idxById >= 0) {
          updatedList[idxById] = item;
        } else {
          updatedList.add(item);
        }
      }
      final updatedBudget = current.copyWith(taxAllowances: updatedList);
      await widget.repository.saveMonth(updatedBudget);
      await widget.repository.syncBusinessReport(_selectedMonthId);
      await _loadMonthData(_selectedMonthId);
    }

    setState(() {
      _editingAllowance = null;
      _editingAllowanceIndex = null;
      _businessTabIndex = 1;
      _shellMode = AppShellMode.businessHub;
    });
  }

  Future<void> _confirmDeleteEditingAllowance() async {
    if (_editingAllowance == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        title: Center(
          child: Text(
            'delete_allowance_confirm'.tr(),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppDialog.primaryButton(
            text: 'delete'.tr(),
            backgroundColor: AppDialog.dangerColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed == true && _currentBudget != null) {
      final current = _currentBudget!;
      final updated = List<TaxAllowanceItem>.from(current.taxAllowances);
      if (_editingAllowanceIndex != null &&
          _editingAllowanceIndex! >= 0 &&
          _editingAllowanceIndex! < updated.length) {
        updated.removeAt(_editingAllowanceIndex!);
      } else {
        updated.removeWhere((x) => x.id == _editingAllowance!.id);
      }
      final updatedBudget = current.copyWith(taxAllowances: updated);
      await widget.repository.saveMonth(updatedBudget);
      await widget.repository.syncBusinessReport(_selectedMonthId);
      await _loadMonthData(_selectedMonthId);

      setState(() {
        _editingAllowance = null;
        _editingAllowanceIndex = null;
        _shellMode = AppShellMode.businessHub;
      });
    }
  }

  bool _canSaveBusinessAsset() {
    final cost = double.tryParse(_assetCostController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final months = int.tryParse(_assetMonthsController.text.trim()) ?? 0;
    return _assetNameController.text.trim().isNotEmpty && cost > 0 && months > 0;
  }

  Future<void> _saveBusinessAsset() async {
    if (!_canSaveBusinessAsset()) return;
    final cost = double.tryParse(_assetCostController.text.trim().replaceAll(',', '.')) ?? 0.0;
    final months = int.tryParse(_assetMonthsController.text.trim()) ?? 36;
    final pct = int.tryParse(_assetPercentController.text.trim().replaceAll('%', '')) ?? 100;
    final String id = (_editingAsset != null && _editingAsset!.id.isNotEmpty)
        ? _editingAsset!.id
        : RecordId.generate('as');
    final asset = BusinessAsset(
      id: id,
      name: _assetNameController.text.trim(),
      purchaseDate: _assetDateController.text.trim(),
      initialCost: cost,
      currency: _assetCurrency,
      usefulLifeMonths: months,
      businessPercent: pct,
      notes: _assetNoteController.text.trim(),
    );

    await widget.repository.addAsset(asset);
    await widget.repository.syncBusinessReport(_selectedMonthId);
    await _loadMonthData(_selectedMonthId);

    setState(() {
      _editingAsset = null;
      _businessTabIndex = 2;
      _shellMode = AppShellMode.businessHub;
    });
  }

  Future<void> _confirmDeleteEditingAsset() async {
    if (_editingAsset == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        title: Center(
          child: Text(
            'delete_asset_confirm'.tr(),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppDialog.primaryButton(
            text: 'delete'.tr(),
            backgroundColor: AppDialog.dangerColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.repository.deleteAsset(_editingAsset!.id);
      await widget.repository.syncBusinessReport(_selectedMonthId);
      await _loadMonthData(_selectedMonthId);

      setState(() {
        _editingAsset = null;
        _shellMode = AppShellMode.businessHub;
      });
    }
  }

  Future<void> _pickAssetDate() async {
    DateTime initialDate = DateTime.tryParse(_assetDateController.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      final y = picked.year.toString();
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      setState(() {
        _assetDateController.text = '$y-$m-$d';
      });
    }
  }

  // Numpad key handlers
  ({String amount, bool isCentsMode})? _applyNumpadPress(
    String currentStr,
    bool isCentsMode,
    String key,
  ) {
    final isInitialZero = currentStr == '0.00' || currentStr == '0' || currentStr.isEmpty;

    if (key == '.') {
      if (isCentsMode) return null;
      if (isInitialZero) {
        return (amount: '0.', isCentsMode: true);
      }
      if (currentStr.contains('.')) {
        return (amount: currentStr, isCentsMode: true);
      }
      return (amount: '$currentStr.', isCentsMode: true);
    }

    if (isCentsMode) {
      if (!currentStr.contains('.')) {
        final base = isInitialZero ? '0.' : '$currentStr.';
        return (amount: '$base$key', isCentsMode: true);
      }
      final parts = currentStr.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return null;
      return (amount: '$currentStr$key', isCentsMode: true);
    }

    if (isInitialZero) {
      if (key == '0') {
        return (amount: '0.00', isCentsMode: false);
      }
      return (amount: key, isCentsMode: false);
    }

    if (currentStr.contains('.')) {
      final dotIdx = currentStr.indexOf('.');
      final intPart = currentStr.substring(0, dotIdx);
      final decPart = currentStr.substring(dotIdx + 1);
      if (intPart.length >= 10) return null;
      final nextInt = intPart == '0' ? key : '$intPart$key';
      return (amount: '$nextInt.$decPart', isCentsMode: false);
    }

    if (currentStr.length >= 10) return null;
    return (amount: '$currentStr$key', isCentsMode: false);
  }

  ({String amount, bool isCentsMode})? _applyNumpadDelete(
    String currentStr,
    bool isCentsMode,
  ) {
    if (currentStr.isEmpty || currentStr == '0.00') {
      if (isCentsMode) {
        return (amount: '0.00', isCentsMode: false);
      }
      return null;
    }

    if (isCentsMode) {
      if (currentStr.endsWith('.')) {
        final stripped = currentStr.substring(0, currentStr.length - 1);
        return (
          amount: (stripped.isEmpty || stripped == '0') ? '0.00' : stripped,
          isCentsMode: false,
        );
      }
      if (currentStr.contains('.')) {
        final sub = currentStr.substring(0, currentStr.length - 1);
        if (sub.endsWith('.')) {
          final stripped = sub.substring(0, sub.length - 1);
          return (
            amount: (stripped.isEmpty || stripped == '0') ? '0.00' : stripped,
            isCentsMode: false,
          );
        }
        return (amount: sub, isCentsMode: true);
      }
      // Whole-euro edit starting in cents mode (e.g. '7600' -> switch to euros)
      return (amount: currentStr, isCentsMode: false);
    }

    if (currentStr.length <= 1) {
      return (amount: '0.00', isCentsMode: false);
    }
    var sub = currentStr.substring(0, currentStr.length - 1);
    if (sub.endsWith('.')) {
      sub = sub.substring(0, sub.length - 1);
    }
    return (
      amount: (sub.isEmpty || sub == '0') ? '0.00' : sub,
      isCentsMode: false,
    );
  }

  void _onTxNumpadPress(String key) {
    final result = _applyNumpadPress(_txAmountString, _txIsCentsInputMode, key);
    if (result == null) return;
    _animateVfdRoll = false;
    _txAmountString = result.amount;
    _txIsCentsInputMode = result.isCentsMode;
    _amountRevision.value++;
  }

  void _onTxNumpadDelete() {
    final result = _applyNumpadDelete(_txAmountString, _txIsCentsInputMode);
    if (result == null) return;
    _animateVfdRoll = false;
    _txAmountString = result.amount;
    _txIsCentsInputMode = result.isCentsMode;
    _amountRevision.value++;
  }

  void _onTxNumpadClear() {
    _animateVfdRoll = true;
    _txAmountString = '0.00';
    _txIsCentsInputMode = false;
    _amountRevision.value++;
  }

  void _onTransferNumpadPress(String key) {
    final currentStr = _activeTransferRow == 0 ? _fromAmountString : _toAmountString;
    final currentCentsMode = _activeTransferRow == 0 ? _fromIsCentsInputMode : _toIsCentsInputMode;
    final result = _applyNumpadPress(currentStr, currentCentsMode, key);
    if (result == null) return;

    _animateVfdRoll = false;
    if (_activeTransferRow == 0) {
      _fromAmountString = result.amount;
      _fromIsCentsInputMode = result.isCentsMode;
      if (!_hasUserEditedToAmount && !_isDifferentCurrencyTransfer()) {
        _toAmountString = result.amount;
        _toIsCentsInputMode = result.isCentsMode;
      }
    } else {
      _hasUserEditedToAmount = true;
      _toAmountString = result.amount;
      _toIsCentsInputMode = result.isCentsMode;
    }
    _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
      _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
    );
    _amountRevision.value++;
  }

  void _onTransferNumpadDelete() {
    final currentStr = _activeTransferRow == 0 ? _fromAmountString : _toAmountString;
    final currentCentsMode = _activeTransferRow == 0 ? _fromIsCentsInputMode : _toIsCentsInputMode;
    final result = _applyNumpadDelete(currentStr, currentCentsMode);
    if (result == null) return;

    _animateVfdRoll = false;
    if (_activeTransferRow == 0) {
      _fromAmountString = result.amount;
      _fromIsCentsInputMode = result.isCentsMode;
      if (!_hasUserEditedToAmount && !_isDifferentCurrencyTransfer()) {
        _toAmountString = result.amount;
        _toIsCentsInputMode = result.isCentsMode;
      }
    } else {
      _hasUserEditedToAmount = true;
      _toAmountString = result.amount;
      _toIsCentsInputMode = result.isCentsMode;
    }
    _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
      _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
    );
    _amountRevision.value++;
  }

  void _onTransferNumpadClear() {
    _animateVfdRoll = true;
    if (_activeTransferRow == 0) {
      _fromAmountString = '0.00';
      _fromIsCentsInputMode = false;
      if (!_hasUserEditedToAmount && !_isDifferentCurrencyTransfer()) {
        _toAmountString = '0.00';
        _toIsCentsInputMode = false;
      }
    } else {
      _hasUserEditedToAmount = true;
      _toAmountString = '0.00';
      _toIsCentsInputMode = false;
    }
    _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
      _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
    );
    _amountRevision.value++;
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
                                color: isSelected ? accColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? accColor : accColor.withValues(alpha: 0.3),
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
                            color: isSelected ? accColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected ? accColor : accColor.withValues(alpha: 0.3),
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
          _rebuildLookupIndexes();
        });
      }
    } catch (_) {}
  }

  Future<CategoryModel?> _showCreateCategoryDialog({bool isIncome = false, bool isTransfer = false}) async {
    final createdName = await showCreateCategoryDialog(
      context: context,
      repository: widget.repository,
      isIncome: isIncome,
      isTransfer: isTransfer,
    );
    if (createdName != null && mounted) {
      await _reloadCategoriesOnly();
      return _categoryByName[createdName];
    }
    return null;
  }

  Future<CategoryModel?> _showCreateSubcategoryDialog({required CategoryModel category}) async {
    final created = await showCreateSubcategoryDialog(
      context: context,
      repository: widget.repository,
      category: category,
    );
    if (created && mounted) {
      await _reloadCategoriesOnly();
      return _categoryByName[category.name];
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
            final availableCategories = _userCategories.where((c) => !c.isTransfer && c.isIncome == !_txIsExpense).toList();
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
                                          color: themeColor.withValues(alpha: 0.5),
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
                                      color: isSelected ? themeColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? themeColor : themeColor.withValues(alpha: 0.3),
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
                                              color: isSelected ? themeColor : themeColor.withValues(alpha: 0.3),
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
                                        color: isSelected ? themeColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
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
                                          color: themeColor.withValues(alpha: 0.5),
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
                                      color: isSelected ? themeColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? themeColor : themeColor.withValues(alpha: 0.3),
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
            minLines: 2,
            maxLines: 2,
            maxLength: 50,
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
                    tileColor: _toAccount == '-' ? const Color(0xFF3B82F6).withValues(alpha: 0.18) : const Color(0xFF0F172A),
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
                        _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
                          _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
                        );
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
                              final toAcc = _userAccounts.where((a) => a.name == _toAccount).firstOrNull;
                              if (toAcc != null && _toAccount != '-') {
                                if (toAcc.currency != acc.currency) {
                                  _toAmountString = '0.00';
                                  _hasUserEditedToAmount = true;
                                } else if (!_hasUserEditedToAmount || _toAmountString == '0.00' || _toAmountString == '0') {
                                  _toAmountString = _fromAmountString;
                                  _hasUserEditedToAmount = false;
                                }
                              }
                            } else {
                              _toAccount = acc.name;
                              final fromAcc = _userAccounts.where((a) => a.name == _fromAccount).firstOrNull;
                              final bool isDiffCurrency = fromAcc != null && fromAcc.currency != acc.currency;
                              if (isDiffCurrency) {
                                _toAmountString = '0.00';
                                _hasUserEditedToAmount = true;
                              } else {
                                final toAmt = double.tryParse(_toAmountString) ?? 0.0;
                                if (!_hasUserEditedToAmount || toAmt == 0.0 || _toAmountString == '0.00' || _toAmountString == '0') {
                                  _toAmountString = _fromAmountString;
                                  _hasUserEditedToAmount = false;
                                }
                              }
                            }
                            _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
                              _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
                            );
                          });
                          Navigator.pop(ctx);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? accColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected ? accColor : accColor.withValues(alpha: 0.3),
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

  void _showTransferTypePicker({CategoryModel? initialCategory}) {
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
            final transferCats = _userCategories.where((c) => c.isTransfer).toList();
            final availableCategories = transferCats.isNotEmpty
                ? transferCats
                : CategoryModel.defaultTransferCategories;
            const themeColor = Color(0xFF38BDF8);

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
                                      ? 'select_transfer_type'.tr()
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
                                      final newCat = await _showCreateCategoryDialog(isTransfer: true);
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
                                          color: themeColor.withValues(alpha: 0.5),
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
                                final isSelected = _transferType == cat.name;
                                final catIconId = cat.icon != null && cat.icon!.isNotEmpty
                                    ? cat.icon!
                                    : IconCatalog.suggestIconForName(cat.name);

                                return InkWell(
                                  onTap: () {
                                    if (cat.subcategories.isNotEmpty) {
                                      setSheetState(() {
                                        selectedCategoryForSub = cat;
                                      });
                                    } else {
                                      setState(() {
                                        _transferType = cat.name;
                                      });
                                      Navigator.pop(ctx);
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected ? themeColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? themeColor : themeColor.withValues(alpha: 0.3),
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
                                                AppIcon(
                                                  iconId: catIconId,
                                                  size: 22,
                                                  color: themeColor,
                                                  fallback: Icons.swap_horiz,
                                                ),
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
                                              color: isSelected ? themeColor : themeColor.withValues(alpha: 0.3),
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
                                  final isSelected = _transferType == selectedCategoryForSub!.name;
                                  return InkWell(
                                    onTap: () {
                                      setState(() {
                                        _transferType = selectedCategoryForSub!.name;
                                      });
                                      Navigator.pop(ctx);
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: isSelected ? themeColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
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
                                          color: themeColor.withValues(alpha: 0.5),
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

                                final sub = selectedCategoryForSub!.subcategoryItems[index - 1];
                                final isSelected = _transferType == selectedCategoryForSub!.name &&
                                    _transferNoteController.text.startsWith(sub.name);
                                final subIconId = sub.icon != null && sub.icon!.isNotEmpty
                                    ? sub.icon!
                                    : IconCatalog.suggestIconForName(sub.name);

                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _transferType = selectedCategoryForSub!.name;
                                      final curNote = _transferNoteController.text.trim();
                                      if (curNote.isEmpty) {
                                        _transferNoteController.text = sub.name;
                                      } else if (!curNote.startsWith(sub.name)) {
                                        _transferNoteController.text = '${sub.name} - $curNote';
                                      }
                                    });
                                    Navigator.pop(ctx);
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected ? themeColor.withValues(alpha: 0.25) : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? themeColor : themeColor.withValues(alpha: 0.3),
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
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
            minLines: 2,
            maxLines: 2,
            maxLength: 50,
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
    final inc = _calculateTotalIncomeMainCurrency(budget);
    final exp = _calculateTotalExpenseMainCurrency(budget);
    final symbol = CurrencyCatalog.getSymbol(CurrencyRateService.instance.mainCurrency);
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
              '${inc.abs().toStringAsFixed(2)} $symbol',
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
              '${exp.abs().toStringAsFixed(2)} $symbol',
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

  Widget _buildAccountSubline(AccountModel acc, double income, double expense) {
    const incomeColor = Color(0xFF10B981);
    const expenseColor = Color(0xFFEF4444);
    final curr = CurrencyCatalog.getSymbol(acc.currency);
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
              '${income.abs().toStringAsFixed(2)} $curr',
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
              '${expense.abs().toStringAsFixed(2)} $curr',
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
    final curr = CurrencyCatalog.getSymbol(accModel.currency);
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
    double closing = _currentBudget?.closingBalances[_fromAccount] ?? 0.0;
    if (_editingTransfer != null && _editingTransfer!.fromAccount == _fromAccount) {
      closing += _editingTransfer!.amount.abs();
    }
    final double projected = closing - entered;

    final accModel = _userAccounts.firstWhere(
      (a) => a.name == _fromAccount,
      orElse: () => AccountModel(name: _fromAccount, currency: 'EUR'),
    );
    final curr = CurrencyCatalog.getSymbol(accModel.currency);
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
    double closing = _currentBudget?.closingBalances[_toAccount] ?? 0.0;
    if (_editingTransfer != null && _editingTransfer!.toAccount == _toAccount) {
      closing -= _editingTransfer!.effectiveToAmount;
    }
    final double projected = closing + entered;

    final accModel = _userAccounts.firstWhere(
      (a) => a.name == _toAccount,
      orElse: () => AccountModel(name: _toAccount, currency: 'EUR'),
    );
    final curr = CurrencyCatalog.getSymbol(accModel.currency);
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
    final bool isHome = _shellMode == AppShellMode.home || _shellMode == AppShellMode.businessHub;
    final String dateText = isHome
        ? _formatMonthDisplay(_selectedMonthId)
        : _formatDateDisplay(_selectedDate);

    final String prevMonthId = MonthHelper.getPreviousMonthId(_selectedMonthId);
    final String nextMonthId = MonthHelper.getNextMonthId(_selectedMonthId);
    final bool hasPrevMonth = _availableMonths.contains(prevMonthId);
    final bool hasNextMonth = _availableMonths.contains(nextMonthId);

    final int activeYear = _selectedDate.year;
    final int activeMonth = _selectedDate.month;
    final int daysInActiveMonth = DateUtils.getDaysInMonth(activeYear, activeMonth);

    final bool canPrevDay = _selectedDate.day > 1;
    final bool canNextDay = _selectedDate.day < daysInActiveMonth;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(
              isHome && !hasPrevMonth ? Icons.add : Icons.chevron_left,
              color: isHome
                  ? (!hasPrevMonth ? Colors.white : Colors.white70)
                  : (canPrevDay ? Colors.white70 : Colors.white24),
            ),
            tooltip: isHome
                ? (hasPrevMonth
                    ? 'previous_month'.tr()
                    : 'create_month_tooltip'.tr(params: {'month': _formatMonthDisplay(prevMonthId)}))
                : 'previous_day'.tr(),
            onPressed: isHome
                ? () async {
                    if (hasPrevMonth) {
                      setState(() => _animateVfdRoll = true);
                      _loadMonthData(prevMonthId);
                    } else {
                      final confirmed = await ConfirmMonthCreateDialog.show(context, isNext: false);
                      if (confirmed == true) {
                        _createAndNavigateToMonth(prevMonthId);
                      }
                    }
                  }
                : (canPrevDay
                    ? () {
                        setState(() {
                          _selectedDate = DateTime(activeYear, activeMonth, _selectedDate.day - 1);
                        });
                      }
                    : null),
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
            icon: Icon(
              isHome && !hasNextMonth ? Icons.add : Icons.chevron_right,
              color: isHome
                  ? (!hasNextMonth ? Colors.white : Colors.white70)
                  : (canNextDay ? Colors.white70 : Colors.white24),
            ),
            tooltip: isHome
                ? (hasNextMonth
                    ? 'next_month'.tr()
                    : 'create_month_tooltip'.tr(params: {'month': _formatMonthDisplay(nextMonthId)}))
                : 'next_day'.tr(),
            onPressed: isHome
                ? () async {
                    if (hasNextMonth) {
                      setState(() => _animateVfdRoll = true);
                      _loadMonthData(nextMonthId);
                    } else {
                      final confirmed = await ConfirmMonthCreateDialog.show(context, isNext: true);
                      if (confirmed == true) {
                        _createAndNavigateToMonth(nextMonthId);
                      }
                    }
                  }
                : (canNextDay
                    ? () {
                        setState(() {
                          _selectedDate = DateTime(activeYear, activeMonth, _selectedDate.day + 1);
                        });
                      }
                    : null),
          ),
        ],
      ),
    );
  }

  double _calculateTotalMainCurrency(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    final accountBalances = _getOrderedAccountBalances(budget);
    return CurrencyRateService.instance.calculateTotalInMainCurrency(
      accounts: accountBalances,
    );
  }

  Map<String, AccountModel> get _accountMap => {for (final a in _userAccounts) a.name: a};

  double _calculateBusinessRevenue(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    final accMap = _accountMap;
    double sum = 0.0;
    for (final tx in budget.transactions) {
      if (tx.isIncome && BusinessReportService.isTransactionBusiness(tx, accMap)) {
        final pct = BusinessReportService.getEffectiveBusinessPercent(tx, accMap);
        sum += tx.amount * (pct / 100.0);
      }
    }
    return sum;
  }

  double _calculateBusinessTotalExpenses(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    final accMap = _accountMap;
    final opExpenseTxs = BusinessReportService.getBusinessExpenses(
      monthId: budget.monthId,
      budget: budget,
      accounts: _userAccounts,
      creditFirstMonths: _creditFirstBusinessMonths,
    );
    double opExpenses = 0.0;
    for (final tx in opExpenseTxs) {
      final pct = BusinessReportService.getEffectiveBusinessPercent(tx, accMap);
      opExpenses += tx.amount * (pct / 100.0);
    }

    double depreciation = 0.0;
    for (final asset in _userAssets.where((a) => a.isDepreciableInMonth(budget.monthId))) {
      depreciation += asset.depreciationForMonth(budget.monthId);
    }

    double allowances = 0.0;
    for (final item in budget.taxAllowances) {
      allowances += item.amount.abs();
    }

    return opExpenses.abs() + depreciation + allowances;
  }

  double _calculateNetBusinessProfit(MonthlyBudget? budget) {
    return _calculateBusinessRevenue(budget) - _calculateBusinessTotalExpenses(budget);
  }

  double _calculateTotalExpenseMainCurrency(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    final target = CurrencyRateService.instance.mainCurrency;
    final accMap = _accountMap;
    return budget.transactions.fold<double>(0.0, (sum, t) {
      if (!t.isExpense) return sum;
      final curr = t.currency.isNotEmpty ? t.currency : (accMap[t.account]?.currency ?? 'EUR');
      final converted = CurrencyRateService.instance.convert(t.amount.abs(), from: curr, to: target);
      return sum + converted;
    });
  }

  double _calculateTotalIncomeMainCurrency(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    final target = CurrencyRateService.instance.mainCurrency;
    final accMap = _accountMap;
    return budget.transactions.fold<double>(0.0, (sum, t) {
      if (!t.isIncome) return sum;
      final curr = t.currency.isNotEmpty ? t.currency : (accMap[t.account]?.currency ?? 'EUR');
      final converted = CurrencyRateService.instance.convert(t.amount.abs(), from: curr, to: target);
      return sum + converted;
    });
  }

  double _calculateTotalTransfersMainCurrency(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    final target = CurrencyRateService.instance.mainCurrency;
    final accMap = _accountMap;
    return budget.transfers.fold<double>(0.0, (sum, tr) {
      final curr = tr.currency.isNotEmpty ? tr.currency : (accMap[tr.fromAccount]?.currency ?? 'EUR');
      final converted = CurrencyRateService.instance.convert(tr.amount.abs(), from: curr, to: target);
      return sum + converted;
    });
  }

  double _calculateTotalAllowancesEur(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    double sum = 0.0;
    for (final item in budget.taxAllowances) {
      sum += item.amount.abs();
    }
    return sum;
  }

  double _calculateTotalAssetsDepreciationEur(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    double sum = 0.0;
    for (final asset in _userAssets.where((a) => a.isDepreciableInMonth(budget.monthId))) {
      sum += asset.depreciationForMonth(budget.monthId);
    }
    return sum;
  }

  double _calculateTotalTaxDeductionsEur(MonthlyBudget? budget) {
    if (budget == null) return 0.0;
    double sum = 0.0;
    for (final tx in budget.transactions) {
      if (BusinessReportService.isTaxDeduction(tx)) {
        final pct = tx.businessPercent ?? 100;
        sum += tx.amount.abs() * (pct / 100.0);
      }
    }
    return sum;
  }

  Widget _buildBusinessSubline(MonthlyBudget? budget) {
    if (budget == null) return const SizedBox();
    final revenue = _calculateBusinessRevenue(budget);
    final totalExpenses = _calculateBusinessTotalExpenses(budget);
    const revenueColor = Color(0xFF10B981);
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
              color: revenueColor,
              shadows: VfdDisplay.createSublineGlow(revenueColor),
            ),
            const SizedBox(width: 4),
            Text(
              '${revenue.abs().toStringAsFixed(2)} €',
              style: TextStyle(
                color: revenueColor,
                fontWeight: FontWeight.w700,
                fontSize: 20,
                shadows: VfdDisplay.createSublineGlow(revenueColor),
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
              '${totalExpenses.abs().toStringAsFixed(2)} €',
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

  // Persistent header: VFD Card (Always at the exact same location)
  Widget _buildPersistentVfdCard(MonthlyBudget? budget) {
    return ValueListenableBuilder<int>(
      valueListenable: _amountRevision,
      builder: (context, _, __) {
        final Color currentAccentColor;
        final dynamic currentVfdValue;
        final Widget sublineWidget;

    switch (_shellMode) {
      case AppShellMode.home:
        final filteredAcc = _selectedAccountFilter != null
            ? _userAccounts.where((a) => a.name == _selectedAccountFilter).firstOrNull
            : null;

        if (filteredAcc != null) {
          final accExpenses = budget != null
              ? budget.transactions
                  .where((t) => t.isExpense && t.account == filteredAcc.name)
                  .fold<double>(0.0, (s, t) => s + t.amount.abs())
              : 0.0;
          final accIncome = budget != null
              ? budget.transactions
                  .where((t) => t.isIncome && t.account == filteredAcc.name)
                  .fold<double>(0.0, (s, t) => s + t.amount.abs())
              : 0.0;
          final accTransfers = budget != null
              ? budget.transfers
                  .where((tr) => tr.fromAccount == filteredAcc.name || tr.toAccount == filteredAcc.name)
                  .fold<double>(0.0, (s, tr) => s + tr.amount.abs())
              : 0.0;

          final double accBalance;
          if (filteredAcc.isCredit) {
            final totalPaid = _creditAllTimePaidAmounts[filteredAcc.name] ?? _creditPaidAmounts[filteredAcc.name] ?? 0.0;
            final remainingDebt = ((filteredAcc.totalCreditAmount ?? 0.0) - totalPaid).clamp(0.0, double.infinity);
            accBalance = remainingDebt;
          } else {
            accBalance = budget?.closingBalances[filteredAcc.name] ?? 0.0;
          }

          switch (_selectedFilter) {
            case 'expense':
              currentAccentColor = const Color(0xFFEF4444);
              currentVfdValue = accExpenses;
              sublineWidget = const SizedBox.shrink();
              break;
            case 'income':
              currentAccentColor = const Color(0xFF10B981);
              currentVfdValue = accIncome;
              sublineWidget = const SizedBox.shrink();
              break;
            case 'transfer':
              currentAccentColor = const Color(0xFF3B82F6);
              currentVfdValue = accTransfers;
              sublineWidget = const SizedBox.shrink();
              break;
            case 'all':
            default:
              currentAccentColor = accBalance >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444);
              currentVfdValue = accBalance;
              sublineWidget = _buildAccountSubline(filteredAcc, accIncome, accExpenses);
              break;
          }
        } else {
          switch (_selectedFilter) {
            case 'expense':
              currentAccentColor = const Color(0xFFEF4444);
              currentVfdValue = _calculateTotalExpenseMainCurrency(budget);
              sublineWidget = const SizedBox.shrink();
              break;
            case 'income':
              currentAccentColor = const Color(0xFF10B981);
              currentVfdValue = _calculateTotalIncomeMainCurrency(budget);
              sublineWidget = const SizedBox.shrink();
              break;
            case 'transfer':
              currentAccentColor = const Color(0xFF3B82F6);
              currentVfdValue = _calculateTotalTransfersMainCurrency(budget);
              sublineWidget = const SizedBox.shrink();
              break;
            case 'all':
            default:
              final inc = _calculateTotalIncomeMainCurrency(budget);
              final exp = _calculateTotalExpenseMainCurrency(budget);
              final net = inc - exp;
              final totalMain = _calculateTotalMainCurrency(budget);
              final displayVal = _showTotalBalanceOnVfd ? totalMain : net;
              currentAccentColor = displayVal >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444);
              currentVfdValue = displayVal;
              sublineWidget = _buildHomeSubline(budget);
              break;
          }
        }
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
      case AppShellMode.transferStep2:
        currentAccentColor = const Color(0xFF3B82F6);
        currentVfdValue = (_activeTransferRow == 0 ? _fromAmountString : _toAmountString);
        sublineWidget = const SizedBox.shrink();
        break;

      case AppShellMode.accounts:
      case AppShellMode.categories:
      case AppShellMode.charts:
      case AppShellMode.export:
      case AppShellMode.fullTransactions:
        currentAccentColor = const Color(0xFF6366F1);
        currentVfdValue = 0.0;
        sublineWidget = const SizedBox.shrink();
        break;

      case AppShellMode.businessHub:
        switch (_businessTabIndex) {
          case 1: // biz_allowances (Норми)
            currentAccentColor = const Color(0xFF38BDF8);
            currentVfdValue = _calculateTotalAllowancesEur(budget);
            sublineWidget = const SizedBox.shrink();
            break;
          case 2: // biz_assets (Активи - щомісячна амортизація)
            currentAccentColor = const Color(0xFFF59E0B);
            currentVfdValue = _calculateTotalAssetsDepreciationEur(budget);
            sublineWidget = const SizedBox.shrink();
            break;
          case 3: // biz_annual (Вирахування)
            currentAccentColor = const Color(0xFFA78BFA);
            currentVfdValue = _calculateTotalTaxDeductionsEur(budget);
            sublineWidget = const SizedBox.shrink();
            break;
          case 0: // biz_all (Всі)
          default:
            final netProfit = _calculateNetBusinessProfit(budget);
            currentAccentColor = netProfit >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444);
            currentVfdValue = netProfit;
            sublineWidget = _buildBusinessSubline(budget);
            break;
        }
        break;

      case AppShellMode.addTaxAllowance:
        final qty = double.tryParse(_allowanceQtyController.text.trim().replaceAll(',', '.')) ?? 0.0;
        final rate = double.tryParse(_allowanceRateController.text.trim().replaceAll(',', '.')) ?? 0.0;
        final total = -(qty * rate);
        final currSymbol = CurrencyCatalog.getSymbol(_allowanceCurrency);
        currentAccentColor = const Color(0xFF38BDF8);
        currentVfdValue = total;
        sublineWidget = Text(
          '${qty.toStringAsFixed(0)} $_allowanceUnitLabel × ${rate.toStringAsFixed(2)} $currSymbol = ${total.toStringAsFixed(2)} $currSymbol (До вирахування)',
          style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 13, fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
        break;

      case AppShellMode.addBusinessAsset:
        final cost = double.tryParse(_assetCostController.text.trim().replaceAll(',', '.')) ?? 0.0;
        final months = int.tryParse(_assetMonthsController.text.trim()) ?? 36;
        final pct = int.tryParse(_assetPercentController.text.trim().replaceAll('%', '')) ?? 100;
        final monthlyAfa = months > 0 ? (cost / months) * (pct / 100.0) : 0.0;
        currentAccentColor = const Color(0xFFF59E0B);
        currentVfdValue = -monthlyAfa;
        sublineWidget = Text(
          '${cost.toStringAsFixed(2)} € / $months міс ($pct%) = -${monthlyAfa.toStringAsFixed(2)} €/міс (AfA)',
          style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 13, fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: currentAccentColor),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        builder: (context, animatedColor, child) {
          final effectiveColor = animatedColor ?? currentAccentColor;
          final bool isTransferMode = _shellMode == AppShellMode.transferStep1 || _shellMode == AppShellMode.transferStep2;
          final bool isTxInputMode = _shellMode == AppShellMode.addExpense ||
              _shellMode == AppShellMode.addIncome ||
              _shellMode == AppShellMode.editTransaction;
          final VfdInputBlinkTarget activeInputBlinkTarget;
          if (isTransferMode) {
            final activeCents = _activeTransferRow == 0
                ? _fromIsCentsInputMode
                : _toIsCentsInputMode;
            activeInputBlinkTarget = activeCents
                ? VfdInputBlinkTarget.cents
                : VfdInputBlinkTarget.units;
          } else if (isTxInputMode) {
            activeInputBlinkTarget = _txIsCentsInputMode
                ? VfdInputBlinkTarget.cents
                : VfdInputBlinkTarget.units;
          } else {
            activeInputBlinkTarget = VfdInputBlinkTarget.none;
          }

          final isTestEnv = WidgetsBinding.instance.runtimeType.toString().contains('Test');
          if (!isTestEnv) {
            if (activeInputBlinkTarget != VfdInputBlinkTarget.none) {
              if (!_vfdInputBlinkController.isAnimating) {
                _vfdInputBlinkController.value = 0.0;
                _vfdInputBlinkController.repeat();
              }
            } else if (_vfdInputBlinkController.isAnimating) {
              _vfdInputBlinkController.stop();
              _vfdInputBlinkController.value = 0.0;
            }
          }

          return Container(
            decoration: BoxDecoration(
              color: const Color(0xFF090D16),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: effectiveColor.withValues(alpha: 0.35),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: effectiveColor.withValues(alpha: 0.12),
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
            child: CustomPaint(
              foregroundPainter: VfdInnerFramePainter(
                accentColor: effectiveColor,
                slotsNotifier: isTransferMode ? null : _vfdSlotsNotifier,
                cardHorizontalPadding: 16.0,
                cardTopPadding: isTransferMode ? 18.0 : 25.0,
                fontSize: 72.0,
                isTransferMode: isTransferMode,
                transferTopSlots: isTransferMode ? VfdSlotsData.fromValue(_fromAmountString) : null,
                transferBottomSlots: isTransferMode ? VfdSlotsData.fromValue(_toAmountString) : null,
                transferTopColor: effectiveColor,
                transferBottomColor: (_highlightToAccount || _highlightToAmount)
                    ? Color.lerp(effectiveColor, const Color(0xFFEF4444), _blinkAnimation.value)
                    : effectiveColor,
                transferTopOpacity: _activeTransferRow == 0 ? 1.0 : 0.45,
                transferBottomOpacity: _activeTransferRow == 1
                    ? 1.0
                    : ((_highlightToAccount || _highlightToAmount)
                        ? math.max(0.45, _blinkAnimation.value)
                        : 0.45),
                inputBlinkTarget: activeInputBlinkTarget,
                inputBlinkAnimation: _vfdInputBlinkAnimation,
                activeTransferRow: _activeTransferRow,
                repaint: Listenable.merge([
                  _vfdSlotsNotifier,
                  _blinkAnimation,
                  _vfdInputBlinkAnimation,
                ]),
              ),
              child: Material(
                color: Colors.transparent,
                child: Builder(
                  builder: (context) {
                    final VoidCallback? cardOnTap;
                    if (isTransferMode) {
                      cardOnTap = () {
                        AppHaptics.buttonClick();
                        _activeTransferRow = _activeTransferRow == 0 ? 1 : 0;
                        if (_activeTransferRow == 1) {
                          _hasUserEditedToAmount = true;
                        }
                        _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
                          _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
                        );
                        _amountRevision.value++;
                      };
                    } else if (_shellMode == AppShellMode.home && _selectedFilter == 'all') {
                      cardOnTap = () {
                        setState(() {
                          _animateVfdRoll = true;
                          _showTotalBalanceOnVfd = !_showTotalBalanceOnVfd;
                        });
                      };
                    } else {
                      cardOnTap = null;
                    }

                    return InkWell(
                      key: const ValueKey('persistent_vfd_card_touch_area'),
                      borderRadius: BorderRadius.circular(16),
                      splashColor: effectiveColor.withValues(alpha: 0.12),
                      highlightColor: effectiveColor.withValues(alpha: 0.06),
                      onTap: cardOnTap,
                      child: isTransferMode
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 14.0),
                              child: AnimatedBuilder(
                                animation: _blinkAnimation,
                                builder: (context, _) {
                                  return TransferVfdDisplay(
                                    fromAmountString: _fromAmountString,
                                    toAmountString: _toAmountString,
                                    activeRow: _activeTransferRow,
                                    fromAccount: _fromAccount,
                                    toAccount: _toAccount,
                                    color: effectiveColor,
                                    fontSize: 72.0,
                                    isBlinkingTo: _highlightToAccount || _highlightToAmount,
                                    blinkProgress: (_highlightToAccount || _highlightToAmount) ? _blinkAnimation.value : 0.0,
                                    activeRowBlinkTarget: activeInputBlinkTarget,
                                    inputBlinkAnimation: _vfdInputBlinkAnimation,
                                  );
                                },
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(16.0, 25.0, 16.0, 15.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  RollingVfdDisplay(
                                    value: currentVfdValue,
                                    fontSize: 72,
                                    color: effectiveColor,
                                    letterSpacing: 2.0,
                                    rollOnChange: _animateVfdRoll,
                                    slotsNotifier: _vfdSlotsNotifier,
                                    inputBlinkTarget: activeInputBlinkTarget,
                                    inputBlinkAnimation: _vfdInputBlinkAnimation,
                                  ),
                                  const SizedBox(height: 14),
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
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
      },
    );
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
        return ValueListenableBuilder<int>(
          valueListenable: _amountRevision,
          builder: (context, _, __) => TransactionInputPanel(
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
            onNoteChanged: (val) => setState(() => _txNoteController.text = val),
            onClearNote: () => setState(() => _txNoteController.clear()),
            onKeyPress: _onTxNumpadPress,
            onDelete: _onTxNumpadDelete,
            onClear: _onTxNumpadClear,
            onSubmit: _saveTransaction,
            showSubmitButton: false,
            showBusinessFeatures: BusinessFeatureService.isEnabled.value,
            isBusiness: _txIsBusiness,
            businessPercent: _txBusinessPercent,
            isTaxDeduction: _txIsTaxDeduction,
            onToggleTaxDeduction: (val) {
              setState(() => _txIsTaxDeduction = val);
            },
            onToggleBusiness: (val) {
              setState(() {
                _txIsBusiness = val;
                if (val && _txBusinessPercent == 0) _txBusinessPercent = 100;
              });
            },
            onChangeBusinessPercent: (pct) {
              setState(() => _txBusinessPercent = pct);
            },
          ),
        );

      case AppShellMode.transferStep1:
      case AppShellMode.transferStep2:
        return ValueListenableBuilder<int>(
          valueListenable: _amountRevision,
          builder: (context, _, __) => TransferInputPanel(
            key: const ValueKey('transfer_input_panel'),
            isEditing: _editingTransfer != null,
            fromAccount: _fromAccount,
            toAccount: _toAccount,
            fromAmountString: _fromAmountString,
            toAmountString: _toAmountString,
            selectedType: _transferType,
            categories: _userCategories,
            note: _transferNoteController.text,
            accounts: _userAccounts,
            highlightFromAccount: _highlightAccount,
            highlightToAccount: _highlightToAccount,
            blinkAnimation: _blinkAnimation,
            onPickFromAccount: () => _showTransferAccountPicker(isFrom: true),
            onPickToAccount: () => _showTransferAccountPicker(isFrom: false),
            onPickType: _showTransferTypePicker,
            onNoteChanged: (val) => setState(() => _transferNoteController.text = val),
            onClearNote: () => setState(() => _transferNoteController.clear()),
            onKeyPress: _onTransferNumpadPress,
            onDelete: _onTransferNumpadDelete,
            onClear: _onTransferNumpadClear,
            onSubmit: _saveTransfer,
            showActionButton: false,
          ),
        );

      case AppShellMode.businessHub:
        return BusinessHubView(
          key: const ValueKey('business_hub_view'),
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          budget: budget,
          assets: _userAssets,
          accounts: _userAccounts,
          categories: _userCategories,
          creditFirstMonths: _creditFirstBusinessMonths,
          initialTabIndex: _businessTabIndex,
          onTabChanged: (index) {
            setState(() {
              _businessTabIndex = index;
              _animateVfdRoll = true;
            });
          },
          onDataChanged: () => _loadMonthData(_selectedMonthId),
          onAddTaxAllowance: () async {
            await showTaxAllowanceDialog(
              context: context,
              repository: widget.repository,
              monthId: _selectedMonthId,
              onDataChanged: () => _loadMonthData(_selectedMonthId),
            );
          },
          onAddBusinessAsset: () async {
            await showBusinessAssetDialog(
              context: context,
              repository: widget.repository,
              monthId: _selectedMonthId,
              onDataChanged: () => _loadMonthData(_selectedMonthId),
            );
          },
          onEditTaxAllowance: (item, index) async {
            await showTaxAllowanceDialog(
              context: context,
              repository: widget.repository,
              monthId: _selectedMonthId,
              initialItem: item,
              editIndex: index,
              onDataChanged: () => _loadMonthData(_selectedMonthId),
            );
          },
          onEditBusinessAsset: (asset) async {
            await showBusinessAssetDialog(
              context: context,
              repository: widget.repository,
              monthId: _selectedMonthId,
              initialAsset: asset,
              onDataChanged: () => _loadMonthData(_selectedMonthId),
            );
          },
          transactionCardBuilder: (context, tx, originalIndex) =>
              _buildTransactionCard(tx, originalIndex, null, true),
          onTransactionTap: (tx, originalIndex) =>
              _startEditTransaction(tx, originalIndex),
        );

      case AppShellMode.addTaxAllowance:
        return AddTaxAllowanceView(
          key: const ValueKey('add_tax_allowance_view'),
          titleController: _allowanceTitleController,
          quantityController: _allowanceQtyController,
          rateController: _allowanceRateController,
          noteController: _allowanceNoteController,
          unitType: _allowanceUnitType,
          unitLabel: _allowanceUnitLabel,
          currency: _allowanceCurrency,
          onUnitTypeChanged: (type) {
            setState(() {
              _allowanceUnitType = type;
              if (type == 'days') {
                _allowanceUnitLabel = 'дні';
              } else if (type == 'distance') {
                _allowanceUnitLabel = 'км';
              } else if (type == 'hours') {
                _allowanceUnitLabel = 'год';
              } else if (type == 'flat') {
                _allowanceUnitLabel = 'фікс';
              }
            });
          },
          onCurrencyChanged: (c) => setState(() => _allowanceCurrency = c),
          onChanged: () => setState(() {}),
        );

      case AppShellMode.addBusinessAsset:
        return AddBusinessAssetView(
          key: const ValueKey('add_business_asset_view'),
          nameController: _assetNameController,
          dateController: _assetDateController,
          costController: _assetCostController,
          monthsController: _assetMonthsController,
          percentController: _assetPercentController,
          noteController: _assetNoteController,
          currency: _assetCurrency,
          onPickDate: _pickAssetDate,
          onChanged: () => setState(() {}),
        );

      case AppShellMode.accounts:
      case AppShellMode.categories:
      case AppShellMode.charts:
      case AppShellMode.export:
      case AppShellMode.fullTransactions:
        return const SizedBox.shrink();
    }
  }

  // Normal Home Dashboard View (Accounts chips, filters, feed)
  Widget _buildHomeDashboardView(MonthlyBudget budget) {
    final accountBalances = _getOrderedAccountBalances(budget);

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

                    return Stack(
                      children: [
                        GridView.builder(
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
                            return _buildHomeAccountCard(acc, index, cardWidth, cardHeight, displayedAccounts.length);
                          },
                        ),
                        if (_activeAccountDragData != null)
                          Positioned.fill(
                            child: _buildAccountReorderDropOverlay(
                              displayedAccounts: displayedAccounts,
                              cardWidth: cardWidth,
                              cardHeight: cardHeight,
                            ),
                          ),
                      ],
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
                  Builder(
                    builder: (context) {
                      final totalMain = _calculateTotalMainCurrency(budget);
                      final mainCurr = CurrencyRateService.instance.mainCurrency;
                      final symbol = CurrencyCatalog.getSymbol(mainCurr);
                      return Text(
                        '${totalMain.toStringAsFixed(2)} $symbol',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      );
                    },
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

        // 1. Folder Tab Bar at the top, identical to Business Hub
        Container(
          color: const Color(0xFF171A24),
          child: _buildFilterTabBar(),
        ),

        // 2. Tab views with smooth fading top and bottom edge gradients and horizontal paging
        Expanded(
          child: Container(
            color: const Color(0xFF171A24),
            child: TabBarView(
              controller: _homeTabController,
              children: [
                _buildFeedTabForFilter(budget, 'all', _feedScrollController, const PageStorageKey('home_feed_list_key')),
                _buildFeedTabForFilter(budget, 'expense', _expenseFeedScrollController, const PageStorageKey('home_feed_expense_key')),
                _buildFeedTabForFilter(budget, 'income', _incomeFeedScrollController, const PageStorageKey('home_feed_income_key')),
                _buildFeedTabForFilter(budget, 'transfer', _transferFeedScrollController, const PageStorageKey('home_feed_transfer_key')),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _onReorderAccountToPosition(String fromName, int targetIndex) async {
    final fromIdx = _userAccounts.indexWhere((a) => a.name == fromName);
    if (fromIdx == -1) return;

    int destination = targetIndex;
    if (fromIdx < destination) {
      destination -= 1;
    }
    if (destination == fromIdx) return;
    destination = destination.clamp(0, _userAccounts.length - 1);

    setState(() {
      final moved = _userAccounts.removeAt(fromIdx);
      _userAccounts.insert(destination, moved);
    });

    await widget.repository.saveAccounts(_userAccounts);
    AppHaptics.buttonClick();
  }

  Widget _buildHomeAccountCard(
    _AccountDisplayItem acc,
    int index,
    double cardWidth,
    double cardHeight,
    int totalAccountsCount,
  ) {
    final isCredit = acc.isCredit;
    final accColor = isCredit
        ? const Color(0xFFF59E0B)
        : (acc.isPaymentSystem
            ? const Color(0xFFA78BFA)
            : (acc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
    final accIconId = acc.icon != null && acc.icon!.isNotEmpty
        ? acc.icon!
        : IconCatalog.suggestIconForName(acc.name);
    final curr = CurrencyCatalog.getSymbol(acc.currency);

    // Determine lateral shift and highlight for this card during reorder hovering
    double shiftX = 0.0;
    bool isReorderNeighbor = false;
    if (_hoveredAccountReorderSlot != null) {
      if (_hoveredAccountReorderSlot!.leftCardIndex == index) {
        shiftX = -5.0; // Left card shifts slightly left to widen the gap
        isReorderNeighbor = true;
      } else if (_hoveredAccountReorderSlot!.rightCardIndex == index) {
        shiftX = 5.0; // Right card shifts slightly right to widen the gap
        isReorderNeighbor = true;
      }
    }

    final tintedBgColor = Color.alphaBlend(
      accColor.withValues(alpha: 0.12),
      const Color(0xFF1E293B),
    );

    Widget buildCardBox({
      required bool isDragging,
      bool isHighlighted = false,
    }) {
      return Container(
        decoration: BoxDecoration(
          color: isDragging
              ? tintedBgColor
              : (isHighlighted ? tintedBgColor : Colors.transparent),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: (isDragging || isHighlighted)
                ? accColor.withValues(alpha: 0.75)
                : accColor.withValues(alpha: 0.35),
            width: (isDragging || isHighlighted) ? 1.5 : 1.0,
          ),
          boxShadow: (isDragging || isHighlighted)
              ? [
                  BoxShadow(
                    color: accColor.withValues(alpha: isDragging ? 0.38 : 0.22),
                    blurRadius: isDragging ? 14 : 8,
                    spreadRadius: isDragging ? 1 : 0,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                              Shadow(color: accColor.withValues(alpha: 0.6), blurRadius: 4.0),
                              Shadow(color: accColor.withValues(alpha: 0.25), blurRadius: 8.0),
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
    }

    final cardContent = Material(
      color: isReorderNeighbor ? tintedBgColor : const Color(0xFF1E293B),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () {
          final isCreditAcc = acc.isCredit || _isCreditAccount(acc.name);
          if (isCreditAcc) {
            setState(() {
              _selectedAccountFilter = acc.name;
              _creditAllFeedItems = null;
              _shellMode = AppShellMode.fullTransactions;
            });
            _loadCreditAccountAllFeedItems(acc.name);
          } else {
            setState(() {
              _selectedAccountFilter = acc.name;
              _creditAllFeedItems = null;
              _shellMode = AppShellMode.fullTransactions;
            });
          }
          if (_fullFeedScrollController.hasClients) {
            _fullFeedScrollController.jumpTo(0.0);
          }
        },
        borderRadius: BorderRadius.circular(10),
        hoverColor: accColor.withValues(alpha: 0.08),
        splashColor: accColor.withValues(alpha: 0.16),
        highlightColor: accColor.withValues(alpha: 0.08),
        child: buildCardBox(isDragging: false, isHighlighted: isReorderNeighbor),
      ),
    );

    final dragData = _HomeAccountDragData(
      fromIndex: index,
      accountName: acc.name,
    );

    return Container(
      key: ValueKey('account_card_target_${acc.name}'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(shiftX, 0, 0),
        child: LongPressDraggable<_HomeAccountDragData>(
          key: ValueKey('account_card_drag_${acc.name}'),
          data: dragData,
          delay: const Duration(milliseconds: 180),
          onDragStarted: () {
            AppHaptics.buttonClick();
            setState(() {
              _activeAccountDragData = dragData;
            });
          },
          onDragEnd: (_) {
            setState(() {
              _activeAccountDragData = null;
              _hoveredAccountReorderSlot = null;
            });
          },
          onDraggableCanceled: (_, __) {
            setState(() {
              _activeAccountDragData = null;
              _hoveredAccountReorderSlot = null;
            });
          },
          feedback: Material(
            color: Colors.transparent,
            elevation: 8,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: buildCardBox(isDragging: true),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: 0.25,
            child: cardContent,
          ),
          child: cardContent,
        ),
      ),
    );
  }

  Widget _buildAccountReorderDropOverlay({
    required List<_AccountDisplayItem> displayedAccounts,
    required double cardWidth,
    required double cardHeight,
  }) {
    final rowCount = (displayedAccounts.length / 3).ceil();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int r = 0; r < rowCount; r++) ...[
          if (r > 0) const SizedBox(height: 8.0),
          SizedBox(
            height: cardHeight,
            child: Builder(
              builder: (context) {
                final startIndex = r * 3;
                final endIndex = math.min((r + 1) * 3, displayedAccounts.length);
                final count = endIndex - startIndex;

                return Row(
                  children: [
                    // Before 1st card in row
                    _buildReorderDropZone(
                      width: cardWidth * 0.5,
                      height: cardHeight,
                      slot: _AccountReorderSlot(
                        leftCardIndex: null,
                        rightCardIndex: startIndex,
                        insertIndex: startIndex,
                      ),
                    ),

                    if (count >= 2) ...[
                      // Between 1st and 2nd card (covers right half of 1st, 8px gap, left half of 2nd)
                      _buildReorderDropZone(
                        width: cardWidth + 8.0,
                        height: cardHeight,
                        slot: _AccountReorderSlot(
                          leftCardIndex: startIndex,
                          rightCardIndex: startIndex + 1,
                          insertIndex: startIndex + 1,
                        ),
                      ),
                    ],

                    if (count >= 3) ...[
                      // Between 2nd and 3rd card (covers right half of 2nd, 8px gap, left half of 3rd)
                      _buildReorderDropZone(
                        width: cardWidth + 7.5,
                        height: cardHeight,
                        slot: _AccountReorderSlot(
                          leftCardIndex: startIndex + 1,
                          rightCardIndex: startIndex + 2,
                          insertIndex: startIndex + 2,
                        ),
                      ),
                      // After 3rd card
                      _buildReorderDropZone(
                        width: cardWidth * 0.5 + 0.5,
                        height: cardHeight,
                        slot: _AccountReorderSlot(
                          leftCardIndex: startIndex + 2,
                          rightCardIndex: null,
                          insertIndex: startIndex + 3,
                        ),
                      ),
                    ] else if (count == 2) ...[
                      Expanded(
                        child: _buildReorderDropZone(
                          width: double.infinity,
                          height: cardHeight,
                          slot: _AccountReorderSlot(
                            leftCardIndex: startIndex + 1,
                            rightCardIndex: null,
                            insertIndex: startIndex + 2,
                          ),
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: _buildReorderDropZone(
                          width: double.infinity,
                          height: cardHeight,
                          slot: _AccountReorderSlot(
                            leftCardIndex: startIndex,
                            rightCardIndex: null,
                            insertIndex: startIndex + 1,
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReorderDropZone({
    required double width,
    required double height,
    required _AccountReorderSlot slot,
  }) {
    bool isSlotValid(_AccountReorderSlot slot, _HomeAccountDragData data) {
      if (slot.insertIndex == data.fromIndex || slot.insertIndex == data.fromIndex + 1) {
        return false;
      }
      return true;
    }

    Widget content = DragTarget<_HomeAccountDragData>(
      onWillAcceptWithDetails: (details) {
        final valid = isSlotValid(slot, details.data);
        if (valid && _hoveredAccountReorderSlot != slot) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _activeAccountDragData != null) {
              setState(() => _hoveredAccountReorderSlot = slot);
            }
          });
        }
        return valid;
      },
      onMove: (details) {
        if (isSlotValid(slot, details.data)) {
          if (_hoveredAccountReorderSlot != slot) {
            setState(() => _hoveredAccountReorderSlot = slot);
          }
        }
      },
      onLeave: (_) {
        if (_hoveredAccountReorderSlot == slot) {
          setState(() => _hoveredAccountReorderSlot = null);
        }
      },
      onAcceptWithDetails: (details) {
        setState(() {
          _activeAccountDragData = null;
          _hoveredAccountReorderSlot = null;
        });
        _onReorderAccountToPosition(details.data.accountName, slot.insertIndex);
      },
      builder: (_, __, ___) => const ColoredBox(
        color: Colors.transparent,
        child: SizedBox.expand(),
      ),
    );

    if (width == double.infinity) {
      return SizedBox(height: height, child: content);
    }
    return SizedBox(width: width, height: height, child: content);
  }

  Widget _buildFeedTabForFilter(
    MonthlyBudget budget,
    String filter,
    ScrollController scrollController,
    PageStorageKey<String> key,
  ) {
    final feedItems = _buildFeedItemsForFilter(budget, filter);

    if (feedItems.isEmpty) {
      return Center(
        child: Text(
          'no_transactions_filter'.tr(),
          style: const TextStyle(color: Colors.white54, fontSize: 14),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -2.0,
          left: 0,
          right: 0,
          bottom: -2.0,
          child: _FeedWithFadingEdges(
            scrollController: scrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            child: ListView.builder(
              key: key,
              controller: scrollController,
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
      ],
    );
  }

  Widget _buildCreditAccountSummaryBanner(AccountModel creditAcc) {
    final totalCredit = creditAcc.totalCreditAmount ?? 0.0;
    final totalPaid = _creditAllTimePaidAmounts[creditAcc.name] ?? _creditPaidAmounts[creditAcc.name] ?? 0.0;
    final remaining = (totalCredit - totalPaid).clamp(0.0, double.infinity);
    final curr = CurrencyCatalog.getSymbol(creditAcc.currency);
    final double progress = totalCredit > 0 ? (totalPaid / totalCredit).clamp(0.0, 1.0) : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 10.0, 16.0, 4.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'total_credit_amount'.tr(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white54,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${totalCredit.toStringAsFixed(2)} $curr',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: Colors.white12,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'total_paid'.tr(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white54,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${totalPaid.toStringAsFixed(2)} $curr',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF10B981),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: Colors.white12,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'remaining_debt'.tr(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white54,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${remaining.toStringAsFixed(2)} $curr',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: Colors.white10,
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress >= 1.0 ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Full screen transaction feed view displayed when tapping on the active filter tab.
  Widget _buildFullTransactionsView(MonthlyBudget budget) {
    AccountModel? creditAcc;
    final isCredit = _selectedAccountFilter != null && _userAccounts.any((a) {
      if (a.name == _selectedAccountFilter && a.isCredit) {
        creditAcc = a;
        return true;
      }
      return false;
    });

    final bool isAllPeriods = isCredit || _isAllPeriodsAccountFilter;

    final List<_FeedItem> feedItems;
    if (isAllPeriods) {
      feedItems = _creditAllFeedItems ?? [];
    } else {
      feedItems = _buildFeedItems(budget);
    }

    final bool isPreviewFromAudit = _isAllPeriodsAccountFilter || _returnShellMode == AppShellMode.accounts;

    return Container(
      key: const ValueKey('full_transactions_view'),
      color: const Color(0xFF171A24),
      child: SafeArea(
        top: false,
        bottom: isPreviewFromAudit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isCredit && creditAcc != null)
              _buildCreditAccountSummaryBanner(creditAcc!),
            Expanded(
              child: (isAllPeriods && _isLoadingCreditFeed)
                  ? Center(
                      child: CircularProgressIndicator(
                        color: isCredit ? const Color(0xFFF59E0B) : const Color(0xFF818CF8),
                      ),
                    )
                  : (feedItems.isEmpty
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
                                  padding: EdgeInsets.fromLTRB(16.0, (isCredit ? 4.0 : 18.0), 16.0, isPreviewFromAudit ? 24.0 : 16.0),
                                itemCount: feedItems.length,
                                itemBuilder: (context, index) {
                                  final item = feedItems[index];
                                  if (item is _TransactionFeedItem) {
                                    return _buildTransactionCard(item.transaction, item.index, item.monthId);
                                  } else if (item is _TransferFeedItem) {
                                    return _buildTransferCard(item.transfer, item.index, item.monthId);
                                  }
                                  return const SizedBox.shrink();
                                },
                              ),
                            ),
                          ),
                        ],
                      )),
          ),
        ],
      ),
    ),
  );
  }

  Widget _buildFilterTabBar() {
    final tabs = [
      FolderTabItem(
        key: 'all',
        icon: Icons.format_list_bulleted_rounded,
        color: const Color(0x40FFFFFF),
        tooltip: 'all'.tr(),
      ),
      FolderTabItem(
        key: 'expense',
        icon: Icons.south_east,
        color: const Color(0xFFEF4444),
        tooltip: 'expenses'.tr(),
      ),
      FolderTabItem(
        key: 'income',
        icon: Icons.north_east,
        color: const Color(0xFF10B981),
        tooltip: 'income'.tr(),
      ),
      FolderTabItem(
        key: 'transfer',
        customIconBuilder: (color, shadows) => TransferIcon(
          size: 20,
          color: color,
          shadows: shadows,
        ),
        color: const Color(0xFF3B82F6),
        tooltip: 'transfers'.tr(),
      ),
    ];

    final selectedIndex = _selectedHomeTabIndex.clamp(0, tabs.length - 1);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: FolderTabsBar(
        tabs: tabs,
        selectedIndex: selectedIndex,
        onTabSelected: (index) {
          setState(() {
            _selectedHomeTabIndex = index;
            _selectedFilter = tabs[index].key;
            _animateVfdRoll = true;
          });
          _homeTabController.animateTo(index);
        },
        onActiveTabReselected: () {
          setState(() {
            _selectedAccountFilter = null;
            _shellMode = AppShellMode.fullTransactions;
          });
          if (_fullFeedScrollController.hasClients) {
            _fullFeedScrollController.jumpTo(0.0);
          }
        },
      ),
    );
  }

  List<_AccountDisplayItem> _getOrderedAccountBalances(MonthlyBudget budget) {
    final closing = budget.closingBalances;
    final list = <_AccountDisplayItem>[];
    final knownAccountNames = <String>{};

    for (final acc in _userAccounts) {
      // Record all user accounts so fallback loop never resurrects archived or credit accounts
      knownAccountNames.add(acc.name);
      knownAccountNames.add(acc.name.toLowerCase());

      if (acc.isCredit) {
        final firstMonth = _creditFirstPaymentMonths[acc.name] ?? acc.creditStartMonth;
        final lastMonth = _creditLastPaymentMonths[acc.name] ?? firstMonth;

        if (acc.isArchived) {
          // Archived credit accounts ONLY display in months where they were active / being paid
          if (firstMonth == null || lastMonth == null) {
            continue;
          }
          if (budget.monthId.compareTo(firstMonth) < 0 || budget.monthId.compareTo(lastMonth) > 0) {
            continue;
          }
        } else {
          // Active (unarchived) credit accounts display from their first payment month onward
          if (firstMonth != null && budget.monthId.compareTo(firstMonth) < 0) {
            continue;
          }
        }

        final totalPaid = _creditPaidAmounts[acc.name] ?? 0.0;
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
        if (acc.isArchived) continue;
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
    }

    for (final entry in closing.entries) {
      if (knownAccountNames.contains(entry.key) ||
          knownAccountNames.contains(entry.key.toLowerCase())) {
        continue;
      }

      final lower = entry.key.toLowerCase();
      final isPayment = lower.contains('paypal') ||
          lower.contains('klarna') ||
          lower.contains('payoneer') ||
          lower.contains('пейпел') ||
          lower.contains('пайонір');
      final isCash = !isPayment && (lower.contains('готівка') || lower == 'гаманець' || lower.contains('cash'));
      String detectedCurrency = 'EUR';
      for (final c in CurrencyCatalog.majorCurrencies) {
        final code = c['code']!;
        if (entry.key.toUpperCase().contains(code)) {
          detectedCurrency = code;
          break;
        }
      }
      list.add(_AccountDisplayItem(
        name: entry.key,
        balance: entry.value,
        currency: detectedCurrency,
        isCredit: false,
        isCash: isCash,
        isPaymentSystem: isPayment,
      ));
    }
    return list;
  }

  List<_FeedItem> _buildFeedItems(MonthlyBudget budget) {
    return _buildFeedItemsForFilter(budget, _selectedFilter);
  }

  List<_FeedItem> _buildFeedItemsForFilter(MonthlyBudget budget, String filter) {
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
        if (filter == 'all') {
          items.add(_TransactionFeedItem(tx, i));
        } else if (filter == 'expense' && tx.isExpense) {
          items.add(_TransactionFeedItem(tx, i));
        } else if (filter == 'income' && !tx.isExpense) {
          items.add(_TransactionFeedItem(tx, i));
        }
      }

      if (filter == 'all' || filter == 'transfer') {
        for (int i = budget.transfers.length - 1; i >= 0; i--) {
          items.add(_TransferFeedItem(budget.transfers[i], i));
        }
      }
    }

    final indexed = items.asMap().entries.toList();
    indexed.sort(_compareFeedItems);
    return indexed.map((e) => e.value).toList();
  }

  static int _compareFeedItems(MapEntry<int, _FeedItem> a, MapEntry<int, _FeedItem> b) {
    final itemA = a.value;
    final itemB = b.value;

    final dateA = itemA.date.length >= 10 ? itemA.date.substring(0, 10) : itemA.date;
    final dateB = itemB.date.length >= 10 ? itemB.date.substring(0, 10) : itemB.date;
    final cmp = dateB.compareTo(dateA);
    if (cmp != 0) return cmp;

    // If both dates contain time (length > 10, e.g. YYYY-MM-DD HH:mm:ss), sort by time descending
    if (itemA.date.length > 10 && itemB.date.length > 10) {
      final timeCmp = itemB.date.compareTo(itemA.date);
      if (timeCmp != 0) return timeCmp;
    }

    // Interleave transactions and transfers seamlessly according to chronological RecordId sequence
    final suffixA = _extractRecordTimestampSuffix(itemA.id);
    final suffixB = _extractRecordTimestampSuffix(itemB.id);
    final hasSuffixA = _isValidRecordSuffix(suffixA);
    final hasSuffixB = _isValidRecordSuffix(suffixB);

    if (hasSuffixA && hasSuffixB) {
      final idCmp = suffixB.compareTo(suffixA);
      if (idCmp != 0) return idCmp;
    } else if (hasSuffixA && !hasSuffixB) {
      return -1;
    } else if (!hasSuffixA && hasSuffixB) {
      return 1;
    }

    return a.key.compareTo(b.key);
  }

  static String _extractRecordTimestampSuffix(String id) {
    final idx = id.indexOf('_');
    return idx != -1 ? id.substring(idx + 1) : id;
  }

  static bool _isValidRecordSuffix(String suffix) {
    return suffix.length >= 8 && RegExp(r'^[0-9a-zA-Z]+$').hasMatch(suffix);
  }

  Widget _buildTransactionCard(TransactionItem tx, int index, [String? monthId, bool isBusinessContext = false]) {
    final isExpense = tx.isExpense;

    final CategoryModel? category = (isExpense
            ? _expenseCategoryByName[tx.category]
            : _incomeCategoryByName[tx.category]) ??
        _categoryByName[tx.category];

    SubcategoryModel? subcategory;
    if (category != null && tx.subcategory.isNotEmpty) {
      for (final s in category.subcategoryItems) {
        if (s.name == tx.subcategory) {
          subcategory = s;
          break;
        }
      }
    }
    if (subcategory == null && tx.subcategory.isNotEmpty) {
      final matchCat = _categoryByName[tx.subcategory];
      if (matchCat != null) {
        subcategory = SubcategoryModel(
          name: matchCat.name,
          icon: matchCat.icon,
          color: matchCat.color,
        );
      }
    }

    final AccountModel? account = _accountByName[tx.account];

    final isTaxDed = BusinessReportService.isTaxDeduction(tx);
    final isBiz = tx.businessPercent != null
        ? tx.businessPercent! > 0
        : (account?.isBusiness ?? false);

    AccountModel? creditAcc;
    if (_creditAccountsLower.isNotEmpty) {
      final cat = tx.category.trim().toLowerCase();
      final sub = tx.subcategory.trim().toLowerCase();
      final accName = tx.account.trim().toLowerCase();
      for (final entry in _creditAccountsLower) {
        final target = entry.lowerName;
        if (accName == target ||
            (sub.isNotEmpty && sub == target) ||
            cat == 'виплата за $target' ||
            cat == 'payment for $target' ||
            ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
            (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
            (cat.startsWith('payment for ') && cat.endsWith(target))) {
          creditAcc = entry.account;
          break;
        }
      }
    }
    return TransactionCard(
      transaction: tx,
      category: category,
      subcategory: subcategory,
      account: account,
      creditAccount: creditAcc,
      accountMap: _accountMap,
      isBusinessContext: isBusinessContext,
      onTap: () => _startEditTransaction(tx, index, monthId),
    );
  }

  Widget _buildTransferCard(TransferItem tr, int index, [String? monthId]) {
    final fromAcc = _accountByName[tr.fromAccount] ??
        AccountModel(name: tr.fromAccount, currency: tr.currency);
    final toAcc = _accountByName[tr.toAccount] ??
        AccountModel(name: tr.toAccount, currency: tr.effectiveToCurrency);

    // Identify transfer category and note from description
    CategoryModel? matchedCategory;
    String categoryName = tr.description;
    String transferNote = '';

    for (final cat in _sortedTransferCategories) {
      if (tr.description == cat.name ||
          tr.description.startsWith('${cat.name}:') ||
          tr.description.startsWith('${cat.name} -')) {
        matchedCategory = cat;
        categoryName = cat.name;
        final remainder = tr.description.substring(cat.name.length).trim();
        if (remainder.startsWith(':') || remainder.startsWith('-')) {
          transferNote = remainder.substring(1).trim();
        } else {
          transferNote = remainder;
        }
        break;
      }
    }

    if (matchedCategory == null) {
      final colonIndex = tr.description.indexOf(':');
      if (colonIndex != -1) {
        categoryName = tr.description.substring(0, colonIndex).trim();
        transferNote = tr.description.substring(colonIndex + 1).trim();
      } else {
        categoryName = tr.description.trim().isNotEmpty ? tr.description.trim() : 'transfer_type_funds'.tr();
        transferNote = '';
      }
      matchedCategory = _categoryByLowerName[categoryName.toLowerCase()] ??
          CategoryModel(name: categoryName, isTransfer: true);
    }

    return TransferCard(
      transfer: tr,
      fromAccount: fromAcc,
      toAccount: toAcc,
      matchedCategory: matchedCategory,
      categoryName: categoryName,
      transferNote: transferNote,
      onTap: () => _startEditTransfer(tr, index, monthId),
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
      case AppShellMode.transferStep2:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text(
            _editingTransfer != null
                ? 'edit_transfer'.tr()
                : 'Трансфер коштів',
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

      case AppShellMode.charts:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text('charts_analytics'.tr()),
        );

      case AppShellMode.export:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text('export_screen_title'.tr()),
        );

      case AppShellMode.fullTransactions:
        final isCreditAcc = _selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!);
        final bool isAllPeriods = isCreditAcc || _isAllPeriodsAccountFilter;
        final feedItems = isAllPeriods
            ? (_creditAllFeedItems ?? <_FeedItem>[])
            : (_currentBudget != null ? _buildFeedItems(_currentBudget!) : <_FeedItem>[]);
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
              if (isAllPeriods) ...[
                const SizedBox(width: 8),
                Text(
                  '• ${'all_periods'.tr()}',
                  style: const TextStyle(fontSize: 13, color: Colors.white54, fontWeight: FontWeight.normal),
                ),
              ] else if (_currentBudget != null) ...[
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

      case AppShellMode.businessHub:
        return AppBar(
          centerTitle: true,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'back'.tr(),
            onPressed: _cancelToHome,
          ),
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.work_outline, color: Color(0xFF38BDF8), size: 20),
              SizedBox(width: 8),
              Text(
                'Бізнес та Податки',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
        );

      case AppShellMode.addTaxAllowance:
        return AppBar(
          centerTitle: true,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'back'.tr(),
            onPressed: () {
              _resetAllowanceForm();
              setState(() => _shellMode = AppShellMode.businessHub);
            },
          ),
          title: Text(
            _editingAllowance != null ? 'edit_allowance'.tr() : 'Норми',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_editingAllowance != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'delete'.tr(),
                onPressed: _confirmDeleteEditingAllowance,
              ),
          ],
        );

      case AppShellMode.addBusinessAsset:
        return AppBar(
          centerTitle: true,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'back'.tr(),
            onPressed: () {
              _resetAssetForm();
              setState(() => _shellMode = AppShellMode.businessHub);
            },
          ),
          title: Text(
            _editingAsset != null ? 'edit_asset'.tr() : 'new_asset'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_editingAsset != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'delete'.tr(),
                onPressed: _confirmDeleteEditingAsset,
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
          initialDeleteAccountName: _pendingDeleteAccountModalName,
          onInitialDeleteHandled: () {
            setState(() {
              _pendingDeleteAccountModalName = null;
            });
          },
          onTabChanged: (tabIndex) {
            if (_accountsTabIndex != tabIndex && mounted) {
              setState(() {
                _accountsTabIndex = tabIndex;
              });
            }
          },
          onViewAccountFeed: (accountName) {
            setState(() {
              _selectedAccountFilter = accountName;
              _isAllPeriodsAccountFilter = true;
              _pendingDeleteAccountModalName = accountName;
              _creditAllFeedItems = null;
              _returnShellMode = AppShellMode.accounts;
              _shellMode = AppShellMode.fullTransactions;
            });
            _loadAccountAllFeedItems(accountName);
            if (_fullFeedScrollController.hasClients) {
              _fullFeedScrollController.jumpTo(0.0);
            }
          },
        );

      case AppShellMode.categories:
        return CategoriesScreen(
          key: _categoriesScreenKey,
          repository: widget.repository,
          isEmbedded: true,
          onCategoriesChanged: _reloadCategoriesOnly,
          onTabChanged: (tabIndex) {
            if (_categoriesTabIndex != tabIndex && mounted) {
              setState(() {
                _categoriesTabIndex = tabIndex;
                _categoriesIsIncome = tabIndex == 1;
              });
            }
          },
        );

      case AppShellMode.charts:
        return ChartsScreen(
          key: const ValueKey('embedded_charts_screen'),
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          isEmbedded: true,
        );

      case AppShellMode.export:
        return ExportScreen(
          key: const ValueKey('embedded_export_screen'),
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          isEmbedded: true,
        );

      case AppShellMode.fullTransactions:
        return _buildFullTransactionsView(budget);

      case AppShellMode.home:
      case AppShellMode.addExpense:
      case AppShellMode.addIncome:
      case AppShellMode.editTransaction:
      case AppShellMode.transferStep1:
      case AppShellMode.transferStep2:
      case AppShellMode.businessHub:
      case AppShellMode.addTaxAllowance:
      case AppShellMode.addBusinessAsset:
        return Column(
          key: const ValueKey('home_core_flow'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Fixed Top Section (Date Bar & Big VFD Card)
            _buildPersistentDateBar(),
            const SizedBox(height: 6),
            RepaintBoundary(
              child: _buildPersistentVfdCard(budget),
            ),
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
    return HomeDrawer(
      showDebugSection: HomeScreen.showDebugSection,
      onOpenAccounts: () {
        _saveFeedOffsets();
        Navigator.pop(context);
        setState(() {
          _returnShellMode = _shellMode;
          _accountsTabIndex = 0;
          _shellMode = AppShellMode.accounts;
        });
      },
      onOpenCategories: () {
        _saveFeedOffsets();
        Navigator.pop(context);
        setState(() {
          _returnShellMode = _shellMode;
          _categoriesIsIncome = false;
          _categoriesTabIndex = 0;
          _accountsTabIndex = 0;
          _shellMode = AppShellMode.categories;
        });
      },
      onOpenCharts: () {
        _saveFeedOffsets();
        Navigator.pop(context);
        setState(() {
          _returnShellMode = _shellMode;
          _shellMode = AppShellMode.charts;
        });
      },
      onOpenExport: () {
        _saveFeedOffsets();
        Navigator.pop(context);
        setState(() {
          _returnShellMode = _shellMode;
          _shellMode = AppShellMode.export;
        });
      },
      onOpenBusinessHub: () {
        _saveFeedOffsets();
        Navigator.pop(context);
        setState(() {
          _returnShellMode = _shellMode;
          _shellMode = AppShellMode.businessHub;
          _animateVfdRoll = true;
        });
      },
      onSelectFolder: () async {
        Navigator.pop(context);
        final changed = await SettingsDialog.show(context, repository: widget.repository);
        if (changed == true) {
          await _initData();
        }
      },
      onRefreshData: () async {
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
      onSelectLanguage: _showLanguageDialog,
      onSelectMainCurrency: _showMainCurrencyDialog,
      onSelectTheme: _showThemeDialog,
    );
  }

  void _showThemeDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return ValueListenableBuilder<AppThemePreset>(
          valueListenable: ThemeService.currentTheme,
          builder: (context, activeTheme, _) {
            return AlertDialog(
              backgroundColor: AppDialog.backgroundColor,
              shape: AppDialog.shape,
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              actionsAlignment: MainAxisAlignment.center,
              title: Center(
                child: Text(
                  'select_theme_title'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: ThemeService.presets.map((preset) {
                  final isSelected = preset.id == activeTheme.id;

                  return ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    tileColor: isSelected
                        ? const Color(0xFF10B981).withValues(alpha: 0.15)
                        : null,
                    leading: Icon(
                      isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: isSelected ? const Color(0xFF10B981) : Colors.white38,
                    ),
                    title: Text(
                      preset.nameKey.tr(),
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        width: 40,
                        height: 28,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF10B981)
                                : Colors.white12,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: Image.asset(
                            preset.wallpaperAsset,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                          ),
                        ),
                      ),
                    ),
                    onTap: () async {
                      await ThemeService.setTheme(preset.id);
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
      },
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
                tileColor: isSelected ? const Color(0xFF10B981).withValues(alpha: 0.15) : null,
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

  void _showMainCurrencyDialog() {
    final currentCurrency = CurrencyRateService.instance.mainCurrency;
    final availableCurrencies = CurrencyCatalog.majorCurrencies;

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
              'menu_main_currency'.tr(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: availableCurrencies.map((curr) {
                  final code = curr['code']!;
                  final symbol = curr['symbol']!;
                  final label = curr['label']!;
                  final isSelected = code == currentCurrency;

                  return ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    tileColor: isSelected ? const Color(0xFF0284C7).withValues(alpha: 0.15) : null,
                    leading: Icon(
                      isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: isSelected ? const Color(0xFF38BDF8) : Colors.white38,
                    ),
                    title: Text(
                      label,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: Text(
                      symbol,
                      style: TextStyle(
                        fontSize: 14,
                        color: isSelected ? const Color(0xFF38BDF8) : Colors.white30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onTap: () async {
                      await CurrencyRateService.instance.setMainCurrency(code);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ),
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
    if (_showWelcome) {
      return WelcomeScreen(
        repository: widget.repository,
        onCompleted: () {
          setState(() => _showWelcome = false);
          _vfdInputBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _vfdInputBlinkAnimation = VfdInputBlinkHost.createPhosphorBlinkAnimation(
      _vfdInputBlinkController,
    );

    _initData();
        },
      );
    }

    final budget = _currentBudget;

    return PopScope(
      canPop: _shellMode == AppShellMode.home,
      onPopInvoked: (didPop) {
        if (!didPop) {
          _cancelToHome();
        }
      },
      child: MetalBackground(
        child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(),
        drawer: _buildDrawer(),
        drawerEnableOpenDragGesture: _shellMode == AppShellMode.home,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : (_initErrorMessage != null || budget == null)
                ? _buildEmptyOrErrorView()
                : PageStorage(
                    bucket: _feedPageStorageBucket,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      layoutBuilder: (currentChild, previousChildren) {
                        return Stack(
                          alignment: Alignment.topCenter,
                          children: <Widget>[
                            ...previousChildren,
                            if (currentChild != null) currentChild,
                          ],
                        );
                      },
                      child: _buildMainBody(budget),
                    ),
                  ),
        bottomNavigationBar: (_isLoading || _initErrorMessage != null || budget == null)
            ? null
            : Builder(
                builder: (context) {
                  final hideBottomBar = _shellMode == AppShellMode.charts ||
                      _shellMode == AppShellMode.export ||
                      (_shellMode == AppShellMode.fullTransactions &&
                          (_isAllPeriodsAccountFilter || _returnShellMode == AppShellMode.accounts));
                  return ClipRect(
                    child: AnimatedAlign(
                      alignment: Alignment.topCenter,
                      heightFactor: hideBottomBar ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      child: AnimatedSlide(
                        offset: hideBottomBar ? const Offset(0.0, 1.0) : Offset.zero,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        child: Container(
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
                },
              ),
        ),
      ),
    );
  }

  /// Persistent bottom action bar with fluid expanding and contracting button animation across all shell modes.
  Widget _buildPersistentBottomBar() {
    return ValueListenableBuilder<int>(
      valueListenable: _amountRevision,
      builder: (context, _, __) {
        final parsedTx = double.tryParse(_txAmountString);
        final canSubmitTx = parsedTx != null && parsedTx > 0;
        final isEditingTx = _editingTx != null;

        final parsedFrom = double.tryParse(_fromAmountString);
        final canProceedTransfer = parsedFrom != null && parsedFrom > 0;
        final canSaveTransfer = canProceedTransfer;
        final isEditingTransfer = _editingTransfer != null;

        return PersistentAnimatedBottomBar(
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
          onTransferStep1Next: canProceedTransfer ? _saveTransfer : null,
          canSaveTransfer: canSaveTransfer,
          isEditingTransfer: isEditingTransfer,
          onSaveTransfer: canSaveTransfer ? _saveTransfer : null,
          onAddAccount: () => _accountsScreenKey.currentState?.showAddAccountDialog(
            tabIndexDefault: _accountsTabIndex,
          ),
          onAddCategory: () => _categoriesScreenKey.currentState?.showAddCategoryDialog(
            tabIndexDefault: _categoriesTabIndex,
          ),
          categoriesIsIncome: _categoriesIsIncome,
          categoriesTabIndex: _categoriesTabIndex,
          accountsTabIndex: _accountsTabIndex,
          onAddTaxAllowance: () async {
            await showTaxAllowanceDialog(
              context: context,
              repository: widget.repository,
              monthId: _selectedMonthId,
              onDataChanged: () => _loadMonthData(_selectedMonthId),
            );
          },
          canSaveTaxAllowance: _canSaveTaxAllowance(),
          onSaveTaxAllowance: _saveTaxAllowance,
          onAddBusinessAsset: () async {
            await showBusinessAssetDialog(
              context: context,
              repository: widget.repository,
              monthId: _selectedMonthId,
              onDataChanged: () => _loadMonthData(_selectedMonthId),
            );
          },
          canSaveBusinessAsset: _canSaveBusinessAsset(),
          onSaveBusinessAsset: _saveBusinessAsset,
        );
      },
    );
  }
}

/// Backward-compatible alias for the shared [FadingEdgesWrapper].
typedef _FeedWithFadingEdges = FadingEdgesWrapper;

class _HomeAccountDragData {
  final int fromIndex;
  final String accountName;

  const _HomeAccountDragData({
    required this.fromIndex,
    required this.accountName,
  });
}

class _AccountReorderSlot {
  final int? leftCardIndex;
  final int? rightCardIndex;
  final int insertIndex;

  const _AccountReorderSlot({
    this.leftCardIndex,
    this.rightCardIndex,
    required this.insertIndex,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _AccountReorderSlot &&
          runtimeType == other.runtimeType &&
          leftCardIndex == other.leftCardIndex &&
          rightCardIndex == other.rightCardIndex &&
          insertIndex == other.insertIndex;

  @override
  int get hashCode => Object.hash(leftCardIndex, rightCardIndex, insertIndex);
}


