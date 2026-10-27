import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';
import 'transfer_icon.dart';
import 'numpad_widget.dart';
import 'vfd_display.dart';
import 'button_dot_grid.dart';
import '../services/app_haptics.dart';

/// Input panel for transferring funds in Step 1 or Step 2 within the persistent shell.
/// Matches the exact pixel-perfect layout and animations of the original transfer screen.
class TransferInputPanel extends StatelessWidget {
  final int step; // 1 or 2
  final bool isEditing;
  final String fromAccount;
  final String toAccount;
  final String fromAmountString;
  final String toAmountString;
  final String selectedType;
  final String note;
  final List<AccountModel> accounts;
  final bool highlightAccount;
  final bool highlightType;
  final Animation<double> blinkAnimation;
  final VoidCallback onPickAccount;
  final VoidCallback? onPickType;
  final VoidCallback onAddNote;
  final VoidCallback onClearNote;
  final ValueChanged<String> onKeyPress;
  final VoidCallback onDelete;
  final VoidCallback onClear;
  final VoidCallback? onNext;
  final VoidCallback? onSubmit;
  final bool showActionButton;

  const TransferInputPanel({
    super.key,
    required this.step,
    required this.isEditing,
    required this.fromAccount,
    required this.toAccount,
    required this.fromAmountString,
    required this.toAmountString,
    required this.selectedType,
    required this.note,
    required this.accounts,
    required this.highlightAccount,
    required this.highlightType,
    required this.blinkAnimation,
    required this.onPickAccount,
    this.onPickType,
    required this.onAddNote,
    required this.onClearNote,
    required this.onKeyPress,
    required this.onDelete,
    required this.onClear,
    this.onNext,
    this.onSubmit,
    this.showActionButton = true,
  });

  /// Next button in Step 1 is active as long as an amount > 0 is entered.
  bool get _canProceedToStep2 {
    final parsed = double.tryParse(fromAmountString);
    return parsed != null && parsed > 0;
  }

  /// Save button in Step 2 is active as long as destination is 'without account' (-) or amount > 0 is entered.
  bool get _canSaveTransfer {
    final fromParsed = double.tryParse(fromAmountString);
    if (fromParsed == null || fromParsed <= 0) return false;
    if (toAccount == '-') {
      return true;
    }
    final toParsed = double.tryParse(toAmountString);
    return toParsed != null && toParsed > 0;
  }

  Color _getAccountColor(String name) {
    if (name.isEmpty || name == '-') return const Color(0xFF38BDF8);
    final acc = accounts.firstWhere(
      (a) => a.name == name,
      orElse: () => AccountModel(name: name, currency: 'EUR'),
    );
    if (acc.isCredit) return const Color(0xFFF59E0B);
    if (acc.isPaymentSystem) return const Color(0xFFA78BFA);
    if (acc.isCash) return const Color(0xFF10B981);
    return const Color(0xFF38BDF8);
  }

  String _getAccountIconId(String name) {
    if (name.isEmpty || name == '-') return 'wallet';
    final acc = accounts.firstWhere(
      (a) => a.name == name,
      orElse: () => AccountModel(name: name, currency: 'EUR'),
    );
    if (acc.icon != null && acc.icon!.isNotEmpty) {
      return acc.icon!;
    }
    return IconCatalog.suggestIconForName(name);
  }

  String _getCurrencySymbolForAccount(String name) {
    if (name.isEmpty || name == '-') return '€';
    final acc = accounts.firstWhere(
      (a) => a.name == name,
      orElse: () => AccountModel(name: name, currency: 'EUR'),
    );
    return acc.currency == 'USD' ? '\$' : '€';
  }

  Widget _buildTypeIcon(String type, {double size = 22, Color? color}) {
    final c = color ?? const Color(0xFF60A5FA);
    switch (type) {
      case 'Продаж валюти':
      case 'Обмін валют':
      case 'Currency exchange':
        return Icon(Icons.currency_exchange, size: size, color: c);
      case 'Отримання готівки':
      case 'Зняття готівки':
      case 'Cash withdrawal':
        return Icon(Icons.local_atm, size: size, color: c);
      case 'Поповнення рахунку':
      case 'Поповнення':
      case 'Top up':
        return Icon(Icons.add_card, size: size, color: c);
      case 'Комісія':
      case 'Commission':
        return Icon(Icons.percent, size: size, color: c);
      case 'Трансфер коштів':
      case 'Власні кошти':
      case 'Own funds':
      default:
        return TransferIcon(size: size, color: c);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 12.0),
                child: step == 1 ? _buildStep1() : _buildStep2(),
              ),
            ),
          ),
        );
      },
    );
  }

  // Step 1: Pick source account & amount, press Next
  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top: Summary Card directly under persistent Amount Display
        Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF334155), width: 1),
          ),
          child: AnimatedBuilder(
            animation: blinkAnimation,
            builder: (context, child) {
              final t = highlightAccount ? blinkAnimation.value : 0.0;
              final rowBg = t > 0
                  ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                  : Colors.transparent;
              final borderColor = t > 0
                  ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                  : Colors.transparent;
              return Container(
                decoration: BoxDecoration(
                  color: rowBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor, width: 1.5),
                ),
                child: child,
              );
            },
            child: InkWell(
              onTap: onPickAccount,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                child: Row(
                  children: [
                    AppIcon(
                      iconId: fromAccount.isNotEmpty ? _getAccountIconId(fromAccount) : null,
                      fallback: Icons.account_balance_wallet_outlined,
                      size: 24,
                      color: fromAccount.isNotEmpty ? _getAccountColor(fromAccount) : const Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('from_label'.tr(), style: const TextStyle(fontSize: 11, color: Colors.white54)),
                          Text(
                            fromAccount.isNotEmpty ? fromAccount : 'select_account'.tr(),
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: fromAccount.isNotEmpty ? FontWeight.w600 : FontWeight.bold,
                              color: fromAccount.isNotEmpty ? Colors.white : const Color(0xFF60A5FA),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (fromAccount.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _getAccountColor(fromAccount).withOpacity(0.18),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _getCurrencySymbolForAccount(fromAccount),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: _getAccountColor(fromAccount),
                          ),
                        ),
                      )
                    else
                      const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Spacer pushes the action button, numpad, and next button to the bottom!
        const Spacer(),

        // Single Action Button above Numpad (Step 1)
        Material(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onPickAccount,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: fromAccount.isNotEmpty
                      ? _getAccountColor(fromAccount).withOpacity(0.5)
                      : const Color(0xFF334155),
                  width: fromAccount.isNotEmpty ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon(
                    iconId: fromAccount.isNotEmpty ? _getAccountIconId(fromAccount) : null,
                    fallback: Icons.account_balance_wallet_outlined,
                    size: 22,
                    color: fromAccount.isNotEmpty ? _getAccountColor(fromAccount) : Colors.white70,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    fromAccount.isNotEmpty ? fromAccount : 'select_account'.tr(),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Numpad Widget
        NumpadWidget(
          onKeyPress: onKeyPress,
          onDelete: onDelete,
          onClear: onClear,
        ),

        if (showActionButton) ...[
          const SizedBox(height: 8),

          // Next Button (Step 1 -> Step 2)
          Builder(
            builder: (context) {
              const buttonColor = Color(0xFF2563EB);
              final activeColor = _canProceedToStep2 ? buttonColor : const Color(0xFF64748B);
              final borderColor = _canProceedToStep2 ? buttonColor : const Color(0xFF334155);

              return SizedBox(
                width: double.infinity,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      if (_canProceedToStep2)
                        BoxShadow(
                          color: buttonColor.withOpacity(0.22),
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
                      foregroundColor: activeColor,
                      disabledBackgroundColor: const Color(0xFF090D16),
                      disabledForegroundColor: activeColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                        side: BorderSide(
                          color: borderColor,
                          width: 1.5,
                        ),
                      ),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: _canProceedToStep2
                        ? () {
                            AppHaptics.buttonClick();
                            onNext?.call();
                          }
                        : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ButtonDotGrid(
                          color: buttonColor,
                          maxAlpha: _canProceedToStep2 ? 0.28 : 0.08,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                'transfer_step1_next'.tr(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.bold,
                                  color: activeColor,
                                  shadows: _canProceedToStep2
                                      ? VfdDisplay.createButtonGlow(buttonColor, 16.5)
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.arrow_forward,
                              size: 20,
                              color: activeColor,
                              shadows: _canProceedToStep2
                                  ? VfdDisplay.createButtonGlow(buttonColor, 20.0)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  // Step 2: Pick destination account & transfer type & note, press Save
  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top: Summary Card (Destination account, Type, Optional Note)
        Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF334155), width: 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: Destination Account
              AnimatedBuilder(
                animation: blinkAnimation,
                builder: (context, child) {
                  final t = highlightAccount ? blinkAnimation.value : 0.0;
                  final rowBg = t > 0
                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                      : Colors.transparent;
                  final borderColor = t > 0
                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                      : Colors.transparent;
                  return Container(
                    decoration: BoxDecoration(
                      color: rowBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor, width: 1.5),
                    ),
                    child: child,
                  );
                },
                child: InkWell(
                  onTap: onPickAccount,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                    child: Row(
                      children: [
                        if (toAccount == '-')
                          const Icon(Icons.block, size: 24, color: Colors.amberAccent)
                        else
                          AppIcon(
                            iconId: toAccount.isNotEmpty ? _getAccountIconId(toAccount) : null,
                            fallback: Icons.account_balance_wallet_outlined,
                            size: 24,
                            color: toAccount.isNotEmpty ? _getAccountColor(toAccount) : const Color(0xFF38BDF8),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('to_label'.tr(), style: const TextStyle(fontSize: 11, color: Colors.white54)),
                              Text(
                                toAccount == '-'
                                    ? 'without_account'.tr()
                                    : (toAccount.isNotEmpty ? toAccount : 'select_account'.tr()),
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: toAccount.isNotEmpty ? FontWeight.w600 : FontWeight.bold,
                                  color: toAccount == '-'
                                      ? Colors.amberAccent
                                      : (toAccount.isNotEmpty ? Colors.white : const Color(0xFF60A5FA)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (toAccount.isNotEmpty && toAccount != '-')
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _getAccountColor(toAccount).withOpacity(0.18),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _getCurrencySymbolForAccount(toAccount),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _getAccountColor(toAccount),
                              ),
                            ),
                          )
                        else
                          const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                      ],
                    ),
                  ),
                ),
              ),

              const Divider(color: Color(0xFF334155), height: 12),

              // Row 2: Transfer Type
              AnimatedBuilder(
                animation: blinkAnimation,
                builder: (context, child) {
                  final t = highlightType ? blinkAnimation.value : 0.0;
                  final rowBg = t > 0
                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                      : Colors.transparent;
                  final borderColor = t > 0
                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                      : Colors.transparent;
                  return Container(
                    decoration: BoxDecoration(
                      color: rowBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor, width: 1.5),
                    ),
                    child: child,
                  );
                },
                child: InkWell(
                  onTap: onPickType,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                    child: Row(
                      children: [
                        _buildTypeIcon(
                          selectedType,
                          size: 24,
                          color: const Color(0xFF60A5FA),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('transfer_type_label'.tr(), style: const TextStyle(fontSize: 11, color: Colors.white54)),
                              Text(
                                selectedType.isNotEmpty ? selectedType.tr() : 'select_transfer_type'.tr(),
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: selectedType.isNotEmpty ? FontWeight.w600 : FontWeight.bold,
                                  color: selectedType.isNotEmpty ? Colors.white : const Color(0xFF60A5FA),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                      ],
                    ),
                  ),
                ),
              ),

              // Row 3: Optional Comment
              if (note.trim().isNotEmpty) ...[
                const Divider(color: Color(0xFF334155), height: 12),
                InkWell(
                  onTap: onAddNote,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.chat_bubble_outline, size: 20, color: Color(0xFF60A5FA)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            note.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5, color: Colors.white70, fontWeight: FontWeight.w500),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18, color: Colors.white38),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: onClearNote,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Spacer pushes the action buttons, numpad, and save button to the bottom!
        const Spacer(),

        // Three Action Buttons above Numpad (Step 2: Account, Type, Comment)
        Row(
          children: [
            // Account Action Button
            Expanded(
              child: Material(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onPickAccount,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: toAccount == '-'
                            ? Colors.amber.withOpacity(0.5)
                            : (toAccount.isNotEmpty ? _getAccountColor(toAccount).withOpacity(0.5) : const Color(0xFF334155)),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: toAccount == '-'
                          ? const Icon(Icons.block, size: 22, color: Colors.amberAccent)
                          : AppIcon(
                              iconId: toAccount.isNotEmpty ? _getAccountIconId(toAccount) : null,
                              fallback: Icons.account_balance_wallet_outlined,
                              size: 22,
                              color: toAccount.isNotEmpty ? _getAccountColor(toAccount) : Colors.white70,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Type Action Button
            Expanded(
              child: Material(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onPickType,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selectedType.isNotEmpty ? const Color(0xFF3B82F6).withOpacity(0.5) : const Color(0xFF334155),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: _buildTypeIcon(
                        selectedType,
                        size: 22,
                        color: selectedType.isNotEmpty ? const Color(0xFF60A5FA) : Colors.white70,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Note Action Button
            Expanded(
              child: Material(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onAddNote,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: note.trim().isNotEmpty ? const Color(0xFF3B82F6).withOpacity(0.5) : const Color(0xFF334155),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        note.trim().isNotEmpty ? Icons.chat_bubble : Icons.chat_bubble_outline,
                        size: 22,
                        color: note.trim().isNotEmpty ? const Color(0xFF60A5FA) : Colors.white70,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Numpad Widget
        NumpadWidget(
          onKeyPress: onKeyPress,
          onDelete: onDelete,
          onClear: onClear,
        ),

        if (showActionButton) ...[
          const SizedBox(height: 8),

          // Submit Button (Step 2)
          Builder(
            builder: (context) {
              const buttonColor = Color(0xFF2563EB);
              final activeColor = _canSaveTransfer ? buttonColor : const Color(0xFF64748B);
              final borderColor = _canSaveTransfer ? buttonColor : const Color(0xFF334155);

              return SizedBox(
                width: double.infinity,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      if (_canSaveTransfer)
                        BoxShadow(
                          color: buttonColor.withOpacity(0.22),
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
                      foregroundColor: activeColor,
                      disabledBackgroundColor: const Color(0xFF090D16),
                      disabledForegroundColor: activeColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                        side: BorderSide(
                          color: borderColor,
                          width: 1.5,
                        ),
                      ),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: _canSaveTransfer
                        ? () {
                            AppHaptics.buttonClick();
                            onSubmit?.call();
                          }
                        : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ButtonDotGrid(
                          color: buttonColor,
                          maxAlpha: _canSaveTransfer ? 0.28 : 0.08,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TransferIcon(
                              size: 20,
                              color: activeColor,
                              shadows: _canSaveTransfer
                                  ? VfdDisplay.createButtonGlow(buttonColor, 20.0)
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isEditing ? 'save_changes'.tr() : 'record_transfer'.tr(),
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                                color: activeColor,
                                shadows: _canSaveTransfer
                                    ? VfdDisplay.createButtonGlow(buttonColor, 16.5)
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
