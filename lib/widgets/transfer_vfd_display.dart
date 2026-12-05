import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/localization_service.dart';
import 'vfd_display.dart';

/// A specialized dual-row VFD display for transfers between accounts.
///
/// Features:
/// - Two stacked fixed-slot digital rows in DSEG14 font.
/// - Top row: prefixed with '-' adjacent to the amount (funds leaving source account).
/// - Bottom row: prefixed with '+' adjacent to the amount (funds entering destination account).
/// - The active row displays with 100% normal brightness and phosphor glow;
///   the inactive row is dimmed to half brightness (~42% opacity).
/// - Dynamic subline at the bottom: "From Account → To Account".
///   When no account is selected, "Оберіть рахунок" is rendered in matching display blue at 50% opacity.
/// - Visual validation blinking on the destination row when required.
class TransferVfdDisplay extends StatelessWidget {
  final String fromAmountString;
  final String toAmountString;
  final int activeRow; // 0 for from, 1 for to
  final String fromAccount;
  final String toAccount;
  final Color color;
  final double fontSize;
  final bool isBlinkingTo;
  final double blinkProgress;
  final VfdInputBlinkTarget activeRowBlinkTarget;
  final Animation<double>? inputBlinkAnimation;

  const TransferVfdDisplay({
    super.key,
    required this.fromAmountString,
    required this.toAmountString,
    required this.activeRow,
    required this.fromAccount,
    required this.toAccount,
    this.color = const Color(0xFF3B82F6),
    this.fontSize = 72.0,
    this.isBlinkingTo = false,
    this.blinkProgress = 0.0,
    this.activeRowBlinkTarget = VfdInputBlinkTarget.none,
    this.inputBlinkAnimation,
  });

  Widget _buildDigitCell({
    required String? char,
    required TextStyle backgroundStyle,
    required TextStyle foregroundStyle,
    required bool enableFlicker,
    bool isInputBlinking = false,
  }) {
    Widget? activeChild;
    if (char != null && char != ' ') {
      activeChild = VfdTubeFlicker(
        enabled: enableFlicker,
        child: Text(char, style: foregroundStyle),
      );
      if (isInputBlinking) {
        activeChild = VfdInputBlinkCell(
          active: true,
          child: activeChild,
        );
      }
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        Text('~', style: backgroundStyle),
        if (activeChild != null) activeChild,
      ],
    );
  }

  Widget _buildDotCell({
    required bool active,
    required TextStyle backgroundStyle,
    required TextStyle foregroundStyle,
    required bool enableFlicker,
  }) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text('.', style: backgroundStyle),
        if (active)
          VfdTubeFlicker(
            enabled: enableFlicker,
            child: Text('.', style: foregroundStyle),
          ),
      ],
    );
  }

  Widget _buildRow({
    required String sign,
    required String amountString,
    required bool isActive,
    required Color baseColor,
    required bool isBlinking,
    required double blinkT,
    VfdInputBlinkTarget inputBlinkTarget = VfdInputBlinkTarget.none,
  }) {
    final effectiveColor = isBlinking
        ? Color.lerp(baseColor, const Color(0xFFEF4444), blinkT)!
        : baseColor;

    final targetOpacity = isBlinking
        ? math.max(0.45, blinkT)
        : (isActive ? 1.0 : 0.42);

    final baseStyle = TextStyle(
      fontFamily: 'DSEG14',
      fontSize: fontSize,
      fontWeight: FontWeight.normal,
      letterSpacing: 2.0,
      height: 1.0,
    );

    final backgroundStyle = baseStyle.copyWith(
      color: effectiveColor.withValues(alpha: 0.08),
      shadows: [
        Shadow(
          color: effectiveColor.withValues(alpha: 0.04),
          blurRadius: 1.2,
        ),
      ],
    );

    final foregroundStyle = baseStyle.copyWith(
      color: effectiveColor,
      shadows: (isActive || isBlinking)
          ? VfdDisplay.createPhosphorGlow(effectiveColor, fontSize)
          : null,
    );

    final parsed = VfdDisplay.parseFixedSlots(amountString);
    int firstDigitIndex = 6;
    for (int i = 0; i < parsed.intSlots.length; i++) {
      if (parsed.intSlots[i] != null && parsed.intSlots[i] != ' ') {
        firstDigitIndex = i;
        break;
      }
    }
    if (parsed.overflow.isNotEmpty) {
      firstDigitIndex = 0;
    }

    final rowSlots = List<String?>.filled(7, null);
    final overflowSlots = <String>[];

    // Populate actual digits from amount
    for (int i = firstDigitIndex; i < 7; i++) {
      rowSlots[i] = parsed.intSlots[i];
    }
    for (final ov in parsed.overflow) {
      overflowSlots.add(ov);
    }

    // Place '-' or '+' directly adjacent to the first digit (no unlit gap slot)
    final signIndex = firstDigitIndex - 1;
    if (signIndex >= 0) {
      rowSlots[signIndex] = sign;
    } else {
      overflowSlots.insert(0, sign);
    }

    final isUnitsBlinking = inputBlinkTarget == VfdInputBlinkTarget.units;
    final isCentsBlinking = inputBlinkTarget == VfdInputBlinkTarget.cents;
    final displayDec0 = (isCentsBlinking && (parsed.decSlot0 == null || parsed.decSlot0 == ' '))
        ? '0'
        : parsed.decSlot0;
    final displayDec1 = (isCentsBlinking && (parsed.decSlot1 == null || parsed.decSlot1 == ' '))
        ? '0'
        : parsed.decSlot1;

    final children = <Widget>[];
    final signCount = signIndex < 0 ? 1 : 0;

    // Overflow cells (if amount >= 10,000,000 or overflow exists)
    for (int i = 0; i < overflowSlots.length; i++) {
      final isEuroDigit = parsed.overflow.isNotEmpty && i >= signCount;
      children.add(_buildDigitCell(
        char: overflowSlots[i],
        backgroundStyle: backgroundStyle,
        foregroundStyle: foregroundStyle,
        enableFlicker: isActive,
        isInputBlinking: isUnitsBlinking && isEuroDigit,
      ));
    }

    // Slot 0 (Millions)
    children.add(_buildDigitCell(
      char: rowSlots[0],
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isUnitsBlinking && 0 >= firstDigitIndex,
    ));
    children.add(Text(' ', style: baseStyle));

    // Slots 1, 2, 3 (Thousands)
    children.add(_buildDigitCell(
      char: rowSlots[1],
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isUnitsBlinking && 1 >= firstDigitIndex,
    ));
    children.add(_buildDigitCell(
      char: rowSlots[2],
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isUnitsBlinking && 2 >= firstDigitIndex,
    ));
    children.add(_buildDigitCell(
      char: rowSlots[3],
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isUnitsBlinking && 3 >= firstDigitIndex,
    ));
    children.add(Text(' ', style: baseStyle));

    // Slots 4, 5, 6 (Hundreds, Tens, Units)
    children.add(_buildDigitCell(
      char: rowSlots[4],
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isUnitsBlinking && 4 >= firstDigitIndex,
    ));
    children.add(_buildDigitCell(
      char: rowSlots[5],
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isUnitsBlinking && 5 >= firstDigitIndex,
    ));
    children.add(_buildDigitCell(
      char: rowSlots[6],
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isUnitsBlinking && 6 >= firstDigitIndex,
    ));

    // Decimal separator dot
    children.add(_buildDotCell(
      active: parsed.isDotActive,
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
    ));

    // Space after dot matching standard VfdDisplay and VfdInnerFramePainter
    children.add(Text(' ', style: baseStyle));

    // Decimals
    children.add(_buildDigitCell(
      char: displayDec0,
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isCentsBlinking,
    ));
    children.add(_buildDigitCell(
      char: displayDec1,
      backgroundStyle: backgroundStyle,
      foregroundStyle: foregroundStyle,
      enableFlicker: isActive,
      isInputBlinking: isCentsBlinking,
    ));

    return AnimatedOpacity(
      opacity: targetOpacity,
      duration: const Duration(milliseconds: 200),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: children,
        ),
      ),
    );
  }

  Widget _buildSubline() {
    final bool isFromEmpty = fromAccount.isEmpty;
    final bool isToEmpty = toAccount.isEmpty;

    final fromName = !isFromEmpty ? fromAccount : 'select_account'.tr();
    final toName = toAccount == '-'
        ? 'without_account'.tr()
        : (!isToEmpty ? toAccount : 'select_account'.tr());

    final fromColor = !isFromEmpty
        ? const Color(0xFF93C5FD)
        : color.withValues(alpha: 0.50);

    final toColor = toAccount == '-'
        ? Colors.amberAccent
        : (!isToEmpty ? const Color(0xFF93C5FD) : color.withValues(alpha: 0.50));

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            fromName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fromColor,
              fontWeight: FontWeight.w600,
              fontSize: 15,
              shadows: !isFromEmpty
                  ? VfdDisplay.createSublineGlow(fromColor)
                  : null,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10.0),
          child: Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: Color(0xFF60A5FA),
          ),
        ),
        Flexible(
          child: Text(
            toName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: toColor,
              fontWeight: FontWeight.w600,
              fontSize: 15,
              shadows: (!isToEmpty && toAccount != '-')
                  ? VfdDisplay.createSublineGlow(toColor)
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return VfdFlickerHost(
      enabled: true,
      child: VfdInputBlinkHost(
        enabled: activeRowBlinkTarget != VfdInputBlinkTarget.none,
        externalAnimation: inputBlinkAnimation,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Row 1: Source (Leaving funds '-')
            _buildRow(
              sign: '-',
              amountString: fromAmountString,
              isActive: activeRow == 0,
              baseColor: color,
              isBlinking: false,
              blinkT: 0.0,
              inputBlinkTarget: activeRow == 0 ? activeRowBlinkTarget : VfdInputBlinkTarget.none,
            ),

            const SizedBox(height: 14),

            // Row 2: Destination (Entering funds '+')
            _buildRow(
              sign: '+',
              amountString: toAmountString,
              isActive: activeRow == 1,
              baseColor: color,
              isBlinking: isBlinkingTo,
              blinkT: blinkProgress,
              inputBlinkTarget: activeRow == 1 ? activeRowBlinkTarget : VfdInputBlinkTarget.none,
            ),

            const SizedBox(height: 14),

            // Subline: "From Account → To Account"
            SizedBox(
              height: 28,
              child: Center(
                child: _buildSubline(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
