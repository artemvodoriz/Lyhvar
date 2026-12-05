import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../models/app_shell_mode.dart';
import '../services/app_haptics.dart';
import '../services/localization_service.dart';
import 'button_dot_grid.dart';
import 'transfer_icon.dart';
import 'vfd_display.dart';

enum _BarTarget {
  home,
  expense,
  income,
  transfer,
  accounts,
  categories,
  businessHub,
  businessAllowance,
  businessAsset,
}

class PersistentAnimatedBottomBar extends StatefulWidget {
  final AppShellMode shellMode;
  final bool txIsExpense;
  final bool canSubmitTx;
  final bool isEditingTx;
  final VoidCallback onAddExpense;
  final VoidCallback? onSaveExpense;
  final VoidCallback onAddIncome;
  final VoidCallback? onSaveIncome;
  final VoidCallback onAddTransfer;
  final bool canProceedTransfer;
  final VoidCallback? onTransferStep1Next;
  final bool canSaveTransfer;
  final bool isEditingTransfer;
  final VoidCallback? onSaveTransfer;
  final VoidCallback? onAddAccount;
  final VoidCallback? onAddCategory;
  final bool categoriesIsIncome;
  final int categoriesTabIndex;
  final int accountsTabIndex;
  final VoidCallback? onAddTaxAllowance;
  final bool canSaveTaxAllowance;
  final VoidCallback? onSaveTaxAllowance;
  final VoidCallback? onAddBusinessAsset;
  final bool canSaveBusinessAsset;
  final VoidCallback? onSaveBusinessAsset;

  const PersistentAnimatedBottomBar({
    Key? key,
    required this.shellMode,
    required this.txIsExpense,
    required this.canSubmitTx,
    required this.isEditingTx,
    required this.onAddExpense,
    required this.onSaveExpense,
    required this.onAddIncome,
    required this.onSaveIncome,
    required this.onAddTransfer,
    required this.canProceedTransfer,
    required this.onTransferStep1Next,
    required this.canSaveTransfer,
    required this.isEditingTransfer,
    required this.onSaveTransfer,
    this.onAddAccount,
    this.onAddCategory,
    this.categoriesIsIncome = false,
    this.categoriesTabIndex = 0,
    this.accountsTabIndex = 0,
    this.onAddTaxAllowance,
    this.canSaveTaxAllowance = false,
    this.onSaveTaxAllowance,
    this.onAddBusinessAsset,
    this.canSaveBusinessAsset = false,
    this.onSaveBusinessAsset,
  }) : super(key: key);

  @override
  State<PersistentAnimatedBottomBar> createState() => PersistentAnimatedBottomBarState();
}

class PersistentAnimatedBottomBarState extends State<PersistentAnimatedBottomBar>
    with TickerProviderStateMixin {
  static const buttonDarkBg = Color(0xFF090D16);
  late final AnimationController _controller;
  _BarTarget _currentTarget = _BarTarget.home;
  _BarTarget _animatingTarget = _BarTarget.home;
  bool _isHomeBizMorph = false;

  static _BarTarget _resolveTarget(AppShellMode mode, bool txIsExpense) {
    switch (mode) {
      case AppShellMode.home:
      case AppShellMode.fullTransactions:
        return _BarTarget.home;
      case AppShellMode.businessHub:
        return _BarTarget.businessHub;
      case AppShellMode.addTaxAllowance:
        return _BarTarget.businessAllowance;
      case AppShellMode.addBusinessAsset:
        return _BarTarget.businessAsset;
      case AppShellMode.addExpense:
        return _BarTarget.expense;
      case AppShellMode.addIncome:
        return _BarTarget.income;
      case AppShellMode.editTransaction:
        return txIsExpense ? _BarTarget.expense : _BarTarget.income;
      case AppShellMode.transferStep1:
      case AppShellMode.transferStep2:
        return _BarTarget.transfer;
      case AppShellMode.accounts:
        return _BarTarget.accounts;
      case AppShellMode.categories:
        return _BarTarget.categories;
      case AppShellMode.charts:
      case AppShellMode.export:
        return _BarTarget.home;
    }
  }

  @override
  void initState() {
    super.initState();
    _currentTarget = _resolveTarget(widget.shellMode, widget.txIsExpense);
    _animatingTarget = _currentTarget;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    if (_currentTarget != _BarTarget.home && _currentTarget != _BarTarget.businessHub) {
      _controller.value = 1.0;
    }
    _controller.addListener(() {
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant PersistentAnimatedBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newTarget = _resolveTarget(widget.shellMode, widget.txIsExpense);
    if (newTarget != _currentTarget) {
      final oldTarget = _currentTarget;
      _currentTarget = newTarget;

      final isFromIdle = oldTarget == _BarTarget.home || oldTarget == _BarTarget.businessHub;
      final isToIdle = newTarget == _BarTarget.home || newTarget == _BarTarget.businessHub;

      if (isFromIdle && isToIdle) {
        _isHomeBizMorph = true;
        _animatingTarget = newTarget;
        if (newTarget == _BarTarget.businessHub) {
          _controller.forward(from: 0.0).then((_) {
            if (mounted && _currentTarget == _BarTarget.businessHub) {
              setState(() => _isHomeBizMorph = false);
            }
          });
        } else {
          _controller.reverse(from: 1.0).then((_) {
            if (mounted && _currentTarget == _BarTarget.home) {
              setState(() => _isHomeBizMorph = false);
            }
          });
        }
      } else if (isFromIdle && !isToIdle) {
        _isHomeBizMorph = false;
        _animatingTarget = newTarget;
        _controller.forward(from: 0.0);
      } else if (!isFromIdle && isToIdle) {
        _isHomeBizMorph = false;
        _animatingTarget = oldTarget;
        _controller.reverse().then((_) {
          if (mounted && (newTarget == _BarTarget.home || newTarget == _BarTarget.businessHub)) {
            setState(() {
              _animatingTarget = newTarget;
            });
          }
        });
      } else {
        _isHomeBizMorph = false;
        _animatingTarget = newTarget;
        _controller.value = 1.0;
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildButtonContent({
    required bool isActive,
    required double textProgress,
    required IconData icon,
    required String label,
    required Color iconColor,
    required Color textColor,
    bool hasGlow = true,
    IconData? trailingIcon,
    bool crossfadeStep1 = false,
    bool animateContentChanges = false,
    Widget Function(double size, Color color, List<Shadow>? shadows)? customIconBuilder,
  }) {
    final iconShadows = hasGlow
        ? VfdDisplay.createButtonGlow(iconColor, 22.0)
        : null;

    final textShadows = hasGlow
        ? VfdDisplay.createButtonGlow(textColor, 17.5)
        : null;

    Widget renderIcon(double size) {
      if (customIconBuilder != null) {
        return customIconBuilder(size, iconColor, iconShadows);
      }
      return Icon(icon, size: size, color: iconColor, shadows: iconShadows);
    }

    if (!isActive || textProgress <= 0.0) {
      return renderIcon(isActive ? 22 : 28);
    }

    if (crossfadeStep1) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: (1.0 - textProgress).clamp(0.0, 1.0),
            child: renderIcon(22),
          ),
          Opacity(
            opacity: textProgress.clamp(0.0, 1.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.0,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                      color: textColor,
                      shadows: textShadows,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, size: 20, color: textColor, shadows: iconShadows),
                ],
              ],
            ),
          ),
        ],
      );
    }

    final content = Row(
      key: ValueKey('$icon-$label'),
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        renderIcon(22),
        SizedBox(width: 8.0 * textProgress),
        ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: textProgress,
            child: Opacity(
              opacity: textProgress,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.3,
                  color: textColor,
                  shadows: textShadows,
                ),
              ),
            ),
          ),
        ),
        if (trailingIcon != null) ...[
          SizedBox(width: 8.0 * textProgress),
          Opacity(
            opacity: textProgress,
            child: Icon(trailingIcon, size: 20, color: textColor, shadows: iconShadows),
          ),
        ],
      ],
    );

    if (animateContentChanges && textProgress >= 0.95) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(opacity: animation, child: child);
        },
        child: content,
      );
    }

    return content;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        const gapSize = 8.0;
        final availableW = totalW - (gapSize * 2);

        final homeExpenseW = availableW * 0.5;
        final homeIncomeW = availableW * 0.25;
        final homeTransferW = availableW * 0.25;

        final t = _controller.value;

        // 1. Width progress: 0.0 -> 0.75
        double widthProgress;
        if (t <= 0.0) {
          widthProgress = 0.0;
        } else if (t >= 0.75) {
          widthProgress = 1.0;
        } else {
          widthProgress = Curves.easeInOutCubic.transform(t / 0.75);
        }

        // 2. Corner radius progress: 0.65 -> 1.0 (smoothly rounds into pill only near end of expansion)
        double radiusProgress;
        if (t <= 0.65) {
          radiusProgress = 0.0;
        } else if (t >= 1.0) {
          radiusProgress = 1.0;
        } else {
          radiusProgress = Curves.easeOutCubic.transform((t - 0.65) / 0.35);
        }

        // 3. Text label progress: 0.75 -> 1.0 (text reveals ONLY after button has expanded)
        double textProgress;
        if (t <= 0.75) {
          textProgress = 0.0;
        } else if (t >= 1.0) {
          textProgress = 1.0;
        } else {
          textProgress = Curves.easeOut.transform((t - 0.75) / 0.25);
        }

        // 4. Color transition progress: synchronized with motion (0.0 -> 0.75, easeInOutCubic)
        final double colorProgress = widthProgress;

        // 5. Inactive buttons opacity (fades out smoothly)
        final inactiveOpacity = (1.0 - (t / 0.5)).clamp(0.0, 1.0);
        const buttonDarkBg = Color(0xFF090D16);

        if (_isHomeBizMorph) {
          final halfW = (totalW - gapSize) / 2;

          final leftW = ui.lerpDouble(homeExpenseW, halfW, widthProgress)!;
          final centerW = ui.lerpDouble(homeIncomeW, 0.0, widthProgress)!;
          final rightW = ui.lerpDouble(homeTransferW, halfW, widthProgress)!;
          final centerGap = ui.lerpDouble(gapSize, 0.0, widthProgress)!;

          const leftDockedRadius = BorderRadius.only(
            topLeft: Radius.circular(28),
            bottomLeft: Radius.circular(28),
            topRight: Radius.circular(8),
            bottomRight: Radius.circular(8),
          );
          const rightDockedRadius = BorderRadius.only(
            topLeft: Radius.circular(8),
            bottomLeft: Radius.circular(8),
            topRight: Radius.circular(28),
            bottomRight: Radius.circular(28),
          );

          final leftColor = Color.lerp(const Color(0xFFEF4444), const Color(0xFF38BDF8), colorProgress)!;
          final rightColor = Color.lerp(const Color(0xFF3B82F6), const Color(0xFFF59E0B), colorProgress)!;
          const incomeColor = Color(0xFF10B981);

          final homeAlpha = (1.0 - (colorProgress / 0.45)).clamp(0.0, 1.0);
          final bizAlpha = ((colorProgress - 0.55) / 0.45).clamp(0.0, 1.0);
          final centerAlpha = (1.0 - (colorProgress / 0.5)).clamp(0.0, 1.0);

          return Row(
            children: [
              // Left button: Expense -> Allowance
              SizedBox(
                width: leftW,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: leftDockedRadius,
                    boxShadow: [
                      BoxShadow(
                        color: leftColor.withValues(alpha: 0.22),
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
                      backgroundColor: buttonDarkBg,
                      foregroundColor: leftColor,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: leftDockedRadius,
                        side: BorderSide(color: leftColor, width: 1.5),
                      ),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: () {},
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ButtonDotGrid(
                          color: leftColor,
                          maxAlpha: ButtonDotGrid.defaultActiveAlpha,
                        ),
                        if (homeAlpha > 0)
                          Opacity(
                            opacity: homeAlpha,
                            child: Center(
                              child: Icon(
                                Icons.south_east,
                                size: 22,
                                color: leftColor,
                                shadows: VfdDisplay.createButtonGlow(leftColor, 22.0),
                              ),
                            ),
                          ),
                        if (bizAlpha > 0)
                          Opacity(
                            opacity: bizAlpha,
                            child: Center(
                              child: Icon(
                                Icons.home_work_outlined,
                                size: 26,
                                color: leftColor,
                                shadows: VfdDisplay.createButtonGlow(leftColor, 26.0),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: gapSize),

              // Center button: Income fades & collapses
              if (centerW > 0.5)
                SizedBox(
                  width: centerW,
                  height: 56,
                  child: Opacity(
                    opacity: centerAlpha,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: buttonDarkBg,
                        foregroundColor: incomeColor,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(color: incomeColor, width: 1.5),
                        ),
                        elevation: 0,
                        shadowColor: Colors.transparent,
                      ),
                      onPressed: () {},
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ButtonDotGrid(
                            color: incomeColor,
                            maxAlpha: ButtonDotGrid.defaultActiveAlpha,
                          ),
                          Center(
                            child: Icon(
                              Icons.north_east,
                              size: 22,
                              color: incomeColor,
                              shadows: VfdDisplay.createButtonGlow(incomeColor, 22.0),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (centerGap > 0) SizedBox(width: centerGap),

              // Right button: Transfer -> Asset
              SizedBox(
                width: rightW,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: rightDockedRadius,
                    boxShadow: [
                      BoxShadow(
                        color: rightColor.withValues(alpha: 0.22),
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
                      backgroundColor: buttonDarkBg,
                      foregroundColor: rightColor,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: rightDockedRadius,
                        side: BorderSide(color: rightColor, width: 1.5),
                      ),
                      elevation: 0,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: () {},
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ButtonDotGrid(
                          color: rightColor,
                          maxAlpha: ButtonDotGrid.defaultActiveAlpha,
                        ),
                        if (homeAlpha > 0)
                          Opacity(
                            opacity: homeAlpha,
                            child: Center(
                              child: Icon(
                                Icons.swap_horiz,
                                size: 22,
                                color: rightColor,
                                shadows: VfdDisplay.createButtonGlow(rightColor, 22.0),
                              ),
                            ),
                          ),
                        if (bizAlpha > 0)
                          Opacity(
                            opacity: bizAlpha,
                            child: Center(
                              child: Icon(
                                Icons.precision_manufacturing_outlined,
                                size: 26,
                                color: rightColor,
                                shadows: VfdDisplay.createButtonGlow(rightColor, 26.0),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final isBiz = _currentTarget == _BarTarget.businessHub ||
            _currentTarget == _BarTarget.businessAllowance ||
            _currentTarget == _BarTarget.businessAsset ||
            _animatingTarget == _BarTarget.businessHub ||
            _animatingTarget == _BarTarget.businessAllowance ||
            _animatingTarget == _BarTarget.businessAsset;

        if (isBiz) {
          final isBizHub = _currentTarget == _BarTarget.businessHub && _animatingTarget == _BarTarget.businessHub;
          final isAllowanceActive = _animatingTarget == _BarTarget.businessAllowance;
          final isAssetActive = _animatingTarget == _BarTarget.businessAsset;

          final double halfW = (totalW - gapSize) / 2;
          final double allowanceW;
          final double assetW;
          final double bizGap;

          if (isAllowanceActive) {
            allowanceW = ui.lerpDouble(halfW, totalW, widthProgress)!;
            assetW = ui.lerpDouble(halfW, 0.0, widthProgress)!;
            bizGap = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
          } else if (isAssetActive) {
            allowanceW = ui.lerpDouble(halfW, 0.0, widthProgress)!;
            assetW = ui.lerpDouble(halfW, totalW, widthProgress)!;
            bizGap = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
          } else {
            allowanceW = halfW;
            assetW = halfW;
            bizGap = gapSize;
          }

          const allowanceDockedRadius = BorderRadius.only(
            topLeft: Radius.circular(28),
            bottomLeft: Radius.circular(28),
            topRight: Radius.circular(8),
            bottomRight: Radius.circular(8),
          );
          const assetDockedRadius = BorderRadius.only(
            topLeft: Radius.circular(8),
            bottomLeft: Radius.circular(8),
            topRight: Radius.circular(28),
            bottomRight: Radius.circular(28),
          );
          final fullPillRadius = BorderRadius.circular(28);

          final allowanceRadius = isAllowanceActive
              ? BorderRadius.lerp(allowanceDockedRadius, fullPillRadius, radiusProgress)!
              : allowanceDockedRadius;
          final assetRadius = isAssetActive
              ? BorderRadius.lerp(assetDockedRadius, fullPillRadius, radiusProgress)!
              : assetDockedRadius;

          const allowanceColor = Color(0xFF38BDF8);
          const assetColor = Color(0xFFF59E0B);
          const disabledColor = Color(0xFF334155);

          final canSaveAllowance = widget.canSaveTaxAllowance;
          final canSaveAsset = widget.canSaveBusinessAsset;

          final allowanceTargetBorder = canSaveAllowance ? allowanceColor : disabledColor;
          final allowanceTargetFg = canSaveAllowance ? allowanceColor : const Color(0xFF64748B);
          final allowanceBorder = isAllowanceActive
              ? Color.lerp(allowanceColor, allowanceTargetBorder, colorProgress)!
              : allowanceColor;
          final allowanceFg = isAllowanceActive
              ? Color.lerp(allowanceColor, allowanceTargetFg, colorProgress)!
              : allowanceColor;
          final allowanceHasGlow = isAllowanceActive ? canSaveAllowance : true;
          final allowanceGlowAlpha = isAllowanceActive
              ? ui.lerpDouble(0.22, canSaveAllowance ? 0.22 : 0.0, colorProgress)!
              : 0.22;

          final assetTargetBorder = canSaveAsset ? assetColor : disabledColor;
          final assetTargetFg = canSaveAsset ? assetColor : const Color(0xFF64748B);
          final assetBorder = isAssetActive
              ? Color.lerp(assetColor, assetTargetBorder, colorProgress)!
              : assetColor;
          final assetFg = isAssetActive
              ? Color.lerp(assetColor, assetTargetFg, colorProgress)!
              : assetColor;
          final assetHasGlow = isAssetActive ? canSaveAsset : true;
          final assetGlowAlpha = isAssetActive
              ? ui.lerpDouble(0.22, canSaveAsset ? 0.22 : 0.0, colorProgress)!
              : 0.22;

          return Row(
            key: const ValueKey('business_bottom_bar_row'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. HOME-OFFICE / ALLOWANCE BUTTON
              SizedBox(
                width: allowanceW,
                child: allowanceW < 1.0
                    ? const SizedBox.shrink()
                    : Opacity(
                        opacity: isAllowanceActive ? 1.0 : (isBizHub ? 1.0 : inactiveOpacity),
                        child: IgnorePointer(
                          ignoring: !isBizHub && !isAllowanceActive,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: allowanceRadius,
                              boxShadow: [
                                if (allowanceGlowAlpha > 0.001) ...[
                                  BoxShadow(
                                    color: allowanceBorder.withValues(alpha: allowanceGlowAlpha),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: allowanceFg,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: allowanceFg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: allowanceRadius,
                                  side: BorderSide(
                                    color: allowanceBorder,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: (isBizHub
                                      ? widget.onAddTaxAllowance
                                      : (isAllowanceActive && canSaveAllowance
                                          ? widget.onSaveTaxAllowance
                                          : null)) != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      if (isBizHub) {
                                        widget.onAddTaxAllowance?.call();
                                      } else if (isAllowanceActive && canSaveAllowance) {
                                        widget.onSaveTaxAllowance?.call();
                                      }
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: allowanceBorder,
                                    maxAlpha: allowanceHasGlow
                                        ? ButtonDotGrid.defaultActiveAlpha
                                        : ButtonDotGrid.defaultInactiveAlpha,
                                  ),
                                  if (isBizHub)
                                    Center(
                                      child: Icon(
                                        Icons.home_work_outlined,
                                        size: 26,
                                        color: allowanceFg,
                                        shadows: VfdDisplay.createButtonGlow(allowanceFg, 26.0),
                                      ),
                                    )
                                  else
                                    ClipRect(
                                      child: OverflowBox(
                                        minWidth: 0,
                                        maxWidth: totalW,
                                        minHeight: 56,
                                        maxHeight: 56,
                                        alignment: Alignment.center,
                                        child: _buildButtonContent(
                                          isActive: isAllowanceActive,
                                          textProgress: textProgress,
                                          icon: Icons.check,
                                          label: 'save'.tr(),
                                          iconColor: allowanceFg,
                                          textColor: allowanceFg,
                                          hasGlow: allowanceHasGlow,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),

              // GAP
              SizedBox(width: bizGap),

              // 2. ASSETS / AFA BUTTON
              SizedBox(
                width: assetW,
                child: assetW < 1.0
                    ? const SizedBox.shrink()
                    : Opacity(
                        opacity: isAssetActive ? 1.0 : (isBizHub ? 1.0 : inactiveOpacity),
                        child: IgnorePointer(
                          ignoring: !isBizHub && !isAssetActive,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: assetRadius,
                              boxShadow: [
                                if (assetGlowAlpha > 0.001) ...[
                                  BoxShadow(
                                    color: assetBorder.withValues(alpha: assetGlowAlpha),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: assetFg,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: assetFg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: assetRadius,
                                  side: BorderSide(
                                    color: assetBorder,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: (isBizHub
                                      ? widget.onAddBusinessAsset
                                      : (isAssetActive && canSaveAsset
                                          ? widget.onSaveBusinessAsset
                                          : null)) != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      if (isBizHub) {
                                        widget.onAddBusinessAsset?.call();
                                      } else if (isAssetActive && canSaveAsset) {
                                        widget.onSaveBusinessAsset?.call();
                                      }
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: assetBorder,
                                    maxAlpha: assetHasGlow
                                        ? ButtonDotGrid.defaultActiveAlpha
                                        : ButtonDotGrid.defaultInactiveAlpha,
                                  ),
                                  if (isBizHub)
                                    Center(
                                      child: Icon(
                                        Icons.precision_manufacturing_outlined,
                                        size: 26,
                                        color: assetFg,
                                        shadows: VfdDisplay.createButtonGlow(assetFg, 26.0),
                                      ),
                                    )
                                  else
                                    ClipRect(
                                      child: OverflowBox(
                                        minWidth: 0,
                                        maxWidth: totalW,
                                        minHeight: 56,
                                        maxHeight: 56,
                                        alignment: Alignment.center,
                                        child: _buildButtonContent(
                                          isActive: isAssetActive,
                                          textProgress: textProgress,
                                          icon: Icons.check,
                                          label: 'save'.tr(),
                                          iconColor: assetFg,
                                          textColor: assetFg,
                                          hasGlow: assetHasGlow,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          );
        }

        // Compute current widths and gaps based on _animatingTarget
        double expenseW;
        double incomeW;
        double transferW;
        double gap1;
        double gap2;

        switch (_animatingTarget) {
          case _BarTarget.home:
            expenseW = homeExpenseW;
            incomeW = homeIncomeW;
            transferW = homeTransferW;
            gap1 = gapSize;
            gap2 = gapSize;
            break;
          case _BarTarget.expense:
          case _BarTarget.accounts:
          case _BarTarget.categories:
            expenseW = ui.lerpDouble(homeExpenseW, totalW, widthProgress)!;
            incomeW = ui.lerpDouble(homeIncomeW, 0.0, widthProgress)!;
            transferW = ui.lerpDouble(homeTransferW, 0.0, widthProgress)!;
            gap1 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            gap2 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            break;
          case _BarTarget.income:
            expenseW = ui.lerpDouble(homeExpenseW, 0.0, widthProgress)!;
            incomeW = ui.lerpDouble(homeIncomeW, totalW, widthProgress)!;
            transferW = ui.lerpDouble(homeTransferW, 0.0, widthProgress)!;
            gap1 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            gap2 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            break;
          case _BarTarget.transfer:
            expenseW = ui.lerpDouble(homeExpenseW, 0.0, widthProgress)!;
            incomeW = ui.lerpDouble(homeIncomeW, 0.0, widthProgress)!;
            transferW = ui.lerpDouble(homeTransferW, totalW, widthProgress)!;
            gap1 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            gap2 = ui.lerpDouble(gapSize, 0.0, widthProgress)!;
            break;
          case _BarTarget.businessHub:
          case _BarTarget.businessAllowance:
          case _BarTarget.businessAsset:
            expenseW = 0.0;
            incomeW = 0.0;
            transferW = 0.0;
            gap1 = 0.0;
            gap2 = 0.0;
            break;
        }

        // Border radii: morphs from docked composite bar shape to full-pill (28)
        const expenseDockedRadius = BorderRadius.only(
          topLeft: Radius.circular(28),
          bottomLeft: Radius.circular(28),
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        );
        final incomeDockedRadius = BorderRadius.circular(8);
        const transferDockedRadius = BorderRadius.only(
          topLeft: Radius.circular(8),
          bottomLeft: Radius.circular(8),
          topRight: Radius.circular(28),
          bottomRight: Radius.circular(28),
        );
        final fullPillRadius = BorderRadius.circular(28);

        final isHome = _currentTarget == _BarTarget.home && _animatingTarget == _BarTarget.home;
        final isExpenseActive = _animatingTarget == _BarTarget.expense;
        final isIncomeActive = _animatingTarget == _BarTarget.income;
        final isTransferActive = _animatingTarget == _BarTarget.transfer;
        final isAccountsActive = _animatingTarget == _BarTarget.accounts;
        final isCategoriesActive = _animatingTarget == _BarTarget.categories;
        final isLeftActive = isExpenseActive || isAccountsActive || isCategoriesActive;

        final expenseRadius = isLeftActive
            ? BorderRadius.lerp(expenseDockedRadius, fullPillRadius, radiusProgress)!
            : expenseDockedRadius;

        final incomeRadius = _animatingTarget == _BarTarget.income
            ? BorderRadius.lerp(incomeDockedRadius, fullPillRadius, radiusProgress)!
            : incomeDockedRadius;

        final transferRadius = _animatingTarget == _BarTarget.transfer
            ? BorderRadius.lerp(transferDockedRadius, fullPillRadius, radiusProgress)!
            : transferDockedRadius;

        const expenseBaseColor = Color(0xFFEF4444);
        const incomeBaseColor = Color(0xFF10B981);
        const transferBaseColor = Color(0xFF2563EB);
        const disabledColor = Color(0xFF334155);

        // Dynamic contour border colors & glow for each button:
        // Inactive buttons always retain their full base contour color.
        // Active button smoothly interpolates its contour color during expansion if disabled.
        final Color expenseTargetBorder;
        final Color expenseTargetFg;

        if (isAccountsActive) {
          final accountsColor = widget.accountsTabIndex == 1
              ? const Color(0xFF10B981)
              : (widget.accountsTabIndex == 2
                  ? const Color(0xFFA78BFA)
                  : (widget.accountsTabIndex == 3
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF38BDF8)));
          expenseTargetBorder = accountsColor;
          expenseTargetFg = accountsColor;
        } else if (isCategoriesActive) {
          final categoriesColor = widget.categoriesTabIndex == 2
              ? const Color(0xFF3B82F6)
              : (widget.categoriesTabIndex == 1 || widget.categoriesIsIncome
                  ? const Color(0xFF10B981)
                  : const Color(0xFFEF4444));
          expenseTargetBorder = categoriesColor;
          expenseTargetFg = categoriesColor;
        } else if (isExpenseActive) {
          expenseTargetBorder = widget.canSubmitTx ? expenseBaseColor : disabledColor;
          expenseTargetFg = widget.canSubmitTx ? expenseBaseColor : const Color(0xFF64748B);
        } else {
          expenseTargetBorder = expenseBaseColor;
          expenseTargetFg = expenseBaseColor;
        }

        final expenseBorderColor = isLeftActive
            ? Color.lerp(expenseBaseColor, expenseTargetBorder, colorProgress)!
            : expenseBaseColor;
        final expenseFgColor = isLeftActive
            ? Color.lerp(expenseBaseColor, expenseTargetFg, colorProgress)!
            : expenseBaseColor;
        final expenseHasGlow = isLeftActive
            ? (widget.canSubmitTx || isAccountsActive || isCategoriesActive)
            : true;
        final expenseGlowAlpha = isLeftActive
            ? ui.lerpDouble(0.22, expenseHasGlow ? 0.22 : 0.0, colorProgress)!
            : 0.22;

        final incomeTargetBorder = widget.canSubmitTx ? incomeBaseColor : disabledColor;
        final incomeTargetFg = widget.canSubmitTx ? incomeBaseColor : const Color(0xFF64748B);
        final incomeBorderColor = isIncomeActive
            ? Color.lerp(incomeBaseColor, incomeTargetBorder, colorProgress)!
            : incomeBaseColor;
        final incomeFgColor = isIncomeActive
            ? Color.lerp(incomeBaseColor, incomeTargetFg, colorProgress)!
            : incomeBaseColor;
        final incomeHasGlow = isIncomeActive ? widget.canSubmitTx : true;
        final incomeGlowAlpha = isIncomeActive
            ? ui.lerpDouble(0.22, incomeHasGlow ? 0.22 : 0.0, colorProgress)!
            : 0.22;

        final canProceedTransfer = widget.canSaveTransfer;
        final transferLabel = widget.isEditingTransfer ? 'save_changes'.tr() : 'record_transfer'.tr();

        final transferTargetBorder = canProceedTransfer ? transferBaseColor : disabledColor;
        final transferTargetFg = canProceedTransfer ? transferBaseColor : const Color(0xFF64748B);
        final transferBorderColor = isTransferActive
            ? Color.lerp(transferBaseColor, transferTargetBorder, colorProgress)!
            : transferBaseColor;
        final transferFgColor = isTransferActive
            ? Color.lerp(transferBaseColor, transferTargetFg, colorProgress)!
            : transferBaseColor;
        final transferHasGlow = isTransferActive ? canProceedTransfer : true;
        final transferGlowAlpha = isTransferActive
            ? ui.lerpDouble(0.22, transferHasGlow ? 0.22 : 0.0, colorProgress)!
            : 0.22;

        final IconData leftIcon;
        final String leftLabel;

        if (isAccountsActive) {
          leftIcon = Icons.add_circle_outline;
          leftLabel = 'add_account'.tr();
        } else if (isCategoriesActive) {
          final activeTab = widget.categoriesTabIndex != 0
              ? widget.categoriesTabIndex
              : (widget.categoriesIsIncome ? 1 : 0);
          if (activeTab == 2) {
            leftIcon = Icons.swap_horiz;
            leftLabel = 'create_transfer_category'.tr();
          } else if (activeTab == 1) {
            leftIcon = Icons.north_east;
            leftLabel = 'create_income_category'.tr();
          } else {
            leftIcon = Icons.south_east;
            leftLabel = 'create_expense_category'.tr();
          }
        } else {
          leftIcon = Icons.south_east;
          leftLabel = widget.isEditingTx ? 'save_changes'.tr() : 'record_expense'.tr();
        }

        final VoidCallback? leftOnPressed;
        if (isHome) {
          leftOnPressed = widget.onAddExpense;
        } else if (isAccountsActive) {
          leftOnPressed = widget.onAddAccount;
        } else if (isCategoriesActive) {
          leftOnPressed = widget.onAddCategory;
        } else if (isExpenseActive) {
          leftOnPressed = widget.onSaveExpense;
        } else {
          leftOnPressed = null;
        }

        return Row(
          key: const ValueKey('persistent_bottom_bar_row'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. EXPENSE / LEFT BUTTON
            SizedBox(
              width: expenseW,
              child: expenseW < 1.0
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: isLeftActive ? 1.0 : inactiveOpacity,
                      child: IgnorePointer(
                        ignoring: !isHome && !isLeftActive,
                        child: Tooltip(
                          message: isHome ? 'add_expense_tooltip'.tr() : '',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: expenseRadius,
                              boxShadow: [
                                if (expenseGlowAlpha > 0.001) ...[
                                  BoxShadow(
                                    color: expenseBorderColor.withValues(alpha: expenseGlowAlpha),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: expenseFgColor,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: expenseFgColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: expenseRadius,
                                  side: BorderSide(
                                    color: expenseBorderColor,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: leftOnPressed != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      leftOnPressed?.call();
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: expenseBorderColor,
                                    maxAlpha: expenseHasGlow
                                        ? ButtonDotGrid.defaultActiveAlpha
                                        : ButtonDotGrid.defaultInactiveAlpha,
                                  ),
                                  ClipRect(
                                    child: OverflowBox(
                                      minWidth: 0,
                                      maxWidth: totalW,
                                      minHeight: 56,
                                      maxHeight: 56,
                                      alignment: Alignment.center,
                                      child: _buildButtonContent(
                                        isActive: isLeftActive,
                                        textProgress: textProgress,
                                        icon: leftIcon,
                                        label: leftLabel,
                                        iconColor: expenseFgColor,
                                        textColor: expenseFgColor,
                                        hasGlow: expenseHasGlow,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),

            // GAP 1
            SizedBox(width: gap1),

            // 2. INCOME BUTTON
            SizedBox(
              width: incomeW,
              child: incomeW < 1.0
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: isIncomeActive ? 1.0 : inactiveOpacity,
                      child: IgnorePointer(
                        ignoring: !isHome && !isIncomeActive,
                        child: Tooltip(
                          message: isHome ? 'add_income_tooltip'.tr() : '',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: incomeRadius,
                              boxShadow: [
                                if (incomeGlowAlpha > 0.001) ...[
                                  BoxShadow(
                                    color: incomeBorderColor.withValues(alpha: incomeGlowAlpha),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: incomeFgColor,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: incomeFgColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: incomeRadius,
                                  side: BorderSide(
                                    color: incomeBorderColor,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: (isHome ? widget.onAddIncome : (isIncomeActive ? widget.onSaveIncome : null)) != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      if (isHome) {
                                        widget.onAddIncome();
                                      } else if (isIncomeActive) {
                                        widget.onSaveIncome?.call();
                                      }
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: incomeBorderColor,
                                    maxAlpha: incomeHasGlow
                                        ? ButtonDotGrid.defaultActiveAlpha
                                        : ButtonDotGrid.defaultInactiveAlpha,
                                  ),
                                  ClipRect(
                                    child: OverflowBox(
                                      minWidth: 0,
                                      maxWidth: totalW,
                                      minHeight: 56,
                                      maxHeight: 56,
                                      alignment: Alignment.center,
                                      child: _buildButtonContent(
                                        isActive: isIncomeActive,
                                        textProgress: textProgress,
                                        icon: Icons.north_east,
                                        label: widget.isEditingTx ? 'save_changes'.tr() : 'record_income'.tr(),
                                        iconColor: incomeFgColor,
                                        textColor: incomeFgColor,
                                        hasGlow: incomeHasGlow,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),

            // GAP 2
            SizedBox(width: gap2),

            // 3. TRANSFER BUTTON
            SizedBox(
              width: transferW,
              child: transferW < 1.0
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: isTransferActive ? 1.0 : inactiveOpacity,
                      child: IgnorePointer(
                        ignoring: !isHome && !isTransferActive,
                        child: Tooltip(
                          message: isHome ? 'add_transfer_tooltip'.tr() : '',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: transferRadius,
                              boxShadow: [
                                if (transferGlowAlpha > 0.001) ...[
                                  BoxShadow(
                                    color: transferBorderColor.withValues(alpha: transferGlowAlpha),
                                    blurRadius: 18,
                                    spreadRadius: 0.8,
                                  ),
                                ],
                                const BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: buttonDarkBg,
                                foregroundColor: transferFgColor,
                                disabledBackgroundColor: buttonDarkBg,
                                disabledForegroundColor: transferFgColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: transferRadius,
                                  side: BorderSide(
                                    color: transferBorderColor,
                                    width: 1.5,
                                  ),
                                ),
                                elevation: 0,
                                shadowColor: Colors.transparent,
                              ),
                              onPressed: (isHome
                                      ? widget.onAddTransfer
                                      : (isTransferActive
                                          ? widget.onSaveTransfer
                                          : null)) != null
                                  ? () {
                                      AppHaptics.buttonClick();
                                      if (isHome) {
                                        widget.onAddTransfer();
                                      } else if (isTransferActive) {
                                        widget.onSaveTransfer?.call();
                                      }
                                    }
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ButtonDotGrid(
                                    color: transferBorderColor,
                                    maxAlpha: transferHasGlow
                                        ? ButtonDotGrid.defaultActiveAlpha
                                        : ButtonDotGrid.defaultInactiveAlpha,
                                  ),
                                  ClipRect(
                                    child: OverflowBox(
                                      minWidth: 0,
                                      maxWidth: totalW,
                                      minHeight: 56,
                                      maxHeight: 56,
                                      alignment: Alignment.center,
                                      child: _buildButtonContent(
                                        isActive: isTransferActive,
                                        textProgress: textProgress,
                                        icon: Icons.swap_horiz,
                                        label: transferLabel,
                                        iconColor: transferFgColor,
                                        textColor: transferFgColor,
                                        hasGlow: transferHasGlow,
                                        trailingIcon: null,
                                        crossfadeStep1: false,
                                        customIconBuilder: (size, color, shadows) => TransferIcon(
                                          size: size,
                                          color: color,
                                          shadows: shadows,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

