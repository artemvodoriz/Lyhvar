import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../widgets/app_icon.dart';
import '../widgets/color_picker_widget.dart';
import '../widgets/icon_picker_dialog.dart';

/// Screen for managing categories, subcategories, custom icons, color palettes, and refactoring history.
class CategoriesScreen extends StatefulWidget {
  final IBudgetRepository repository;

  const CategoriesScreen({super.key, required this.repository});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<CategoryModel> _categories = [];
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    final cats = await widget.repository.loadCategories();
    setState(() {
      _categories = cats;
      _isLoading = false;
    });
  }

  List<CategoryModel> get _filteredCategories {
    if (_searchQuery.trim().isEmpty) return _categories;
    final q = _searchQuery.toLowerCase();
    return _categories.where((c) {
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
    if (category.color != null && category.color!.isNotEmpty) {
      return ColorCatalog.fromHex(category.color);
    }
    return const Color(0xFF6366F1);
  }

  /// Opens the editor for an existing category (name, icon, base color).
  Future<void> _showEditCategoryDialog(CategoryModel category) async {
    final nameController = TextEditingController(text: category.name);
    final formKey = GlobalKey<FormState>();
    bool clearSubcategories = false;
    String selectedIcon = category.icon ?? IconCatalog.suggestIconForName(category.name);
    String selectedColor = category.color ?? '#6366F1';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Редагувати категорію'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Поточна категорія: ${category.name}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Назва категорії',
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Введіть назву';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Іконка та колір категорії:',
                    style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedIcon,
                            selectedColorHex: selectedColor,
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
                            color: ColorCatalog.fromHex(selectedColor).withOpacity(0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: ColorCatalog.fromHex(selectedColor), width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedIcon,
                              color: ColorCatalog.fromHex(selectedColor),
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
                                side: const BorderSide(color: Color(0xFF6366F1), width: 0.8),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              icon: const Icon(Icons.palette_outlined, size: 14, color: Color(0xFF818CF8)),
                              label: const Text('Обрати іншу іконку', style: TextStyle(fontSize: 12, color: Color(0xFF818CF8))),
                              onPressed: () async {
                                final picked = await showIconPickerDialog(
                                  context,
                                  selectedIconName: selectedIcon,
                                  selectedColorHex: selectedColor,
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
                  const SizedBox(height: 14),
                  ColorPickerWidget(
                    label: 'Основний колір категорії:',
                    selectedHex: selectedColor,
                    onColorSelected: (hex) => setDialogState(() => selectedColor = hex),
                  ),
                  if (category.subcategories.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    CheckboxListTile(
                      value: clearSubcategories,
                      onChanged: (val) => setDialogState(() => clearSubcategories = val ?? false),
                      title: const Text(
                        'Очистити всі підкатегорії у старих записах',
                        style: TextStyle(fontSize: 13, color: Colors.white),
                      ),
                      subtitle: Text(
                        'Поточні підкатегорії: ${category.subcategories.join(", ")}',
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
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.amber, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Зміна назви автоматично оновиться в categories.json та у всіх файлах (.md).',
                            style: TextStyle(fontSize: 12, color: Colors.amberAccent),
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
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Зберегти зміни', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final newName = nameController.text.trim();
      final nameChanged = newName != category.name;

      setState(() => _isLoading = true);

      try {
        if (nameChanged) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Оновлюю історію файлів...'), duration: Duration(seconds: 1)),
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
        final idx = cats.indexWhere((c) => c.name == targetName);
        if (idx != -1) {
          cats[idx] = cats[idx].copyWith(
            icon: selectedIcon,
            color: selectedColor,
            subcategories: clearSubcategories ? [] : cats[idx].subcategoryItems,
          );
          await widget.repository.saveCategories(cats);
        }

        await _loadCategories();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: Color(0xFF10B981),
              content: Text('Категорію успішно оновлено.'),
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(backgroundColor: Colors.redAccent, content: Text('Помилка збереження: $e')),
          );
        }
      }
    }
  }

  /// Opens the editor for an existing subcategory (name, icon, parent-derived shade).
  Future<void> _showEditSubcategoryDialog(CategoryModel category, SubcategoryModel oldSub) async {
    final controller = TextEditingController(text: oldSub.name);
    final formKey = GlobalKey<FormState>();
    final parentColor = _getCategoryColor(category);

    String? selectedSubIcon = oldSub.icon;
    // Default subcategory shade is either saved color or 2nd light shade of parent
    String selectedSubColor = oldSub.color ??
        ColorCatalog.toHex(ColorCatalog.generateSubcategoryShades(parentColor)[2]);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Редагувати підкатегорію'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Категорія: ${category.name}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: controller,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Назва підкатегорії',
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'Введіть назву';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Іконка підкатегорії:',
                    style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedSubIcon,
                            selectedColorHex: selectedSubColor,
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
                            color: ColorCatalog.fromHex(selectedSubColor).withOpacity(0.2),
                            shape: BoxShape.circle,
                            border: Border.all(color: ColorCatalog.fromHex(selectedSubColor), width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedSubIcon,
                              color: ColorCatalog.fromHex(selectedSubColor),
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
                                  : 'За замовчуванням',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    side: const BorderSide(color: Color(0xFF6366F1), width: 0.8),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  ),
                                  onPressed: () async {
                                    final picked = await showIconPickerDialog(
                                      context,
                                      selectedIconName: selectedSubIcon,
                                      selectedColorHex: selectedSubColor,
                                      repository: widget.repository,
                                    );
                                    if (picked != null) {
                                      setDialogState(() => selectedSubIcon = picked);
                                    }
                                  },
                                  child: const Text('Обрати іконку', style: TextStyle(fontSize: 11, color: Color(0xFF818CF8))),
                                ),
                                if (selectedSubIcon != null) ...[
                                  const SizedBox(width: 6),
                                  TextButton(
                                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                    onPressed: () => setDialogState(() => selectedSubIcon = null),
                                    child: const Text('Скинути', style: TextStyle(fontSize: 11, color: Colors.white54)),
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
                  ColorPickerWidget(
                    label: 'Відтінок кольору категорії (${category.name}):',
                    parentColor: parentColor,
                    selectedHex: selectedSubColor,
                    onColorSelected: (hex) => setDialogState(() => selectedSubColor = hex),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Зміна назви автоматично оновиться у всіх .md файлах та списку категорій.',
                    style: TextStyle(fontSize: 12, color: Colors.amberAccent),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Зберегти', style: TextStyle(color: Colors.white)),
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
            const SnackBar(content: Text('Оновлюю історію...'), duration: Duration(seconds: 1)),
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
                color: selectedSubColor,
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
            const SnackBar(
              backgroundColor: Color(0xFF10B981),
              content: Text('Підкатегорію успішно оновлено.'),
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(backgroundColor: Colors.redAccent, content: Text('Помилка оновлення: $e')),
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
    String selectedSubColor =
        ColorCatalog.toHex(ColorCatalog.generateSubcategoryShades(parentColor)[2]);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Text('Додати підкатегорію до «${category.name}»'),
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
                    decoration: const InputDecoration(
                      labelText: 'Назва підкатегорії',
                      hintText: 'наприклад: Електрика, Інтернет...',
                      border: OutlineInputBorder(),
                    ),
                    validator: (val) {
                      final trimmed = val?.trim() ?? '';
                      if (trimmed.isEmpty) return 'Введіть назву';
                      if (category.subcategories.contains(trimmed)) {
                        return 'Така підкатегорія вже існує';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Іконка підкатегорії (необов\'язково):',
                    style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedSubIcon,
                            selectedColorHex: selectedSubColor,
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
                            color: ColorCatalog.fromHex(selectedSubColor).withOpacity(0.2),
                            shape: BoxShape.circle,
                            border: Border.all(color: ColorCatalog.fromHex(selectedSubColor), width: 2),
                          ),
                          child: Center(
                            child: AppIcon(
                              iconId: selectedSubIcon,
                              color: ColorCatalog.fromHex(selectedSubColor),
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
                                  : 'За замовчуванням',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    side: const BorderSide(color: Color(0xFF6366F1), width: 0.8),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  ),
                                  onPressed: () async {
                                    final picked = await showIconPickerDialog(
                                      context,
                                      selectedIconName: selectedSubIcon,
                                      selectedColorHex: selectedSubColor,
                                      repository: widget.repository,
                                    );
                                    if (picked != null) {
                                      setDialogState(() => selectedSubIcon = picked);
                                    }
                                  },
                                  child: const Text('Обрати іконку', style: TextStyle(fontSize: 11, color: Color(0xFF818CF8))),
                                ),
                                if (selectedSubIcon != null) ...[
                                  const SizedBox(width: 6),
                                  TextButton(
                                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                    onPressed: () => setDialogState(() => selectedSubIcon = null),
                                    child: const Text('Скинути', style: TextStyle(fontSize: 11, color: Colors.white54)),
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
                  ColorPickerWidget(
                    label: 'Відтінок кольору категорії (${category.name}):',
                    parentColor: parentColor,
                    selectedHex: selectedSubColor,
                    onColorSelected: (hex) => setDialogState(() => selectedSubColor = hex),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Додати', style: TextStyle(color: Colors.white)),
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
        subcategoryColor: selectedSubColor,
      );
      await _loadCategories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: Text('Підкатегорію «$newSub» додано до «${category.name}».'),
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
        title: const Text('Видалити категорію?'),
        content: Text(
          'Ви дійсно бажаєте видалити категорію «${category.name}» зі списку?\n\nВона перестане відображатися для нових записів. Існуючі транзакції у файлах історії збережуться без змін.',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Скасувати'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Видалити', style: TextStyle(color: Colors.white)),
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
            content: Text('Категорію «${category.name}» видалено зі списку.'),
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
          title: const Text('Видалити підкатегорію?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Видалити підкатегорію «$subcategory» з категорії «${category.name}»?',
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              CheckboxListTile(
                value: deleteFromHistory,
                onChanged: (val) => setDialogState(() => deleteFromHistory = val ?? true),
                title: const Text(
                  'Очистити цю підкатегорію також у всіх записах файлів (.md)',
                  style: TextStyle(fontSize: 13, color: Colors.white),
                ),
                subtitle: const Text(
                  'Якщо вимкнено, підкатегорія видалиться лише зі списку вибору для нових записів.',
                  style: TextStyle(fontSize: 11, color: Colors.white54),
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
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Видалити', style: TextStyle(color: Colors.white)),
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
                  ? 'Підкатегорію «$subcategory» видалено зі списку та історії .md файлів.'
                  : 'Підкатегорію «$subcategory» видалено зі списку.',
            ),
          ),
        );
      }
    }
  }

  /// Creates a new main category with optional icon, base color, and initial subcategory.
  Future<void> _showAddCategoryDialog() async {
    final catController = TextEditingController();
    final subcatController = TextEditingController();
    String selectedIcon = 'tag';
    String selectedColor = '#6366F1';

    String? selectedSubIcon;
    String selectedSubColor =
        ColorCatalog.toHex(ColorCatalog.generateSubcategoryShades(const Color(0xFF6366F1))[2]);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentColor = ColorCatalog.fromHex(selectedColor);

          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            title: const Text('Нова категорія'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                    decoration: const InputDecoration(
                      labelText: 'Назва категорії',
                      hintText: 'наприклад: Продукти, Комуналка...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Іконка та колір категорії:',
                    style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () async {
                          final picked = await showIconPickerDialog(
                            context,
                            selectedIconName: selectedIcon,
                            selectedColorHex: selectedColor,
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
                                side: const BorderSide(color: Color(0xFF6366F1), width: 0.8),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              icon: const Icon(Icons.palette_outlined, size: 14, color: Color(0xFF818CF8)),
                              label: const Text('Обрати іншу іконку', style: TextStyle(fontSize: 12, color: Color(0xFF818CF8))),
                              onPressed: () async {
                                final picked = await showIconPickerDialog(
                                  context,
                                  selectedIconName: selectedIcon,
                                  selectedColorHex: selectedColor,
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
                  const SizedBox(height: 14),
                  ColorPickerWidget(
                    label: 'Основний колір категорії:',
                    selectedHex: selectedColor,
                    onColorSelected: (hex) {
                      setDialogState(() {
                        selectedColor = hex;
                        selectedSubColor = ColorCatalog.toHex(
                          ColorCatalog.generateSubcategoryShades(ColorCatalog.fromHex(hex))[2],
                        );
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white24),
                  const SizedBox(height: 8),
                  TextField(
                    controller: subcatController,
                    decoration: const InputDecoration(
                      labelText: 'Підкатегорія (необов\'язково)',
                      hintText: 'наприклад: Супермаркет, Ринок...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Скасувати'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
                onPressed: () async {
                  final cat = catController.text.trim();
                  final sub = subcatController.text.trim();
                  if (cat.isNotEmpty) {
                    await widget.repository.registerCategory(
                      category: cat,
                      subcategory: sub.isNotEmpty ? sub : null,
                      icon: selectedIcon,
                      color: selectedColor,
                      subcategoryIcon: sub.isNotEmpty ? selectedSubIcon : null,
                      subcategoryColor: sub.isNotEmpty ? selectedSubColor : null,
                    );
                    if (mounted) {
                      Navigator.pop(ctx);
                      _loadCategories();
                    }
                  }
                },
                child: const Text('Створити', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _moveUp(int index) async {
    if (index <= 0) return;
    setState(() {
      final item = _categories.removeAt(index);
      _categories.insert(index - 1, item);
    });
    await widget.repository.reorderCategories(_categories);
  }

  Future<void> _moveDown(int index) async {
    if (index >= _categories.length - 1) return;
    setState(() {
      final item = _categories.removeAt(index);
      _categories.insert(index + 1, item);
    });
    await widget.repository.reorderCategories(_categories);
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      final item = _categories.removeAt(oldIndex);
      _categories.insert(newIndex, item);
    });
    await widget.repository.reorderCategories(_categories);
  }

  @override
  Widget build(BuildContext context) {
    final isSearching = _searchQuery.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Категорії витрат та доходів'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Додати категорію',
            onPressed: _showAddCategoryDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'Пошук категорії чи підкатегорії...',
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
          if (!isSearching && _categories.isNotEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 14, color: Colors.white54),
                  SizedBox(width: 6),
                  Text(
                    'Тягніть за ручку ⋮⋮ або стрілки для зміни порядку слотів',
                    style: TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredCategories.isEmpty
                    ? const Center(
                        child: Text(
                          'Категорій не знайдено',
                          style: TextStyle(color: Colors.white54),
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
                            itemCount: _categories.length,
                            onReorder: _onReorder,
                            buildDefaultDragHandles: false,
                            itemBuilder: (context, index) {
                              final cat = _categories[index];
                              return _buildCategoryCard(cat, index, isReorderable: true);
                            },
                          ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF6366F1),
        onPressed: _showAddCategoryDialog,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Створити категорію', style: TextStyle(color: Colors.white)),
      ),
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
                if (isReorderable) ...[
                  ReorderableDragStartListener(
                    index: index,
                    child: const MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Padding(
                        padding: EdgeInsets.only(right: 8.0),
                        child: Icon(Icons.drag_indicator, color: Colors.white38, size: 22),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: index > 0 ? () => _moveUp(index) : null,
                        child: Icon(
                          Icons.keyboard_arrow_up,
                          size: 18,
                          color: index > 0 ? Colors.white70 : Colors.white24,
                        ),
                      ),
                      InkWell(
                        onTap: index < _categories.length - 1 ? () => _moveDown(index) : null,
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          size: 18,
                          color: index < _categories.length - 1 ? Colors.white70 : Colors.white24,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                ],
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
                  tooltip: 'Додати підкатегорію',
                  onPressed: () => _showAddSubcategoryDialog(cat),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white70),
                  tooltip: 'Редагувати категорію (назву, іконку, колір)',
                  onPressed: () => _showEditCategoryDialog(cat),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                  tooltip: 'Видалити категорію зі списку',
                  onPressed: () => _confirmDeleteCategory(cat),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ...cat.subcategoryItems.map((subItem) {
                  final subColor = subItem.color != null && subItem.color!.isNotEmpty
                      ? ColorCatalog.fromHex(subItem.color)
                      : ColorCatalog.generateSubcategoryShades(catColor)[2];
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
                    tooltip: 'Натисніть, щоб змінити назву, іконку чи відтінок',
                    onPressed: () => _showEditSubcategoryDialog(cat, subItem),
                    onDeleted: () => _confirmDeleteSubcategory(cat, subItem.name),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 14, color: Color(0xFF818CF8)),
                  label: const Text(
                    'Підкатегорія',
                    style: TextStyle(fontSize: 11, color: Color(0xFF818CF8)),
                  ),
                  backgroundColor: const Color(0xFF1E293B),
                  side: BorderSide(color: const Color(0xFF6366F1).withOpacity(0.5), width: 0.8),
                  tooltip: 'Додати підкатегорію до «${cat.name}»',
                  onPressed: () => _showAddSubcategoryDialog(cat),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
