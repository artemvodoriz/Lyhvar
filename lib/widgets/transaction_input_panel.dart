import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';
import 'numpad_widget.dart';
import 'vfd_display.dart';
import 'button_dot_grid.dart';
import 'custom_business_switch.dart';
import 'app_dialog.dart';
import '../services/app_haptics.dart';

/// Input panel for adding or editing a transaction within the persistent shell.
/// Matches the exact pixel-perfect layout and animations of the original add screen.
class TransactionInputPanel extends StatelessWidget {
  final bool isExpense;
  final bool isEditing;
  final String selectedAccount;
  final String selectedCategory;
  final String selectedSubcategory;
  final String note;
  final String amountString;
  final bool highlightAccount;
  final bool highlightCategory;
  final Animation<double> blinkAnimation;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final VoidCallback onPickAccount;
  final VoidCallback onPickCategory;
  final VoidCallback onAddNote;
  final VoidCallback onClearNote;
  final ValueChanged<String> onKeyPress;
  final VoidCallback onDelete;
  final VoidCallback onClear;
  final bool isCreditAccount;
  final String paymentSourceAccount;
  final VoidCallback? onPickPaymentSourceAccount;
  final VoidCallback onSubmit;
  final bool showSubmitButton;
  final bool isBusiness;
  final int businessPercent;
  final ValueChanged<bool>? onToggleBusiness;
  final ValueChanged<int>? onChangeBusinessPercent;

  const TransactionInputPanel({
    super.key,
    required this.isExpense,
    required this.isEditing,
    required this.selectedAccount,
    required this.selectedCategory,
    required this.selectedSubcategory,
    required this.note,
    required this.amountString,
    required this.highlightAccount,
    required this.highlightCategory,
    required this.blinkAnimation,
    required this.accounts,
    required this.categories,
    required this.onPickAccount,
    required this.onPickCategory,
    required this.onAddNote,
    required this.onClearNote,
    required this.onKeyPress,
    required this.onDelete,
    required this.onClear,
    required this.onSubmit,
    this.isCreditAccount = false,
    this.paymentSourceAccount = '',
    this.onPickPaymentSourceAccount,
    this.showSubmitButton = true,
    this.isBusiness = false,
    this.businessPercent = 100,
    this.onToggleBusiness,
    this.onChangeBusinessPercent,
  });

  /// Submit button is active as long as an amount > 0 is typed.
  /// If required fields are missing on submit, clicking it triggers the gentle red blink.
  bool get _canSubmit {
    final parsed = double.tryParse(amountString);
    return parsed != null && parsed > 0;
  }

  Color _getAccountColor(String name) {
    final acc = accounts.firstWhere(
      (a) => a.name == name,
      orElse: () => AccountModel(name: name, currency: 'EUR'),
    );
    if (acc.isCredit) {
      return const Color(0xFFF59E0B);
    }
    if (acc.isPaymentSystem) {
      return const Color(0xFFA78BFA);
    }
    if (acc.isCash) {
      return const Color(0xFF10B981);
    }
    return const Color(0xFF38BDF8);
  }

  String _getAccountIconId(String name) {
    final acc = accounts.firstWhere(
      (a) => a.name == name,
      orElse: () => AccountModel(name: name, currency: 'EUR'),
    );
    if (acc.icon != null && acc.icon!.isNotEmpty) {
      return acc.icon!;
    }
    return IconCatalog.suggestIconForName(name);
  }

  String _getAccountCurrency(String name) {
    final acc = accounts.firstWhere(
      (a) => a.name == name,
      orElse: () => AccountModel(name: name, currency: 'EUR'),
    );
    return acc.currency;
  }

  CategoryModel? _findCategory(String name) {
    try {
      return categories.firstWhere((c) => c.name == name);
    } catch (_) {
      return null;
    }
  }

  SubcategoryModel? _findSubcategory(CategoryModel? cat, String subName) {
    if (cat == null || subName.isEmpty) return null;
    try {
      return cat.subcategoryItems.firstWhere((s) => s.name == subName);
    } catch (_) {
      return null;
    }
  }

  Widget _buildPercentButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          AppHaptics.buttonClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          height: 28,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF10B981) : const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? const Color(0xFF34D399) : const Color(0xFF334155),
              width: 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF10B981).withOpacity(0.35),
                      blurRadius: 4,
                      spreadRadius: 0.5,
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white70,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  void _showCustomPercentDialog(BuildContext context) {
    final controller = TextEditingController(text: businessPercent.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        title: const Center(
          child: Text(
            'Частка для бізнесу (%)',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          decoration: AppDialog.inputDecoration(
            hintText: 'Введіть % (1 - 100)',
            suffixText: '%',
            focusedBorderColor: AppDialog.businessColor,
          ),
          onSubmitted: (_) {
            final val = int.tryParse(controller.text.trim());
            if (val != null && val > 0 && val <= 100 && onChangeBusinessPercent != null) {
              onChangeBusinessPercent!(val);
            }
            Navigator.pop(ctx);
          },
        ),
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx),
          ),
          AppDialog.primaryButton(
            text: 'save'.tr(),
            backgroundColor: AppDialog.businessColor,
            onPressed: () {
              final val = int.tryParse(controller.text.trim());
              if (val != null && val > 0 && val <= 100 && onChangeBusinessPercent != null) {
                onChangeBusinessPercent!(val);
              }
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catModel = _findCategory(selectedCategory);
    final subModel = _findSubcategory(catModel, selectedSubcategory);

    final catColor = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final catIconId = catModel != null && catModel.icon != null && catModel.icon!.isNotEmpty
        ? catModel.icon!
        : (isExpense ? 'arrow-down' : 'arrow-up');

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top: 3-Line Summary Card directly under persistent Amount Display
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF334155), width: 1),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Row 1: Selected Account (gentle red blink when missing)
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
                                padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 6),
                                child: Row(
                                  children: [
                                    AnimatedBuilder(
                                      animation: blinkAnimation,
                                      builder: (context, _) {
                                        final t = highlightAccount ? blinkAnimation.value : 0.0;
                                        final fallbackColor = t > 0
                                            ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                            : const Color(0xFFFBBF24);
                                        return SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: Center(
                                            child: AppIcon(
                                              iconId: selectedAccount.isNotEmpty
                                                  ? _getAccountIconId(selectedAccount)
                                                  : null,
                                              fallback: Icons.account_balance_wallet_outlined,
                                              size: 22,
                                              color: selectedAccount.isNotEmpty
                                                  ? _getAccountColor(selectedAccount)
                                                  : fallbackColor,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: AnimatedBuilder(
                                        animation: blinkAnimation,
                                        builder: (context, _) {
                                          final t = highlightAccount ? blinkAnimation.value : 0.0;
                                          final textColor = selectedAccount.isNotEmpty
                                              ? Colors.white
                                              : (t > 0
                                                  ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                                  : const Color(0xFFFBBF24));
                                          return Text(
                                            selectedAccount.isNotEmpty
                                                ? selectedAccount
                                                : 'select_account'.tr(),
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: selectedAccount.isNotEmpty
                                                  ? FontWeight.w600
                                                  : FontWeight.bold,
                                              color: textColor,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    if (selectedAccount.isNotEmpty) ...[
                                      if (isCreditAccount) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF59E0B).withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
                                          ),
                                          child: Text(
                                            'credit_badge'.tr(),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFF59E0B),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: _getAccountColor(selectedAccount).withOpacity(0.18),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          _getAccountCurrency(selectedAccount),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: _getAccountColor(selectedAccount),
                                          ),
                                        ),
                                      ),
                                    ] else
                                      const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          if (isCreditAccount) ...[
                            const Divider(color: Color(0xFF334155), height: 6, thickness: 1),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.transparent, width: 1.5),
                              ),
                              child: InkWell(
                                onTap: onPickPaymentSourceAccount,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 6),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: Center(
                                          child: AppIcon(
                                            iconId: paymentSourceAccount.isNotEmpty
                                                ? _getAccountIconId(paymentSourceAccount)
                                                : null,
                                            fallback: Icons.account_balance_wallet_outlined,
                                            size: 22,
                                            color: paymentSourceAccount.isNotEmpty
                                                ? _getAccountColor(paymentSourceAccount)
                                                : const Color(0xFFFBBF24),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          paymentSourceAccount.isNotEmpty
                                              ? paymentSourceAccount
                                              : 'select_account'.tr(),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: paymentSourceAccount.isNotEmpty
                                                ? FontWeight.w600
                                                : FontWeight.bold,
                                            color: paymentSourceAccount.isNotEmpty
                                                ? Colors.white
                                                : const Color(0xFFFBBF24),
                                          ),
                                        ),
                                      ),
                                      if (paymentSourceAccount.isNotEmpty) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: _getAccountColor(paymentSourceAccount).withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            _getAccountCurrency(paymentSourceAccount),
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: _getAccountColor(paymentSourceAccount),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],

                          // Row 2: Selected Category (gentle red blink when missing, hidden for credit accounts)
                          if (!isCreditAccount) ...[
                            const Divider(color: Color(0xFF334155), height: 6, thickness: 1),
                            AnimatedBuilder(
                              animation: blinkAnimation,
                              builder: (context, child) {
                                final t = highlightCategory ? blinkAnimation.value : 0.0;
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
                                onTap: onPickCategory,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 6),
                                  child: Row(
                                    children: [
                                      AnimatedBuilder(
                                        animation: blinkAnimation,
                                        builder: (context, _) {
                                          final t = highlightCategory ? blinkAnimation.value : 0.0;
                                          final fallbackColor = t > 0
                                              ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                              : const Color(0xFFFBBF24);
                                          return SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: Center(
                                              child: AppIcon(
                                                iconId: selectedCategory.isNotEmpty ? catIconId : null,
                                                fallback: Icons.category_outlined,
                                                size: 22,
                                                color: selectedCategory.isNotEmpty ? catColor : fallbackColor,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Flexible(
                                              child: AnimatedBuilder(
                                                animation: blinkAnimation,
                                                builder: (context, _) {
                                                  final t = highlightCategory ? blinkAnimation.value : 0.0;
                                                  final textColor = selectedCategory.isNotEmpty
                                                      ? Colors.white
                                                      : (t > 0
                                                          ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                                          : const Color(0xFFFBBF24));
                                                  return Text(
                                                    selectedCategory.isNotEmpty
                                                        ? selectedCategory
                                                        : 'select_category'.tr(),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: selectedCategory.isNotEmpty
                                                          ? FontWeight.w600
                                                          : FontWeight.bold,
                                                      color: textColor,
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                            if (selectedSubcategory.isNotEmpty) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: catColor.withOpacity(0.2),
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: catColor.withOpacity(0.4)),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    if (subModel?.icon != null && subModel!.icon!.isNotEmpty) ...[
                                                      AppIcon(iconId: subModel.icon!, size: 11, color: catColor),
                                                      const SizedBox(width: 3),
                                                    ],
                                                    Text(
                                                      selectedSubcategory,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: catColor,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],

                          // Row 3: Business Allocation (PRO)
                          const Divider(color: Color(0xFF334155), height: 6, thickness: 1),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.transparent, width: 1.5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                InkWell(
                                  onTap: onToggleBusiness != null
                                      ? () {
                                          AppHaptics.buttonClick();
                                          onToggleBusiness!(!isBusiness);
                                        }
                                      : null,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 6),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: Center(
                                            child: Icon(
                                              Icons.work_outline,
                                              size: 20,
                                              color: isBusiness ? const Color(0xFF10B981) : Colors.white38,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            'Для бізнесу / податкової',
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: isBusiness ? FontWeight.w600 : FontWeight.w500,
                                              color: isBusiness ? Colors.white : Colors.white60,
                                            ),
                                          ),
                                        ),
                                        CustomBusinessSwitch(
                                          value: isBusiness,
                                          onChanged: onToggleBusiness,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (isBusiness) ...[
                                  const SizedBox(height: 6),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                                    child: Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 320),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            for (final pct in [100, 50, 30]) ...[
                                              Expanded(
                                                child: _buildPercentButton(
                                                  label: '$pct%',
                                                  isSelected: businessPercent == pct,
                                                  onTap: () {
                                                    if (onChangeBusinessPercent != null) {
                                                      onChangeBusinessPercent!(pct);
                                                    }
                                                  },
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Expanded(
                                              child: _buildPercentButton(
                                                label: (businessPercent != 100 && businessPercent != 50 && businessPercent != 30)
                                                    ? '$businessPercent%'
                                                    : '...%',
                                                isSelected: (businessPercent != 100 && businessPercent != 50 && businessPercent != 30),
                                                onTap: () => _showCustomPercentDialog(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // Row 4: Comment (Only if comment is added, always last!)
                          if (note.trim().isNotEmpty) ...[
                            const Divider(color: Color(0xFF334155), height: 6, thickness: 1),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.transparent, width: 1.5),
                              ),
                              child: InkWell(
                                onTap: onAddNote,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 6),
                                  child: Row(
                                    children: [
                                      const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: Center(
                                          child: Icon(
                                            Icons.chat_bubble_outline,
                                            size: 20,
                                            color: Color(0xFF818CF8),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          note.trim(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            color: Colors.white70,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close, size: 18, color: Colors.white38),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                        onPressed: onClearNote,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Spacer pushes the action buttons, numpad, and submit button to the bottom!
                    const Spacer(),

                    // Three Icon-Only Action Buttons: Account, Category, Comment
                    Row(
                      children: [
                        // Account Icon Button
                        Expanded(
                          child: Material(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: onPickAccount,
                              child: AnimatedBuilder(
                                animation: blinkAnimation,
                                builder: (context, _) {
                                  final t = highlightAccount ? blinkAnimation.value : 0.0;
                                  final borderColor = selectedAccount.isNotEmpty
                                      ? _getAccountColor(selectedAccount).withOpacity(0.5)
                                      : (t > 0.05
                                          ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withOpacity(0.85), t)!
                                          : const Color(0xFF334155));
                                  final bgColor = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)!
                                      : Colors.transparent;

                                  return Container(
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: borderColor,
                                        width: selectedAccount.isNotEmpty || t > 0.05 ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Center(
                                      child: AppIcon(
                                        iconId: selectedAccount.isNotEmpty
                                            ? _getAccountIconId(selectedAccount)
                                            : null,
                                        fallback: Icons.account_balance_wallet_outlined,
                                        size: 24,
                                        color: selectedAccount.isNotEmpty
                                            ? _getAccountColor(selectedAccount)
                                            : (t > 0
                                                ? Color.lerp(Colors.white54, const Color(0xFFF87171), t)!
                                                : Colors.white54),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Category Icon Button
                        Expanded(
                          child: Material(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: isCreditAccount ? null : onPickCategory,
                              child: AnimatedBuilder(
                                animation: blinkAnimation,
                                builder: (context, _) {
                                  final t = highlightCategory ? blinkAnimation.value : 0.0;
                                  final borderColor = isCreditAccount
                                      ? Colors.white12
                                      : (selectedCategory.isNotEmpty
                                          ? catColor.withOpacity(0.5)
                                          : (t > 0.05
                                              ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withOpacity(0.85), t)!
                                              : const Color(0xFF334155)));
                                  final bgColor = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)!
                                      : Colors.transparent;

                                  return Container(
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: borderColor,
                                        width: selectedCategory.isNotEmpty || t > 0.05 ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Center(
                                      child: isCreditAccount
                                          ? const Icon(Icons.lock_outline, size: 22, color: Colors.white38)
                                          : AppIcon(
                                              iconId: selectedCategory.isNotEmpty ? catIconId : null,
                                              fallback: Icons.category_outlined,
                                              size: 24,
                                              color: selectedCategory.isNotEmpty
                                                  ? catColor
                                                  : (t > 0
                                                      ? Color.lerp(Colors.white54, const Color(0xFFF87171), t)!
                                                      : Colors.white54),
                                            ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Comment / Note Icon Button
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
                                    color: note.trim().isNotEmpty
                                        ? const Color(0xFF818CF8).withOpacity(0.6)
                                        : const Color(0xFF334155),
                                    width: note.trim().isNotEmpty ? 1.5 : 1,
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    note.trim().isNotEmpty
                                        ? Icons.chat_bubble
                                        : Icons.chat_bubble_outline,
                                    size: 22,
                                    color: note.trim().isNotEmpty
                                        ? const Color(0xFF818CF8)
                                        : Colors.white54,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Numpad Widget
                    NumpadWidget(
                      onKeyPress: onKeyPress,
                      onDelete: onDelete,
                      onClear: onClear,
                    ),

                    if (showSubmitButton) ...[
                      const SizedBox(height: 10),

                      // Submit Button (Enabled immediately as amount is entered)
                      Builder(
                        builder: (context) {
                          final buttonColor = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);
                          final activeColor = _canSubmit ? buttonColor : const Color(0xFF64748B);
                          final borderColor = _canSubmit ? buttonColor : const Color(0xFF334155);

                          return SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                boxShadow: [
                                  if (_canSubmit)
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
                                onPressed: _canSubmit
                                    ? () {
                                        AppHaptics.buttonClick();
                                        onSubmit();
                                      }
                                    : null,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ButtonDotGrid(
                                      color: buttonColor,
                                      maxAlpha: _canSubmit ? 0.28 : 0.08,
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          isExpense ? Icons.south_east : Icons.north_east,
                                          size: 22,
                                          color: activeColor,
                                          shadows: _canSubmit
                                              ? VfdDisplay.createButtonGlow(buttonColor, 22.0)
                                              : null,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          isEditing
                                              ? 'save_changes'.tr()
                                              : (isExpense ? 'record_expense'.tr() : 'record_income'.tr()),
                                          style: TextStyle(
                                            fontSize: 17.5,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.3,
                                            color: activeColor,
                                            shadows: _canSubmit
                                                ? VfdDisplay.createButtonGlow(buttonColor, 17.5)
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
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
