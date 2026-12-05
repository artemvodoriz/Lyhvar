import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/tax_allowance_item.dart';
import '../models/transaction_item.dart';
import '../services/budget_repository_interface.dart';
import '../services/business_report_service.dart';
import '../services/currency_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_dialog.dart';
import 'app_icon.dart';
import 'business_dialogs.dart';
import 'fading_edges_wrapper.dart';
import 'folder_tabs_bar.dart';

/// Embedded interactive bottom view for Business & Tax Hub:
/// Folder tab bar at top, scrollable tab views with fading gradients,
/// and consistent transaction/allowance/asset cards.
class BusinessHubView extends StatefulWidget {
  final IBudgetRepository repository;
  final String currentMonthId;
  final MonthlyBudget? budget;
  final List<BusinessAsset> assets;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final VoidCallback onDataChanged;
  final VoidCallback? onAddTaxAllowance;
  final VoidCallback? onAddBusinessAsset;
  final void Function(TaxAllowanceItem item, int index)? onEditTaxAllowance;
  final void Function(BusinessAsset asset)? onEditBusinessAsset;
  final Widget Function(BuildContext context, TransactionItem tx, int originalIndex)? transactionCardBuilder;
  final void Function(TransactionItem tx, int originalIndex)? onTransactionTap;
  final int initialTabIndex;
  final ValueChanged<int>? onTabChanged;
  final Map<String, String>? creditFirstMonths;
  final bool useTransparentBackdrop;

  const BusinessHubView({
    super.key,
    required this.repository,
    required this.currentMonthId,
    required this.budget,
    required this.assets,
    required this.accounts,
    this.categories = const [],
    required this.onDataChanged,
    this.onAddTaxAllowance,
    this.onAddBusinessAsset,
    this.onEditTaxAllowance,
    this.onEditBusinessAsset,
    this.transactionCardBuilder,
    this.onTransactionTap,
    this.initialTabIndex = 0,
    this.onTabChanged,
    this.creditFirstMonths,
    this.useTransparentBackdrop = false,
  });

  @override
  State<BusinessHubView> createState() => _BusinessHubViewState();
}

class _BusinessHubViewState extends State<BusinessHubView> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedTabIndex = 0;

  late final ScrollController _txScrollController;
  late final ScrollController _allowanceScrollController;
  late final ScrollController _assetScrollController;
  late final ScrollController _annualScrollController;

  List<FolderTabItem> get _businessTabs => [
    FolderTabItem(
      key: 'biz_all',
      icon: Icons.format_list_bulleted_rounded,
      color: const Color(0x40FFFFFF),
      tooltip: 'all_transactions_tab'.tr(),
    ),
    FolderTabItem(
      key: 'biz_allowances',
      icon: Icons.home_work_outlined,
      color: const Color(0xFF38BDF8),
      tooltip: 'allowances_tab'.tr(),
    ),
    FolderTabItem(
      key: 'biz_assets',
      icon: Icons.precision_manufacturing_outlined,
      color: const Color(0xFFF59E0B),
      tooltip: 'assets_afa_tab'.tr(),
    ),
    FolderTabItem(
      key: 'biz_annual',
      icon: Icons.medical_services_outlined,
      color: const Color(0xFFA78BFA),
      tooltip: 'tax_deductions_tab'.tr(),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTabIndex.clamp(0, _businessTabs.length - 1);
    _tabController = TabController(
      length: _businessTabs.length,
      initialIndex: _selectedTabIndex,
      vsync: this,
    );
    _tabController.addListener(_handleTabSelection);

    _txScrollController = ScrollController();
    _allowanceScrollController = ScrollController();
    _assetScrollController = ScrollController();
    _annualScrollController = ScrollController();
  }

  @override
  void didUpdateWidget(covariant BusinessHubView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex &&
        widget.initialTabIndex != _selectedTabIndex) {
      _selectedTabIndex = widget.initialTabIndex.clamp(0, _businessTabs.length - 1);
      _tabController.animateTo(_selectedTabIndex);
    }
  }

  void _handleTabSelection() {
    if (_tabController.index != _selectedTabIndex) {
      setState(() {
        _selectedTabIndex = _tabController.index;
      });
      widget.onTabChanged?.call(_tabController.index);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabSelection);
    _tabController.dispose();
    _txScrollController.dispose();
    _allowanceScrollController.dispose();
    _assetScrollController.dispose();
    _annualScrollController.dispose();
    super.dispose();
  }

  Map<String, AccountModel> get _accountMap => {for (final a in widget.accounts) a.name: a};

  List<TransactionItem> get _businessTransactions {
    if (widget.budget == null) return [];
    final incomes = widget.budget!.transactions
        .where((tx) => tx.isIncome && BusinessReportService.isTransactionBusiness(tx, _accountMap))
        .toList();
    final expenses = BusinessReportService.getBusinessExpenses(
      monthId: widget.budget!.monthId,
      budget: widget.budget!,
      accounts: widget.accounts,
      creditFirstMonths: widget.creditFirstMonths,
    );
    return [...incomes, ...expenses];
  }

  List<TransactionItem> get _taxDeductionTransactions {
    if (widget.budget == null) return [];
    return widget.budget!.transactions
        .where((tx) => BusinessReportService.isTaxDeduction(tx))
        .toList();
  }

  // --- Deletion confirmation dialogs ---

  Future<void> _confirmDeleteAllowance(TaxAllowanceItem item, int index) async {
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

    if (confirmed == true && widget.budget != null) {
      final updated = List<TaxAllowanceItem>.from(widget.budget!.taxAllowances)..removeAt(index);
      final updatedBudget = widget.budget!.copyWith(
        taxAllowances: updated,
      );
      await widget.repository.saveMonth(updatedBudget);
      widget.onDataChanged();
    }
  }

  Future<void> _confirmDeleteAsset(BusinessAsset asset) async {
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
      await widget.repository.deleteAsset(asset.id);
      widget.onDataChanged();
    }
  }

  // --- Dialogs ---

  Future<void> _showAddAllowanceDialog({TaxAllowanceItem? item, int? index}) async {
    if (widget.onEditTaxAllowance != null && item != null) {
      widget.onEditTaxAllowance!(item, index ?? 0);
      return;
    }
    if (widget.onAddTaxAllowance != null && item == null) {
      widget.onAddTaxAllowance!();
      return;
    }
    await showTaxAllowanceDialog(
      context: context,
      repository: widget.repository,
      monthId: widget.currentMonthId,
      initialItem: item,
      editIndex: index,
      onDataChanged: widget.onDataChanged,
    );
  }

  Future<void> _showAddAssetDialog({BusinessAsset? asset}) async {
    if (widget.onEditBusinessAsset != null && asset != null) {
      widget.onEditBusinessAsset!(asset);
      return;
    }
    if (widget.onAddBusinessAsset != null && asset == null) {
      widget.onAddBusinessAsset!();
      return;
    }
    await showBusinessAssetDialog(
      context: context,
      repository: widget.repository,
      monthId: widget.currentMonthId,
      initialAsset: asset,
      onDataChanged: widget.onDataChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.useTransparentBackdrop ? Colors.transparent : const Color(0xFF171A24);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top spacing matching Home Screen distance from VFD display to account cards
        SizedBox(height: widget.useTransparentBackdrop ? 6 : 12),

        // 1. Folder Tab Bar at the top, identical to the main screen
        Container(
          color: bgColor,
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: FolderTabsBar(
            tabs: _businessTabs,
            selectedIndex: _selectedTabIndex,
            onTabSelected: (index) {
              setState(() => _selectedTabIndex = index);
              _tabController.animateTo(index);
              widget.onTabChanged?.call(index);
            },
          ),
        ),

        // 2. Tab views with smooth fading top and bottom edge gradients
        Expanded(
          child: Container(
            color: bgColor,
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTransactionsTab(),
                _buildAllowancesTab(),
                _buildAssetsTab(),
                _buildAnnualInfoTab(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsTab() {
    final txs = _businessTransactions;
    if (txs.isEmpty) {
      return Center(
        child: Text(
          'no_business_tx_month'.tr(),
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
          child: FadingEdgesWrapper(
            scrollController: _txScrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            useAlphaMask: widget.useTransparentBackdrop,
            child: ListView.builder(
              key: const PageStorageKey('business_transactions_feed'),
              controller: _txScrollController,
              padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 16.0),
              itemCount: txs.length,
              itemBuilder: (ctx, i) {
                final tx = txs[i];
                int originalIndex = -1;
                if (tx.effectiveId.isNotEmpty) {
                  originalIndex = widget.budget?.transactions.indexWhere((t) => t.effectiveId == tx.effectiveId) ?? -1;
                }
                if (originalIndex == -1) {
                  originalIndex = widget.budget?.transactions.indexOf(tx) ?? -1;
                }
                if (originalIndex == -1) {
                  originalIndex = widget.budget?.transactions.indexWhere((t) =>
                      BusinessReportService.findLinkedCreditAccount(t, widget.accounts)?.name == tx.subcategory) ?? -1;
                }
                if (originalIndex == -1) {
                  originalIndex = i;
                }

                if (widget.transactionCardBuilder != null) {
                  return widget.transactionCardBuilder!(ctx, tx, originalIndex);
                }
                return _buildDefaultTransactionCard(tx, originalIndex);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDefaultTransactionCard(TransactionItem tx, int originalIndex) {
    final isExpense = tx.isExpense;

    CategoryModel? category;
    try {
      category = widget.categories.firstWhere(
        (c) => c.name == tx.category && c.isIncome == !isExpense && !c.isTransfer,
        orElse: () => widget.categories.firstWhere((c) => c.name == tx.category),
      );
    } catch (_) {}

    SubcategoryModel? subcategory;
    if (category != null && tx.subcategory.isNotEmpty) {
      try {
        subcategory = category.subcategoryItems.firstWhere((s) => s.name == tx.subcategory);
      } catch (_) {}
    }

    AccountModel? account;
    try {
      account = widget.accounts.firstWhere((a) => a.name == tx.account);
    } catch (_) {}

    final curr = CurrencyCatalog.getSymbol(account?.currency ?? tx.currency);
    final hasSubcategory = tx.subcategory.isNotEmpty;
    final subIcon = subcategory?.icon;
    final iconColor = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);

    final txIconId = (hasSubcategory && subIcon != null && subIcon.isNotEmpty)
        ? subIcon
        : (category != null && category.icon != null && category.icon!.isNotEmpty
            ? category.icon!
            : (isExpense ? 'arrow-down' : 'arrow-up'));

    final accIconId = account != null && account.icon != null && account.icon!.isNotEmpty
        ? account.icon!
        : IconCatalog.suggestIconForName(tx.account);

    final isTaxDed = BusinessReportService.isTaxDeduction(tx);
    final effectivePct = BusinessReportService.getEffectiveBusinessPercent(tx, _accountMap);
    final displayAmount = tx.amount * (effectivePct / 100.0);

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        onTap: () => widget.onTransactionTap?.call(tx, originalIndex),
        minLeadingWidth: 36,
        leading: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: AppIcon(
              iconId: txIconId,
              color: iconColor,
              size: 30,
              fallback: isExpense ? Icons.arrow_downward : Icons.arrow_upward,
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
                      text: tx.category,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (hasSubcategory) ...[
                      const TextSpan(
                        text: ' - ',
                        style: TextStyle(fontWeight: FontWeight.w300, color: Colors.white54),
                      ),
                      TextSpan(
                        text: tx.subcategory,
                        style: const TextStyle(fontWeight: FontWeight.w300, color: Colors.white70),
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
              '${isExpense ? '' : '+'}${displayAmount.toStringAsFixed(2)} $curr',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: iconColor,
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
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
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
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: (isTaxDed ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8)).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: (isTaxDed ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8)).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    isTaxDed ? Icons.medical_services_outlined : Icons.work_outline,
                    size: 10.5,
                    color: isTaxDed ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8),
                  ),
                  const SizedBox(width: 3.5),
                  Text(
                    isTaxDed
                        ? 'deduction_badge'.tr()
                        : (effectivePct < 100
                            ? '$effectivePct% (${'of_word'.tr()} ${tx.amount.abs().toStringAsFixed(2)} $curr)'
                            : '$effectivePct%'),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isTaxDed ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAllowancesTab() {
    final allowances = widget.budget?.taxAllowances ?? [];
    if (allowances.isEmpty) {
      return Center(
        child: Text(
          'no_allowances_month'.tr(),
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
          child: FadingEdgesWrapper(
            scrollController: _allowanceScrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            useAlphaMask: widget.useTransparentBackdrop,
            child: ListView.builder(
              key: const PageStorageKey('business_allowances_feed'),
              controller: _allowanceScrollController,
              padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 16.0),
              itemCount: allowances.length,
              itemBuilder: (ctx, i) {
                final item = allowances[i];
                final currencySymbol = CurrencyCatalog.getSymbol(item.currency);
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    onTap: () {
                      if (widget.onEditTaxAllowance != null) {
                        widget.onEditTaxAllowance!(item, i);
                      } else {
                        _showAddAllowanceDialog(item: item, index: i);
                      }
                    },
                    minLeadingWidth: 36,
                    leading: SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: AppIcon(
                          iconId: item.icon,
                          color: const Color(0xFF38BDF8),
                          size: 26,
                          fallback: Icons.home_work_outlined,
                        ),
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${item.amount.toStringAsFixed(2)} $currencySymbol',
                          style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                    subtitle: Row(
                      children: [
                        Text(
                          item.unitType == 'flat'
                              ? 'fixed_allowance'.tr()
                              : '${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity} ${item.unitLabel} × ${item.ratePerUnit.toStringAsFixed(2)} $currencySymbol',
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                        if (item.notes.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '• ${item.notes}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white60, fontSize: 12),
                            ),
                          ),
                        ] else ...[
                          const Spacer(),
                        ],
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.white38, size: 18),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _confirmDeleteAllowance(item, i),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssetsTab() {
    if (widget.assets.isEmpty) {
      return Center(
        child: Text(
          'no_assets_added'.tr(),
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
          child: FadingEdgesWrapper(
            scrollController: _assetScrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            useAlphaMask: widget.useTransparentBackdrop,
            child: ListView.builder(
              key: const PageStorageKey('business_assets_feed'),
              controller: _assetScrollController,
              padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 16.0),
              itemCount: widget.assets.length,
              itemBuilder: (ctx, i) {
                final asset = widget.assets[i];
                final elapsed = asset.monthsElapsedTo(widget.currentMonthId);
                final isFuture = elapsed < 0;
                final isActive = asset.isDepreciableInMonth(widget.currentMonthId);
                final depMonth = asset.depreciationForMonth(widget.currentMonthId);
                final remaining = asset.remainingValueAt(widget.currentMonthId);
                final currencySymbol = CurrencyCatalog.getSymbol(asset.currency);

                final String statusText;
                final Color statusColor;
                if (isActive) {
                  statusText = '-${depMonth.toStringAsFixed(2)} $currencySymbol';
                  statusColor = const Color(0xFFF59E0B);
                } else if (isFuture) {
                  final purchaseMonthStr = asset.purchaseDate.length >= 7
                      ? asset.purchaseDate.substring(0, 7)
                      : asset.purchaseDate;
                  statusText = '${'from_month_prefix'.tr()} $purchaseMonthStr';
                  statusColor = Colors.white54;
                } else {
                  statusText = 'written_off'.tr();
                  statusColor = Colors.white38;
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    onTap: () {
                      if (widget.onEditBusinessAsset != null) {
                        widget.onEditBusinessAsset!(asset);
                      } else {
                        _showAddAssetDialog(asset: asset);
                      }
                    },
                    minLeadingWidth: 36,
                    leading: SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: AppIcon(
                          iconId: asset.icon,
                          color: const Color(0xFFF59E0B),
                          size: 26,
                          fallback: Icons.precision_manufacturing_outlined,
                        ),
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            asset.name,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          statusText,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${asset.purchaseDate} • ${asset.initialCost.toStringAsFixed(2)} $currencySymbol • ${asset.usefulLifeMonths} ${'months_short'.tr()} (${asset.businessPercent}%) • ${'rem_short'.tr()} ${remaining.toStringAsFixed(2)} $currencySymbol',
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.white38, size: 18),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _confirmDeleteAsset(asset),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnnualInfoTab() {
    final txs = _taxDeductionTransactions;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -2.0,
          left: 0,
          right: 0,
          bottom: -2.0,
          child: FadingEdgesWrapper(
            scrollController: _annualScrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            useAlphaMask: widget.useTransparentBackdrop,
            child: txs.isEmpty
                ? ListView(
                    key: const PageStorageKey('business_annual_feed'),
                    controller: _annualScrollController,
                    padding: const EdgeInsets.fromLTRB(16.0, 40.0, 16.0, 16.0),
                    children: [
                      Center(
                        child: Text(
                          'no_tax_deductions_month'.tr(),
                          style: const TextStyle(color: Colors.white54, fontSize: 14),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    key: const PageStorageKey('business_annual_feed'),
                    controller: _annualScrollController,
                    padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 16.0),
                    itemCount: txs.length,
                    itemBuilder: (ctx, i) {
                      final tx = txs[i];
                      final originalIndex = widget.budget?.transactions.indexOf(tx) ?? i;

                      if (widget.transactionCardBuilder != null) {
                        return widget.transactionCardBuilder!(ctx, tx, originalIndex);
                      }
                      return _buildDefaultTransactionCard(tx, originalIndex);
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
