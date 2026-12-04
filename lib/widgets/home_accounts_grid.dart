import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/app_haptics.dart';
import '../services/currency_catalog.dart';
import '../services/icon_catalog.dart';
import 'app_icon.dart';

/// Display view model for an account card rendered inside [HomeAccountsGrid].
class HomeAccountDisplayItem {
  final String name;
  final double balance;
  final String currency;
  final String? icon;
  final String? color;
  final bool isCredit;
  final bool isCash;
  final bool isPaymentSystem;
  final double? remainingDebt;

  const HomeAccountDisplayItem({
    required this.name,
    required this.balance,
    required this.currency,
    this.icon,
    this.color,
    this.isCredit = false,
    this.isCash = false,
    this.isPaymentSystem = false,
    this.remainingDebt,
  });
}

/// Interactive 3-column home account grid with expand/collapse and gap-aware drag-and-drop reordering.
class HomeAccountsGrid extends StatefulWidget {
  final List<HomeAccountDisplayItem> accountBalances;
  final double totalMainCurrency;
  final String mainCurrencySymbol;
  final bool isExpanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<HomeAccountDisplayItem> onTapAccount;
  final void Function(String accountName, int targetInsertIndex) onReorderAccount;

  const HomeAccountsGrid({
    super.key,
    required this.accountBalances,
    required this.totalMainCurrency,
    required this.mainCurrencySymbol,
    required this.isExpanded,
    required this.onToggleExpanded,
    required this.onTapAccount,
    required this.onReorderAccount,
  });

  @override
  State<HomeAccountsGrid> createState() => _HomeAccountsGridState();
}

class _HomeAccountsGridState extends State<HomeAccountsGrid> {
  _AccountReorderSlot? _hoveredAccountReorderSlot;
  _HomeAccountDragData? _activeAccountDragData;

  @override
  Widget build(BuildContext context) {
    final accountBalances = widget.accountBalances;

    return Padding(
      key: const ValueKey('accounts_summary_section'),
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final hasMoreThanThree = accountBalances.length > 3;
                final displayedAccounts = (hasMoreThanThree && !widget.isExpanded)
                    ? accountBalances.sublist(0, 3)
                    : accountBalances;

                final cardWidth = (constraints.maxWidth - 16) / 3;
                const cardHeight = 52.0;
                final aspectRatio = (cardWidth / cardHeight).clamp(1.2, 6.0);

                return Stack(
                  children: [
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: displayedAccounts.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: aspectRatio,
                      ),
                      itemBuilder: (context, index) {
                        final acc = displayedAccounts[index];
                        return _buildAccountCard(acc, index, cardWidth, cardHeight);
                      },
                    ),
                    if (_activeAccountDragData != null)
                      Positioned.fill(
                        child: _buildAccountReorderDropOverlay(
                          displayedAccounts: displayedAccounts,
                          cardWidth: cardWidth,
                          cardHeight: cardHeight,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '${widget.totalMainCurrency.toStringAsFixed(2)} ${widget.mainCurrencySymbol}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.3,
                ),
              ),
              if (accountBalances.length > 3)
                InkWell(
                  key: const ValueKey('toggle_accounts_expansion_button'),
                  onTap: widget.onToggleExpanded,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Icon(
                      widget.isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      color: const Color(0xFF38BDF8),
                      size: 26,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(
    HomeAccountDisplayItem acc,
    int index,
    double cardWidth,
    double cardHeight,
  ) {
    final isCredit = acc.isCredit;
    final accColor = isCredit
        ? const Color(0xFFF59E0B)
        : (acc.isPaymentSystem
            ? const Color(0xFFA78BFA)
            : (acc.isCash ? const Color(0xFF10B981) : const Color(0xFF38BDF8)));
    final accIconId = acc.icon != null && acc.icon!.isNotEmpty
        ? acc.icon!
        : IconCatalog.suggestIconForName(acc.name);
    final curr = CurrencyCatalog.getSymbol(acc.currency);

    double shiftX = 0.0;
    bool isReorderNeighbor = false;
    if (_hoveredAccountReorderSlot != null) {
      if (_hoveredAccountReorderSlot!.leftCardIndex == index) {
        shiftX = -5.0;
        isReorderNeighbor = true;
      } else if (_hoveredAccountReorderSlot!.rightCardIndex == index) {
        shiftX = 5.0;
        isReorderNeighbor = true;
      }
    }

    final tintedBgColor = Color.alphaBlend(
      accColor.withValues(alpha: 0.12),
      const Color(0xFF1E293B),
    );

    Widget buildCardBox({
      required bool isDragging,
      bool isHighlighted = false,
    }) {
      return Container(
        decoration: BoxDecoration(
          color: (isDragging || isHighlighted) ? tintedBgColor : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: (isDragging || isHighlighted)
                ? accColor.withValues(alpha: 0.75)
                : accColor.withValues(alpha: 0.35),
            width: (isDragging || isHighlighted) ? 1.5 : 1.0,
          ),
          boxShadow: (isDragging || isHighlighted)
              ? [
                  BoxShadow(
                    color: accColor.withValues(alpha: isDragging ? 0.38 : 0.22),
                    blurRadius: isDragging ? 14 : 8,
                    spreadRadius: isDragging ? 1 : 0,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Opacity(
                  opacity: 0.85,
                  child: AppIcon(
                    iconId: accIconId,
                    size: 24,
                    color: accColor,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        acc.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          isCredit
                              ? '${(acc.remainingDebt ?? acc.balance).toStringAsFixed(2)} $curr'
                              : '${acc.balance.toStringAsFixed(2)} $curr',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: accColor,
                            height: 1.15,
                            shadows: [
                              Shadow(color: accColor.withValues(alpha: 0.6), blurRadius: 4.0),
                              Shadow(color: accColor.withValues(alpha: 0.25), blurRadius: 8.0),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final cardContent = Material(
      color: isReorderNeighbor ? tintedBgColor : const Color(0xFF1E293B),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => widget.onTapAccount(acc),
        borderRadius: BorderRadius.circular(10),
        hoverColor: accColor.withValues(alpha: 0.08),
        splashColor: accColor.withValues(alpha: 0.16),
        highlightColor: accColor.withValues(alpha: 0.08),
        child: buildCardBox(isDragging: false, isHighlighted: isReorderNeighbor),
      ),
    );

    final dragData = _HomeAccountDragData(
      fromIndex: index,
      accountName: acc.name,
    );

    return Container(
      key: ValueKey('account_card_target_${acc.name}'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(shiftX, 0, 0),
        child: LongPressDraggable<_HomeAccountDragData>(
          key: ValueKey('account_card_drag_${acc.name}'),
          data: dragData,
          delay: const Duration(milliseconds: 180),
          onDragStarted: () {
            AppHaptics.buttonClick();
            setState(() {
              _activeAccountDragData = dragData;
            });
          },
          onDragEnd: (_) {
            setState(() {
              _activeAccountDragData = null;
              _hoveredAccountReorderSlot = null;
            });
          },
          onDraggableCanceled: (_, _) {
            setState(() {
              _activeAccountDragData = null;
              _hoveredAccountReorderSlot = null;
            });
          },
          feedback: Material(
            color: Colors.transparent,
            elevation: 8,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: buildCardBox(isDragging: true),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: 0.25,
            child: cardContent,
          ),
          child: cardContent,
        ),
      ),
    );
  }

  Widget _buildAccountReorderDropOverlay({
    required List<HomeAccountDisplayItem> displayedAccounts,
    required double cardWidth,
    required double cardHeight,
  }) {
    final rowCount = (displayedAccounts.length / 3).ceil();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int r = 0; r < rowCount; r++) ...[
          if (r > 0) const SizedBox(height: 8.0),
          SizedBox(
            height: cardHeight,
            child: Builder(
              builder: (context) {
                final startIndex = r * 3;
                final endIndex = math.min((r + 1) * 3, displayedAccounts.length);
                final count = endIndex - startIndex;

                return Row(
                  children: [
                    _buildReorderDropZone(
                      width: cardWidth * 0.5,
                      height: cardHeight,
                      slot: _AccountReorderSlot(
                        leftCardIndex: null,
                        rightCardIndex: startIndex,
                        insertIndex: startIndex,
                      ),
                    ),
                    if (count >= 2)
                      _buildReorderDropZone(
                        width: cardWidth + 8.0,
                        height: cardHeight,
                        slot: _AccountReorderSlot(
                          leftCardIndex: startIndex,
                          rightCardIndex: startIndex + 1,
                          insertIndex: startIndex + 1,
                        ),
                      ),
                    if (count >= 3) ...[
                      _buildReorderDropZone(
                        width: cardWidth + 7.5,
                        height: cardHeight,
                        slot: _AccountReorderSlot(
                          leftCardIndex: startIndex + 1,
                          rightCardIndex: startIndex + 2,
                          insertIndex: startIndex + 2,
                        ),
                      ),
                      _buildReorderDropZone(
                        width: cardWidth * 0.5 + 0.5,
                        height: cardHeight,
                        slot: _AccountReorderSlot(
                          leftCardIndex: startIndex + 2,
                          rightCardIndex: null,
                          insertIndex: startIndex + 3,
                        ),
                      ),
                    ] else if (count == 2)
                      Expanded(
                        child: _buildReorderDropZone(
                          width: double.infinity,
                          height: cardHeight,
                          slot: _AccountReorderSlot(
                            leftCardIndex: startIndex + 1,
                            rightCardIndex: null,
                            insertIndex: startIndex + 2,
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: _buildReorderDropZone(
                          width: double.infinity,
                          height: cardHeight,
                          slot: _AccountReorderSlot(
                            leftCardIndex: startIndex,
                            rightCardIndex: null,
                            insertIndex: startIndex + 1,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReorderDropZone({
    required double width,
    required double height,
    required _AccountReorderSlot slot,
  }) {
    bool isSlotValid(_AccountReorderSlot slot, _HomeAccountDragData data) {
      return slot.insertIndex != data.fromIndex && slot.insertIndex != data.fromIndex + 1;
    }

    final content = DragTarget<_HomeAccountDragData>(
      onWillAcceptWithDetails: (details) {
        final valid = isSlotValid(slot, details.data);
        if (valid && _hoveredAccountReorderSlot != slot) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _activeAccountDragData != null) {
              setState(() => _hoveredAccountReorderSlot = slot);
            }
          });
        }
        return valid;
      },
      onMove: (details) {
        if (isSlotValid(slot, details.data) && _hoveredAccountReorderSlot != slot) {
          setState(() => _hoveredAccountReorderSlot = slot);
        }
      },
      onLeave: (_) {
        if (_hoveredAccountReorderSlot == slot) {
          setState(() => _hoveredAccountReorderSlot = null);
        }
      },
      onAcceptWithDetails: (details) {
        setState(() {
          _activeAccountDragData = null;
          _hoveredAccountReorderSlot = null;
        });
        widget.onReorderAccount(details.data.accountName, slot.insertIndex);
      },
      builder: (_, _, _) => const ColoredBox(
        color: Colors.transparent,
        child: SizedBox.expand(),
      ),
    );

    if (width == double.infinity) {
      return SizedBox(height: height, child: content);
    }
    return SizedBox(width: width, height: height, child: content);
  }
}

class _HomeAccountDragData {
  final int fromIndex;
  final String accountName;

  const _HomeAccountDragData({
    required this.fromIndex,
    required this.accountName,
  });
}

class _AccountReorderSlot {
  final int? leftCardIndex;
  final int? rightCardIndex;
  final int insertIndex;

  const _AccountReorderSlot({
    this.leftCardIndex,
    this.rightCardIndex,
    required this.insertIndex,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _AccountReorderSlot &&
          runtimeType == other.runtimeType &&
          leftCardIndex == other.leftCardIndex &&
          rightCardIndex == other.rightCardIndex &&
          insertIndex == other.insertIndex;

  @override
  int get hashCode => Object.hash(leftCardIndex, rightCardIndex, insertIndex);
}
