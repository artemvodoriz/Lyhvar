import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/icon_picker_dialog.dart';
import '../widgets/metal_background.dart';

/// Screen for managing categories, subcategories, custom icons, color palettes, and refactoring history.
class CategoriesScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final bool isEmbedded;
  final ValueChanged<bool>? onTabChanged;

  const CategoriesScreen({
    super.key,
    required this.repository,
    this.isEmbedded = false,
    this.onTabChanged,
  });

  @override
  State<CategoriesScreen> createState() => CategoriesScreenState();
}

class CategoriesScreenState extends State<CategoriesScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<CategoryModel> _categories = [];
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {});
        if (!_tabController.indexIsChanging) {
          widget.onTabChanged?.call(_tabController.index == 1);
        }
      }
    });
    _loadCategories();
  }

  @override
  void dispose() {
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

  bool get _isIncomeTab => _tabController.index == 1;

  List<CategoryModel> get _currentTabCategories =>
      _categories.where((c) => c.isIncome == _isIncomeTab).toList();

  List<CategoryModel> get _filteredCategories {
    final list = _currentTabCategories;
    if (_searchQuery.trim().isEmpty) return list;
    final q = _searchQuery.toLowerCase();
    return list.where((c) {
      final nameMatches = c.name.toLowerCase().contains(q);
      final subMatches = c.subcategories.any((s) => s.toLowerCase().contains(q));
      return nameMatches || subMatches;
    }).toList();
  }

  String _getCategoryIconId(CategoryModel category) {
    if (category.icon != null && category.icon!.isNotEmpty) {
      return category.icon!;
    }
    return IconCatalog.suggestIconForName(category.name);
  }

  Color _getCategoryColor(CategoryModel category) {
    return ColorCatalog.colorForCategory(isIncome: category.isIncome);
  }

  /// Opens the editor for an existing category (name and icon).
  Future<void> _showEditCategoryDialog(CategoryModel category) async {
    final nameController = TextEditingController(text: category.name);
    final formKey = GlobalKey<FormState>();
    bool clearSubcategories = false;
    bool editIsIncome = category.isIncome;
    String selectedIcon = category.icon ?? IconCatalog.suggestIconForName(category.name);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final typeColor = ColorCatalog.colorForCategory(isIncome: editIsIncome);

          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            title: Center(child: Text('edit_category'.tr())),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${'current_category_label'.tr()}: ${category.name}',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'category_type'.tr(),
                      style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: [
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('expense'.tr()),
                            icon: const Icon(Icons.arrow_downward, color: Color(0xFFEF4444), size: 16),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('income'.tr()),
                            icon: const Icon(Icons.arrow_upward, color: Color(0xFF10B981), size: 16),
                          ),
                        ],
                        selected: {editIsIncome},
                        onSelectionChanged: (newSelection) {
                          setDialogState(() {
                            editIsIncome = newSelection.first;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameController,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'category_name_label'.tr(),
                        border: const OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'category_icon'.tr(),
                      style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        InkWell(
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
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: typeColor.withOpacity(0.18),
                              shape: BoxShape.circle,
                              border: Border.all(color: typeColor, width: 2),
                            ),
                            child: Center(
                              child: AppIcon(
                                iconId: selectedIcon,
                                color: typeColor,
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                IconCatalog.find(selectedIcon)?.name ?? selectedIcon,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              const SizedBox(height: 2),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide(color: typeColor.withOpacity(0.6), width: 0.8),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                ),
                                icon: Icon(Icons.apps_outlined, size: 14, color: typeColor),
                                label: Text('choose_other_icon'.tr(), style: TextStyle(fontSize: 12, color: typeColor)),
                                onPressed: () async {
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
                            ],
                          ),
                        ),
                      ],
                    ),
                  if (category.subcategories.isNotEmpty) ...[
                    const SizedBox(height: 16),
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
                      activeColor: const Color(0xFF6366F1),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.amber, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'category_rename_info'.tr(),
                            style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.tr()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text('save_changes'.tr(), style: const TextStyle(color: Colors.white)),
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
          );
        }

        // Update icon & color in categories.json
        final cats = await widget.repository.loadCategories();
        final targetName = nameChanged ? newName : category.name;
        final idx = cats.indexWhere((c) => c.name == targetName || c.name == category.name);
        if (idx != -1) {
          final standardHex = ColorCatalog.hexForCategory(isIncome: editIsIncome);
          cats[idx] = cats[idx].copyWith(
            name: targetName,
            icon: selectedIcon,
            color: standardHex,
            isIncome: editIsIncome,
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

        if (editIsIncome != _isIncomeTab && mounted) {
          _tabController.animateTo(editIsIncome ? 1 : 0);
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
          title: Center(child: Text('edit_subcategory'.tr())),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${'category_prefix'.tr()}: ${category.name}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'subcategory_name_label'.tr(),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'subcategory_icon_label'.tr(),
                    style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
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
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: parentColor.withOpacity(0.2),
                            shape: BoxShape.circle,
                            border: Border.all(color: parentColor, width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedSubIcon,
                              color: parentColor,
                              size: 22,
                              fallback: Icons.subdirectory_arrow_right,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedSubIcon != null
                                  ? (IconCatalog.find(selectedSubIcon)?.name ?? selectedSubIcon!)
                                  : 'default_label'.tr(),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    side: BorderSide(color: parentColor.withOpacity(0.6), width: 0.8),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  ),
                                  onPressed: () async {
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
                                  child: Text('choose_icon'.tr(), style: TextStyle(fontSize: 11, color: parentColor)),
                                ),
                                if (selectedSubIcon != null) ...[
                                  const SizedBox(width: 6),
                                  TextButton(
                                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                    onPressed: () => setDialogState(() => selectedSubIcon = null),
                                    child: Text('reset'.tr(), style: const TextStyle(fontSize: 11, color: Colors.white54)),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'subcategory_rename_info'.tr(),
                    style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.tr()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text('save'.tr(), style: const TextStyle(color: Colors.white)),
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
          );
        }

        // Update subcategory icon and color
        final cats = await widget.repository.loadCategories();
        final catIdx = cats.indexWhere((c) => c.name == category.name);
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
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final parentColor = _getCategoryColor(category);

    String? selectedSubIcon;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Center(child: Text('add_subcategory_to'.tr(params: {'category': category.name}))),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: controller,
                    autofocus: true,
                    onChanged: (text) {
                      if (selectedSubIcon == null) {
                        final suggested = IconCatalog.suggestIconForName(text);
                        if (suggested != 'tag') {
                          setDialogState(() => selectedSubIcon = suggested);
                        }
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'subcategory_name_label'.tr(),
                      hintText: 'subcategory_hint'.tr(),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (val) {
                      final trimmed = val?.trim() ?? '';
                      if (trimmed.isEmpty) return 'enter_name'.tr();
                      if (category.subcategories.contains(trimmed)) {
                        return 'subcategory_exists'.tr();
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'subcategory_icon_optional'.tr(),
                    style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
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
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: parentColor.withOpacity(0.2),
                            shape: BoxShape.circle,
                            border: Border.all(color: parentColor, width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedSubIcon,
                              color: parentColor,
                              size: 22,
                              fallback: Icons.subdirectory_arrow_right,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedSubIcon != null
                                  ? (IconCatalog.find(selectedSubIcon)?.name ?? selectedSubIcon!)
                                  : 'default_label'.tr(),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    side: BorderSide(color: parentColor.withOpacity(0.6), width: 0.8),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  ),
                                  onPressed: () async {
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
                                  child: Text('choose_icon'.tr(), style: TextStyle(fontSize: 11, color: parentColor)),
                                ),
                                if (selectedSubIcon != null) ...[
                                  const SizedBox(width: 6),
                                  TextButton(
                                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                    onPressed: () => setDialogState(() => selectedSubIcon = null),
                                    child: Text('reset'.tr(), style: const TextStyle(fontSize: 11, color: Colors.white54)),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.tr()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: Text('add'.tr(), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final newSub = controller.text.trim();
      await widget.repository.registerCategory(
        category: category.name,
        subcategory: newSub,
        subcategoryIcon: selectedSubIcon,
        subcategoryColor: ColorCatalog.hexForCategory(isIncome: category.isIncome),
        isIncome: category.isIncome,
      );
      await _loadCategories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: Text('subcategory_added'.tr(params: {'sub': newSub, 'cat': category.name})),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteCategory(CategoryModel category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Center(child: Text('delete_category_confirm'.tr())),
        content: Text(
          'delete_category_confirm_full'.tr(params: {'name': category.name}),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.tr()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('delete'.tr(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.repository.deleteCategory(category: category.name);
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
    bool deleteFromHistory = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Center(child: Text('delete_subcategory_confirm'.tr())),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'delete_subcategory_question'.tr(params: {'sub': subcategory, 'cat': category.name}),
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              CheckboxListTile(
                value: deleteFromHistory,
                onChanged: (val) => setDialogState(() => deleteFromHistory = val ?? true),
                title: Text(
                  'clear_subcat_in_files'.tr(),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                ),
                subtitle: Text(
                  'clear_subcat_in_files_desc'.tr(),
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: const Color(0xFF6366F1),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.tr()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('delete'.tr(), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      await widget.repository.deleteCategory(
        category: category.name,
        subcategory: subcategory,
        deleteFromHistory: deleteFromHistory,
      );
      await _loadCategories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text(
              deleteFromHistory
                  ? 'subcat_deleted_history'.tr(params: {'sub': subcategory})
                  : 'subcat_deleted_list'.tr(params: {'sub': subcategory}),
            ),
          ),
        );
      }
    }
  }

  /// Creates a new main category with optional icon, type, and initial subcategory.
  Future<void> _showAddCategoryDialog({bool? isIncomeDefault}) async {
    final catController = TextEditingController();
    final subcatController = TextEditingController();
    bool selectedIsIncome = isIncomeDefault ?? _isIncomeTab;
    String selectedIcon = selectedIsIncome ? 'cash' : 'tag';
    String? selectedSubIcon;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentColor = ColorCatalog.colorForCategory(isIncome: selectedIsIncome);

          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            title: Center(
              child: Text(
                selectedIsIncome ? 'new_income_category'.tr() : 'new_expense_category'.tr(),
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'category_type'.tr(),
                    style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('expense'.tr()),
                          icon: const Icon(Icons.arrow_downward, color: Color(0xFFEF4444), size: 16),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('income'.tr()),
                          icon: const Icon(Icons.arrow_upward, color: Color(0xFF10B981), size: 16),
                        ),
                      ],
                      selected: {selectedIsIncome},
                      onSelectionChanged: (newSelection) {
                        setDialogState(() {
                          selectedIsIncome = newSelection.first;
                          if (selectedIsIncome && selectedIcon == 'tag') {
                            selectedIcon = 'cash';
                          } else if (!selectedIsIncome && selectedIcon == 'cash') {
                            selectedIcon = 'tag';
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: catController,
                    autofocus: true,
                    onChanged: (text) {
                      if (selectedIcon == 'tag') {
                        final suggested = IconCatalog.suggestIconForName(text);
                        if (suggested != 'tag') {
                          setDialogState(() => selectedIcon = suggested);
                        }
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'category_name_label'.tr(),
                      hintText: selectedIsIncome ? 'income_hint'.tr() : 'expense_hint'.tr(),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'category_icon'.tr(),
                    style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedIcon,
                            previewColor: currentColor,
                            repository: widget.repository,
                          );
                          if (picked != null) {
                            setDialogState(() => selectedIcon = picked);
                          }
                        },
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: currentColor.withOpacity(0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: currentColor, width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedIcon,
                              color: currentColor,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              IconCatalog.find(selectedIcon)?.name ?? selectedIcon,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                side: BorderSide(color: currentColor.withOpacity(0.6), width: 0.8),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              icon: Icon(Icons.apps_outlined, size: 14, color: currentColor),
                              label: Text('choose_other_icon'.tr(), style: TextStyle(fontSize: 12, color: currentColor)),
                              onPressed: () async {
                                final picked = await showIconPickerDialog(
                                  context,
                                  selectedIconName: selectedIcon,
                                  previewColor: currentColor,
                                  repository: widget.repository,
                                );
                                if (picked != null) {
                                  setDialogState(() => selectedIcon = picked);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white24),
                  const SizedBox(height: 8),
                  TextField(
                    controller: subcatController,
                    decoration: InputDecoration(
                      labelText: 'subcategory_optional'.tr(),
                      hintText: 'subcategory_hint'.tr(),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('cancel'.tr()),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: currentColor,
                ),
                onPressed: () async {
                  final cat = catController.text.trim();
                  final sub = subcatController.text.trim();
                  if (cat.isNotEmpty) {
                    final standardHex = ColorCatalog.hexForCategory(isIncome: selectedIsIncome);
                    await widget.repository.registerCategory(
                      category: cat,
                      subcategory: sub.isNotEmpty ? sub : null,
                      icon: selectedIcon,
                      color: standardHex,
                      isIncome: selectedIsIncome,
                      subcategoryIcon: sub.isNotEmpty ? selectedSubIcon : null,
                      subcategoryColor: sub.isNotEmpty ? standardHex : null,
                    );
                    if (mounted) {
                      Navigator.pop(ctx);
                      await _loadCategories();
                      if (_isIncomeTab != selectedIsIncome && mounted) {
                        _tabController.animateTo(selectedIsIncome ? 1 : 0);
                      }
                    }
                  }
                },
                child: Text('create'.tr(), style: const TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }



  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final currentTabList = _currentTabCategories;
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final item = currentTabList.removeAt(oldIndex);
    currentTabList.insert(newIndex, item);
    await _syncReorderedCategories(currentTabList);
  }

  Future<void> _syncReorderedCategories(List<CategoryModel> reorderedCurrentTab) async {
    setState(() {
      final otherTabCategories = _categories.where((c) => c.isIncome != _isIncomeTab).toList();
      if (_isIncomeTab) {
        _categories = [...otherTabCategories, ...reorderedCurrentTab];
      } else {
        _categories = [...reorderedCurrentTab, ...otherTabCategories];
      }
    });
    await widget.repository.reorderCategories(_categories);
  }

  void showAddCategoryDialog({bool? isIncomeDefault}) {
    _showAddCategoryDialog(isIncomeDefault: isIncomeDefault ?? _isIncomeTab);
  }

  Widget _buildTabBarWidget(int expenseCount, int incomeCount) {
    return Container(
      margin: EdgeInsets.fromLTRB(16, widget.isEmbedded ? 8 : 0, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: TabBar(
        controller: _tabController,
        onTap: (index) {
          widget.onTabChanged?.call(index == 1);
        },
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: _tabController.index == 0
              ? const Color(0xFFEF4444).withOpacity(0.18)
              : const Color(0xFF10B981).withOpacity(0.18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _tabController.index == 0
                ? const Color(0xFFEF4444)
                : const Color(0xFF10B981),
            width: 1.5,
          ),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white60,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        tabs: [
          Tab(
            height: 38,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.arrow_downward, size: 15, color: Color(0xFFEF4444)),
                const SizedBox(width: 8),
                Text('${'expenses'.tr()} ($expenseCount)'),
              ],
            ),
          ),
          Tab(
            height: 38,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.arrow_upward, size: 15, color: Color(0xFF10B981)),
                const SizedBox(width: 8),
                Text('${'incomes'.tr()} ($incomeCount)'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(bool isSearching) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: _isIncomeTab ? 'search_categories_income'.tr() : 'search_categories_expense'.tr(),
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: const Color(0xFF1E293B),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ),
        if (!isSearching && _currentTabCategories.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 14, color: Colors.white54),
                const SizedBox(width: 6),
                Text(
                  'drag_reorder_categories'.tr(),
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredCategories.isEmpty
                  ? Center(
                      child: Text(
                        _isIncomeTab ? 'no_income_categories_found'.tr() : 'no_expense_categories_found'.tr(),
                        style: const TextStyle(color: Colors.white54),
                      ),
                    )
                  : isSearching
                      ? ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: _filteredCategories.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final cat = _filteredCategories[index];
                            return _buildCategoryCard(cat, index, isReorderable: false);
                          },
                        )
                      : ReorderableListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: _currentTabCategories.length,
                          onReorder: _onReorder,
                          buildDefaultDragHandles: false,
                          itemBuilder: (context, index) {
                            final cat = _currentTabCategories[index];
                            return _buildCategoryCard(cat, index, isReorderable: true);
                          },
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
        final isSearching = _searchQuery.trim().isNotEmpty;
        final expenseCount = _categories.where((c) => !c.isIncome).length;
        final incomeCount = _categories.where((c) => c.isIncome).length;

        if (widget.isEmbedded) {
          return Material(
            color: Colors.transparent,
            child: Column(
              children: [
                _buildTabBarWidget(expenseCount, incomeCount),
                Expanded(child: _buildBody(isSearching)),
              ],
            ),
          );
        }

        return MetalBackground(
          child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text('menu_categories'.tr()),
            centerTitle: true,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(50),
              child: _buildTabBarWidget(expenseCount, incomeCount),
            ),
          ),
          body: _buildBody(isSearching),
          bottomNavigationBar: SafeArea(
            child: Container(
              height: 76,
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: Builder(
                  builder: (context) {
                    final currentColor = _isIncomeTab ? const Color(0xFF10B981) : const Color(0xFFEF4444);

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOutCubic,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        color: const Color(0xFF090D16),
                        border: Border.all(color: currentColor, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: currentColor.withOpacity(0.35),
                            blurRadius: 10,
                            spreadRadius: 0.5,
                          ),
                          const BoxShadow(
                            color: Colors.black45,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: currentColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                          elevation: 0,
                        ),
                        onPressed: () => _showAddCategoryDialog(isIncomeDefault: _isIncomeTab),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(opacity: animation, child: child),
                          child: Row(
                            key: ValueKey(_isIncomeTab),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _isIncomeTab ? Icons.add_circle_outline : Icons.remove_circle_outline,
                                size: 22,
                                color: currentColor,
                                shadows: [
                                  Shadow(color: currentColor.withOpacity(0.85), blurRadius: 4.0),
                                  Shadow(color: currentColor.withOpacity(0.35), blurRadius: 10.0),
                                ],
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isIncomeTab ? 'create_income_category'.tr() : 'create_expense_category'.tr(),
                                style: TextStyle(
                                  fontSize: 17.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.3,
                                  color: currentColor,
                                  shadows: [
                                    Shadow(color: currentColor.withOpacity(0.70), blurRadius: 4.0),
                                    Shadow(color: currentColor.withOpacity(0.25), blurRadius: 8.0),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    },
    );
  }

  Widget _buildCategoryCard(CategoryModel cat, int index, {required bool isReorderable}) {
    final catColor = _getCategoryColor(cat);
    final catIconId = _getCategoryIconId(cat);

    return Card(
      key: ValueKey(cat.name),
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: catColor.withOpacity(0.35), width: 1),
      ),
      color: const Color(0xFF1E293B),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: catColor.withOpacity(0.18),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ...cat.subcategoryItems.map((subItem) {
                    final subColor = catColor;
                    final subIconId = subItem.icon;

                    return InputChip(
                      avatar: subIconId != null && subIconId.isNotEmpty
                          ? AppIcon(iconId: subIconId, size: 15, color: subColor)
                          : null,
                      label: Text(
                        subItem.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withOpacity(0.92),
                        ),
                      ),
                      backgroundColor: subColor.withOpacity(0.2),
                      side: BorderSide(color: subColor.withOpacity(0.6), width: 1),
                      deleteIcon: const Icon(Icons.close, size: 14, color: Colors.white54),
                      tooltip: 'tap_to_edit_subcat'.tr(),
                      onPressed: () => _showEditSubcategoryDialog(cat, subItem),
                      onDeleted: () => _confirmDeleteSubcategory(cat, subItem.name),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    );
                  }),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
