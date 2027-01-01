part of 'categories_screen.dart';

/// Two-column drag-and-drop subcategory grid helpers for [CategoriesScreenState].
extension _CategoriesSubcategoryGrid on CategoriesScreenState {
  Widget _buildDraggableSubcategoryChip({
    required CategoryModel cat,
    required SubcategoryModel subItem,
    required int subIndex,
    required Color catColor,
    required double cardWidth,
    required double cardHeight,
  }) {
    final subColor = catColor;
    final subIconId = subItem.icon;
    final canReorder = cat.subcategoryItems.length > 1;

    double shiftX = 0.0;
    bool isReorderNeighbor = false;
    if (_hoveredSubcategorySlot != null && _hoveredSubcategorySlot!.categoryName == cat.name) {
      if (_hoveredSubcategorySlot!.leftIndex == subIndex) {
        shiftX = -5.0;
        isReorderNeighbor = true;
      } else if (_hoveredSubcategorySlot!.rightIndex == subIndex) {
        shiftX = 5.0;
        isReorderNeighbor = true;
      }
    }

    final tintedBgColor = Color.alphaBlend(
      subColor.withValues(alpha: 0.14),
      const Color(0xFF171E2E),
    );
    final normalBgColor = Color.alphaBlend(
      subColor.withValues(alpha: 0.08),
      const Color(0xFF171E2E),
    );

    Widget buildCardBox({required bool isHighlighted, required bool isDragging}) {
      return Container(
        width: cardWidth,
        height: cardHeight,
        decoration: BoxDecoration(
          color: isDragging
              ? tintedBgColor
              : (isHighlighted ? tintedBgColor : Colors.transparent),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: (isHighlighted || isDragging)
                ? subColor.withValues(alpha: 0.85)
                : subColor.withValues(alpha: 0.38),
            width: (isHighlighted || isDragging) ? 1.5 : 1.0,
          ),
          boxShadow: (isHighlighted || isDragging)
              ? [
                  BoxShadow(
                    color: subColor.withValues(alpha: isDragging ? 0.38 : 0.22),
                    blurRadius: isDragging ? 14 : 8,
                    spreadRadius: isDragging ? 1 : 0,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.only(left: 10, right: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (subIconId != null && subIconId.isNotEmpty) ...[
                  AppIcon(iconId: subIconId, size: 17, color: subColor),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Text(
                    subItem.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.94),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: isDragging ? null : () => _confirmDeleteSubcategory(cat, subItem.name),
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
                if (canReorder) ...[
                  const SizedBox(width: 2),
                  Icon(
                    Icons.drag_indicator,
                    size: 18,
                    color: isHighlighted ? Colors.white : Colors.white38,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final cardContent = Material(
      color: isReorderNeighbor ? tintedBgColor : normalBgColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => _showEditSubcategoryDialog(cat, subItem),
        borderRadius: BorderRadius.circular(10),
        hoverColor: subColor.withValues(alpha: 0.08),
        splashColor: subColor.withValues(alpha: 0.16),
        highlightColor: subColor.withValues(alpha: 0.08),
        child: buildCardBox(isHighlighted: isReorderNeighbor, isDragging: false),
      ),
    );

    if (!canReorder) {
      return SizedBox(
        width: cardWidth,
        height: cardHeight,
        child: cardContent,
      );
    }

    final dragData = _SubcategoryDragData(
      categoryName: cat.name,
      fromIndex: subIndex,
      subcategory: subItem,
    );

    return Container(
      key: ValueKey('${cat.name}_sub_${subItem.name}_target'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(shiftX, 0, 0),
        child: LongPressDraggable<_SubcategoryDragData>(
          key: ValueKey('${cat.name}_sub_${subItem.name}_drag'),
          data: dragData,
          delay: const Duration(milliseconds: 150),
          onDragStarted: () {
            AppHaptics.buttonClick();
            _applyState(() {
              _activeSubcategoryDragData = dragData;
            });
          },
          onDragEnd: (_) {
            if (_activeSubcategoryDragData != null || _hoveredSubcategorySlot != null) {
              _applyState(() {
                _activeSubcategoryDragData = null;
                _hoveredSubcategorySlot = null;
              });
            }
          },
          onDraggableCanceled: (_, _) {
            if (_activeSubcategoryDragData != null || _hoveredSubcategorySlot != null) {
              _applyState(() {
                _activeSubcategoryDragData = null;
                _hoveredSubcategorySlot = null;
              });
            }
          },
          feedback: Material(
            color: Colors.transparent,
            elevation: 8,
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: buildCardBox(isHighlighted: false, isDragging: true),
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

  Widget _buildSubcategoryReorderDropOverlay({
    required CategoryModel cat,
    required double cardWidth,
    required double cardHeight,
  }) {
    final total = cat.subcategoryItems.length;
    final rowCount = (total / 2).ceil();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int r = 0; r < rowCount; r++) ...[
          Builder(
            builder: (context) {
              final startIndex = r * 2;
              final endIndex = math.min((r + 1) * 2, total);
              final count = endIndex - startIndex;
              final zoneHeight = cardHeight + (r < rowCount - 1 ? 8.0 : 0.0);

              return SizedBox(
                height: zoneHeight,
                child: Row(
                  children: [
                    // Left half of 1st card in row
                    _buildSubcategoryReorderDropZone(
                      cat: cat,
                      width: cardWidth * 0.5 + 1.0,
                      height: zoneHeight,
                      slot: _SubcategoryReorderSlot(
                        categoryName: cat.name,
                        leftIndex: null,
                        rightIndex: startIndex,
                        insertIndex: startIndex,
                      ),
                    ),
                    if (count >= 2) ...[
                      // Between 1st and 2nd card (covers right half of 1st, 8px gap, left half of 2nd)
                      _buildSubcategoryReorderDropZone(
                        cat: cat,
                        width: cardWidth + 8.0,
                        height: zoneHeight,
                        slot: _SubcategoryReorderSlot(
                          categoryName: cat.name,
                          leftIndex: startIndex,
                          rightIndex: startIndex + 1,
                          insertIndex: startIndex + 1,
                        ),
                      ),
                      // Right half of 2nd card
                      Expanded(
                        child: _buildSubcategoryReorderDropZone(
                          cat: cat,
                          width: double.infinity,
                          height: zoneHeight,
                          slot: _SubcategoryReorderSlot(
                            categoryName: cat.name,
                            leftIndex: startIndex + 1,
                            rightIndex: null,
                            insertIndex: startIndex + 2,
                          ),
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: _buildSubcategoryReorderDropZone(
                          cat: cat,
                          width: double.infinity,
                          height: zoneHeight,
                          slot: _SubcategoryReorderSlot(
                            categoryName: cat.name,
                            leftIndex: startIndex,
                            rightIndex: null,
                            insertIndex: startIndex + 1,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildSubcategoryReorderDropZone({
    required CategoryModel cat,
    required double width,
    required double height,
    required _SubcategoryReorderSlot slot,
  }) {
    bool isSlotValid(_SubcategoryReorderSlot s, _SubcategoryDragData data) {
      if (data.categoryName != cat.name) return false;
      if (s.insertIndex == data.fromIndex || s.insertIndex == data.fromIndex + 1) {
        return false;
      }
      return true;
    }

    final content = DragTarget<_SubcategoryDragData>(
      onWillAcceptWithDetails: (details) {
        final valid = isSlotValid(slot, details.data);
        if (valid && _hoveredSubcategorySlot != slot) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _activeSubcategoryDragData != null) {
              _applyState(() => _hoveredSubcategorySlot = slot);
            }
          });
        }
        return valid;
      },
      onMove: (details) {
        if (isSlotValid(slot, details.data)) {
          if (_hoveredSubcategorySlot != slot) {
            _applyState(() => _hoveredSubcategorySlot = slot);
          }
        }
      },
      onLeave: (_) {
        if (_hoveredSubcategorySlot == slot) {
          _applyState(() => _hoveredSubcategorySlot = null);
        }
      },
      onAcceptWithDetails: (details) {
        final fromIdx = details.data.fromIndex;
        final rawInsert = slot.insertIndex;
        final targetIdx = (fromIdx < rawInsert ? rawInsert - 1 : rawInsert)
            .clamp(0, cat.subcategoryItems.length - 1);
        _applyState(() {
          _activeSubcategoryDragData = null;
          _hoveredSubcategorySlot = null;
        });
        _onReorderSubcategory(cat, fromIdx, targetIdx);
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

class _SubcategoryDragData {
  final String categoryName;
  final int fromIndex;
  final SubcategoryModel subcategory;

  const _SubcategoryDragData({
    required this.categoryName,
    required this.fromIndex,
    required this.subcategory,
  });
}

class _SubcategoryReorderSlot {
  final String categoryName;
  final int? leftIndex;
  final int? rightIndex;
  final int insertIndex;

  const _SubcategoryReorderSlot({
    required this.categoryName,
    this.leftIndex,
    this.rightIndex,
    required this.insertIndex,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _SubcategoryReorderSlot &&
          runtimeType == other.runtimeType &&
          categoryName == other.categoryName &&
          leftIndex == other.leftIndex &&
          rightIndex == other.rightIndex &&
          insertIndex == other.insertIndex;

  @override
  int get hashCode => Object.hash(categoryName, leftIndex, rightIndex, insertIndex);
}
