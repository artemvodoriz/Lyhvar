import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import '../services/currency_catalog.dart';
import '../services/localization_service.dart';
import 'fading_edges_wrapper.dart';
import 'folder_tabs_bar.dart';
import 'transaction_card.dart';
import 'transfer_card.dart';
import 'transfer_icon.dart';

/// Base item for unified chronological transaction and transfer feeds.
abstract class FeedItem {
  String get date;
  String? get monthId;
  String get id;
}

/// Feed item wrapping a [TransactionItem] and its original index in the source month.
class TransactionFeedItem extends FeedItem {
  final TransactionItem transaction;
  final int index;
  @override
  final String? monthId;

  TransactionFeedItem(this.transaction, this.index, [this.monthId]);

  @override
  String get date => transaction.date;

  @override
  String get id => transaction.id;
}

/// Feed item wrapping a [TransferItem] and its original index in the source month.
class TransferFeedItem extends FeedItem {
  final TransferItem transfer;
  final int index;
  @override
  final String? monthId;

  TransferFeedItem(this.transfer, this.index, [this.monthId]);

  @override
  String get date => transfer.date;

  @override
  String get id => transfer.id;
}

/// Stateless helpers for filtering, sorting, and rendering transaction/transfer cards.
class HomeFeedHelper {
  HomeFeedHelper._();

  /// Builds chronologically sorted [FeedItem]s for a [budget] and [filter] or [selectedAccountFilter].
  static List<FeedItem> buildFeedItemsForFilter({
    required MonthlyBudget budget,
    required String filter,
    required String? selectedAccountFilter,
    required List<AccountModel> userAccounts,
  }) {
    final items = <FeedItem>[];

    if (selectedAccountFilter != null) {
      final isCreditFilter = userAccounts.any((a) => a.name == selectedAccountFilter && a.isCredit);
      final target = selectedAccountFilter.trim().toLowerCase();
      for (int i = budget.transactions.length - 1; i >= 0; i--) {
        final tx = budget.transactions[i];
        final cat = tx.category.trim().toLowerCase();
        final sub = tx.subcategory.trim().toLowerCase();
        final matchesCredit = isCreditFilter &&
            (sub == target ||
                ((cat == 'виплата за' || cat == 'payment for') && sub == target) ||
                cat == 'виплата за $target' ||
                cat == 'payment for $target' ||
                (cat.startsWith('виплата за ') && cat.endsWith(target)) ||
                (cat.startsWith('payment for ') && cat.endsWith(target)));
        if (tx.account == selectedAccountFilter || matchesCredit) {
          items.add(TransactionFeedItem(tx, i, budget.monthId));
        }
      }
      for (int i = budget.transfers.length - 1; i >= 0; i--) {
        final tr = budget.transfers[i];
        if (tr.fromAccount == selectedAccountFilter || tr.toAccount == selectedAccountFilter) {
          items.add(TransferFeedItem(tr, i, budget.monthId));
        }
      }
    } else {
      for (int i = budget.transactions.length - 1; i >= 0; i--) {
        final tx = budget.transactions[i];
        if (filter == 'all' ||
            (filter == 'expense' && tx.isExpense) ||
            (filter == 'income' && !tx.isExpense)) {
          items.add(TransactionFeedItem(tx, i, budget.monthId));
        }
      }

      if (filter == 'all' || filter == 'transfer') {
        for (int i = budget.transfers.length - 1; i >= 0; i--) {
          items.add(TransferFeedItem(budget.transfers[i], i, budget.monthId));
        }
      }
    }

    final indexed = items.asMap().entries.toList();
    indexed.sort(compareFeedItems);
    return indexed.map((e) => e.value).toList();
  }

  /// Descending date/time/RecordId comparator for interleaved feed items.
  static int compareFeedItems(MapEntry<int, FeedItem> a, MapEntry<int, FeedItem> b) {
    final itemA = a.value;
    final itemB = b.value;

    final dateA = itemA.date.length >= 10 ? itemA.date.substring(0, 10) : itemA.date;
    final dateB = itemB.date.length >= 10 ? itemB.date.substring(0, 10) : itemB.date;
    final cmp = dateB.compareTo(dateA);
    if (cmp != 0) return cmp;

    if (itemA.date.length > 10 && itemB.date.length > 10) {
      final timeCmp = itemB.date.compareTo(itemA.date);
      if (timeCmp != 0) return timeCmp;
    }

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

  /// Resolves category/account metadata and builds a [TransactionCard].
  static Widget buildTransactionCard({
    required TransactionItem tx,
    required int index,
    String? monthId,
    bool isBusinessContext = false,
    required Map<String, CategoryModel> expenseCategoryByName,
    required Map<String, CategoryModel> incomeCategoryByName,
    required Map<String, CategoryModel> categoryByName,
    required Map<String, AccountModel> accountByName,
    required Map<String, AccountModel> accountMap,
    required List<({AccountModel account, String lowerName})> creditAccountsLower,
    required VoidCallback onTap,
  }) {
    final isExpense = tx.isExpense;

    final CategoryModel? category = (isExpense
            ? expenseCategoryByName[tx.category]
            : incomeCategoryByName[tx.category]) ??
        categoryByName[tx.category];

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
      final matchCat = categoryByName[tx.subcategory];
      if (matchCat != null) {
        subcategory = SubcategoryModel(
          name: matchCat.name,
          icon: matchCat.icon,
          color: matchCat.color,
        );
      }
    }

    final AccountModel? account = accountByName[tx.account];

    AccountModel? creditAcc;
    if (creditAccountsLower.isNotEmpty) {
      final cat = tx.category.trim().toLowerCase();
      final sub = tx.subcategory.trim().toLowerCase();
      final accName = tx.account.trim().toLowerCase();
      for (final entry in creditAccountsLower) {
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
      accountMap: accountMap,
      isBusinessContext: isBusinessContext,
      onTap: onTap,
    );
  }

  /// Resolves transfer category/accounts metadata and builds a [TransferCard].
  static Widget buildTransferCard({
    required TransferItem tr,
    required Map<String, AccountModel> accountByName,
    required List<CategoryModel> sortedTransferCategories,
    required Map<String, CategoryModel> categoryByLowerName,
    required VoidCallback onTap,
  }) {
    final fromAcc = accountByName[tr.fromAccount] ?? AccountModel(name: tr.fromAccount, currency: tr.currency);
    final toAcc = accountByName[tr.toAccount] ?? AccountModel(name: tr.toAccount, currency: tr.effectiveToCurrency);

    CategoryModel? matchedCategory;
    String categoryName = tr.description;
    String transferNote = '';

    for (final cat in sortedTransferCategories) {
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
      matchedCategory =
          categoryByLowerName[categoryName.toLowerCase()] ?? CategoryModel(name: categoryName, isTransfer: true);
    }

    return TransferCard(
      transfer: tr,
      fromAccount: fromAcc,
      toAccount: toAcc,
      matchedCategory: matchedCategory,
      categoryName: categoryName,
      transferNote: transferNote,
      onTap: onTap,
    );
  }
}

/// 4-tab home feed folder bar (All / Expense / Income / Transfer).
class HomeFilterTabBar extends StatelessWidget {
  final int selectedIndex;
  final void Function(int index, String filterKey) onTabSelected;
  final VoidCallback onActiveTabReselected;

  const HomeFilterTabBar({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onActiveTabReselected,
  });

  @override
  Widget build(BuildContext context) {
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

    final clampedIndex = selectedIndex.clamp(0, tabs.length - 1);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: FolderTabsBar(
        tabs: tabs,
        selectedIndex: clampedIndex,
        onTabSelected: (index) => onTabSelected(index, tabs[index].key),
        onActiveTabReselected: onActiveTabReselected,
      ),
    );
  }
}

/// Scrollable feed list with top/bottom fading edges used inside home filter tabs.
class HomeFeedTabList extends StatelessWidget {
  final List<FeedItem> feedItems;
  final ScrollController scrollController;
  final PageStorageKey<String> listKey;
  final Widget Function(TransactionItem tx, int index, String? monthId) buildTransactionCard;
  final Widget Function(TransferItem tr, int index, String? monthId) buildTransferCard;
  final bool useAlphaMask;

  const HomeFeedTabList({
    super.key,
    required this.feedItems,
    required this.scrollController,
    required this.listKey,
    required this.buildTransactionCard,
    required this.buildTransferCard,
    this.useAlphaMask = false,
  });

  @override
  Widget build(BuildContext context) {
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
          child: FadingEdgesWrapper(
            scrollController: scrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            useAlphaMask: useAlphaMask,
            child: ListView.builder(
              key: listKey,
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 14.0),
              itemCount: feedItems.length,
              itemBuilder: (context, index) {
                final item = feedItems[index];
                if (item is TransactionFeedItem) {
                  return buildTransactionCard(item.transaction, item.index, item.monthId);
                } else if (item is TransferFeedItem) {
                  return buildTransferCard(item.transfer, item.index, item.monthId);
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Credit account payoff progress summary card shown at the top of a credit account's full feed.
class CreditAccountSummaryBanner extends StatelessWidget {
  final AccountModel creditAccount;
  final double totalPaid;

  const CreditAccountSummaryBanner({
    super.key,
    required this.creditAccount,
    required this.totalPaid,
  });

  @override
  Widget build(BuildContext context) {
    final totalCredit = creditAccount.totalCreditAmount ?? 0.0;
    final remaining = (totalCredit - totalPaid).clamp(0.0, double.infinity);
    final curr = CurrencyCatalog.getSymbol(creditAccount.currency);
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
                _buildMetricColumn('total_credit_amount'.tr(), '${totalCredit.toStringAsFixed(2)} $curr', Colors.white),
                _buildMetricDivider(),
                _buildMetricColumn('total_paid'.tr(), '${totalPaid.toStringAsFixed(2)} $curr', const Color(0xFF10B981)),
                _buildMetricDivider(),
                _buildMetricColumn('remaining_debt'.tr(), '${remaining.toStringAsFixed(2)} $curr', const Color(0xFFF59E0B)),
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

  Widget _buildMetricDivider() {
    return Container(
      width: 1,
      height: 32,
      color: Colors.white12,
      margin: const EdgeInsets.symmetric(horizontal: 10),
    );
  }

  Widget _buildMetricColumn(String label, String valueText, Color valueColor) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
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
              valueText,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen transaction feed view displayed when tapping an active filter tab or account card.
class HomeFullTransactionsView extends StatelessWidget {
  final AccountModel? creditAccount;
  final double creditTotalPaid;
  final bool isAllPeriods;
  final bool isLoadingCreditFeed;
  final bool isPreviewFromAudit;
  final List<FeedItem> feedItems;
  final ScrollController scrollController;
  final Widget Function(TransactionItem tx, int index, String? monthId) buildTransactionCard;
  final Widget Function(TransferItem tr, int index, String? monthId) buildTransferCard;
  final bool useAlphaMask;

  const HomeFullTransactionsView({
    super.key,
    required this.creditAccount,
    required this.creditTotalPaid,
    required this.isAllPeriods,
    required this.isLoadingCreditFeed,
    required this.isPreviewFromAudit,
    required this.feedItems,
    required this.scrollController,
    required this.buildTransactionCard,
    required this.buildTransferCard,
    this.useAlphaMask = false,
  });

  @override
  Widget build(BuildContext context) {
    final isCredit = creditAccount != null;

    return Container(
      key: const ValueKey('full_transactions_view'),
      color: useAlphaMask ? Colors.transparent : const Color(0xFF171A24),
      child: SafeArea(
        top: false,
        bottom: isPreviewFromAudit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isCredit)
              CreditAccountSummaryBanner(
                creditAccount: creditAccount!,
                totalPaid: creditTotalPaid,
              ),
            Expanded(
              child: (isAllPeriods && isLoadingCreditFeed)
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
                              child: FadingEdgesWrapper(
                                scrollController: scrollController,
                                minHeight: 20.0,
                                maxHeight: 64.0,
                                useAlphaMask: useAlphaMask,
                                child: ListView.builder(
                                  key: const PageStorageKey('full_feed_list_key'),
                                  controller: scrollController,
                                  padding: EdgeInsets.fromLTRB(
                                    16.0,
                                    isCredit ? 4.0 : 18.0,
                                    16.0,
                                    isPreviewFromAudit ? 24.0 : 16.0,
                                  ),
                                  itemCount: feedItems.length,
                                  itemBuilder: (context, index) {
                                    final item = feedItems[index];
                                    if (item is TransactionFeedItem) {
                                      return buildTransactionCard(item.transaction, item.index, item.monthId);
                                    } else if (item is TransferFeedItem) {
                                      return buildTransferCard(item.transfer, item.index, item.monthId);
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
}
