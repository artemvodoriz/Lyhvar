import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/transfer_item.dart';
import '../services/currency_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';

/// Displays a single transfer item card in the home or account feed.
class TransferCard extends StatelessWidget {
  final TransferItem transfer;
  final AccountModel fromAccount;
  final AccountModel toAccount;
  final CategoryModel matchedCategory;
  final String categoryName;
  final String transferNote;
  final VoidCallback onTap;

  const TransferCard({
    super.key,
    required this.transfer,
    required this.fromAccount,
    required this.toAccount,
    required this.matchedCategory,
    required this.categoryName,
    required this.transferNote,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tr = transfer;
    final fromIconId = fromAccount.icon != null && fromAccount.icon!.isNotEmpty
        ? fromAccount.icon!
        : IconCatalog.suggestIconForName(fromAccount.name);
    final toIconId = toAccount.icon != null && toAccount.icon!.isNotEmpty
        ? toAccount.icon!
        : IconCatalog.suggestIconForName(toAccount.name);
    final catIconId = matchedCategory.icon != null && matchedCategory.icon!.isNotEmpty
        ? matchedCategory.icon!
        : IconCatalog.suggestIconForName(categoryName);

    const transferColor = Color(0xFF3B82F6);
    final fromCurrency = fromAccount.currency.isNotEmpty ? fromAccount.currency : tr.currency;
    final toCurrency = toAccount.currency.isNotEmpty ? toAccount.currency : tr.effectiveToCurrency;
    final fromCurrSymbol = CurrencyCatalog.getSymbol(fromCurrency);
    final toCurrSymbol = CurrencyCatalog.getSymbol(toCurrency);
    final displayAmountText = tr.toAccount != '-'
        ? '${tr.amount.abs().toStringAsFixed(2)} $fromCurrSymbol ➔ ${tr.effectiveToAmount.toStringAsFixed(2)} $toCurrSymbol'
        : '-${tr.amount.abs().toStringAsFixed(2)} $fromCurrSymbol';

    return RepaintBoundary(
      child: Card(
        margin: const EdgeInsets.only(bottom: 6),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: transferColor.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            highlightColor: transferColor.withValues(alpha: 0.12),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            splashColor: transferColor.withValues(alpha: 0.20),
            hoverColor: transferColor.withValues(alpha: 0.08),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            onTap: onTap,
            minLeadingWidth: 36,
            leading: SizedBox(
              width: 36,
              height: 36,
              child: Center(
                child: AppIcon(
                  iconId: catIconId,
                  color: const Color(0xFF60A5FA),
                  size: 30,
                  fallback: Icons.swap_horiz,
                ),
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    categoryName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  displayAmountText,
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
                if (transferNote.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '• $transferNote',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.white60),
                    ),
                  ),
                ] else ...[
                  const Spacer(),
                ],
                const SizedBox(width: 6),
                _TransferAccountChip(
                  iconId: fromIconId,
                  label: tr.fromAccount,
                  isWithoutAccount: false,
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward, size: 10, color: Colors.white54),
                const SizedBox(width: 4),
                _TransferAccountChip(
                  iconId: toIconId,
                  label: tr.toAccount == '-' ? 'without_account'.tr() : tr.toAccount,
                  isWithoutAccount: tr.toAccount == '-',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TransferAccountChip extends StatelessWidget {
  final String iconId;
  final String label;
  final bool isWithoutAccount;

  const _TransferAccountChip({
    required this.iconId,
    required this.label,
    required this.isWithoutAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isWithoutAccount)
            const Icon(Icons.block, size: 11, color: Colors.amberAccent)
          else
            AppIcon(iconId: iconId, size: 11, color: Colors.white70),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: isWithoutAccount ? Colors.amberAccent : Colors.white70,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
