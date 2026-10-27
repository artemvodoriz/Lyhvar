import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';
import 'numpad_widget.dart';
import 'vfd_display.dart';
import 'button_dot_grid.dart';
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

  @override
  Widget build(BuildContext context) {
    final catModel = _findCategory(selectedCategory);
    final subModel = _findSubcategory(catModel, selectedSubcategory);

    final catColor = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    final catIconId = catModel != null && catModel.icon != null && catModel.icon!.isNotEmpty
        ? catModel.icon!
        : (isExpense ? 'arrow-down' : 'arrow-up');

    final subColor = catColor;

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
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                                padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                                child: Row(
                                  children: [
                                    AnimatedBuilder(
                                      animation: blinkAnimation,
                                      builder: (context, _) {
                                        final t = highlightAccount ? blinkAnimation.value : 0.0;
                                        final fallbackColor = t > 0
                                            ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                            : const Color(0xFFFBBF24);
                                        return AppIcon(
                                          iconId: selectedAccount.isNotEmpty
                                              ? _getAccountIconId(selectedAccount)
                                              : null,
                                          fallback: Icons.account_balance_wallet_outlined,
                                          size: 24,
                                          color: selectedAccount.isNotEmpty
                                              ? _getAccountColor(selectedAccount)
                                              : fallbackColor,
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
                                              fontSize: 16.5,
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
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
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
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                            const Divider(color: Color(0xFF334155), height: 12),
                            InkWell(
                              onTap: onPickPaymentSourceAccount,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.account_balance_wallet_outlined,
                                      size: 24,
                                      color: Color(0xFF38BDF8),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'source_account'.tr(),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.white54,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            paymentSourceAccount.isNotEmpty
                                                ? paymentSourceAccount
                                                : 'select_account'.tr(),
                                            style: TextStyle(
                                              fontSize: 15,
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
                                    if (paymentSourceAccount.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF38BDF8).withOpacity(0.18),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          _getAccountCurrency(paymentSourceAccount),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF38BDF8),
                                          ),
                                        ),
                                      )
                                    else
                                      const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                  ],
                                ),
                              ),
                            ),
                          ],

                          const Divider(color: Color(0xFF334155), height: 12),

                          // Row 2: Selected Category (gentle red blink when missing)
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
                              onTap: isCreditAccount ? null : onPickCategory,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                                child: Row(
                                  children: [
                                    AnimatedBuilder(
                                      animation: blinkAnimation,
                                      builder: (context, _) {
                                        final t = highlightCategory ? blinkAnimation.value : 0.0;
                                        final fallbackColor = t > 0
                                            ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                            : const Color(0xFFFBBF24);
                                        return AppIcon(
                                          iconId: selectedCategory.isNotEmpty ? catIconId : null,
                                          fallback: Icons.category_outlined,
                                          size: 24,
                                          color: selectedCategory.isNotEmpty ? catColor : fallbackColor,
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
                                                    fontSize: 16.5,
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
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                                                      fontSize: 12.5,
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
                                    if (isCreditAccount)
                                      const Icon(Icons.lock_outline, size: 18, color: Colors.white38)
                                    else
                                      const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Row 3: Comment (Only if comment is added!)
                          if (note.trim().isNotEmpty) ...[
                            const Divider(color: Color(0xFF334155), height: 12),
                            InkWell(
                              onTap: onAddNote,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    const Icon(Icons.chat_bubble_outline, size: 20, color: Color(0xFF818CF8)),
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
