import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/category_creation_dialogs.dart';
import '../widgets/icon_picker_dialog.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/dialog_editable_icon.dart';
import '../widgets/vfd_display.dart';
import '../widgets/button_dot_grid.dart';
import '../widgets/sentence_capitalization_formatter.dart';
import '../widgets/fading_edges_wrapper.dart';
import '../widgets/folder_tabs_bar.dart';
import '../widgets/transfer_icon.dart';
import '../services/app_haptics.dart';

part 'categories_edit_dialogs.dart';
part 'categories_subcategory_grid.dart';

/// Screen for managing categories, subcategories, custom icons, color palettes, and refactoring history.
class CategoriesScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final bool isEmbedded;
  final ValueChanged<int>? onTabChanged;
  final VoidCallback? onCategoriesChanged;
  final String? selectedCategoryName;
  final ValueChanged<CategoryModel>? onCategorySelected;
  final bool useTransparentBackdrop;

  const CategoriesScreen({
    super.key,
    required this.repository,
    this.isEmbedded = false,
    this.onTabChanged,
    this.onCategoriesChanged,
    this.selectedCategoryName,
    this.onCategorySelected,
    this.useTransparentBackdrop = false,
  });

  @override
  State<CategoriesScreen> createState() => CategoriesScreenState();
}

class CategoriesScreenState extends State<CategoriesScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ScrollController _expenseScrollController;
  late final ScrollController _incomeScrollController;
  late final ScrollController _transferScrollController;
  List<CategoryModel> _categories = [];
  bool _isLoading = true;
  _SubcategoryReorderSlot? _hoveredSubcategorySlot;
  _SubcategoryDragData? _activeSubcategoryDragData;

  @override
  void initState() {
    super.initState();
    _expenseScrollController = ScrollController();
    _incomeScrollController = ScrollController();
    _transferScrollController = ScrollController();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {});
        if (!_tabController.indexIsChanging) {
          widget.onTabChanged?.call(_tabController.index);
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onTabChanged?.call(_tabController.index);
      }
    });
    _loadCategories();
  }

  @override
  void dispose() {
    widget.onTabChanged?.call(0);
    _expenseScrollController.dispose();
    _incomeScrollController.dispose();
    _transferScrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    final cats = await widget.repository.loadCategories();
    setState(() {
      _categories = cats;
      _isLoading = false;
    });
  }

  List<CategoryModel> _getCategoriesForTab(int tabIndex) {
    if (tabIndex == 0) {
      return _categories.where((c) => !c.isIncome && !c.isTransfer).toList();
    } else if (tabIndex == 1) {
      return _categories.where((c) => c.isIncome && !c.isTransfer).toList();
    } else {
      return _categories.where((c) => c.isTransfer).toList();
    }
  }

  String _getCategoryIconId(CategoryModel category) {
    if (category.icon != null && category.icon!.isNotEmpty) {
      return category.icon!;
    }
    return IconCatalog.suggestIconForName(category.name);
  }

  Color _getCategoryColor(CategoryModel category) {
    return ColorCatalog.colorForCategory(isIncome: category.isIncome, isTransfer: category.isTransfer);
  }


  void _applyState(VoidCallback fn) => setState(fn);

  /// Opens the dialog to add a new subcategory to a category with icon & shade picker.
  Future<void> _showAddSubcategoryDialog(CategoryModel category) async {
    String? createdSub;
    final created = await showCreateSubcategoryDialog(
      context: context,
      repository: widget.repository,
      category: category,
      onCreated: (name) => createdSub = name,
    );

    if (created && mounted) {
      await _loadCategories();
      if (mounted && createdSub != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: Text('subcategory_added'.tr(params: {'sub': createdSub!, 'cat': category.name})),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteCategory(CategoryModel category) async {
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_category_confirm'.tr(),
    );

    if (confirmed == true && mounted) {
      await widget.repository.deleteCategory(
        category: category.name,
        isIncome: category.isIncome,
        isTransfer: category.isTransfer,
      );
      await _loadCategories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text('category_deleted'.tr(params: {'name': category.name})),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteSubcategory(CategoryModel category, String subcategory) async {
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_subcategory_confirm'.tr(),
    );

    if (confirmed == true && mounted) {
      await widget.repository.deleteCategory(
        category: category.name,
        subcategory: subcategory,
        deleteFromHistory: false,
        isIncome: category.isIncome,
        isTransfer: category.isTransfer,
      );
      await _loadCategories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text('subcat_deleted_list'.tr(params: {'sub': subcategory})),
          ),
        );
      }
    }
  }

  /// Creates a new main category with optional icon and type inferred from the active tab.
  Future<void> _showAddCategoryDialog({int? tabIndexDefault, bool? isIncomeDefault}) async {
    final int selectedTabIndex = tabIndexDefault ??
        (isIncomeDefault != null ? (isIncomeDefault ? 1 : 0) : _tabController.index);
    final bool selectedIsIncome = selectedTabIndex == 1;
    final bool selectedIsTransfer = selectedTabIndex == 2;

    final createdName = await showCreateCategoryDialog(
      context: context,
      repository: widget.repository,
      isIncome: selectedIsIncome,
      isTransfer: selectedIsTransfer,
    );

    if (createdName != null && mounted) {
      await _loadCategories();
      if (_tabController.index != selectedTabIndex && mounted) {
        _tabController.animateTo(selectedTabIndex);
      }
    }
  }



  Future<void> _onReorderForTab(int tabIndex, int oldIndex, int newIndex) async {
    final currentTabList = _getCategoriesForTab(tabIndex);
    final item = currentTabList.removeAt(oldIndex);
    currentTabList.insert(newIndex, item);
    await _syncReorderedCategories(currentTabList, tabIndex);
  }

  Future<void> _syncReorderedCategories(List<CategoryModel> reorderedCurrentTab, int tabIndex) async {
    setState(() {
      final tab0 = tabIndex == 0
          ? reorderedCurrentTab
          : _categories.where((c) => !c.isIncome && !c.isTransfer).toList();
      final tab1 = tabIndex == 1
          ? reorderedCurrentTab
          : _categories.where((c) => c.isIncome && !c.isTransfer).toList();
      final tab2 = tabIndex == 2
          ? reorderedCurrentTab
          : _categories.where((c) => c.isTransfer).toList();
      _categories = [...tab0, ...tab1, ...tab2];
    });
    await widget.repository.reorderCategories(_categories);
    widget.onCategoriesChanged?.call();
  }

  Future<void> _onReorderSubcategory(CategoryModel category, int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;

    final catIndex = _categories.indexWhere((c) =>
        c.name == category.name &&
        c.isIncome == category.isIncome &&
        c.isTransfer == category.isTransfer);
    if (catIndex == -1) return;

    final currentSubList = List<SubcategoryModel>.from(_categories[catIndex].subcategoryItems);
    if (oldIndex < 0 || oldIndex >= currentSubList.length) return;
    if (newIndex < 0 || newIndex >= currentSubList.length) return;

    final item = currentSubList.removeAt(oldIndex);
    currentSubList.insert(newIndex, item);

    final updatedCategory = _categories[catIndex].copyWith(
      subcategories: currentSubList,
    );

    setState(() {
      _categories[catIndex] = updatedCategory;
    });

    AppHaptics.buttonClick();

    try {
      await widget.repository.saveCategories(_categories);
      widget.onCategoriesChanged?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text('${'error_saving_category'.tr()}: $e'),
          ),
        );
      }
    }
  }

  void showAddCategoryDialog({int? tabIndexDefault, bool? isIncomeDefault}) {
    _showAddCategoryDialog(
      tabIndexDefault: tabIndexDefault,
      isIncomeDefault: isIncomeDefault,
    );
  }

  Widget _buildTabBarWidget() {
    final tabs = [
      const FolderTabItem(
        key: 'expense',
        icon: Icons.south_east,
        color: Color(0xFFEF4444),
      ),
      const FolderTabItem(
        key: 'income',
        icon: Icons.north_east,
        color: Color(0xFF10B981),
      ),
      FolderTabItem(
        key: 'transfer',
        customIconBuilder: (color, shadows) => TransferIcon(
          size: 20,
          color: color,
          shadows: shadows,
        ),
        color: const Color(0xFF3B82F6),
      ),
    ];

    final selectedIndex = _tabController.index.clamp(0, tabs.length - 1);

    return FolderTabsBar(
      tabs: tabs,
      selectedIndex: selectedIndex,
      showTooltips: false,
      onTabSelected: (index) {
        setState(() {});
        _tabController.animateTo(index);
        widget.onTabChanged?.call(index);
      },
    );
  }

  Widget _buildTabBarView() {
    return TabBarView(
      controller: _tabController,
      children: [
        _buildCategoryListForTab(0, _expenseScrollController),
        _buildCategoryListForTab(1, _incomeScrollController),
        _buildCategoryListForTab(2, _transferScrollController),
      ],
    );
  }

  Widget _buildCategoryListForTab(int tabIndex, ScrollController scrollController) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final categories = _getCategoriesForTab(tabIndex);
    if (categories.isEmpty) {
      final emptyText = tabIndex == 0
          ? 'no_expense_categories_found'.tr()
          : (tabIndex == 1
              ? 'no_income_categories_found'.tr()
              : 'no_transfer_categories_found'.tr());
      return Center(
        child: Text(
          emptyText,
          style: const TextStyle(color: Colors.white54, fontSize: 14),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -2.0,
          left: 0,
          right: 0,
          bottom: -2.0,
          child: FadingEdgesWrapper(
            scrollController: scrollController,
            minHeight: 20.0,
            maxHeight: 64.0,
            useAlphaMask: widget.useTransparentBackdrop,
            child: ReorderableListView.builder(
              key: PageStorageKey<String>('categories_list_tab_$tabIndex'),
              scrollController: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              itemCount: categories.length,
              onReorderItem: (oldIndex, newIndex) => _onReorderForTab(tabIndex, oldIndex, newIndex),
              buildDefaultDragHandles: false,
              proxyDecorator: _proxyDecorator,
              itemBuilder: (context, index) {
                final cat = categories[index];
                return _buildCategoryCard(cat, index, isReorderable: true);
              },
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        if (widget.isEmbedded) {
          final bgColor = widget.useTransparentBackdrop ? Colors.transparent : const Color(0xFF171A24);
          return Material(
            color: bgColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: widget.useTransparentBackdrop ? 6 : 12),
                Container(
                  color: bgColor,
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: _buildTabBarWidget(),
                ),
                Expanded(
                  child: Container(
                    color: bgColor,
                    child: _buildTabBarView(),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF171A24),
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text('menu_categories'.tr()),
            centerTitle: true,
            backgroundColor: const Color(0xFF171A24),
            scrolledUnderElevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(42.0 + 8.0),
              child: Container(
                color: const Color(0xFF171A24),
                padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 8.0),
                child: _buildTabBarWidget(),
              ),
            ),
          ),
          body: Container(
            color: const Color(0xFF171A24),
            child: _buildTabBarView(),
          ),
          bottomNavigationBar: Builder(
            builder: (context) {
              final currentColor = _tabController.index == 0
                  ? const Color(0xFFEF4444)
                  : (_tabController.index == 1
                      ? const Color(0xFF10B981)
                      : const Color(0xFF3B82F6));
              final currentIcon = _tabController.index == 0
                  ? Icons.south_east
                  : (_tabController.index == 1 ? Icons.north_east : Icons.swap_horiz);
              final currentLabel = _tabController.index == 0
                  ? 'create_expense_category'.tr()
                  : (_tabController.index == 1
                      ? 'create_income_category'.tr()
                      : 'create_transfer_category'.tr());

              return Container(
                color: const Color(0xFF171A24),
                child: SafeArea(
                  top: false,
                  child: Container(
                    height: 76,
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: currentColor.withValues(alpha: 0.22),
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
                            foregroundColor: currentColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                              side: BorderSide(color: currentColor, width: 1.5),
                            ),
                            elevation: 0,
                            shadowColor: Colors.transparent,
                          ),
                          onPressed: () {
                            AppHaptics.buttonClick();
                            _showAddCategoryDialog(tabIndexDefault: _tabController.index);
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ButtonDotGrid(
                                color: currentColor,
                                maxAlpha: ButtonDotGrid.defaultActiveAlpha,
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    currentIcon,
                                    size: 22,
                                    color: currentColor,
                                    shadows: VfdDisplay.createButtonGlow(currentColor, 22.0),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    currentLabel,
                                    style: TextStyle(
                                      fontSize: 17.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                      color: currentColor,
                                      shadows: VfdDisplay.createButtonGlow(currentColor, 17.5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _proxyDecorator(Widget child, int index, Animation<double> animation) {
    return Material(
      color: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      child: child,
    );
  }

  Widget _buildCategoryCard(CategoryModel cat, int index, {bool isReorderable = true}) {
    final catColor = _getCategoryColor(cat);
    final catIconId = _getCategoryIconId(cat);
    final isSelected = widget.selectedCategoryName == cat.name;

    final cardContent = Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: catColor.withValues(alpha: 0.18),
                  radius: 17,
                  child: AppIcon(iconId: catIconId, color: catColor, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    cat.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline, size: 18, color: Color(0xFF818CF8)),
                  tooltip: 'add_subcategory'.tr(),
                  onPressed: () => _showAddSubcategoryDialog(cat),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
                  tooltip: 'edit_category_tooltip'.tr(),
                  onPressed: () => _showEditCategoryDialog(cat),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                  tooltip: 'delete_category_tooltip'.tr(),
                  onPressed: () => _confirmDeleteCategory(cat),
                ),
                if (isReorderable) ...[
                  const SizedBox(width: 4),
                  ReorderableDragStartListener(
                    index: index,
                    child: const MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
                        child: Icon(Icons.drag_indicator, color: Colors.white38, size: 22),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (cat.subcategoryItems.isNotEmpty) ...[
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = ((constraints.maxWidth - 8.0) / 2.0).clamp(100.0, double.infinity);
                  const double cardHeight = 42.0;
                  final isDraggingThisCat = _activeSubcategoryDragData?.categoryName == cat.name;

                  return Stack(
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (int subIndex = 0; subIndex < cat.subcategoryItems.length; subIndex++)
                            _buildDraggableSubcategoryChip(
                              cat: cat,
                              subItem: cat.subcategoryItems[subIndex],
                              subIndex: subIndex,
                              catColor: catColor,
                              cardWidth: cardWidth,
                              cardHeight: cardHeight,
                            ),
                        ],
                      ),
                      if (isDraggingThisCat)
                        Positioned.fill(
                          child: _buildSubcategoryReorderDropOverlay(
                            cat: cat,
                            cardWidth: cardWidth,
                            cardHeight: cardHeight,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      );

    return Card(
      key: ValueKey(cat.name),
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? catColor : catColor.withValues(alpha: 0.35),
          width: isSelected ? 1.8 : 1.0,
        ),
      ),
      color: isSelected ? catColor.withValues(alpha: 0.14) : const Color(0xFF1E293B),
      child: widget.onCategorySelected != null
          ? InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onCategorySelected!(cat),
              child: cardContent,
            )
          : cardContent,
    );
  }

}
