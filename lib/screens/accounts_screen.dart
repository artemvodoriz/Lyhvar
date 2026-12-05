import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/budget_summary_service.dart';
import '../services/business_feature_service.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/account_dialogs.dart';
import '../widgets/app_icon.dart';
import '../widgets/vfd_display.dart';
import '../widgets/button_dot_grid.dart';
import '../widgets/fading_edges_wrapper.dart';
import '../widgets/folder_tabs_bar.dart';
import '../services/app_haptics.dart';
import '../services/currency_catalog.dart';

String _getCurrencySymbol(String code) => CurrencyCatalog.getSymbol(code);

/// Screen for managing financial accounts: creating, renaming, reordering, and deleting.
class AccountsScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String? currentMonthId;
  final bool isEmbedded;
  final ValueChanged<int>? onTabChanged;
  final ValueChanged<String>? onViewAccountFeed;
  final String? initialDeleteAccountName;
  final VoidCallback? onInitialDeleteHandled;
  final int initialTabIndex;
  final String? selectedAccountName;
  final ValueChanged<AccountModel>? onAccountSelected;
  final bool useTransparentBackdrop;
  final VoidCallback? onAccountsChanged;

  const AccountsScreen({
    super.key,
    required this.repository,
    this.currentMonthId,
    this.isEmbedded = false,
    this.onTabChanged,
    this.onViewAccountFeed,
    this.initialDeleteAccountName,
    this.onInitialDeleteHandled,
    this.initialTabIndex = 0,
    this.selectedAccountName,
    this.onAccountSelected,
    this.useTransparentBackdrop = false,
    this.onAccountsChanged,
  });

  @override
  State<AccountsScreen> createState() => AccountsScreenState();
}

class AccountsScreenState extends State<AccountsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ScrollController _bankScrollController;
  late final ScrollController _cashScrollController;
  late final ScrollController _paymentScrollController;
  late final ScrollController _creditScrollController;
  List<AccountModel> _accounts = [];
  Map<String, double> _currentMonthBalances = {};
  Map<String, double> _openingBalances = {};
  Map<String, double> _creditPaidAmounts = {};
  bool _isLoading = true;
  String? _pendingDeleteAccountName;

  @override
  void initState() {
    super.initState();
    _pendingDeleteAccountName = widget.initialDeleteAccountName;
    _bankScrollController = ScrollController();
    _cashScrollController = ScrollController();
    _paymentScrollController = ScrollController();
    _creditScrollController = ScrollController();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _tabController.addListener(() {
      if (mounted) {
        setState(() {});
        if (!_tabController.indexIsChanging) {
          widget.onTabChanged?.call(_tabController.index);
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onTabChanged?.call(_tabController.index);
      }
    });
    _loadAccounts();
  }

  @override
  void didUpdateWidget(covariant AccountsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDeleteAccountName != null &&
        widget.initialDeleteAccountName != oldWidget.initialDeleteAccountName) {
      showDeleteAccountDialogByName(widget.initialDeleteAccountName!);
      widget.onInitialDeleteHandled?.call();
    }
  }

  @override
  void dispose() {
    widget.onTabChanged?.call(0);
    _bankScrollController.dispose();
    _cashScrollController.dispose();
    _paymentScrollController.dispose();
    _creditScrollController.dispose();
    _tabController.dispose();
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
      if (_pendingDeleteAccountName != null) {
        final target = _pendingDeleteAccountName!;
        _pendingDeleteAccountName = null;
        widget.onInitialDeleteHandled?.call();
        showDeleteAccountDialogByName(target);
      } else {
        // If the current tab (e.g. Bank) is empty and only another tab has accounts, switch to it automatically
        if (_tabController.index == 0 && _getAccountsForTab(0).isEmpty && _getArchivedAccountsForTab(0).isEmpty) {
          for (int i = 1; i < 4; i++) {
            if (_getAccountsForTab(i).isNotEmpty || _getArchivedAccountsForTab(i).isNotEmpty) {
              _tabController.animateTo(i);
              break;
            }
          }
        }
      }
    }
  }

  String? _effectiveMonthId;

  List<AccountModel> _getAccountsForTab(int tabIndex) {
    switch (tabIndex) {
      case 0: // Bank
        return _accounts.where((a) => !a.isArchived && !a.isCredit && !a.isCash && !a.isPaymentSystem).toList();
      case 1: // Cash
        return _accounts.where((a) => !a.isArchived && !a.isCredit && a.isCash && !a.isPaymentSystem).toList();
      case 2: // Payment system
        return _accounts.where((a) => !a.isArchived && !a.isCredit && a.isPaymentSystem).toList();
      case 3: // Credit
        return _accounts.where((a) => !a.isArchived && a.isCredit).toList();
      default:
        return [];
    }
  }

  List<AccountModel> _getArchivedAccountsForTab(int tabIndex) {
    switch (tabIndex) {
      case 0: // Bank
        return _accounts.where((a) => a.isArchived && !a.isCredit && !a.isCash && !a.isPaymentSystem).toList();
      case 1: // Cash
        return _accounts.where((a) => a.isArchived && !a.isCredit && a.isCash && !a.isPaymentSystem).toList();
      case 2: // Payment system
        return _accounts.where((a) => a.isArchived && !a.isCredit && a.isPaymentSystem).toList();
      case 3: // Credit
        return _accounts.where((a) => a.isArchived && a.isCredit).toList();
      default:
        return [];
    }
  }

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

  Future<void> _showAddAccountDialog({int? tabIndexDefault}) async {
    await showAddAccountDialogModal(
      context: context,
      repository: widget.repository,
      effectiveMonthId: _effectiveMonthId,
      accounts: _accounts,
      effectiveTabIndex: tabIndexDefault ?? _tabController.index,
      onReload: _loadAccounts,
      onSwitchTab: (targetTab) {
        if (_tabController.index != targetTab && mounted) {
          _tabController.animateTo(targetTab);
        }
      },
    );
  }

  Future<void> _showEditAccountDialog(AccountModel account) async {
    await showEditAccountDialogModal(
      context: context,
      repository: widget.repository,
      account: account,
      effectiveMonthId: _effectiveMonthId,
      currentMonthBalances: _currentMonthBalances,
      openingBalances: _openingBalances,
      onSetLoadingStart: () {
        if (mounted) setState(() => _isLoading = true);
      },
      onSetLoadingEnd: () {
        if (mounted) setState(() => _isLoading = false);
      },
      onReload: _loadAccounts,
      onSwitchTab: (targetTab) {
        if (_tabController.index != targetTab && mounted) {
          _tabController.animateTo(targetTab);
        }
      },
      onArchive: _confirmArchiveAccount,
      onUnarchive: (acc) => _confirmUnarchiveAccount(acc),
      onDelete: (acc) => _confirmDeleteAccount(acc),
    );
  }

  Future<void> _confirmArchiveAccount(AccountModel account) async {
    await showConfirmArchiveAccountDialog(
      context: context,
      repository: widget.repository,
      account: account,
      accounts: _accounts,
      onReload: _loadAccounts,
    );
  }

  Future<void> _confirmUnarchiveAccount(AccountModel account, [StateSetter? dialogSetState]) async {
    await showConfirmUnarchiveAccountDialog(
      context: context,
      repository: widget.repository,
      account: account,
      accounts: _accounts,
      onReload: _loadAccounts,
      dialogSetState: dialogSetState,
    );
  }

  Future<void> _confirmDeleteAccount(AccountModel account, [StateSetter? setOuterDialogState]) async {
    await showConfirmDeleteAccountDialog(
      context: context,
      repository: widget.repository,
      account: account,
      accounts: _accounts,
      onReload: _loadAccounts,
      getAccountColor: _getAccountColor,
      getAccountIconId: _getAccountIconId,
      onViewAccountFeed: widget.onViewAccountFeed,
      setOuterDialogState: setOuterDialogState,
    );
  }
  Widget _buildAccountCard(
    AccountModel account,
    int index, {
    bool isArchivedView = false,
    StateSetter? setDialogState,
  }) {
    final accColor = _getAccountColor(account);
    final accIconId = _getAccountIconId(account);
    final isCredit = account.isCredit;
    final isArchived = account.isArchived;

    final totalPaid = _creditPaidAmounts[account.name] ?? 0.0;
    final remaining = BudgetSummaryService.calculateCreditRemainingDebt(
      account,
      totalPaid: totalPaid,
    );

    final isSelected = !isArchivedView && widget.selectedAccountName == account.name;
    final cardContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
          children: [
            CircleAvatar(
              backgroundColor: (isArchivedView || isArchived)
                  ? Colors.white.withValues(alpha: 0.06)
                  : accColor.withValues(alpha: 0.18),
              radius: 19,
              child: AppIcon(
                iconId: accIconId,
                size: 20,
                color: (isArchivedView || isArchived) ? Colors.white38 : accColor,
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
                              ? const Color(0xFF047857).withValues(alpha: 0.3)
                              : const Color(0xFF4338CA).withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: account.currency == 'USD'
                                ? const Color(0xFF10B981).withValues(alpha: 0.4)
                                : const Color(0xFF818CF8).withValues(alpha: 0.4),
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
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.5)),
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
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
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
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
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
                            color: const Color(0xFFA78BFA).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFA78BFA).withValues(alpha: 0.5)),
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
                      if (BusinessFeatureService.isEnabled.value && account.isBusiness)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.work_outline, size: 10, color: Color(0xFF38BDF8)),
                              const SizedBox(width: 3),
                              Text(
                                'business_badge'.tr(),
                                style: const TextStyle(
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
                      if (isCredit && account.creditStartDate != null && account.creditStartDate!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_today, size: 10, color: Colors.white70),
                              const SizedBox(width: 3),
                              Text(
                                account.creditStartDate!,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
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
            if (isArchivedView || isArchived) ...[
              IconButton(
                icon: const Icon(Icons.unarchive_outlined, size: 20, color: Color(0xFF38BDF8)),
                tooltip: 'unarchive_account'.tr(),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onPressed: () => _confirmUnarchiveAccount(account, setDialogState),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFEF4444)),
                tooltip: 'delete_account'.tr(),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onPressed: () => _confirmDeleteAccount(account, setDialogState),
              ),
            ] else
              IconButton(
                icon: const Icon(Icons.archive_outlined, size: 20, color: Color(0xFFF59E0B)),
                tooltip: 'archive_account'.tr(),
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                onPressed: () => _confirmArchiveAccount(account),
              ),
          ],
        ),
      );

    return Card(
      key: ValueKey(account.name),
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected
              ? accColor
              : ((isArchivedView || isArchived)
                  ? Colors.white12
                  : accColor.withValues(alpha: 0.35)),
          width: isSelected ? 1.8 : 1.0,
        ),
      ),
      color: isSelected
          ? accColor.withValues(alpha: 0.14)
          : ((isArchivedView || isArchived) ? const Color(0xFF0F172A) : const Color(0xFF1E293B)),
      child: (widget.onAccountSelected != null && !isArchivedView)
          ? InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onAccountSelected!(account),
              child: cardContent,
            )
          : cardContent,
    );
  }

  void showAddAccountDialog({int? tabIndexDefault}) =>
      _showAddAccountDialog(tabIndexDefault: tabIndexDefault);

  void showDeleteAccountDialogByName(String accountName) {
    if (_isLoading) {
      _pendingDeleteAccountName = accountName;
      return;
    }
    AccountModel? targetAcc;
    for (final acc in _accounts) {
      if (acc.name == accountName) {
        targetAcc = acc;
        break;
      }
    }
    if (targetAcc != null && mounted) {
      final targetTab = targetAcc.isCredit ? 3 : (targetAcc.isPaymentSystem ? 2 : (targetAcc.isCash ? 1 : 0));
      if (_tabController.index != targetTab) {
        _tabController.animateTo(targetTab);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _confirmDeleteAccount(targetAcc!);
        }
      });
    }
  }

  /// Opens a modal dialog listing archived accounts with options to unarchive or permanently delete.
  Future<void> showArchivedAccountsDialog() async {
    await showArchivedAccountsDialogModal(
      context: context,
      accounts: _accounts,
      buildArchivedCard: (acc, index, setDialogState) => _buildAccountCard(
        acc,
        index,
        isArchivedView: true,
        setDialogState: setDialogState,
      ),
    );
  }
  Widget _buildTabBarWidget() {
    final tabs = const [
      FolderTabItem(
        key: 'bank',
        icon: Icons.account_balance,
        color: Color(0xFF38BDF8),
      ),
      FolderTabItem(
        key: 'cash',
        icon: Icons.account_balance_wallet,
        color: Color(0xFF10B981),
      ),
      FolderTabItem(
        key: 'payment_system',
        icon: Icons.payments_outlined,
        color: Color(0xFFA78BFA),
      ),
      FolderTabItem(
        key: 'credit',
        icon: Icons.credit_score,
        color: Color(0xFFF59E0B),
      ),
    ];

    final selectedIndex = _tabController.index.clamp(0, tabs.length - 1);

    return FolderTabsBar(
      tabs: tabs,
      selectedIndex: selectedIndex,
      showTooltips: false,
      onTabSelected: (index) {
        setState(() {});
        _tabController.animateTo(index);
        widget.onTabChanged?.call(index);
      },
    );
  }

  Widget _buildTabBarView() {
    return TabBarView(
      controller: _tabController,
      children: [
        _buildAccountListForTab(0, _bankScrollController),
        _buildAccountListForTab(1, _cashScrollController),
        _buildAccountListForTab(2, _paymentScrollController),
        _buildAccountListForTab(3, _creditScrollController),
      ],
    );
  }

  Widget _buildArchiveDivider() {
    return Padding(
      padding: const EdgeInsets.only(top: 14.0, bottom: 12.0),
      child: Row(
        children: [
          const Expanded(child: Divider(color: Color(0xFF334155), thickness: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.inventory_2_outlined, size: 13, color: Colors.white38),
                const SizedBox(width: 6),
                Text(
                  'archived_badge'.tr().toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                    color: Colors.white38,
                  ),
                ),
              ],
            ),
          ),
          const Expanded(child: Divider(color: Color(0xFF334155), thickness: 1)),
        ],
      ),
    );
  }

  Widget _buildAccountListForTab(int tabIndex, ScrollController scrollController) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final activeAccounts = _getAccountsForTab(tabIndex);
    final archivedAccounts = _getArchivedAccountsForTab(tabIndex);
    final bool hasArchived = archivedAccounts.isNotEmpty;

    final int dividerIndex = activeAccounts.length;
    final int archivedStartIndex = dividerIndex + 1;
    final int footerIndex = activeAccounts.length + (hasArchived ? 1 + archivedAccounts.length : 0);
    final int totalCount = footerIndex + 1;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -2.0,
          left: 0,
          right: 0,
          bottom: -2.0,
          child: FadingEdgesWrapper(
            scrollController: scrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            useAlphaMask: widget.useTransparentBackdrop,
            child: ListView.builder(
              key: PageStorageKey<String>('accounts_list_tab_$tabIndex'),
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              itemCount: totalCount,
              itemBuilder: (context, index) {
                if (index == footerIndex) {
                  return _buildTabGuideFooter(tabIndex, activeAccounts.isEmpty && archivedAccounts.isEmpty);
                }
                if (hasArchived && index == dividerIndex) {
                  return _buildArchiveDivider();
                }
                if (hasArchived && index >= archivedStartIndex && index < footerIndex) {
                  final archivedAcc = archivedAccounts[index - archivedStartIndex];
                  return _buildAccountCard(archivedAcc, index, isArchivedView: true);
                }
                final acc = activeAccounts[index];
                return _buildAccountCard(acc, index);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabGuideFooter(int tabIndex, bool isListEmpty) {
    final String title;
    final String desc;
    final Color accentColor;

    switch (tabIndex) {
      case 0:
        title = 'accounts_guide_bank_title'.tr();
        desc = 'accounts_guide_bank_desc'.tr();
        accentColor = const Color(0xFF38BDF8);
        break;
      case 1:
        title = 'accounts_guide_cash_title'.tr();
        desc = 'accounts_guide_cash_desc'.tr();
        accentColor = const Color(0xFF10B981);
        break;
      case 2:
        title = 'accounts_guide_payment_title'.tr();
        desc = 'accounts_guide_payment_desc'.tr();
        accentColor = const Color(0xFFA78BFA);
        break;
      case 3:
        title = 'accounts_guide_credit_title'.tr();
        desc = 'accounts_guide_credit_desc'.tr();
        accentColor = const Color(0xFFF59E0B);
        break;
      default:
        return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(
        top: isListEmpty ? 16.0 : 16.0,
        bottom: 24.0,
        left: 2.0,
        right: 2.0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 12.0,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            desc,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: Colors.white60,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        if (widget.isEmbedded) {
          final bgColor = widget.useTransparentBackdrop ? Colors.transparent : const Color(0xFF171A24);
          return Material(
            color: bgColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: widget.useTransparentBackdrop ? 6 : 12),
                Container(
                  color: bgColor,
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: _buildTabBarWidget(),
                ),
                Expanded(
                  child: Container(
                    color: bgColor,
                    child: _buildTabBarView(),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF171A24),
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text('accounts_management'.tr()),
            centerTitle: true,
            backgroundColor: const Color(0xFF171A24),
            scrolledUnderElevation: 0,
            actions: [
              if (_accounts.any((a) => a.isArchived))
                IconButton(
                  icon: const Icon(Icons.inventory_2_outlined, color: Colors.white70),
                  tooltip: 'archived_accounts'.tr(),
                  onPressed: showArchivedAccountsDialog,
                ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(42.0 + 8.0),
              child: Container(
                color: const Color(0xFF171A24),
                padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 8.0),
                child: _buildTabBarWidget(),
              ),
            ),
          ),
          body: Container(
            color: const Color(0xFF171A24),
            child: _buildTabBarView(),
          ),
          bottomNavigationBar: Builder(
            builder: (context) {
              final currentColor = _tabController.index == 0
                  ? const Color(0xFF38BDF8)
                  : (_tabController.index == 1
                      ? const Color(0xFF10B981)
                      : (_tabController.index == 2
                          ? const Color(0xFFA78BFA)
                          : const Color(0xFFF59E0B)));
              return Container(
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
                              color: currentColor.withValues(alpha: 0.22),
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
                            foregroundColor: currentColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                              side: BorderSide(color: currentColor, width: 1.5),
                            ),
                            elevation: 0,
                            shadowColor: Colors.transparent,
                          ),
                          onPressed: () {
                            AppHaptics.buttonClick();
                            _showAddAccountDialog(tabIndexDefault: _tabController.index);
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ButtonDotGrid(
                                color: currentColor,
                                maxAlpha: ButtonDotGrid.defaultActiveAlpha,
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_circle_outline,
                                    size: 22,
                                    color: currentColor,
                                    shadows: VfdDisplay.createButtonGlow(currentColor, 22.0),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'add_account'.tr(),
                                    style: TextStyle(
                                      fontSize: 17.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                      color: currentColor,
                                      shadows: VfdDisplay.createButtonGlow(currentColor, 17.5),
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
              );
            },
          ),
        );
      },
    );
  }
}

