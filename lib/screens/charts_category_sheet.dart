part of 'charts_screen.dart';

/// Expense category drill-down bottom sheet for [_ChartsScreenState].
extension _ChartsCategorySheet on _ChartsScreenState {
  /// Displays a modal bottom sheet with all expense transactions for the tapped category.
  void _showCategoryTransactions(_PieSliceData slice) {
    final budget = _selectedMonthBudget;
    final categoryTxs = (budget?.transactions ?? [])
        .where((tx) => tx.isExpense && tx.category == slice.categoryName)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    String monthLabel = _selectedMonthId;
    final p = _selectedMonthId.split('-');
    if (p.length == 2) {
      final num = int.tryParse(p[1]) ?? 1;
      if (num >= 1 && num <= 12) {
        monthLabel = '${_getMonthNameFull(num)} ${p[0]}';
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.75,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: slice.color.withValues(alpha: 0.2),
                        child: slice.iconId != null && slice.iconId!.isNotEmpty
                            ? AppIcon(iconId: slice.iconId!, size: 22, color: slice.color)
                            : Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(color: slice.color, shape: BoxShape.circle),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              slice.categoryName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$monthLabel • ${'records_count'.tr(params: {'count': categoryTxs.length.toString()})}',
                              style: const TextStyle(color: Colors.white60, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '-${slice.amount.toStringAsFixed(2)} ${CurrencyCatalog.getSymbol(CurrencyRateService.instance.mainCurrency)}',
                            style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${slice.percentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: slice.color,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white60, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: Colors.white12, height: 1),
                if (categoryTxs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40.0),
                    child: Center(
                      child: Text(
                        'no_transactions'.tr(),
                        style: const TextStyle(color: Colors.white54, fontSize: 15),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      shrinkWrap: true,
                      itemCount: categoryTxs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final tx = categoryTxs[index];
                        return _buildCategoryTransactionItem(tx, slice);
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

  /// Builds a styled list card for a category transaction.
  Widget _buildCategoryTransactionItem(TransactionItem tx, _PieSliceData slice) {
    final targetCurrency = CurrencyRateService.instance.mainCurrency;
    final targetSymbol = CurrencyCatalog.getSymbol(targetCurrency);
    final txCurrency = _resolveTxCurrency(tx);
    final curr = CurrencyCatalog.getSymbol(txCurrency);
    final isDifferentCurrency = txCurrency != targetCurrency;
    final convertedAmount = CurrencyRateService.instance.convert(tx.amount.abs(), from: txCurrency, to: targetCurrency);

    CategoryModel? cat;
    try {
      cat = _categories.firstWhere(
        (c) => c.name == tx.category && c.isIncome == tx.isIncome && !c.isTransfer,
        orElse: () => _categories.firstWhere((c) => c.name == tx.category),
      );
    } catch (_) {}

    SubcategoryModel? subcat;
    if (cat != null && tx.subcategory.isNotEmpty) {
      try {
        subcat = cat.subcategoryItems.firstWhere((s) => s.name == tx.subcategory);
      } catch (_) {}
    }

    final txIconId = (subcat?.icon != null && subcat!.icon!.isNotEmpty)
        ? subcat.icon!
        : (cat?.icon != null && cat!.icon!.isNotEmpty
            ? cat.icon!
            : (slice.iconId != null && slice.iconId!.isNotEmpty ? slice.iconId! : 'arrow-down'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: slice.color.withValues(alpha: 0.15),
            child: AppIcon(
              iconId: txIconId,
              color: slice.color,
              size: 16,
              fallback: Icons.arrow_downward,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.subcategory.isNotEmpty ? tx.subcategory : tx.category,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      tx.displayDate,
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    if (tx.account.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          tx.account,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    ],
                  ],
                ),
                if (tx.note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    tx.note,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '-${tx.amount.abs().toStringAsFixed(2)} $curr',
                style: const TextStyle(
                  color: Color(0xFFEF4444),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              if (isDifferentCurrency) ...[
                const SizedBox(height: 2),
                Text(
                  '≈ ${convertedAmount.toStringAsFixed(2)} $targetSymbol',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
