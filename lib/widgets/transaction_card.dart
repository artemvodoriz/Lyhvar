import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/transaction_item.dart';
import '../services/business_feature_service.dart';
import '../services/business_report_service.dart';
import '../services/currency_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';

/// Displays a single transaction item card in the home or account feed.
class TransactionCard extends StatelessWidget {
  final TransactionItem transaction;
  final CategoryModel? category;
  final SubcategoryModel? subcategory;
  final AccountModel? account;
  final AccountModel? creditAccount;
  final Map<String, AccountModel> accountMap;
  final bool isBusinessContext;
  final VoidCallback onTap;

  const TransactionCard({
    super.key,
    required this.transaction,
    required this.category,
    required this.subcategory,
    required this.account,
    required this.creditAccount,
    required this.accountMap,
    this.isBusinessContext = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tx = transaction;
    final isExpense = tx.isExpense;
    final isTaxDed = BusinessReportService.isTaxDeduction(tx);
    final isBiz = tx.businessPercent != null
        ? tx.businessPercent! > 0
        : (account?.isBusiness ?? false);
    final isCreditTx = creditAccount != null;
    const creditColor = Color(0xFFF59E0B);

    final effectiveCurrency = creditAccount?.currency.isNotEmpty == true
        ? creditAccount!.currency
        : (account?.currency.isNotEmpty == true ? account!.currency : tx.currency);
    final curr = CurrencyCatalog.getSymbol(effectiveCurrency);

    final hasSubcategory = tx.subcategory.isNotEmpty;
    final subIcon = subcategory?.icon;
    final iconColor = isCreditTx
        ? creditColor
        : (isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981));

    final txIconId = isCreditTx
        ? ((creditAccount!.icon != null && creditAccount!.icon!.isNotEmpty)
            ? creditAccount!.icon!
            : 'credit-card')
        : ((hasSubcategory && subIcon != null && subIcon.isNotEmpty)
            ? subIcon
            : (category != null && category!.icon != null && category!.icon!.isNotEmpty
                ? category!.icon!
                : (isExpense ? 'arrow-down' : 'arrow-up')));

    final accIconId = account != null && account!.icon != null && account!.icon!.isNotEmpty
        ? account!.icon!
        : IconCatalog.suggestIconForName(tx.account);

    final isLegacyCreditFormat = hasSubcategory &&
        (tx.category.toLowerCase() == 'виплата за ${tx.subcategory.toLowerCase()}' ||
            tx.category.toLowerCase() == 'payment for ${tx.subcategory.toLowerCase()}');
    final displayCategory = isLegacyCreditFormat
        ? (tx.category.toLowerCase().startsWith('payment') ? 'Payment for' : 'Виплата за')
        : tx.category;

    final effectivePct = BusinessReportService.getEffectiveBusinessPercent(tx, accountMap);
    final displayAmount = isBusinessContext ? (tx.amount * (effectivePct / 100.0)) : tx.amount;

    return RepaintBoundary(
      child: Card(
        margin: const EdgeInsets.only(bottom: 6),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: iconColor.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            highlightColor: iconColor.withValues(alpha: 0.12),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            splashColor: iconColor.withValues(alpha: 0.20),
            hoverColor: iconColor.withValues(alpha: 0.08),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            onTap: onTap,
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
                  '${isExpense ? '' : '+'}${displayAmount.toStringAsFixed(2)} $curr',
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
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Colors.white70,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (BusinessFeatureService.isEnabled.value && (isBiz || isTaxDed)) ...[
                  const SizedBox(width: 5),
                  _BusinessBadge(
                    isTaxDed: isTaxDed,
                    effectivePct: effectivePct,
                    businessPercent: tx.businessPercent,
                    isBusinessContext: isBusinessContext,
                    absAmount: tx.amount.abs(),
                    currencySymbol: curr,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BusinessBadge extends StatelessWidget {
  final bool isTaxDed;
  final int effectivePct;
  final int? businessPercent;
  final bool isBusinessContext;
  final double absAmount;
  final String currencySymbol;

  const _BusinessBadge({
    required this.isTaxDed,
    required this.effectivePct,
    required this.businessPercent,
    required this.isBusinessContext,
    required this.absAmount,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = isTaxDed ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8);
    final String badgeText = isTaxDed
        ? 'deduction_badge'.tr()
        : (isBusinessContext && effectivePct < 100
            ? '$effectivePct% (${'of_word'.tr()} ${absAmount.toStringAsFixed(2)} $currencySymbol)'
            : '${businessPercent ?? 100}%');
    final IconData badgeIcon = isTaxDed
        ? Icons.medical_services_outlined
        : Icons.work_outline;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(badgeIcon, size: 10.5, color: badgeColor),
          const SizedBox(width: 3.5),
          Text(
            badgeText,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }
}
