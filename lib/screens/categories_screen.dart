import 'package:flutter/material.dart';
import '../models/category_model.dart';
import '../services/budget_repository_interface.dart';

/// Screen for managing categories, subcategories, and refactoring category names across history.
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

  Future<void> _showRenameDialog(CategoryModel category) async {
    final controller = TextEditingController(text: category.name);
    final formKey = GlobalKey<FormState>();
    bool clearSubcategories = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Перейменувати категорію'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Поточна назва: ${category.name}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Нова назва',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Введіть назву';
                    if (val.trim() == category.name && !clearSubcategories) return 'Назва не змінилася';
                    return null;
                  },
                ),
                if (category.subcategories.isNotEmpty) ...[
                  const SizedBox(height: 12),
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
                          'Ця дія автоматично оновить назву категорії у списку та у всіх місяцях (.md файлах).',
                          style: TextStyle(fontSize: 12, color: Colors.amberAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
              child: const Text('Перейменувати всюди', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && mounted) {
      final newName = controller.text.trim();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Оновлюю історію файлів...'), duration: Duration(seconds: 1)),
      );

      final result = await widget.repository.refactorCategory(
        oldCategory: category.name,
        newCategory: newName,
        clearSubcategories: clearSubcategories,
      );

      await _loadCategories();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: Text(
              'Успішно! Оновлено ${result.totalRecordsUpdated} записів у ${result.totalFilesUpdated} файлах місяців.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showRenameSubcategoryDialog(CategoryModel category, String oldSubcategory) async {
    final controller = TextEditingController(text: oldSubcategory);
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Перейменувати підкатегорію'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Категорія: ${category.name}\nПоточна підкатегорія: $oldSubcategory',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Нова назва підкатегорії',
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Введіть назву';
                  if (val.trim() == oldSubcategory) return 'Назва не змінилася';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Назву буде автоматично оновлено у всіх .md файлах та списку категорій.',
                style: TextStyle(fontSize: 12, color: Colors.amberAccent),
              ),
            ],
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
            child: const Text('Перейменувати всюди', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final newSub = controller.text.trim();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Оновлюю історію...'), duration: Duration(seconds: 1)),
      );

      final result = await widget.repository.refactorCategory(
        oldCategory: category.name,
        newCategory: category.name,
        oldSubcategory: oldSubcategory,
        newSubcategory: newSub,
      );

      await _loadCategories();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            content: Text(
              'Оновлено ${result.totalRecordsUpdated} записів у ${result.totalFilesUpdated} файлах.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showAddSubcategoryDialog(CategoryModel category) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text('Додати підкатегорію до «${category.name}»'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Введіть назву нової підкатегорії:',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                autofocus: true,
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
            ],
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
    );

    if (confirmed == true && mounted) {
      final newSub = controller.text.trim();
      await widget.repository.registerCategory(
        category: category.name,
        subcategory: newSub,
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

  Future<void> _showAddCategoryDialog() async {
    final catController = TextEditingController();
    final subcatController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Нова категорія'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: catController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Назва категорії',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: subcatController,
              decoration: const InputDecoration(
                labelText: 'Підкатегорія (необов\'язково)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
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
    return Card(
      key: ValueKey(cat.name),
      margin: const EdgeInsets.only(bottom: 8),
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
                const Icon(Icons.folder_outlined, color: Color(0xFF6366F1), size: 20),
                const SizedBox(width: 8),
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
                  tooltip: 'Перейменувати категорію всюди',
                  onPressed: () => _showRenameDialog(cat),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                  tooltip: 'Видалити категорію зі списку',
                  onPressed: () => _confirmDeleteCategory(cat),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ...cat.subcategories.map((sub) {
                  return InputChip(
                    label: Text(
                      sub,
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    backgroundColor: const Color(0xFF334155),
                    deleteIcon: const Icon(Icons.close, size: 14, color: Colors.white54),
                    tooltip: 'Натисніть, щоб перейменувати підкатегорію',
                    onPressed: () => _showRenameSubcategoryDialog(cat, sub),
                    onDeleted: () => _confirmDeleteSubcategory(cat, sub),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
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
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
