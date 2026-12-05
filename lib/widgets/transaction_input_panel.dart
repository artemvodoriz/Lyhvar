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
import 'quick_comment_bar.dart';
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
  final VoidCallback? onAddNote;
  final VoidCallback onClearNote;
  final ValueChanged<String>? onNoteChanged;
  final ValueChanged<String> onKeyPress;
  final VoidCallback onDelete;
  final VoidCallback onClear;
  final bool isCreditAccount;
  final String paymentSourceAccount;
  final VoidCallback? onPickPaymentSourceAccount;
  final VoidCallback onSubmit;
  final bool showSubmitButton;
  final bool showBusinessFeatures;
  final bool isBusiness;
  final int businessPercent;
  final bool isTaxDeduction;
  final ValueChanged<bool>? onToggleBusiness;
  final ValueChanged<int>? onChangeBusinessPercent;
  final ValueChanged<bool>? onToggleTaxDeduction;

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
    this.onAddNote,
    required this.onClearNote,
    this.onNoteChanged,
    required this.onKeyPress,
    required this.onDelete,
    required this.onClear,
    required this.onSubmit,
    this.isCreditAccount = false,
    this.paymentSourceAccount = '',
    this.onPickPaymentSourceAccount,
    this.showSubmitButton = true,
    this.showBusinessFeatures = true,
    this.isBusiness = false,
    this.businessPercent = 100,
    this.isTaxDeduction = false,
    this.onToggleBusiness,
    this.onChangeBusinessPercent,
    this.onToggleTaxDeduction,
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

  CategoryModel? _findCategory(String name) {
    try {
      return categories.firstWhere(
        (c) => c.name == name && c.isIncome == !isExpense && !c.isTransfer,
        orElse: () => categories.firstWhere((c) => c.name == name),
      );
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
                      color: const Color(0xFF10B981).withValues(alpha: 0.35),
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
        title: Center(
          child: Text(
            'business_share_title'.tr(),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          decoration: AppDialog.inputDecoration(
            hintText: 'business_share_hint'.tr(),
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
    final catIconId = (subModel?.icon != null && subModel!.icon!.isNotEmpty)
        ? subModel.icon!
        : (catModel != null && catModel.icon != null && catModel.icon!.isNotEmpty
            ? catModel.icon!
            : (isExpense ? 'arrow-down' : 'arrow-up'));

    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final bool isKeyboardOpen = keyboardHeight > 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 12.0 + keyboardHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top: Optional Business Features & Payment Source (Comment moved to unified bottom position)
                    if (showBusinessFeatures || (isCreditAccount && onPickPaymentSourceAccount != null))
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
                            // If credit account is selected, show payment source selector
                            if (isCreditAccount && onPickPaymentSourceAccount != null) ...[
                              InkWell(
                                onTap: onPickPaymentSourceAccount,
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
                                            Icons.output_rounded,
                                            size: 18,
                                            color: Color(0xFF38BDF8),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'payment_source_account'.tr(),
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                color: Colors.white54,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            Text(
                                              paymentSourceAccount.isNotEmpty
                                                  ? paymentSourceAccount
                                                  : 'select_account'.tr(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: paymentSourceAccount.isNotEmpty
                                                    ? FontWeight.w600
                                                    : FontWeight.bold,
                                                color: paymentSourceAccount.isNotEmpty
                                                    ? Colors.white
                                                    : const Color(0xFFFBBF24),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (paymentSourceAccount.isNotEmpty) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: _getAccountColor(paymentSourceAccount).withValues(alpha: 0.18),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            accounts.firstWhere(
                                              (a) => a.name == paymentSourceAccount,
                                              orElse: () => AccountModel(name: paymentSourceAccount, currency: 'EUR'),
                                            ).currency,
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
                            ],

                            // Row 3: Business & Tax Deductions
                            if (showBusinessFeatures) ...[
                              if (isCreditAccount && onPickPaymentSourceAccount != null)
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
                                              'for_business'.tr(),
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

                            // Row 4: Tax Deduction Switch (Independent of business)
                            const Divider(color: Color(0xFF334155), height: 6, thickness: 1),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.transparent, width: 1.5),
                              ),
                              child: InkWell(
                                onTap: onToggleTaxDeduction != null
                                    ? () {
                                        AppHaptics.buttonClick();
                                        onToggleTaxDeduction!(!isTaxDeduction);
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
                                            Icons.medical_services_outlined,
                                            size: 20,
                                            color: isTaxDeduction ? const Color(0xFFA78BFA) : Colors.white38,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          'tax_deduction'.tr(),
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: isTaxDeduction ? FontWeight.w600 : FontWeight.w500,
                                            color: isTaxDeduction ? Colors.white : Colors.white60,
                                          ),
                                        ),
                                      ),
                                      CustomBusinessSwitch(
                                        value: isTaxDeduction,
                                        activeColor: const Color(0xFFA78BFA),
                                        onChanged: onToggleTaxDeduction,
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

                    // Subtle expanding comment button / capsule bar
                    QuickCommentBar(
                      note: note,
                      maxWidth: constraints.maxWidth - 32.0,
                      onNoteChanged: onNoteChanged,
                      onAddNote: onAddNote,
                      onClearNote: onClearNote,
                    ),

                    if (!isKeyboardOpen) ...[
                      const SizedBox(height: 14),

                      // Two Action Indicator Buttons (height 70px): Account, Category
                      Row(
                      children: [
                        // Account Button (Indicator & Picker)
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
                                      ? _getAccountColor(selectedAccount).withValues(alpha: 0.5)
                                      : (t > 0.05
                                          ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withValues(alpha: 0.85), t)!
                                          : const Color(0xFF334155));
                                  final bgColor = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withValues(alpha: 0.18), t)!
                                      : (selectedAccount.isNotEmpty
                                          ? _getAccountColor(selectedAccount).withValues(alpha: 0.08)
                                          : Colors.transparent);
                                  final textColor = selectedAccount.isNotEmpty
                                      ? Colors.white
                                      : (t > 0
                                          ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                          : const Color(0xFFFBBF24));
                                  final iconColor = selectedAccount.isNotEmpty
                                      ? _getAccountColor(selectedAccount)
                                      : (t > 0
                                          ? Color.lerp(Colors.white54, const Color(0xFFF87171), t)!
                                          : Colors.white54);

                                  return Container(
                                    height: 70,
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: borderColor,
                                        width: selectedAccount.isNotEmpty || t > 0.05 ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: Center(
                                            child: AppIcon(
                                              iconId: selectedAccount.isNotEmpty
                                                  ? _getAccountIconId(selectedAccount)
                                                  : null,
                                              fallback: Icons.account_balance_wallet_outlined,
                                              size: 22,
                                              color: iconColor,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          selectedAccount.isNotEmpty
                                              ? selectedAccount
                                              : 'select_account'.tr(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            height: 1.2,
                                            fontWeight: selectedAccount.isNotEmpty
                                                ? FontWeight.w600
                                                : FontWeight.bold,
                                            color: textColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Category Button (Indicator & Picker)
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
                                          ? catColor.withValues(alpha: 0.5)
                                          : (t > 0.05
                                              ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withValues(alpha: 0.85), t)!
                                              : const Color(0xFF334155)));
                                  final bgColor = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withValues(alpha: 0.18), t)!
                                      : (!isCreditAccount && selectedCategory.isNotEmpty
                                          ? catColor.withValues(alpha: 0.08)
                                          : Colors.transparent);
                                  final textColor = isCreditAccount
                                      ? Colors.white38
                                      : (selectedCategory.isNotEmpty
                                          ? Colors.white
                                          : (t > 0
                                              ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                              : const Color(0xFFFBBF24)));
                                  final iconColor = selectedCategory.isNotEmpty
                                      ? catColor
                                      : (t > 0
                                          ? Color.lerp(Colors.white54, const Color(0xFFF87171), t)!
                                          : Colors.white54);

                                  return Container(
                                    height: 70,
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: borderColor,
                                        width: selectedCategory.isNotEmpty || t > 0.05 ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: Center(
                                            child: isCreditAccount
                                                ? const Icon(Icons.lock_outline, size: 22, color: Colors.white38)
                                                : AppIcon(
                                                    iconId: selectedCategory.isNotEmpty ? catIconId : null,
                                                    fallback: Icons.category_outlined,
                                                    size: 22,
                                                    color: iconColor,
                                                  ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          isCreditAccount
                                              ? 'credit_badge'.tr()
                                              : (selectedCategory.isNotEmpty
                                                  ? selectedCategory
                                                  : 'select_category'.tr()),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            height: 1.2,
                                            fontWeight: selectedCategory.isNotEmpty
                                                ? FontWeight.w600
                                                : FontWeight.bold,
                                            color: textColor,
                                          ),
                                        ),
                                        if (!isCreditAccount && selectedSubcategory.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            selectedSubcategory,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              height: 1.1,
                                              fontWeight: FontWeight.w500,
                                              color: catColor.withValues(alpha: 0.9),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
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
                                      color: buttonColor.withValues(alpha: 0.22),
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
                                      maxAlpha: _canSubmit
                                          ? ButtonDotGrid.defaultActiveAlpha
                                          : ButtonDotGrid.defaultInactiveAlpha,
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
