import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../services/icon_catalog.dart';
import '../services/color_catalog.dart';
import '../services/localization_service.dart';
import 'app_icon.dart';
import 'numpad_widget.dart';
import 'vfd_display.dart';
import 'button_dot_grid.dart';
import 'quick_comment_bar.dart';
import '../services/app_haptics.dart';

/// Unified input panel for transferring funds within the persistent shell or standalone.
/// Features a single-screen layout with 3 indicator buttons (From Account, Transfer Type, To Account)
/// positioned directly above the numpad at height 70px, exactly matching sister screens.
class TransferInputPanel extends StatelessWidget {
  final bool isEditing;
  final String fromAccount;
  final String toAccount;
  final String fromAmountString;
  final String toAmountString;
  final String selectedType;
  final String? typeIcon;
  final List<CategoryModel>? categories;
  final String note;
  final List<AccountModel> accounts;
  final bool highlightFromAccount;
  final bool highlightToAccount;
  final Animation<double> blinkAnimation;
  final VoidCallback? onPickFromAccount;
  final VoidCallback? onPickToAccount;
  final VoidCallback? onPickType;
  final VoidCallback? onPickAccount;
  final VoidCallback? onAddNote;
  final VoidCallback? onClearNote;
  final ValueChanged<String>? onNoteChanged;
  final ValueChanged<String> onKeyPress;
  final VoidCallback onDelete;
  final VoidCallback onClear;
  final VoidCallback? onSubmit;
  final VoidCallback? onNext;
  final bool showActionButton;

  const TransferInputPanel({
    super.key,
    this.isEditing = false,
    required this.fromAccount,
    required this.toAccount,
    this.fromAmountString = '0.00',
    this.toAmountString = '0.00',
    this.selectedType = 'Трансфер коштів',
    this.typeIcon,
    this.categories,
    this.note = '',
    required this.accounts,
    this.highlightFromAccount = false,
    this.highlightToAccount = false,
    required this.blinkAnimation,
    this.onPickFromAccount,
    this.onPickToAccount,
    this.onPickType,
    this.onPickAccount,
    this.onAddNote,
    this.onClearNote,
    this.onNoteChanged,
    required this.onKeyPress,
    required this.onDelete,
    required this.onClear,
    this.onSubmit,
    this.onNext,
    this.showActionButton = true,
    // Optional legacy parameters for compatibility
    int? step,
    bool? highlightAccount,
    bool? highlightType,
  }) : _legacyStep = step,
       _legacyHighlightAccount = highlightAccount;

  final int? _legacyStep;
  final bool? _legacyHighlightAccount;

  VoidCallback? get _effectivePickFrom => onPickFromAccount ?? onPickAccount;
  VoidCallback? get _effectivePickTo => onPickToAccount ?? onPickAccount;
  VoidCallback? get _effectiveSubmit => onSubmit ?? onNext;
  bool get _effectiveHighlightFrom => highlightFromAccount || (_legacyStep == 1 && (_legacyHighlightAccount ?? false));
  bool get _effectiveHighlightTo => highlightToAccount || (_legacyStep == 2 && (_legacyHighlightAccount ?? false));

  /// Factory / convenience constructor supporting legacy call signatures from older tests.
  factory TransferInputPanel.legacy({
    Key? key,
    int step = 1,
    bool isEditing = false,
    required String fromAccount,
    required String toAccount,
    required String fromAmountString,
    required String toAmountString,
    required String selectedType,
    String? typeIcon,
    String note = '',
    required List<AccountModel> accounts,
    required bool highlightAccount,
    required bool highlightType,
    required Animation<double> blinkAnimation,
    required VoidCallback onPickAccount,
    VoidCallback? onPickType,
    VoidCallback? onAddNote,
    VoidCallback? onClearNote,
    ValueChanged<String>? onNoteChanged,
    required ValueChanged<String> onKeyPress,
    required VoidCallback onDelete,
    required VoidCallback onClear,
    VoidCallback? onNext,
    VoidCallback? onSubmit,
    bool showActionButton = true,
  }) {
    return TransferInputPanel(
      key: key,
      isEditing: isEditing,
      fromAccount: fromAccount,
      toAccount: toAccount,
      fromAmountString: fromAmountString,
      toAmountString: toAmountString,
      selectedType: selectedType,
      typeIcon: typeIcon,
      note: note,
      accounts: accounts,
      highlightFromAccount: step == 1 ? highlightAccount : false,
      highlightToAccount: step == 2 ? highlightAccount : false,
      blinkAnimation: blinkAnimation,
      onPickFromAccount: step == 1 ? onPickAccount : null,
      onPickToAccount: step == 2 ? onPickAccount : null,
      onPickType: onPickType,
      onAddNote: onAddNote,
      onClearNote: onClearNote,
      onNoteChanged: onNoteChanged,
      onKeyPress: onKeyPress,
      onDelete: onDelete,
      onClear: onClear,
      onSubmit: onSubmit,
      onNext: onNext,
      showActionButton: showActionButton,
    );
  }

  String? _getTypeIconId() {
    if (typeIcon != null && typeIcon!.isNotEmpty) return typeIcon;
    final catList = categories ?? CategoryModel.defaultTransferCategories;
    final cat = catList.where((c) => c.name == selectedType).firstOrNull;
    if (cat != null && cat.icon != null && cat.icon!.isNotEmpty) {
      return cat.icon;
    }
    return IconCatalog.suggestIconForName(selectedType);
  }

  Color _getTypeColor() {
    final catList = categories ?? CategoryModel.defaultTransferCategories;
    final cat = catList.where((c) => c.name == selectedType).firstOrNull;
    if (cat != null && cat.color != null && cat.color!.isNotEmpty) {
      try {
        return ColorCatalog.fromHex(cat.color!);
      } catch (_) {
        return const Color(0xFF38BDF8);
      }
    }
    return const Color(0xFF38BDF8);
  }

  /// Whether the transfer can be saved.
  bool get _canSaveTransfer {
    final fromParsed = double.tryParse(fromAmountString);
    if (fromParsed == null || fromParsed <= 0) return false;
    if (fromAccount.isEmpty || toAccount.isEmpty) return false;
    if (toAccount == '-') return true;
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

  @override
  Widget build(BuildContext context) {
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
                    // Spacer pushes the action indicator buttons and numpad to the bottom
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

                      // Three Action Indicator Buttons (height 70px): From Account, Transfer Type, To Account
                      Row(
                      children: [
                        // Button 1: Source Account (Left)
                        Expanded(
                          child: Material(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _effectivePickFrom,
                              child: AnimatedBuilder(
                                animation: blinkAnimation,
                                builder: (context, _) {
                                  final t = _effectiveHighlightFrom ? blinkAnimation.value : 0.0;
                                  final isChosen = fromAccount.isNotEmpty;

                                  final borderColor = isChosen
                                      ? _getAccountColor(fromAccount).withValues(alpha: 0.5)
                                      : (t > 0.05
                                          ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withValues(alpha: 0.85), t)!
                                          : const Color(0xFF334155));
                                  final bgColor = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withValues(alpha: 0.18), t)!
                                      : (isChosen
                                          ? _getAccountColor(fromAccount).withValues(alpha: 0.08)
                                          : Colors.transparent);
                                  final textColor = isChosen
                                      ? Colors.white
                                      : (t > 0
                                          ? Color.lerp(const Color(0xFF94A3B8), const Color(0xFFF87171), t)!
                                          : const Color(0xFF94A3B8));
                                  final iconColor = isChosen
                                      ? _getAccountColor(fromAccount)
                                      : (t > 0
                                          ? Color.lerp(const Color(0xFF94A3B8), const Color(0xFFF87171), t)!
                                          : const Color(0xFF94A3B8));

                                  return Container(
                                    height: 70,
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: borderColor,
                                        width: isChosen || t > 0.05 ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.arrow_back_rounded,
                                              size: 15,
                                              color: iconColor.withValues(alpha: 0.8),
                                            ),
                                            const SizedBox(width: 4),
                                            SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: Center(
                                                child: AppIcon(
                                                  iconId: isChosen
                                                      ? _getAccountIconId(fromAccount)
                                                      : null,
                                                  fallback: Icons.account_balance_wallet_outlined,
                                                  size: 22,
                                                  color: iconColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          isChosen
                                              ? fromAccount
                                              : 'select_account'.tr(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            height: 1.2,
                                            fontWeight: isChosen
                                                ? FontWeight.w600
                                                : FontWeight.normal,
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

                        // Button 2: Transfer Type (Middle - between From and To accounts)
                        Expanded(
                          child: Material(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: onPickType,
                              child: Container(
                                height: 70,
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _getTypeColor().withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _getTypeColor().withValues(alpha: 0.5),
                                    width: 1.5,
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
                                          iconId: _getTypeIconId(),
                                          fallback: Icons.swap_horiz_rounded,
                                          size: 22,
                                          color: _getTypeColor(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      (selectedType.isEmpty || selectedType == 'Трансфер коштів')
                                          ? 'transfer_type_funds'.tr()
                                          : selectedType,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        height: 1.2,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Button 3: Destination Account (Right)
                        Expanded(
                          child: Material(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _effectivePickTo,
                              child: AnimatedBuilder(
                                animation: blinkAnimation,
                                builder: (context, _) {
                                  final t = _effectiveHighlightTo ? blinkAnimation.value : 0.0;
                                  final isWithoutAcc = toAccount == '-';
                                  final isChosen = toAccount.isNotEmpty;

                                  final borderColor = isWithoutAcc
                                      ? Colors.amber.withValues(alpha: 0.5)
                                      : (isChosen
                                          ? _getAccountColor(toAccount).withValues(alpha: 0.5)
                                          : (t > 0.05
                                              ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withValues(alpha: 0.85), t)!
                                              : const Color(0xFF334155)));

                                  final bgColor = t > 0
                                      ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withValues(alpha: 0.18), t)!
                                      : (isWithoutAcc
                                          ? Colors.amber.withValues(alpha: 0.08)
                                          : (isChosen
                                              ? _getAccountColor(toAccount).withValues(alpha: 0.08)
                                              : Colors.transparent));

                                  final textColor = isWithoutAcc
                                      ? Colors.amberAccent
                                      : (isChosen
                                          ? Colors.white
                                          : (t > 0
                                              ? Color.lerp(const Color(0xFF94A3B8), const Color(0xFFF87171), t)!
                                              : const Color(0xFF94A3B8)));

                                  final iconColor = isWithoutAcc
                                      ? Colors.amberAccent
                                      : (isChosen
                                          ? _getAccountColor(toAccount)
                                          : (t > 0
                                              ? Color.lerp(const Color(0xFF94A3B8), const Color(0xFFF87171), t)!
                                              : const Color(0xFF94A3B8)));

                                  return Container(
                                    height: 70,
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: borderColor,
                                        width: isChosen || t > 0.05 ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 15,
                                              color: iconColor.withValues(alpha: 0.8),
                                            ),
                                            const SizedBox(width: 4),
                                            SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: Center(
                                                child: isWithoutAcc
                                                    ? const Icon(Icons.block, size: 22, color: Colors.amberAccent)
                                                    : AppIcon(
                                                        iconId: isChosen
                                                            ? _getAccountIconId(toAccount)
                                                            : null,
                                                        fallback: Icons.account_balance_wallet_outlined,
                                                        size: 22,
                                                        color: iconColor,
                                                      ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          isWithoutAcc
                                              ? 'without_account'.tr()
                                              : (isChosen
                                                  ? toAccount
                                                  : 'select_account'.tr()),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            height: 1.2,
                                            fontWeight: isChosen
                                                ? FontWeight.w600
                                                : FontWeight.normal,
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

                      // Submit Button (for standalone use)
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
                                onPressed: _canSaveTransfer
                                    ? () {
                                        AppHaptics.buttonClick();
                                        _effectiveSubmit?.call();
                                      }
                                    : null,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ButtonDotGrid(
                                      color: buttonColor,
                                      maxAlpha: _canSaveTransfer
                                          ? ButtonDotGrid.defaultActiveAlpha
                                          : ButtonDotGrid.defaultInactiveAlpha,
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            isEditing ? 'save_changes'.tr() : 'record_transfer'.tr(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.bold,
                                              color: activeColor,
                                              shadows: _canSaveTransfer
                                                  ? VfdDisplay.createButtonGlow(buttonColor, 16.5)
                                                  : null,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.check,
                                          size: 20,
                                          color: activeColor,
                                          shadows: _canSaveTransfer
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
