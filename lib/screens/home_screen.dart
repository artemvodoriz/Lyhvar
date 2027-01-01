import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import '../models/business_asset.dart';
import '../services/app_update_service.dart';
import '../services/budget_repository_interface.dart';
import '../services/business_report_service.dart';
import '../services/database_safety_service.dart';
import '../services/icon_catalog.dart';
import '../services/sqlite_budget_repository.dart';
import '../widgets/app_icon.dart';
import '../widgets/transaction_input_panel.dart';
import '../widgets/transfer_input_panel.dart';
import '../widgets/transfer_vfd_display.dart';
import '../widgets/transfer_icon.dart';
import '../widgets/lyhvar_logo.dart';
import '../widgets/metal_background.dart';
import '../widgets/app_dialog.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/confirm_month_create_dialog.dart';
import '../widgets/vfd_display.dart';
import '../widgets/business_hub_view.dart';
import '../widgets/add_tax_allowance_view.dart';
import '../widgets/add_business_asset_view.dart';
import '../widgets/business_dialogs.dart';
import '../widgets/category_creation_dialogs.dart';
import '../widgets/home_drawer.dart';
import '../widgets/home_accounts_grid.dart';
import '../widgets/home_feed_section.dart';
import '../widgets/home_pickers.dart';
import '../widgets/home_preference_dialogs.dart';
import '../widgets/home_vfd_sublines.dart';
import '../models/tax_allowance_item.dart';
import '../services/currency_catalog.dart';
import '../services/currency_rate_service.dart';
import '../services/record_id.dart';
import '../services/business_feature_service.dart';
import '../services/home_numpad_logic.dart';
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

part 'home_entry_handlers.dart';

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
  String? _selectedCategoryFilter;
  String? _chartsCategoryFilter;
  String? _chartsPreviewMonthId;
  MonthlyBudget? _chartsPreviewBudget;
  ExportPreviewSummary? _exportPreviewSummary;
  bool _isAllPeriodsAccountFilter = false;
  String? _pendingDeleteAccountModalName;
  List<FeedItem>? _creditAllFeedItems;
  bool _isLoadingCreditFeed = false;
  String? _editingTxMonthId;
  String? _editingTransferMonthId;
  bool _isAccountsExpanded = false;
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

  void _applyState(VoidCallback fn) => setState(fn);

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
    try {
      widget.repository.setSyncDisabledCallback(null);
    } catch (_) {}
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
      try {
        widget.repository.setSyncDisabledCallback(() => _syncRunner?.stop());
      } catch (_) {}

      // Check explicit user disconnect on SQLite repositories so clean-start testing
      // survives restarts without altering or wiping the saved database file.
      SharedPreferences? prefs;
      if (widget.repository is SqliteBudgetRepository) {
        try {
          prefs = await SharedPreferences.getInstance();
        } catch (_) {}
        if (prefs?.getBool(DatabaseSafetyService.prefKeyDisconnected) == true) {
          _syncRunner?.stop();
          if (mounted) {
            setState(() {
              _showWelcome = true;
              _isLoading = false;
            });
          }
          return;
        }
      }

      var months = await widget.repository.listAvailableMonths();
      var accounts = await widget.repository.loadAccounts();
      if (accounts.isNotEmpty || months.isNotEmpty) {
        try {
          await widget.repository.syncMainCurrencyFromDatabase();
        } catch (_) {}
      }
      final categories = await widget.repository.loadCategories();
      final customIcons = await widget.repository.loadCustomIcons();
      IconCatalog.registerCustomIcons(customIcons);

      // Onboarding check: prompt user only on fresh unconfigured installs
      if (accounts.isEmpty && months.isEmpty) {
        prefs ??= await SharedPreferences.getInstance();
        final onboardingCompleted =
            prefs.getBool(DatabaseSafetyService.prefKeyOnboardingCompleted) ?? false;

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
      unawaited(_initAppUpdates());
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
      final items = <FeedItem>[];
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
            items.add(TransactionFeedItem(tx, i, mId));
          }
        }

        for (int i = budget.transfers.length - 1; i >= 0; i--) {
          final tr = budget.transfers[i];
          if (tr.fromAccount == accountName || tr.toAccount == accountName) {
            items.add(TransferFeedItem(tr, i, mId));
          }
        }
      }

      final indexed = items.asMap().entries.toList();
      indexed.sort(HomeFeedHelper.compareFeedItems);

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
              Text(
                'db_section_title'.tr(),
                style: const TextStyle(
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
                        isError ? 'error_title'.tr() : 'db_missing'.tr(),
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
                    : 'db_empty_desc'.tr(),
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
                label: Text(
                  'create_default_folder'.tr(),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                onPressed: () async {
                  final chosenCurrency = await showRequiredMainCurrencyDialog(
                    context,
                    confirmText: 'create_new_action'.tr(),
                  );
                  if (chosenCurrency == null || !mounted) return;
                  setState(() => _isLoading = true);
                  final success = await widget.repository.createDefaultDirectory(
                    mainCurrency: chosenCurrency,
                  );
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
                label: Text(
                  'db_section_title'.tr(),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                onPressed: () async {
                  final changed = await SettingsDialog.show(
                    context,
                    repository: widget.repository,
                    onDisconnected: () {
                      _syncRunner?.stop();
                      if (mounted) {
                        setState(() => _showWelcome = true);
                      }
                    },
                  );
                  if (changed == true && !_showWelcome) {
                    await _initData();
                  } else if (!_showWelcome && await widget.repository.isDatabaseActive()) {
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
            content: Text('month_create_error'.tr(params: {'error': '$e'})),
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

  // Pickers for transaction entry
  void _showTxAccountPicker() {
    showAccountPickerSheet(
      context: context,
      title: 'select_account'.tr(),
      accounts: _userAccounts.where((a) => !a.isArchived).toList(),
      selectedAccountName: _txAccount,
      onSelectAccount: _onSelectTxAccount,
    );
  }

  void _showPaymentSourceAccountPicker() {
    showAccountPickerSheet(
      context: context,
      title: 'source_account'.tr(),
      accounts: _userAccounts.where((a) => !a.isCredit && !a.isArchived).toList(),
      selectedAccountName: _paymentSourceAccount,
      onSelectAccount: (acc) {
        setState(() {
          _paymentSourceAccount = acc.name;
          if (_editingTx == null) {
            _txIsBusiness = acc.isBusiness;
            if (_txIsBusiness) {
              _txBusinessPercent = 100;
            }
          }
        });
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

    showCategoryPickerSheet(
      context: context,
      initialCategory: initialCategory,
      rootTitle: _txIsExpense ? 'select_expense_category'.tr() : 'select_income_category'.tr(),
      themeColor: _txIsExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981),
      getCategories: () => _userCategories.where((c) => !c.isTransfer && c.isIncome == !_txIsExpense).toList(),
      selectedCategoryName: _txCategory,
      isWithoutSubcategorySelected: (cat) => _txCategory == cat.name && _txSubcategory.isEmpty,
      isSubcategorySelected: (cat, sub) => _txCategory == cat.name && _txSubcategory == sub.name,
      resolveCategoryIcon: (cat) =>
          cat.icon != null && cat.icon!.isNotEmpty ? cat.icon! : (_txIsExpense ? 'arrow-down' : 'arrow-up'),
      resolveSubcategoryIcon: (cat, sub) =>
          sub.icon != null && sub.icon!.isNotEmpty ? sub.icon! : (cat.icon ?? (_txIsExpense ? 'arrow-down' : 'arrow-up')),
      categoryFallbackIcon: null,
      onCreateCategory: () => _showCreateCategoryDialog(isIncome: !_txIsExpense),
      onCreateSubcategory: (cat) => _showCreateSubcategoryDialog(category: cat),
      onSelectCategory: (cat) {
        setState(() {
          _txCategory = cat.name;
          _txSubcategory = '';
        });
      },
      onSelectSubcategory: (cat, sub) {
        setState(() {
          _txCategory = cat.name;
          _txSubcategory = sub.name;
        });
      },
    );
  }

  // Pickers for transfer entry
  void _showTransferAccountPicker({required bool isFrom}) {
    final availableAccounts = isFrom
        ? _userAccounts.where((a) => !a.isCredit && !a.isArchived).toList()
        : _userAccounts.where((a) => a.name != _fromAccount && !a.isCredit && !a.isArchived).toList();

    showAccountPickerSheet(
      context: context,
      title: isFrom ? 'select_account_from'.tr() : 'select_account_to'.tr(),
      accounts: availableAccounts,
      selectedAccountName: isFrom ? _fromAccount : _toAccount,
      showWithoutAccountOption: !isFrom,
      isWithoutAccountSelected: _toAccount == '-',
      onSelectWithoutAccount: () {
        setState(() {
          _toAccount = '-';
          _toAmountString = '0';
          _vfdSlotsNotifier.value = VfdSlotsData.fromValue(
            _activeTransferRow == 0 ? _fromAmountString : _toAmountString,
          );
        });
      },
      onSelectAccount: (acc) {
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
      },
    );
  }

  void _showTransferTypePicker({CategoryModel? initialCategory}) {
    showCategoryPickerSheet(
      context: context,
      initialCategory: initialCategory,
      rootTitle: 'select_transfer_type'.tr(),
      themeColor: const Color(0xFF38BDF8),
      getCategories: () {
        final transferCats = _userCategories.where((c) => c.isTransfer).toList();
        return transferCats.isNotEmpty ? transferCats : CategoryModel.defaultTransferCategories;
      },
      selectedCategoryName: _transferType,
      isWithoutSubcategorySelected: (cat) => _transferType == cat.name,
      isSubcategorySelected: (cat, sub) =>
          _transferType == cat.name && _transferNoteController.text.startsWith(sub.name),
      resolveCategoryIcon: (cat) =>
          cat.icon != null && cat.icon!.isNotEmpty ? cat.icon! : IconCatalog.suggestIconForName(cat.name),
      resolveSubcategoryIcon: (_, sub) =>
          sub.icon != null && sub.icon!.isNotEmpty ? sub.icon! : IconCatalog.suggestIconForName(sub.name),
      categoryFallbackIcon: Icons.swap_horiz,
      addSubcategoryFontSize: 10.5,
      onCreateCategory: () => _showCreateCategoryDialog(isTransfer: true),
      onCreateSubcategory: (cat) => _showCreateSubcategoryDialog(category: cat),
      onSelectCategory: (cat) {
        setState(() {
          _transferType = cat.name;
        });
      },
      onSelectSubcategory: (cat, sub) {
        setState(() {
          _transferType = cat.name;
          final curNote = _transferNoteController.text.trim();
          if (curNote.isEmpty) {
            _transferNoteController.text = sub.name;
          } else if (!curNote.startsWith(sub.name)) {
            _transferNoteController.text = '${sub.name} - $curNote';
          }
        });
      },
    );
  }

  // Subline calculation widgets
  Widget _buildHomeSubline(MonthlyBudget? budget) {
    if (budget == null) return const SizedBox();
    return VfdIncomeExpenseSubline(
      income: _calculateTotalIncomeMainCurrency(budget),
      expense: _calculateTotalExpenseMainCurrency(budget),
      currencySymbol: CurrencyCatalog.getSymbol(CurrencyRateService.instance.mainCurrency),
    );
  }

  Widget _buildAccountSubline(AccountModel acc, double income, double expense) {
    return VfdIncomeExpenseSubline(
      income: income,
      expense: expense,
      currencySymbol: CurrencyCatalog.getSymbol(acc.currency),
    );
  }

  Widget _buildTxBalanceSubline({required bool isExpense}) {
    final double entered = double.tryParse(_txAmountString) ?? 0.0;
    final double closing = _currentBudget?.closingBalances[_txAccount] ?? 0.0;
    final double projected = isExpense ? (closing - entered) : (closing + entered);
    final accModel = _userAccounts.firstWhere(
      (a) => a.name == _txAccount,
      orElse: () => AccountModel(name: _txAccount, currency: 'EUR'),
    );
    return VfdTxProjectedBalanceSubline(
      accountName: _txAccount,
      projectedBalance: projected,
      currencySymbol: CurrencyCatalog.getSymbol(accModel.currency),
      isExpense: isExpense,
      onPickAccount: _showTxAccountPicker,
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
    return VfdIncomeExpenseSubline(
      income: _calculateBusinessRevenue(budget),
      expense: _calculateBusinessTotalExpenses(budget),
      currencySymbol: '€',
    );
  }

  // Persistent header: VFD Card (Always at the exact same location)
  Widget _buildPersistentVfdCard(MonthlyBudget? budget) {
    return ValueListenableBuilder<int>(
      valueListenable: _amountRevision,
      builder: (context, _, _) {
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
          '${qty.toStringAsFixed(0)} $_allowanceUnitLabel × ${rate.toStringAsFixed(2)} $currSymbol = ${total.toStringAsFixed(2)} $currSymbol (${'before_deduction'.tr()})',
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
          '${cost.toStringAsFixed(2)} € / $months ${'months_short'.tr()} ($pct%) = -${monthlyAfa.toStringAsFixed(2)} €/${'months_short'.tr()} (AfA)',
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
          builder: (context, _, _) => TransactionInputPanel(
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
          builder: (context, _, _) => TransferInputPanel(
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
        return _buildBusinessHubView(budget);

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
                _allowanceUnitLabel = 'unit_days_short'.tr();
              } else if (type == 'distance') {
                _allowanceUnitLabel = 'unit_km_short'.tr();
              } else if (type == 'hours') {
                _allowanceUnitLabel = 'unit_hours_short'.tr();
              } else if (type == 'flat') {
                _allowanceUnitLabel = 'unit_flat_short'.tr();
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
  Widget _buildBusinessHubView(MonthlyBudget? budget) {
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
      useTransparentBackdrop: true,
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
          _buildTransactionCard(tx, originalIndex, budget?.monthId ?? _selectedMonthId, true),
      onTransactionTap: (tx, originalIndex) =>
          _startEditTransaction(tx, originalIndex, budget?.monthId ?? _selectedMonthId),
    );
  }

  Widget _buildHomeAccountsGridSection(MonthlyBudget budget) {
    final accountBalances = _getOrderedAccountBalances(budget);
    return HomeAccountsGrid(
      accountBalances: accountBalances,
      totalMainCurrency: _calculateTotalMainCurrency(budget),
      mainCurrencySymbol: CurrencyCatalog.getSymbol(CurrencyRateService.instance.mainCurrency),
      isExpanded: _isAccountsExpanded,
      onToggleExpanded: () {
        setState(() {
          _isAccountsExpanded = !_isAccountsExpanded;
        });
      },
      onTapAccount: (acc) {
        final isCreditAcc = acc.isCredit || _isCreditAccount(acc.name);
        if (_isDualPaneMode(context)) {
          final isSame = _selectedAccountFilter == acc.name;
          setState(() {
            _selectedAccountFilter = isSame ? null : acc.name;
            _creditAllFeedItems = null;
          });
          if (!isSame && isCreditAcc) {
            _loadCreditAccountAllFeedItems(acc.name);
          }
          if (_fullFeedScrollController.hasClients) {
            _fullFeedScrollController.jumpTo(0.0);
          }
          return;
        }
        setState(() {
          _selectedAccountFilter = acc.name;
          _creditAllFeedItems = null;
          _shellMode = AppShellMode.fullTransactions;
        });
        if (isCreditAcc) {
          _loadCreditAccountAllFeedItems(acc.name);
        }
        if (_fullFeedScrollController.hasClients) {
          _fullFeedScrollController.jumpTo(0.0);
        }
      },
      onReorderAccount: _onReorderAccountToPosition,
    );
  }

  Widget _buildHomeFeedTabs(MonthlyBudget budget) {
    final isDualPane = _isDualPaneMode(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Folder Tab Bar at the top, identical to Business Hub
        Container(
          color: Colors.transparent,
          padding: isDualPane ? const EdgeInsets.only(top: 6) : EdgeInsets.zero,
          child: HomeFilterTabBar(
            selectedIndex: _selectedHomeTabIndex,
            onTabSelected: (index, filterKey) {
              setState(() {
                _selectedHomeTabIndex = index;
                _selectedFilter = filterKey;
                _animateVfdRoll = true;
              });
              _homeTabController.animateTo(index);
            },
            onActiveTabReselected: () {
              if (_isDualPaneMode(context)) return;
              setState(() {
                _selectedAccountFilter = null;
                _shellMode = AppShellMode.fullTransactions;
              });
              if (_fullFeedScrollController.hasClients) {
                _fullFeedScrollController.jumpTo(0.0);
              }
            },
          ),
        ),

        // 2. Tab views with smooth fading top and bottom edge gradients and horizontal paging
        Expanded(
          child: Container(
            color: Colors.transparent,
            child: TabBarView(
              controller: _homeTabController,
              children: [
                HomeFeedTabList(
                  feedItems: _buildFeedItemsForFilter(budget, 'all'),
                  scrollController: _feedScrollController,
                  listKey: const PageStorageKey('home_feed_list_key'),
                  buildTransactionCard: (tx, idx, monthId) => _buildTransactionCard(tx, idx, monthId),
                  buildTransferCard: (tr, idx, monthId) => _buildTransferCard(tr, idx, monthId),
                  useAlphaMask: true,
                ),
                HomeFeedTabList(
                  feedItems: _buildFeedItemsForFilter(budget, 'expense'),
                  scrollController: _expenseFeedScrollController,
                  listKey: const PageStorageKey('home_feed_expense_key'),
                  buildTransactionCard: (tx, idx, monthId) => _buildTransactionCard(tx, idx, monthId),
                  buildTransferCard: (tr, idx, monthId) => _buildTransferCard(tr, idx, monthId),
                  useAlphaMask: true,
                ),
                HomeFeedTabList(
                  feedItems: _buildFeedItemsForFilter(budget, 'income'),
                  scrollController: _incomeFeedScrollController,
                  listKey: const PageStorageKey('home_feed_income_key'),
                  buildTransactionCard: (tx, idx, monthId) => _buildTransactionCard(tx, idx, monthId),
                  buildTransferCard: (tr, idx, monthId) => _buildTransferCard(tr, idx, monthId),
                  useAlphaMask: true,
                ),
                HomeFeedTabList(
                  feedItems: _buildFeedItemsForFilter(budget, 'transfer'),
                  scrollController: _transferFeedScrollController,
                  listKey: const PageStorageKey('home_feed_transfer_key'),
                  buildTransactionCard: (tx, idx, monthId) => _buildTransactionCard(tx, idx, monthId),
                  buildTransferCard: (tr, idx, monthId) => _buildTransferCard(tr, idx, monthId),
                  useAlphaMask: true,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHomeDashboardView(MonthlyBudget budget) {
    return Column(
      key: const ValueKey('home_dashboard_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 12px top spacing from persistent VFD display
        const SizedBox(height: 12),

        // Account Balances Section (Grid of account buttons + totals below)
        _buildHomeAccountsGridSection(budget),

        // 12px bottom spacing before filter tabs
        const SizedBox(height: 12),

        Expanded(child: _buildHomeFeedTabs(budget)),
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

  /// Full screen transaction feed view displayed when tapping on the active filter tab.
  Widget _buildFullTransactionsView(MonthlyBudget budget) {
    AccountModel? creditAcc;
    final isCredit = _selectedAccountFilter != null &&
        _userAccounts.any((a) {
          if (a.name == _selectedAccountFilter && a.isCredit) {
            creditAcc = a;
            return true;
          }
          return false;
        });

    final bool isAllPeriods = isCredit || _isAllPeriodsAccountFilter;
    final List<FeedItem> feedItems = isAllPeriods ? (_creditAllFeedItems ?? []) : _buildFeedItems(budget);
    final bool isPreviewFromAudit = _isAllPeriodsAccountFilter || _returnShellMode == AppShellMode.accounts;

    return HomeFullTransactionsView(
      creditAccount: isCredit ? creditAcc : null,
      creditTotalPaid: creditAcc != null
          ? (_creditAllTimePaidAmounts[creditAcc!.name] ?? _creditPaidAmounts[creditAcc!.name] ?? 0.0)
          : 0.0,
      isAllPeriods: isAllPeriods,
      isLoadingCreditFeed: _isLoadingCreditFeed,
      isPreviewFromAudit: isPreviewFromAudit,
      feedItems: feedItems,
      scrollController: _fullFeedScrollController,
      buildTransactionCard: (tx, idx, monthId) => _buildTransactionCard(tx, idx, monthId),
      buildTransferCard: (tr, idx, monthId) => _buildTransferCard(tr, idx, monthId),
      useAlphaMask: true,
    );
  }

  List<HomeAccountDisplayItem> _getOrderedAccountBalances(MonthlyBudget budget) {
    final closing = budget.closingBalances;
    final list = <HomeAccountDisplayItem>[];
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
        list.add(HomeAccountDisplayItem(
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
        list.add(HomeAccountDisplayItem(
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
      list.add(HomeAccountDisplayItem(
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

  List<FeedItem> _buildFeedItems(MonthlyBudget budget) {
    return _buildFeedItemsForFilter(budget, _selectedFilter);
  }

  List<FeedItem> _buildFeedItemsForFilter(MonthlyBudget budget, String filter) {
    return HomeFeedHelper.buildFeedItemsForFilter(
      budget: budget,
      filter: filter,
      selectedAccountFilter: _selectedAccountFilter,
      userAccounts: _userAccounts,
    );
  }

  Widget _buildTransactionCard(TransactionItem tx, int index, [String? monthId, bool isBusinessContext = false]) {
    return HomeFeedHelper.buildTransactionCard(
      tx: tx,
      index: index,
      monthId: monthId,
      isBusinessContext: isBusinessContext,
      expenseCategoryByName: _expenseCategoryByName,
      incomeCategoryByName: _incomeCategoryByName,
      categoryByName: _categoryByName,
      accountByName: _accountByName,
      accountMap: _accountMap,
      creditAccountsLower: _creditAccountsLower,
      onTap: () => _startEditTransaction(tx, index, monthId),
    );
  }

  Widget _buildTransferCard(TransferItem tr, int index, [String? monthId]) {
    return HomeFeedHelper.buildTransferCard(
      tr: tr,
      accountByName: _accountByName,
      sortedTransferCategories: _sortedTransferCategories,
      categoryByLowerName: _categoryByLowerName,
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
                : 'transfer_type_funds'.tr(),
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
          actions: const [],
        );

      case AppShellMode.categories:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text('categories_management'.tr()),
          actions: const [],
        );

      case AppShellMode.charts:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text('charts_analytics'.tr()),
          actions: const [],
        );

      case AppShellMode.export:
        return AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancelToHome,
          ),
          title: Text('export_screen_title'.tr()),
          actions: const [],
        );

      case AppShellMode.fullTransactions:
        final isCreditAcc = _selectedAccountFilter != null && _isCreditAccount(_selectedAccountFilter!);
        final bool isAllPeriods = isCreditAcc || _isAllPeriodsAccountFilter;
        final feedItems = isAllPeriods
            ? (_creditAllFeedItems ?? <FeedItem>[])
            : (_currentBudget != null ? _buildFeedItems(_currentBudget!) : <FeedItem>[]);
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
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.work_outline, color: Color(0xFF38BDF8), size: 20),
              const SizedBox(width: 8),
              Text(
                'menu_business_tax'.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          actions: const [],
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
            _editingAllowance != null ? 'edit_allowance'.tr() : 'allowances_tab'.tr(),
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
        final isWide = MediaQuery.sizeOf(context).width >= 860.0;
        if (_isDualPaneMode(context)) {
          return _buildDualPaneAccountsLayout(context, budget);
        }
        final accountsWidget = _buildEmbeddedAccountsScreen(
          useTransparentBackdrop: true,
        );
        if (isWide) {
          return Center(
            child: SizedBox(
              width: 439.0,
              child: accountsWidget,
            ),
          );
        }
        return accountsWidget;

      case AppShellMode.categories:
        final isWide = MediaQuery.sizeOf(context).width >= 860.0;
        if (_isDualPaneMode(context)) {
          return _buildDualPaneCategoriesLayout(context, budget);
        }
        final categoriesWidget = _buildEmbeddedCategoriesScreen(
          useTransparentBackdrop: true,
        );
        if (isWide) {
          return Center(
            child: SizedBox(
              width: 439.0,
              child: categoriesWidget,
            ),
          );
        }
        return categoriesWidget;

      case AppShellMode.charts:
        final isWide = MediaQuery.sizeOf(context).width >= 860.0;
        if (_isDualPaneMode(context)) {
          return _buildDualPaneChartsLayout(context, budget);
        }
        final chartsWidget = ChartsScreen(
          key: const ValueKey('embedded_charts_screen'),
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          isEmbedded: true,
        );
        if (isWide) {
          return Center(
            child: SizedBox(
              width: 439.0,
              child: chartsWidget,
            ),
          );
        }
        return chartsWidget;

      case AppShellMode.export:
        final isWide = MediaQuery.sizeOf(context).width >= 860.0;
        if (_isDualPaneMode(context)) {
          return _buildDualPaneExportLayout(context);
        }
        final exportWidget = ExportScreen(
          key: const ValueKey('embedded_export_screen'),
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          isEmbedded: true,
        );
        if (isWide) {
          return Center(
            child: SizedBox(
              width: 439.0,
              child: exportWidget,
            ),
          );
        }
        return exportWidget;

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
        if (_isDualPaneMode(context)) {
          return _buildDualPaneCoreLayout(context, budget);
        }
        final singlePaneContent = Column(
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
        if (MediaQuery.sizeOf(context).width >= 860.0) {
          return Center(
            child: SizedBox(
              width: 439.0,
              child: singlePaneContent,
            ),
          );
        }
        return singlePaneContent;
    }
  }

  bool _isDualPaneMode(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= 860.0;
  }

  bool get _isCoreDualPaneShell {
    switch (_shellMode) {
      case AppShellMode.home:
      case AppShellMode.addExpense:
      case AppShellMode.addIncome:
      case AppShellMode.editTransaction:
      case AppShellMode.transferStep1:
      case AppShellMode.transferStep2:
      case AppShellMode.businessHub:
      case AppShellMode.addTaxAllowance:
      case AppShellMode.addBusinessAsset:
      case AppShellMode.accounts:
      case AppShellMode.categories:
        return true;
      case AppShellMode.charts:
      case AppShellMode.export:
      case AppShellMode.fullTransactions:
        return false;
    }
  }

  ({double leftWidth, double seamWidth}) _resolveDualPaneMetrics(BuildContext context) {
    final totalWidth = MediaQuery.sizeOf(context).width;
    final features = MediaQuery.displayFeaturesOf(context);
    double? hingeLeft;
    double seamWidth = 0.0;

    for (final f in features) {
      if ((f.type == ui.DisplayFeatureType.hinge || f.type == ui.DisplayFeatureType.fold) &&
          f.bounds.height > f.bounds.width &&
          f.bounds.left > 200 &&
          f.bounds.right < totalWidth - 200) {
        hingeLeft = f.bounds.left;
        seamWidth = f.bounds.width.clamp(1.0, 32.0);
        break;
      }
    }

    // Symmetric 50/50 Duo screen split when no hardware hinge bounds are reported
    final leftWidth = hingeLeft ?? ((totalWidth - seamWidth) / 2.0);
    return (leftWidth: leftWidth, seamWidth: seamWidth);
  }

  Widget _buildEmbeddedAccountsScreen({
    required bool useTransparentBackdrop,
    ValueChanged<AccountModel>? onAccountSelected,
  }) {
    return AccountsScreen(
      key: _accountsScreenKey,
      repository: widget.repository,
      currentMonthId: _selectedMonthId,
      isEmbedded: true,
      useTransparentBackdrop: useTransparentBackdrop,
      selectedAccountName: useTransparentBackdrop ? _selectedAccountFilter : null,
      onAccountSelected: onAccountSelected,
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
        if (_isDualPaneMode(context)) {
          setState(() {
            _selectedAccountFilter = accountName;
            _isAllPeriodsAccountFilter = true;
            _creditAllFeedItems = null;
          });
          _loadAccountAllFeedItems(accountName);
          if (_fullFeedScrollController.hasClients) {
            _fullFeedScrollController.jumpTo(0.0);
          }
          return;
        }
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
  }

  Widget _buildEmbeddedCategoriesScreen({
    required bool useTransparentBackdrop,
    ValueChanged<CategoryModel>? onCategorySelected,
  }) {
    return CategoriesScreen(
      key: _categoriesScreenKey,
      repository: widget.repository,
      isEmbedded: true,
      useTransparentBackdrop: useTransparentBackdrop,
      selectedCategoryName: useTransparentBackdrop ? _selectedCategoryFilter : null,
      onCategorySelected: onCategorySelected,
      onCategoriesChanged: _reloadCategoriesOnly,
      onTabChanged: (tabIndex) {
        if (_categoriesTabIndex != tabIndex && mounted) {
          setState(() {
            _categoriesTabIndex = tabIndex;
            _categoriesIsIncome = tabIndex == 1;
            _selectedCategoryFilter = null;
          });
        }
      },
    );
  }

  Widget _buildDualPaneCategoriesLayout(BuildContext context, MonthlyBudget budget) {
    return _buildOrderedDualPaneRow(
      context: context,
      rowKey: const ValueKey('categories_dual_pane_flow'),
      feedPane: KeyedSubtree(
        key: const ValueKey('dual_pane_categories_feed_pane'),
        child: _buildDualPaneCategoriesFeedPane(budget),
      ),
      controlPane: Column(
        key: const ValueKey('dual_pane_categories_control_pane'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _buildEmbeddedCategoriesScreen(
              useTransparentBackdrop: true,
              onCategorySelected: (cat) {
                final isSame = _selectedCategoryFilter == cat.name;
                setState(() {
                  _selectedCategoryFilter = isSame ? null : cat.name;
                });
                if (_fullFeedScrollController.hasClients) {
                  _fullFeedScrollController.jumpTo(0.0);
                }
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              height: 84,
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
              child: _buildPersistentBottomBar(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDualPaneCategoriesFeedPane(MonthlyBudget budget) {
    if (_selectedCategoryFilter == null) {
      return _buildDualPaneFeedPane(budget);
    }

    final filterType = _categoriesTabIndex == 0
        ? 'expense'
        : (_categoriesTabIndex == 1 ? 'income' : 'transfer');
    return _buildDualPaneCategoryFilteredFeed(
      budget,
      categoryName: _selectedCategoryFilter!,
      filterType: filterType,
      onClear: () {
        setState(() {
          _selectedCategoryFilter = null;
        });
      },
    );
  }

  Widget _buildDualPaneCategoryFilteredFeed(
    MonthlyBudget budget, {
    required String categoryName,
    required String filterType,
    required VoidCallback onClear,
    String? keyPrefix,
  }) {
    final items = HomeFeedHelper.buildFeedItemsForFilter(
      budget: budget,
      filter: filterType,
      selectedAccountFilter: null,
      userAccounts: _userAccounts,
    ).where((item) {
      if (item is TransactionFeedItem) {
        return item.transaction.category == categoryName;
      }
      if (item is TransferFeedItem) {
        final desc = item.transfer.description;
        return desc == categoryName || desc.startsWith('$categoryName - ');
      }
      return false;
    }).toList();

    return Column(
      key: ValueKey('${keyPrefix ?? 'dual_pane_category_filter'}_$categoryName'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
          color: const Color(0x66171A24),
          child: Row(
            children: [
              const Icon(Icons.category_rounded, size: 16, color: Color(0xFF818CF8)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  categoryName,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white70),
                label: Text('all'.tr(), style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ),
            ],
          ),
        ),
        Expanded(
          child: HomeFullTransactionsView(
            creditAccount: null,
            creditTotalPaid: 0.0,
            isAllPeriods: false,
            isLoadingCreditFeed: false,
            isPreviewFromAudit: false,
            feedItems: items,
            scrollController: _fullFeedScrollController,
            buildTransactionCard: (tx, idx, monthId) => _buildTransactionCard(tx, idx, monthId),
            buildTransferCard: (tr, idx, monthId) => _buildTransferCard(tr, idx, monthId),
            useAlphaMask: true,
          ),
        ),
      ],
    );
  }

  Future<void> _loadChartsPreviewMonth(String monthId) async {
    setState(() {
      _chartsPreviewMonthId = monthId;
      if (monthId == _selectedMonthId) {
        _chartsPreviewBudget = null;
      }
    });
    if (monthId == _selectedMonthId) return;
    try {
      final loaded = await widget.repository.loadMonth(monthId);
      if (mounted && _chartsPreviewMonthId == monthId) {
        setState(() {
          _chartsPreviewBudget = loaded;
        });
      }
    } catch (_) {}
  }

  Widget _buildDualPaneExportLayout(BuildContext context) {
    return _buildOrderedDualPaneRow(
      context: context,
      rowKey: const ValueKey('export_dual_pane_flow'),
      feedPane: KeyedSubtree(
        key: const ValueKey('dual_pane_export_preview_pane'),
        child: _buildDualPaneExportPreviewPane(),
      ),
      controlPane: KeyedSubtree(
        key: const ValueKey('dual_pane_export_control_pane'),
        child: ExportScreen(
          key: const ValueKey('embedded_export_screen'),
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          isEmbedded: true,
          onPreviewUpdated: (summary) {
            if (!mounted) return;
            setState(() {
              _exportPreviewSummary = summary;
            });
          },
        ),
      ),
    );
  }

  Widget _buildDualPaneExportPreviewPane() {
    final summary = _exportPreviewSummary;
    if (summary == null) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF10B981)),
      );
    }

    final fileName = summary.startMonthId == summary.endMonthId
        ? 'Lyhvar_${summary.startMonthId}.xlsx'
        : 'Lyhvar_${summary.startMonthId}_${summary.endMonthId}.xlsx';
    final totalIncome = summary.rows.fold<double>(0.0, (s, r) => s + r.incomeMain);
    final totalExpense = summary.rows.fold<double>(0.0, (s, r) => s + r.expenseMain);
    final totalNet = totalIncome - totalExpense;
    final curr = summary.mainCurrencySymbol;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 12.0, 12.0, 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Report Header Card
          Container(
            padding: const EdgeInsets.all(14.0),
            decoration: BoxDecoration(
              color: const Color(0xCC1E293B),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.table_chart_outlined, size: 18, color: Color(0xFF10B981)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        fileName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildSheetBadge('Summary', const Color(0xFF38BDF8)),
                    _buildSheetBadge('${summary.monthsCount} ${'months'.tr()}', const Color(0xFF10B981)),
                    _buildSheetBadge('${summary.accountsCount} ${'accounts'.tr()}', const Color(0xFFA78BFA)),
                    if (summary.includeBusinessSheet)
                      _buildSheetBadge('business_badge'.tr(), const Color(0xFFF59E0B)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x991E293B),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              border: Border.all(color: Colors.white12),
            ),
            child: const Row(
              children: [
                Expanded(flex: 3, child: Text('YYYY-MM', style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w600))),
                Expanded(flex: 1, child: Text('#', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w600))),
                Expanded(flex: 2, child: Text('+', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: Color(0xFF10B981), fontWeight: FontWeight.w600))),
                Expanded(flex: 2, child: Text('-', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: Color(0xFFEF4444), fontWeight: FontWeight.w600))),
                Expanded(flex: 2, child: Text('Σ', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600))),
              ],
            ),
          ),

          // Table Rows
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0x661E293B),
                border: Border.all(color: Colors.white12),
              ),
              child: summary.rows.isEmpty
                  ? Center(
                      child: Text(
                        'no_transactions_filter'.tr(),
                        style: const TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: summary.rows.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, color: Colors.white10),
                      itemBuilder: (context, index) {
                        final row = summary.rows[index];
                        final net = row.netMain;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  row.monthId,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Expanded(
                                flex: 1,
                                child: Text(
                                  '${row.operationsCount}',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  row.incomeMain.toStringAsFixed(0),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(color: Color(0xFF10B981), fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  row.expenseMain.toStringAsFixed(0),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${net >= 0 ? '+' : ''}${net.toStringAsFixed(0)}',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: net >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),

          // Totals Footer Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xCC1E293B),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Σ $curr',
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    '${summary.operationsCount}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    totalIncome.toStringAsFixed(0),
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    totalExpense.toStringAsFixed(0),
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    '${totalNet >= 0 ? '+' : ''}${totalNet.toStringAsFixed(0)}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: totalNet >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Widget _buildDualPaneChartsLayout(BuildContext context, MonthlyBudget budget) {
    final activeBudget = (_chartsPreviewMonthId == null ||
            _chartsPreviewMonthId == _selectedMonthId ||
            _chartsPreviewBudget == null)
        ? budget
        : _chartsPreviewBudget!;

    final Widget feedPane = _chartsCategoryFilter == null
        ? _buildDualPaneFeedPane(activeBudget)
        : _buildDualPaneCategoryFilteredFeed(
            activeBudget,
            categoryName: _chartsCategoryFilter!,
            filterType: 'expense',
            keyPrefix: 'dual_pane_charts_category_filter',
            onClear: () {
              setState(() {
                _chartsCategoryFilter = null;
              });
            },
          );

    return _buildOrderedDualPaneRow(
      context: context,
      rowKey: const ValueKey('charts_dual_pane_flow'),
      feedPane: KeyedSubtree(
        key: const ValueKey('dual_pane_charts_feed_pane'),
        child: feedPane,
      ),
      controlPane: KeyedSubtree(
        key: const ValueKey('dual_pane_charts_control_pane'),
        child: ChartsScreen(
          key: const ValueKey('embedded_charts_screen'),
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          isEmbedded: true,
          selectedCategoryName: _chartsCategoryFilter,
          onCategorySelected: (categoryName) {
            setState(() {
              _chartsCategoryFilter = _chartsCategoryFilter == categoryName ? null : categoryName;
            });
            if (_fullFeedScrollController.hasClients) {
              _fullFeedScrollController.jumpTo(0.0);
            }
          },
          onMonthChanged: _loadChartsPreviewMonth,
        ),
      ),
    );
  }

  Widget _buildDualPaneAccountsLayout(BuildContext context, MonthlyBudget budget) {
    return _buildOrderedDualPaneRow(
      context: context,
      rowKey: const ValueKey('accounts_dual_pane_flow'),
      feedPane: KeyedSubtree(
        key: const ValueKey('dual_pane_accounts_feed_pane'),
        child: _buildDualPaneFeedPane(budget),
      ),
      controlPane: Column(
        key: const ValueKey('dual_pane_accounts_control_pane'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _buildEmbeddedAccountsScreen(
              useTransparentBackdrop: true,
              onAccountSelected: (acc) {
                final isCreditAcc = acc.isCredit || _isCreditAccount(acc.name);
                final isSame = _selectedAccountFilter == acc.name;
                setState(() {
                  _selectedAccountFilter = isSame ? null : acc.name;
                  _isAllPeriodsAccountFilter = false;
                  _creditAllFeedItems = null;
                });
                if (!isSame && isCreditAcc) {
                  _loadCreditAccountAllFeedItems(acc.name);
                }
                if (_fullFeedScrollController.hasClients) {
                  _fullFeedScrollController.jumpTo(0.0);
                }
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              height: 84,
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
              child: _buildPersistentBottomBar(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderedDualPaneRow({
    required BuildContext context,
    required Key rowKey,
    required Widget feedPane,
    required Widget controlPane,
  }) {
    final metrics = _resolveDualPaneMetrics(context);
    final controlFirst = Theme.of(context).platform == TargetPlatform.macOS;
    final firstPane = controlFirst ? controlPane : feedPane;
    final secondPane = controlFirst ? feedPane : controlPane;

    return Row(
      key: rowKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: metrics.leftWidth,
          child: firstPane,
        ),
        if (metrics.seamWidth > 0) SizedBox(width: metrics.seamWidth),
        Expanded(
          child: secondPane,
        ),
      ],
    );
  }

  Widget _buildDualPaneCoreLayout(BuildContext context, MonthlyBudget budget) {
    final Widget controlBody;
    if (_shellMode == AppShellMode.home || _shellMode == AppShellMode.businessHub) {
      controlBody = SingleChildScrollView(
        key: const ValueKey('dual_pane_control_accounts'),
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: _buildHomeAccountsGridSection(budget),
      );
    } else {
      controlBody = AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: _buildCurrentBottomView(budget),
      );
    }

    return _buildOrderedDualPaneRow(
      context: context,
      rowKey: const ValueKey('home_dual_pane_flow'),
      feedPane: KeyedSubtree(
        key: const ValueKey('dual_pane_feed_pane'),
        child: _buildDualPaneFeedPane(budget),
      ),
      controlPane: Column(
        key: const ValueKey('dual_pane_control_pane'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPersistentDateBar(),
          const SizedBox(height: 6),
          RepaintBoundary(
            child: _buildPersistentVfdCard(budget),
          ),
          const SizedBox(height: 6),
          Expanded(child: controlBody),
          SafeArea(
            top: false,
            child: Container(
              height: 84,
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
              child: _buildPersistentBottomBar(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDualPaneFeedPane(MonthlyBudget budget) {
    if (_shellMode == AppShellMode.businessHub ||
        _shellMode == AppShellMode.addTaxAllowance ||
        _shellMode == AppShellMode.addBusinessAsset) {
      return _buildBusinessHubView(budget);
    }

    if (_selectedAccountFilter != null) {
      final isCreditAcc = _isCreditAccount(_selectedAccountFilter!);
      final headerTitle = isCreditAcc
          ? '${_selectedAccountFilter!} • ${'all_periods'.tr()}'
          : _selectedAccountFilter!;
      return Column(
        key: ValueKey('dual_pane_account_filter_$_selectedAccountFilter'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
            color: const Color(0x66171A24),
            child: Row(
              children: [
                const Icon(Icons.filter_list_rounded, size: 16, color: Color(0xFF38BDF8)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    headerTitle,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedAccountFilter = null;
                      _creditAllFeedItems = null;
                    });
                  },
                  icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white70),
                  label: Text('all'.tr(), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ),
              ],
            ),
          ),
          Expanded(child: _buildFullTransactionsView(budget)),
        ],
      );
    }

    return _buildHomeFeedTabs(budget);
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
          _selectedCategoryFilter = null;
          _shellMode = AppShellMode.categories;
        });
      },
      onOpenCharts: () {
        _saveFeedOffsets();
        Navigator.pop(context);
        setState(() {
          _returnShellMode = _shellMode;
          _chartsCategoryFilter = null;
          _chartsPreviewMonthId = null;
          _chartsPreviewBudget = null;
          _shellMode = AppShellMode.charts;
        });
      },
      onOpenExport: () {
        _saveFeedOffsets();
        Navigator.pop(context);
        setState(() {
          _returnShellMode = _shellMode;
          _exportPreviewSummary = null;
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
        final changed = await SettingsDialog.show(
          context,
          repository: widget.repository,
          onDisconnected: () {
            _syncRunner?.stop();
            if (mounted) {
              setState(() => _showWelcome = true);
            }
          },
        );
        if (changed == true && !_showWelcome) {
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
      onSelectLanguage: () => showLanguagePreferenceDialog(context),
      onSelectMainCurrency: () => showMainCurrencyPreferenceDialog(
        context,
        repository: widget.repository,
      ),
      onSelectTheme: () => showThemePreferenceDialog(context),
      onTapVersion: () {
        Navigator.pop(context);
        unawaited(_handleManualUpdateCheck());
      },
    );
  }

  Future<void> _initAppUpdates() async {
    final service = AppUpdateService.instance;
    await service.getInstalledVersion();
    if (!service.isSupported || !mounted) return;
    await service.cleanupOldApks();

    final result = await service.checkForUpdate();
    if (!mounted || _showWelcome) return;
    if (result.status == UpdateCheckStatus.available &&
        result.update != null &&
        result.installedVersion != null) {
      await AppUpdateDialog.show(
        context,
        update: result.update!,
        installedVersion: result.installedVersion!,
        service: service,
      );
    }
  }

  Future<void> _handleManualUpdateCheck() async {
    final service = AppUpdateService.instance;
    final installed = await service.getInstalledVersion();
    if (!service.isSupported || !mounted) return;

    final cached = service.availableUpdate.value;
    if (cached != null && AppUpdateService.isNewerRelease(installed, cached)) {
      await AppUpdateDialog.show(
        context,
        update: cached,
        installedVersion: installed,
        service: service,
      );
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text('update_checking'.tr()),
        duration: const Duration(seconds: 2),
      ),
    );

    final result = await service.checkForUpdate(force: true);
    if (!mounted) return;
    messenger?.hideCurrentSnackBar();

    if ((result.status == UpdateCheckStatus.available ||
            result.status == UpdateCheckStatus.dismissed) &&
        result.update != null &&
        result.installedVersion != null) {
      await AppUpdateDialog.show(
        context,
        update: result.update!,
        installedVersion: result.installedVersion!,
        service: service,
      );
    } else if (result.status == UpdateCheckStatus.upToDate) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text('update_up_to_date'.tr()),
          duration: const Duration(seconds: 2),
        ),
      );
    } else if (result.status == UpdateCheckStatus.error) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text('update_check_failed'.tr()),
          backgroundColor: AppDialog.dangerColor,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showWelcome) {
      return WelcomeScreen(
        repository: widget.repository,
        onCompleted: () async {
          setState(() {
            _showWelcome = false;
            _isLoading = true;
            _initErrorMessage = null;
          });
          await _initData();
          _startSyncPolling();
          if (mounted && _currentBudget == null) {
            await _loadMonthData(_selectedMonthId);
          }
        },
      );
    }

    final budget = _currentBudget;

    return PopScope(
      canPop: _shellMode == AppShellMode.home,
      onPopInvokedWithResult: (didPop, _) {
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
                      key: ValueKey('body_switcher_${_isDualPaneMode(context)}'),
                      duration: const Duration(milliseconds: 250),
                      layoutBuilder: (currentChild, previousChildren) {
                        return Stack(
                          alignment: Alignment.topCenter,
                          children: <Widget>[
                            ...previousChildren,
                            ?currentChild,
                          ],
                        );
                      },
                      child: _buildMainBody(budget),
                    ),
                  ),
        bottomNavigationBar: (_isLoading ||
                _initErrorMessage != null ||
                budget == null ||
                (_isDualPaneMode(context) && _isCoreDualPaneShell))
            ? null
            : Builder(
                builder: (context) {
                  final hideBottomBar = _shellMode == AppShellMode.charts ||
                      _shellMode == AppShellMode.export ||
                      (_shellMode == AppShellMode.fullTransactions &&
                          (_isAllPeriodsAccountFilter || _returnShellMode == AppShellMode.accounts));
                  return ClipRect(
                    clipBehavior: hideBottomBar ? Clip.hardEdge : Clip.none,
                    child: AnimatedAlign(
                      alignment: Alignment.topCenter,
                      heightFactor: hideBottomBar ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      child: AnimatedSlide(
                        offset: hideBottomBar ? const Offset(0.0, 1.0) : Offset.zero,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        child: SafeArea(
                          top: false,
                          child: Center(
                            heightFactor: 1.0,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.sizeOf(context).width >= 860.0 ? 439.0 : double.infinity,
                              ),
                              child: Container(
                                height: 84,
                                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
                                child: _buildPersistentBottomBar(),
                              ),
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
      builder: (context, _, _) {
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


