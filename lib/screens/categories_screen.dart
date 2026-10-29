import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/icon_picker_dialog.dart';
import '../widgets/metal_background.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/dialog_editable_icon.dart';
import '../widgets/vfd_display.dart';
import '../widgets/button_dot_grid.dart';
import '../widgets/sentence_capitalization_formatter.dart';
import '../widgets/fading_edges_wrapper.dart';
import '../services/app_haptics.dart';

/// Screen for managing categories, subcategories, custom icons, color palettes, and refactoring history.
class CategoriesScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final bool isEmbedded;
  final ValueChanged<bool>? onTabChanged;
  final VoidCallback? onCategoriesChanged;

  const CategoriesScreen({
    super.key,
    required this.repository,
    this.isEmbedded = false,
    this.onTabChanged,
    this.onCategoriesChanged,
  });

  @override
  State<CategoriesScreen> createState() => CategoriesScreenState();
}

class CategoriesScreenState extends State<CategoriesScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final ScrollController _scrollController;
  List<CategoryModel> _categories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {});
        if (!_tabController.indexIsChanging) {
          widget.onTabChanged?.call(_tabController.index == 1);
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(0.0);
          }
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onTabChanged?.call(_tabController.index == 1);
      }
    });
    _loadCategories();
  }

  @override
  void dispose() {
    widget.onTabChanged?.call(false);
    _scrollController.dispose();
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actionsAlignment: MainAxisAlignment.center,
          title: Center(
            child: Text(
              'add_subcategory_to'.tr(params: {'category': category.name}),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
              textAlign: TextAlign.center,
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
                    onChanged: (text) {
                      if (selectedSubIcon == null) {
                        final suggested = IconCatalog.suggestIconForName(text);
                        if (suggested != 'tag') {
                          setDialogState(() => selectedSubIcon = suggested);
                        }
                      }
                    },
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
                      final trimmed = val?.trim() ?? '';
                      if (trimmed.isEmpty) return 'enter_name'.tr();
                      if (category.subcategories.contains(trimmed)) {
                        return 'subcategory_exists'.tr();
                      }
                      return null;
                    },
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
                'create'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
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
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_category_confirm'.tr(),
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
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_subcategory_confirm'.tr(),
    );

    if (confirmed == true && mounted) {
      await widget.repository.deleteCategory(
        category: category.name,
        subcategory: subcategory,
        deleteFromHistory: false,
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
  Future<void> _showAddCategoryDialog({bool? isIncomeDefault}) async {
    final catController = TextEditingController();
    final bool selectedIsIncome = isIncomeDefault ?? _isIncomeTab;
    String selectedIcon = selectedIsIncome ? 'cash' : 'tag';
    final formKey = GlobalKey<FormState>();
    final currentColor = ColorCatalog.colorForCategory(isIncome: selectedIsIncome);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            actionsAlignment: MainAxisAlignment.center,
            title: Center(
              child: Text(
                selectedIsIncome ? 'new_income_category'.tr() : 'new_expense_category'.tr(),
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
                      color: currentColor,
                      fallback: Icons.category,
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
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: catController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: const [SentenceCapitalizationFormatter()],
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      onChanged: (text) {
                        if (selectedIcon == 'tag' || selectedIcon == 'cash') {
                          final suggested = IconCatalog.suggestIconForName(text);
                          if (suggested != 'tag' && suggested != 'cash') {
                            setDialogState(() => selectedIcon = suggested);
                          }
                        }
                      },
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
                          borderSide: BorderSide(color: currentColor, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'enter_name'.tr();
                        return null;
                      },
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
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'cancel'.tr(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: currentColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  minimumSize: const Size(110, 42),
                ),
                onPressed: () async {
                  if (formKey.currentState?.validate() ?? false) {
                    final cat = catController.text.trim();
                    final standardHex = ColorCatalog.hexForCategory(isIncome: selectedIsIncome);
                    await widget.repository.registerCategory(
                      category: cat,
                      subcategory: null,
                      icon: selectedIcon,
                      color: standardHex,
                      isIncome: selectedIsIncome,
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
                child: Text(
                  'create'.tr(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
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
    widget.onCategoriesChanged?.call();
  }

  Future<void> _onReorderSubcategory(CategoryModel category, int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;

    final catIndex = _categories.indexWhere((c) => c.name == category.name);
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

  void showAddCategoryDialog({bool? isIncomeDefault}) {
    _showAddCategoryDialog(isIncomeDefault: isIncomeDefault ?? _isIncomeTab);
  }

  Widget _buildTabBarWidget(int expenseCount, int incomeCount) {
    return Container(
      color: const Color(0xFF171A24),
      padding: EdgeInsets.fromLTRB(16, widget.isEmbedded ? 8 : 0, 16, 8),
      child: Container(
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
                  const Icon(Icons.south_east, size: 15, color: Color(0xFFEF4444)),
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
                  const Icon(Icons.north_east, size: 15, color: Color(0xFF10B981)),
                  const SizedBox(width: 8),
                  Text('${'incomes'.tr()} ($incomeCount)'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_currentTabCategories.isEmpty) {
      return Center(
        child: Text(
          _isIncomeTab ? 'no_income_categories_found'.tr() : 'no_expense_categories_found'.tr(),
          style: const TextStyle(color: Colors.white54),
        ),
      );
    }

    return FadingEdgesWrapper(
      scrollController: _scrollController,
      minHeight: 20.0,
      maxHeight: 64.0,
      child: ReorderableListView.builder(
        scrollController: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        itemCount: _currentTabCategories.length,
        onReorder: _onReorder,
        buildDefaultDragHandles: false,
        proxyDecorator: _proxyDecorator,
        itemBuilder: (context, index) {
          final cat = _currentTabCategories[index];
          return _buildCategoryCard(cat, index, isReorderable: true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        final expenseCount = _categories.where((c) => !c.isIncome).length;
        final incomeCount = _categories.where((c) => c.isIncome).length;

        if (widget.isEmbedded) {
          const double tabBarHeight = 56.0;
          return Material(
            color: const Color(0xFF171A24),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: tabBarHeight - 2.0,
                  left: 0,
                  right: 0,
                  bottom: -2.0,
                  child: _buildBody(),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: tabBarHeight,
                  child: _buildTabBarWidget(expenseCount, incomeCount),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF171A24),
          appBar: AppBar(
            title: Text('menu_categories'.tr()),
            centerTitle: true,
            backgroundColor: const Color(0xFF171A24),
            scrolledUnderElevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: _buildTabBarWidget(expenseCount, incomeCount),
            ),
          ),
          body: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: -2.0,
                left: 0,
                right: 0,
                bottom: -2.0,
                child: _buildBody(),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            color: const Color(0xFF171A24),
            child: SafeArea(
              top: false,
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
                            color: currentColor.withOpacity(0.22),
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
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: currentColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          AppHaptics.buttonClick();
                          _showAddCategoryDialog(isIncomeDefault: _isIncomeTab);
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ButtonDotGrid(
                              color: currentColor,
                              maxAlpha: 0.28,
                            ),
                            Center(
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
                                      _isIncomeTab ? Icons.north_east : Icons.south_east,
                                      size: 22,
                                      color: currentColor,
                                      shadows: VfdDisplay.createButtonGlow(currentColor, 22.0),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _isIncomeTab ? 'create_income_category'.tr() : 'create_expense_category'.tr(),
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
                              ),
                            ),
                          ],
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

    return Card(
      key: ValueKey(cat.name),
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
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
                  for (int subIndex = 0; subIndex < cat.subcategoryItems.length; subIndex++)
                    _buildDraggableSubcategoryChip(
                      cat: cat,
                      subItem: cat.subcategoryItems[subIndex],
                      subIndex: subIndex,
                      catColor: catColor,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDraggableSubcategoryChip({
    required CategoryModel cat,
    required SubcategoryModel subItem,
    required int subIndex,
    required Color catColor,
  }) {
    final subColor = catColor;
    final subIconId = subItem.icon;
    final canReorder = cat.subcategoryItems.length > 1;

    Widget buildChipContent({required bool isTarget, required bool isDragging}) {
      return InputChip(
        avatar: subIconId != null && subIconId.isNotEmpty
            ? AppIcon(iconId: subIconId, size: 15, color: subColor)
            : null,
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              subItem.name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white.withOpacity(0.92),
              ),
            ),
            if (canReorder) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.drag_indicator,
                size: 13,
                color: isTarget ? Colors.white : Colors.white38,
              ),
            ],
          ],
        ),
        backgroundColor: isTarget
            ? subColor.withOpacity(0.45)
            : subColor.withOpacity(0.2),
        side: BorderSide(
          color: isTarget ? Colors.white70 : subColor.withOpacity(0.6),
          width: isTarget ? 1.5 : 1,
        ),
        deleteIcon: const Icon(Icons.close, size: 14, color: Colors.white54),
        tooltip: 'tap_to_edit_subcat'.tr(),
        onPressed: isDragging ? null : () => _showEditSubcategoryDialog(cat, subItem),
        onDeleted: isDragging ? null : () => _confirmDeleteSubcategory(cat, subItem.name),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      );
    }

    if (!canReorder) {
      return buildChipContent(isTarget: false, isDragging: false);
    }

    final dragData = _SubcategoryDragData(
      categoryName: cat.name,
      fromIndex: subIndex,
      subcategory: subItem,
    );

    return DragTarget<_SubcategoryDragData>(
      key: ValueKey('${cat.name}_sub_${subItem.name}_target'),
      onWillAcceptWithDetails: (details) {
        return details.data.categoryName == cat.name && details.data.fromIndex != subIndex;
      },
      onAcceptWithDetails: (details) {
        _onReorderSubcategory(cat, details.data.fromIndex, subIndex);
      },
      builder: (context, candidateData, rejectedData) {
        final isTarget = candidateData.isNotEmpty;

        return LongPressDraggable<_SubcategoryDragData>(
          key: ValueKey('${cat.name}_sub_${subItem.name}_drag'),
          data: dragData,
          delay: const Duration(milliseconds: 150),
          onDragStarted: () => AppHaptics.buttonClick(),
          feedback: Material(
            color: Colors.transparent,
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            child: Transform.scale(
              scale: 1.06,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: catColor.withOpacity(0.5),
                      blurRadius: 16,
                      spreadRadius: 1,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: buildChipContent(isTarget: false, isDragging: true),
              ),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: 0.25,
            child: buildChipContent(isTarget: false, isDragging: false),
          ),
          child: AnimatedScale(
            scale: isTarget ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            child: buildChipContent(isTarget: isTarget, isDragging: false),
          ),
        );
      },
    );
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
