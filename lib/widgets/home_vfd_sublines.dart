import 'package:flutter/material.dart';
import '../services/localization_service.dart';
import 'vfd_display.dart';

/// Dual-metric VFD subline displaying glowing income (left) and expense (right) totals.
/// Used across Home, Account filter, and Business Hub modes.
class VfdIncomeExpenseSubline extends StatelessWidget {
  final double income;
  final double expense;
  final String currencySymbol;

  const VfdIncomeExpenseSubline({
    super.key,
    required this.income,
    required this.expense,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildMetric(
          icon: Icons.north_east,
          amount: income,
          color: const Color(0xFF10B981),
        ),
        const SizedBox(width: 24),
        _buildMetric(
          icon: Icons.south_east,
          amount: expense,
          color: const Color(0xFFEF4444),
        ),
      ],
    );
  }

  Widget _buildMetric({
    required IconData icon,
    required double amount,
    required Color color,
  }) {
    final shadows = VfdDisplay.createSublineGlow(color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: color, shadows: shadows),
        const SizedBox(width: 4),
        Text(
          '${amount.abs().toStringAsFixed(2)} $currencySymbol',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            shadows: shadows,
          ),
        ),
      ],
    );
  }
}

/// VFD subline shown during transaction entry/editing, displaying either
/// a prompt to pick an account or the projected post-transaction balance.
class VfdTxProjectedBalanceSubline extends StatelessWidget {
  final String accountName;
  final double projectedBalance;
  final String currencySymbol;
  final bool isExpense;
  final VoidCallback onPickAccount;

  const VfdTxProjectedBalanceSubline({
    super.key,
    required this.accountName,
    required this.projectedBalance,
    required this.currencySymbol,
    required this.isExpense,
    required this.onPickAccount,
  });

  @override
  Widget build(BuildContext context) {
    if (accountName.isEmpty) {
      return InkWell(
        onTap: onPickAccount,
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

    final sign = projectedBalance >= 0 ? '' : '-';
    final color = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final shadows = VfdDisplay.createSublineGlow(color);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          isExpense ? Icons.south_west : Icons.north_east,
          size: 20,
          color: color,
          shadows: shadows,
        ),
        const SizedBox(width: 4),
        Text(
          '$sign${projectedBalance.abs().toStringAsFixed(2)} $currencySymbol',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            shadows: shadows,
          ),
        ),
      ],
    );
  }
}
