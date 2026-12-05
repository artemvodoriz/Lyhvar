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

  /// Opens the editor for an existing category (name and icon).
  Future<void> _showEditCategoryDialog(CategoryModel category) async {
    final nameController = TextEditingController(text: category.name);
    final formKey = GlobalKey<FormState>();
    bool clearSubcategories = false;
    bool editIsIncome = category.isIncome;
    bool editIsTransfer = category.isTransfer;
    String selectedIcon = category.icon ?? IconCatalog.suggestIconForName(category.name);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final typeColor = ColorCatalog.colorForCategory(
            isIncome: editIsIncome,
            isTransfer: editIsTransfer,
          );

          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            actionsAlignment: MainAxisAlignment.center,
            title: Center(
              child: Text(
                'edit_category'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DialogEditableIcon(
                      iconId: selectedIcon,
                      color: typeColor,
                      fallback: Icons.category,
                      onTap: () async {
                        final picked = await showIconPickerDialog(
                          context,
                          selectedIconName: selectedIcon,
                          previewColor: typeColor,
                          repository: widget.repository,
                        );
                        if (picked != null) {
                          setDialogState(() => selectedIcon = picked);
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: const [SentenceCapitalizationFormatter()],
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'category_name'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                        filled: true,
                        fillColor: const Color(0xFF0F172A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: typeColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                        return null;
                      },
                    ),
                    if (category.subcategories.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        value: clearSubcategories,
                        onChanged: (val) => setDialogState(() => clearSubcategories = val ?? false),
                        title: Text(
                          'clear_all_subcats_old_records'.tr(),
                          style: const TextStyle(fontSize: 13, color: Colors.white),
                        ),
                        subtitle: Text(
                          'current_subcategories'.tr(params: {'subs': category.subcategories.join(', ')}),
                          style: const TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: typeColor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF334155),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  minimumSize: const Size(110, 42),
                ),
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  'cancel'.tr(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: typeColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  minimumSize: const Size(110, 42),
                ),
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: Text(
                  'save'.tr(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && mounted) {
      final newName = nameController.text.trim();
      final nameChanged = newName != category.name;

      setState(() => _isLoading = true);

      try {
        if (nameChanged) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('updating_files_history'.tr()), duration: const Duration(seconds: 1)),
          );
          await widget.repository.refactorCategory(
            oldCategory: category.name,
            newCategory: newName,
            clearSubcategories: clearSubcategories,
            isIncome: category.isIncome,
            isTransfer: category.isTransfer,
          );
        }

        // Update icon & color in categories.json
        final cats = await widget.repository.loadCategories();
        final targetName = nameChanged ? newName : category.name;
        final idx = cats.indexWhere((c) =>
            (c.name == targetName || c.name == category.name) &&
            c.isIncome == category.isIncome &&
            c.isTransfer == category.isTransfer);
        if (idx != -1) {
          final standardHex = ColorCatalog.hexForCategory(
            isIncome: editIsIncome,
            isTransfer: editIsTransfer,
          );
          cats[idx] = cats[idx].copyWith(
            name: targetName,
            icon: selectedIcon,
            color: standardHex,
            isIncome: editIsIncome,
            isTransfer: editIsTransfer,
            subcategories: clearSubcategories
                ? []
                : cats[idx]
                    .subcategoryItems
                    .map((s) => s.copyWith(color: standardHex))
                    .toList(),
          );
          await widget.repository.saveCategories(cats);
        }

        await _loadCategories();

        final targetTabIndex = editIsTransfer ? 2 : (editIsIncome ? 1 : 0);
        if (targetTabIndex != _tabController.index && mounted) {
          _tabController.animateTo(targetTabIndex);
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF10B981),
              content: Text('category_updated'.tr()),
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(backgroundColor: Colors.redAccent, content: Text('${'error_saving_category'.tr()}: $e')),
          );
        }
      }
    }
  }

  /// Opens the editor for an existing subcategory (name and icon).
  Future<void> _showEditSubcategoryDialog(CategoryModel category, SubcategoryModel oldSub) async {
    final controller = TextEditingController(text: oldSub.name);
    final formKey = GlobalKey<FormState>();
    final parentColor = _getCategoryColor(category);

    String? selectedSubIcon = oldSub.icon;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actionsAlignment: MainAxisAlignment.center,
          title: Center(
            child: Text(
              'edit_subcategory'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${'category_prefix'.tr()}: ${category.name}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  DialogEditableIcon(
                    iconId: selectedSubIcon,
                    color: parentColor,
                    fallback: Icons.subdirectory_arrow_right,
                    onTap: () async {
                      final picked = await showIconPickerDialog(
                        context,
                        selectedIconName: selectedSubIcon,
                        previewColor: parentColor,
                        repository: widget.repository,
                      );
                      if (picked != null) {
                        setDialogState(() => selectedSubIcon = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: controller,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: const [SentenceCapitalizationFormatter()],
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'subcategory_name'.tr(),
                      hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: parentColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'subcategory_rename_info'.tr(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'cancel'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: parentColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(110, 42),
              ),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text(
                'save'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final newSub = controller.text.trim();
      final nameChanged = newSub != oldSub.name;

      setState(() => _isLoading = true);

      try {
        if (nameChanged) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('updating_history'.tr()), duration: const Duration(seconds: 1)),
          );
          await widget.repository.refactorCategory(
            oldCategory: category.name,
            newCategory: category.name,
            oldSubcategory: oldSub.name,
            newSubcategory: newSub,
            isIncome: category.isIncome,
            isTransfer: category.isTransfer,
          );
        }

        // Update subcategory icon and color
        final cats = await widget.repository.loadCategories();
        final catIdx = cats.indexWhere((c) =>
            c.name == category.name &&
            c.isIncome == category.isIncome &&
            c.isTransfer == category.isTransfer);
        if (catIdx != -1) {
          final targetSubName = nameChanged ? newSub : oldSub.name;
          final updatedSubs = cats[catIdx].subcategoryItems.map((s) {
            if (s.name == targetSubName) {
              return s.copyWith(
                name: targetSubName,
                icon: selectedSubIcon,
                color: ColorCatalog.hexForCategory(isIncome: category.isIncome),
              );
            }
            return s;
          }).toList();

          cats[catIdx] = cats[catIdx].copyWith(subcategories: updatedSubs);
          await widget.repository.saveCategories(cats);
        }

        await _loadCategories();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF10B981),
              content: Text('subcategory_updated'.tr()),
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(backgroundColor: Colors.redAccent, content: Text('${'error_updating_subcategory'.tr()}: $e')),
          );
        }
      }
    }
  }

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
            setState(() {
              _activeSubcategoryDragData = dragData;
            });
          },
          onDragEnd: (_) {
            if (_activeSubcategoryDragData != null || _hoveredSubcategorySlot != null) {
              setState(() {
                _activeSubcategoryDragData = null;
                _hoveredSubcategorySlot = null;
              });
            }
          },
          onDraggableCanceled: (_, _) {
            if (_activeSubcategoryDragData != null || _hoveredSubcategorySlot != null) {
              setState(() {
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
              setState(() => _hoveredSubcategorySlot = slot);
            }
          });
        }
        return valid;
      },
      onMove: (details) {
        if (isSlotValid(slot, details.data)) {
          if (_hoveredSubcategorySlot != slot) {
            setState(() => _hoveredSubcategorySlot = slot);
          }
        }
      },
      onLeave: (_) {
        if (_hoveredSubcategorySlot == slot) {
          setState(() => _hoveredSubcategorySlot = null);
        }
      },
      onAcceptWithDetails: (details) {
        final fromIdx = details.data.fromIndex;
        final rawInsert = slot.insertIndex;
        final targetIdx = (fromIdx < rawInsert ? rawInsert - 1 : rawInsert)
            .clamp(0, cat.subcategoryItems.length - 1);
        setState(() {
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
