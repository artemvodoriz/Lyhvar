import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/transaction_item.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../widgets/app_icon.dart';
import '../widgets/numpad_widget.dart';

/// Ergonomic transaction entry and editing screen with customizable Numpad,
/// dedicated quick-selector sheets for Account, Category, and Note, and large amount display.
class AddTransactionScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String currentMonthId;
  final TransactionItem? initialTransaction;
  final int? transactionIndex;
  final bool initialIsExpense;

  const AddTransactionScreen({
    super.key,
    required this.repository,
    required this.currentMonthId,
    this.initialTransaction,
    this.transactionIndex,
    this.initialIsExpense = true,
  });

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  bool get _isEditing => widget.initialTransaction != null;

  bool _isExpense = true;
  String _amountString = '';
  String _selectedAccount = '';
  String _selectedCategory = '';
  String _selectedSubcategory = '';
  final TextEditingController _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();

  List<CategoryModel> _categories = [];
  List<AccountModel> _accounts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final tx = widget.initialTransaction!;
      _isExpense = tx.isExpense;
      final absAmount = tx.amount.abs();
      _amountString = absAmount % 1 == 0
          ? absAmount.toInt().toString()
          : absAmount.toStringAsFixed(2);
      _selectedAccount = tx.account;
      _selectedCategory = tx.category;
      _selectedSubcategory = tx.subcategory;
      _noteController.text = tx.note;
      final parsedDate = DateTime.tryParse(tx.date);
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
    } else {
      _isExpense = widget.initialIsExpense;
    }
    _loadData();
  }

  Future<void> _loadData() async {
    final cats = await widget.repository.loadCategories();
    final accs = await widget.repository.loadAccounts();
    setState(() {
      _categories = cats;
      _accounts = accs;
      _isLoading = false;
    });
  }

  void _onNumpadPress(String key) {
    if (key == '.' && _amountString.contains('.')) return;
    if (_amountString.contains('.')) {
      final parts = _amountString.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return;
    }
    setState(() {
      _amountString += key;
    });
  }

  void _onNumpadDelete() {
    if (_amountString.isNotEmpty) {
      setState(() {
        _amountString = _amountString.substring(0, _amountString.length - 1);
      });
    }
  }

  void _onNumpadClear() {
    setState(() {
      _amountString = '';
    });
  }

  String get _currency {
    if (_selectedAccount.isEmpty) return 'EUR';
    final acc = _accounts.firstWhere(
      (a) => a.name == _selectedAccount,
      orElse: () => AccountModel(
        name: _selectedAccount,
        currency: _selectedAccount.contains('USD') ? 'USD' : 'EUR',
      ),
    );
    return acc.currency;
  }

  String _formatDate(DateTime dt) {
    const months = [
      '', 'січня', 'лютого', 'березня', 'квітня', 'травня', 'червня',
      'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня'
    ];
    const weekdays = [
      '', 'Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Нд'
    ];
    final now = DateTime.now();
    final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final isYesterday = dt.year == now.year && dt.month == now.month && dt.day == now.day - 1;

    final prefix = isToday ? 'Сьогодні' : (isYesterday ? 'Вчора' : weekdays[dt.weekday]);
    return '$prefix, ${dt.day} ${months[dt.month]} ${dt.year}';
  }

  String _getAccountIconId(String accountName) {
    if (accountName.isEmpty) return 'wallet';
    final acc = _accounts.firstWhere(
      (a) => a.name == accountName,
      orElse: () => AccountModel(name: accountName, currency: 'EUR'),
    );
    if (acc.icon != null && acc.icon!.isNotEmpty) {
      return acc.icon!;
    }
    return IconCatalog.suggestIconForName(accountName);
  }

  Color _getAccountColor(String accountName) {
    if (accountName.isEmpty) return const Color(0xFF818CF8);
    final acc = _accounts.firstWhere(
      (a) => a.name == accountName,
      orElse: () => AccountModel(name: accountName, currency: 'EUR'),
    );
    if (acc.color != null && acc.color!.isNotEmpty) {
      return ColorCatalog.fromHex(acc.color);
    }
    return ColorCatalog.suggestColorForAccount(accountName);
  }

  String _getCategoryIconId(String categoryName) {
    if (categoryName.isEmpty) return 'tag';
    final cat = _categories.firstWhere(
      (c) => c.name == categoryName,
      orElse: () => CategoryModel(name: categoryName),
    );
    if (_selectedSubcategory.isNotEmpty) {
      final sub = cat.subcategoryItems.firstWhere(
        (s) => s.name == _selectedSubcategory,
        orElse: () => SubcategoryModel(name: _selectedSubcategory),
      );
      if (sub.icon != null && sub.icon!.isNotEmpty) {
        return sub.icon!;
      }
    }
    if (cat.icon != null && cat.icon!.isNotEmpty) {
      return cat.icon!;
    }
    return IconCatalog.suggestIconForName(categoryName);
  }

  Color _getCategoryColor(String categoryName) {
    if (categoryName.isEmpty) return const Color(0xFF6366F1);
    final cat = _categories.firstWhere(
      (c) => c.name == categoryName,
      orElse: () => CategoryModel(name: categoryName),
    );
    if (_selectedSubcategory.isNotEmpty) {
      final sub = cat.subcategoryItems.firstWhere(
        (s) => s.name == _selectedSubcategory,
        orElse: () => SubcategoryModel(name: _selectedSubcategory),
      );
      if (sub.color != null && sub.color!.isNotEmpty) {
        return ColorCatalog.fromHex(sub.color);
      }
    }
    if (cat.color != null && cat.color!.isNotEmpty) {
      return ColorCatalog.fromHex(cat.color);
    }
    return ColorCatalog.suggestColorForName(categoryName);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _showAccountPicker() async {
    final displayedAccounts = List<AccountModel>.from(_accounts);
    final bool isCustomAccount = _selectedAccount.isNotEmpty &&
        !_accounts.any((a) => a.name == _selectedAccount);

    if (isCustomAccount) {
      displayedAccounts.insert(
        0,
        AccountModel(
          name: _selectedAccount,
          currency: _selectedAccount.contains('USD') ? 'USD' : 'EUR',
        ),
      );
    }

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Оберіть рахунок',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: displayedAccounts.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.25,
                  ),
                  itemBuilder: (context, i) {
                    final acc = displayedAccounts[i];
                    final isSelected = acc.name == _selectedAccount;
                    final isCustom = isCustomAccount && acc.name == _selectedAccount;
                    final currencyLabel = acc.currency == 'USD' ? 'USD (\$)' : 'EUR (€)';
                    final accColor = _getAccountColor(acc.name);
                    final accIconId = _getAccountIconId(acc.name);

                    return Material(
                      color: isSelected
                          ? accColor.withOpacity(0.2)
                          : const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          setState(() => _selectedAccount = acc.name);
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? accColor
                                  : (isCustom ? const Color(0xFFF59E0B) : const Color(0xFF334155)),
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AppIcon(
                                iconId: accIconId,
                                size: 22,
                                color: isSelected
                                    ? accColor
                                    : (isCustom ? const Color(0xFFF59E0B) : accColor.withOpacity(0.85)),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isCustom ? '${acc.name} (збережений)' : acc.name,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.0,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                  color: isCustom
                                      ? const Color(0xFFF59E0B)
                                      : (isSelected ? Colors.white : Colors.white.withOpacity(0.9)),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                currencyLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: isSelected ? const Color(0xFFA5B4FC) : Colors.white38,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCategoryPicker() async {
    String searchFilter = '';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final displayedCategories = List<CategoryModel>.from(_categories);
            final bool isCustomCategory = _selectedCategory.isNotEmpty &&
                !_categories.any((c) => c.name == _selectedCategory);

            if (isCustomCategory) {
              displayedCategories.insert(
                0,
                CategoryModel(
                  name: _selectedCategory,
                  subcategories: _selectedSubcategory.isNotEmpty ? [_selectedSubcategory] : [],
                ),
              );
            }

            final filtered = displayedCategories.where((c) {
              if (searchFilter.trim().isEmpty) return true;
              final q = searchFilter.toLowerCase();
              return c.name.toLowerCase().contains(q) ||
                  c.subcategories.any((s) => s.toLowerCase().contains(q));
            }).toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.75,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (context, scrollController) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Оберіть категорію',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _showQuickAddCategory();
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Створити нову', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        onChanged: (val) => setSheetState(() => searchFilter = val),
                        decoration: InputDecoration(
                          hintText: 'Пошук категорії або підкатегорії...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: filtered.isEmpty
                            ? const Center(
                                child: Text('Нічого не знайдено', style: TextStyle(color: Colors.white54)),
                              )
                            : ListView.separated(
                                controller: scrollController,
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final cat = filtered[index];
                                  final isCatSelected = cat.name == _selectedCategory;
                                  final isCustom = isCustomCategory && cat.name == _selectedCategory;

                                  final catColor = _getCategoryColor(cat.name);
                                  final catIconId = _getCategoryIconId(cat.name);

                                  return Container(
                                    decoration: BoxDecoration(
                                      color: isCatSelected
                                          ? catColor.withOpacity(0.18)
                                          : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isCatSelected
                                            ? catColor
                                            : catColor.withOpacity(0.25),
                                        width: isCatSelected ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: Theme(
                                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                      child: ExpansionTile(
                                        initiallyExpanded: isCatSelected,
                                        leading: CircleAvatar(
                                          backgroundColor: catColor.withOpacity(0.2),
                                          child: AppIcon(
                                            iconId: catIconId,
                                            size: 19,
                                            color: catColor,
                                          ),
                                        ),
                                        title: Text(
                                          isCustom ? '${cat.name} (збережена)' : cat.name,
                                          style: TextStyle(
                                            fontWeight: isCatSelected ? FontWeight.bold : FontWeight.w600,
                                            color: isCustom ? const Color(0xFFF59E0B) : Colors.white,
                                          ),
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            TextButton(
                                              onPressed: () {
                                                setState(() {
                                                  _selectedCategory = cat.name;
                                                  _selectedSubcategory = '';
                                                });
                                                Navigator.pop(ctx);
                                              },
                                              child: Text(
                                                isCatSelected && _selectedSubcategory.isEmpty
                                                    ? '✓ Обрано'
                                                    : 'Обрати',
                                                style: TextStyle(
                                                  color: isCatSelected
                                                      ? const Color(0xFF10B981)
                                                      : const Color(0xFF818CF8),
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            if (cat.subcategories.isNotEmpty)
                                              const Icon(Icons.expand_more, color: Colors.white54, size: 20),
                                          ],
                                        ),
                                        children: cat.subcategoryItems.isEmpty
                                            ? []
                                            : [
                                                Padding(
                                                  padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                                                  child: Wrap(
                                                    spacing: 8,
                                                    runSpacing: 6,
                                                    children: cat.subcategoryItems.map((subItem) {
                                                      final isSubSelected = isCatSelected && subItem.name == _selectedSubcategory;
                                                      final subColor = subItem.color != null && subItem.color!.isNotEmpty
                                                          ? ColorCatalog.fromHex(subItem.color)
                                                          : catColor.withOpacity(0.85);
                                                      final subIconId = subItem.icon;

                                                      return ChoiceChip(
                                                        avatar: subIconId != null && subIconId.isNotEmpty
                                                            ? AppIcon(iconId: subIconId, size: 14, color: isSubSelected ? Colors.white : subColor)
                                                            : null,
                                                        label: Text(subItem.name),
                                                        selected: isSubSelected,
                                                        selectedColor: subColor,
                                                        backgroundColor: subColor.withOpacity(0.18),
                                                        side: BorderSide(color: subColor.withOpacity(0.5)),
                                                        labelStyle: TextStyle(
                                                          fontSize: 12,
                                                          color: isSubSelected ? Colors.white : Colors.white.withOpacity(0.9),
                                                          fontWeight: isSubSelected ? FontWeight.bold : FontWeight.normal,
                                                        ),
                                                        onSelected: (val) {
                                                          setState(() {
                                                            _selectedCategory = cat.name;
                                                            _selectedSubcategory = subItem.name;
                                                          });
                                                          Navigator.pop(ctx);
                                                        },
                                                      );
                                                    }).toList(),
                                                  ),
                                                ),
                                              ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _showNoteDialog() async {
    final noteCtrl = TextEditingController(text: _noteController.text);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Коментар / Примітка'),
        content: TextField(
          controller: noteCtrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'наприклад: Kaufland, продукти Ванді, подарунок...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          if (_noteController.text.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() => _noteController.clear());
                Navigator.pop(ctx);
              },
              child: const Text('Очистити', style: TextStyle(color: Colors.redAccent)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Скасувати'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
            onPressed: () {
              setState(() => _noteController.text = noteCtrl.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('Зберегти', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _showQuickAddCategory() async {
    final catController = TextEditingController();
    final subcatController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Створити нову категорію'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: catController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Назва категорії'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: subcatController,
              decoration: const InputDecoration(labelText: 'Підкатегорія (необов\'язково)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Скасувати')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
            onPressed: () async {
              final cat = catController.text.trim();
              final sub = subcatController.text.trim();
              if (cat.isNotEmpty) {
                final assignedColor = ColorCatalog.baseColors[_categories.length % ColorCatalog.baseColors.length];
                await widget.repository.registerCategory(
                  category: cat,
                  subcategory: sub.isNotEmpty ? sub : null,
                  icon: IconCatalog.suggestIconForName(cat),
                  color: assignedColor,
                  subcategoryIcon: sub.isNotEmpty ? IconCatalog.suggestIconForName(sub) : null,
                  subcategoryColor: sub.isNotEmpty
                      ? ColorCatalog.toHex(ColorCatalog.generateSubcategoryShades(ColorCatalog.fromHex(assignedColor))[2])
                      : null,
                );
                await _loadData();
                setState(() {
                  _selectedCategory = cat;
                  _selectedSubcategory = sub;
                });
                if (mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Зберегти', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteTransaction() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Видалити запис?'),
        content: Text(
          'Ви дійсно бажаєте видалити цей запис:\n\n${widget.initialTransaction?.date} | ${widget.initialTransaction?.category} | ${widget.initialTransaction?.amount.toStringAsFixed(2)} €?',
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
      await widget.repository.deleteTransaction(
        monthId: widget.currentMonthId,
        transactionIndex: widget.transactionIndex ?? 0,
        transaction: widget.initialTransaction!,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFFEF4444),
            content: Text('Запис видалено.'),
          ),
        );
        Navigator.pop(context, true);
      }
    }
  }

  void _showError(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFEF4444),
        duration: const Duration(seconds: 4),
        content: Text(message),
        action: action,
      ),
    );
  }

  void _handleBack() {
    final amountVal = double.tryParse(_amountString);
    final hasAccount = _selectedAccount.trim().isNotEmpty;
    final hasCategory = _selectedCategory.trim().isNotEmpty;

    // Block exit if amount is entered but account or category is missing
    if (amountVal != null && amountVal > 0 && (!hasAccount || !hasCategory)) {
      String missing = '';
      if (!hasAccount && !hasCategory) {
        missing = 'рахунок та категорію';
      } else if (!hasAccount) {
        missing = 'рахунок';
      } else {
        missing = 'категорію';
      }

      _showError(
        'Додайте $missing!',
        action: SnackBarAction(
          label: 'Скасувати запис',
          textColor: Colors.white,
          onPressed: () => Navigator.pop(context, false),
        ),
      );
      return;
    }

    Navigator.pop(context, false);
  }

  Future<void> _saveTransaction() async {
    final amountVal = double.tryParse(_amountString);
    if (amountVal == null || amountVal <= 0) {
      _showError('Введіть суму більше 0');
      return;
    }

    final hasAccount = _selectedAccount.trim().isNotEmpty;
    final hasCategory = _selectedCategory.trim().isNotEmpty;

    if (!hasAccount && !hasCategory) {
      _showError('Додайте рахунок та категорію');
      return;
    }

    if (!hasAccount) {
      _showError('Додайте рахунок');
      return;
    }

    if (!hasCategory) {
      _showError('Додайте категорію');
      return;
    }

    final finalAmount = _isExpense ? -amountVal : amountVal;
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);

    final tx = TransactionItem(
      date: dateStr,
      category: _selectedCategory,
      subcategory: _selectedSubcategory,
      note: _noteController.text.trim(),
      account: _selectedAccount,
      amount: finalAmount,
      currency: _currency,
    );

    if (_isEditing) {
      await widget.repository.updateTransaction(
        monthId: widget.currentMonthId,
        transactionIndex: widget.transactionIndex ?? 0,
        oldTransaction: widget.initialTransaction!,
        newTransaction: tx,
      );
    } else {
      final monthId = DateFormat('yyyy-MM').format(_selectedDate);
      await widget.repository.addTransaction(monthId: monthId, transaction: tx);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF10B981),
          content: Text(_isEditing
              ? 'Оновлено: $_selectedCategory (${finalAmount.toStringAsFixed(2)} $_currency)'
              : 'Збережено: $_selectedCategory (${finalAmount.toStringAsFixed(2)} $_currency)'),
        ),
      );
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _handleBack,
          ),
          title: Text(_isEditing
              ? 'Редагувати запис'
              : (_isExpense ? 'Нова витрата' : 'Новий прибуток')),
          actions: [
            if (_isEditing)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'Видалити запис',
                onPressed: _confirmDeleteTransaction,
              ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: IntrinsicHeight(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Compact Amount Display fitted snugly to font height
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: _isExpense
                                          ? const Color(0xFFEF4444).withOpacity(0.4)
                                          : const Color(0xFF10B981).withOpacity(0.4),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text(
                                            _amountString.isEmpty ? '0' : _amountString,
                                            style: TextStyle(
                                              fontSize: 78,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: -1,
                                              color: _isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            _currency == 'EUR' ? '€' : '\$',
                                            style: TextStyle(
                                              fontSize: 38,
                                              fontWeight: FontWeight.bold,
                                              color: _isExpense
                                                  ? const Color(0xFFEF4444).withOpacity(0.8)
                                                  : const Color(0xFF10B981).withOpacity(0.8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                // 3-Line Summary Card Under Amount Display: Account, Category, Comment
                                Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: const Color(0xFF334155), width: 1),
                                  ),
                                  child: Column(
                                    children: [
                                      // Row 1: Selected Account
                                      InkWell(
                                        onTap: _showAccountPicker,
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 6),
                                          child: Row(
                                            children: [
                                              AppIcon(
                                                iconId: _selectedAccount.isNotEmpty
                                                    ? _getAccountIconId(_selectedAccount)
                                                    : null,
                                                fallback: Icons.account_balance_wallet_outlined,
                                                size: 24,
                                                color: _selectedAccount.isNotEmpty
                                                    ? _getAccountColor(_selectedAccount)
                                                    : const Color(0xFFFBBF24),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text(
                                                  _selectedAccount.isNotEmpty
                                                      ? _selectedAccount
                                                      : 'Оберіть рахунок',
                                                  style: TextStyle(
                                                    fontSize: 16.5,
                                                    fontWeight: _selectedAccount.isNotEmpty
                                                        ? FontWeight.w600
                                                        : FontWeight.bold,
                                                    color: _selectedAccount.isNotEmpty
                                                        ? Colors.white
                                                        : const Color(0xFFFBBF24),
                                                  ),
                                                ),
                                              ),
                                              if (_selectedAccount.isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: _getAccountColor(_selectedAccount).withOpacity(0.18),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    _currency,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold,
                                                      color: _getAccountColor(_selectedAccount),
                                                    ),
                                                  ),
                                                )
                                              else
                                                const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                            ],
                                          ),
                                        ),
                                      ),

                                      const Divider(color: Color(0xFF334155), height: 12),

                                      // Row 2: Selected Category
                                      InkWell(
                                        onTap: _showCategoryPicker,
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 6),
                                          child: Row(
                                            children: [
                                              AppIcon(
                                                iconId: _selectedCategory.isNotEmpty
                                                    ? _getCategoryIconId(_selectedCategory)
                                                    : null,
                                                fallback: Icons.category_outlined,
                                                size: 24,
                                                color: _selectedCategory.isNotEmpty
                                                    ? _getCategoryColor(_selectedCategory)
                                                    : const Color(0xFFFBBF24),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        _selectedCategory.isNotEmpty
                                                            ? _selectedCategory
                                                            : 'Оберіть категорію',
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 16.5,
                                                          fontWeight: _selectedCategory.isNotEmpty
                                                              ? FontWeight.w600
                                                              : FontWeight.bold,
                                                          color: _selectedCategory.isNotEmpty
                                                              ? Colors.white
                                                              : const Color(0xFFFBBF24),
                                                        ),
                                                      ),
                                                    ),
                                                    if (_selectedSubcategory.isNotEmpty) ...[
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                        decoration: BoxDecoration(
                                                          color: _getCategoryColor(_selectedCategory).withOpacity(0.2),
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(
                                                            color: _getCategoryColor(_selectedCategory).withOpacity(0.4),
                                                          ),
                                                        ),
                                                        child: Text(
                                                          _selectedSubcategory,
                                                          style: TextStyle(
                                                            fontSize: 12.5,
                                                            color: _getCategoryColor(_selectedCategory),
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
                                            ],
                                          ),
                                        ),
                                      ),

                                      // Row 3: Comment (Only if comment is added!)
                                      if (_noteController.text.trim().isNotEmpty) ...[
                                        const Divider(color: Color(0xFF334155), height: 12),
                                        InkWell(
                                          onTap: _showNoteDialog,
                                          borderRadius: BorderRadius.circular(8),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 6),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.chat_bubble_outline,
                                                  size: 20,
                                                  color: Color(0xFF818CF8),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Text(
                                                    _noteController.text.trim(),
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 14.5,
                                                      color: Colors.white70,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                                IconButton(
                                                  icon: const Icon(Icons.close, size: 18, color: Colors.white38),
                                                  padding: EdgeInsets.zero,
                                                  constraints: const BoxConstraints(),
                                                  onPressed: () => setState(() => _noteController.clear()),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                const Spacer(),

                                // Date Selector Bar with Day Step Buttons
                                Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: const Color(0xFF334155)),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.chevron_left, size: 22, color: Colors.white70),
                                        tooltip: 'Попередній день',
                                        onPressed: () {
                                          setState(() {
                                            _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                                          });
                                        },
                                      ),
                                      Expanded(
                                        child: InkWell(
                                          onTap: _pickDate,
                                          borderRadius: BorderRadius.circular(8),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                const Icon(Icons.calendar_today_outlined, size: 16, color: Color(0xFF818CF8)),
                                                const SizedBox(width: 8),
                                                Text(
                                                  _formatDate(_selectedDate),
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.chevron_right, size: 22, color: Colors.white70),
                                        tooltip: 'Наступний день',
                                        onPressed: () {
                                          setState(() {
                                            _selectedDate = _selectedDate.add(const Duration(days: 1));
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 10),

                                // Three Icon-Only Action Buttons: Account, Category, Comment
                                Row(
                                  children: [
                                    // Account Icon Button
                                    Expanded(
                                      child: Material(
                                        color: const Color(0xFF1E293B),
                                        borderRadius: BorderRadius.circular(12),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(12),
                                          onTap: _showAccountPicker,
                                          child: Container(
                                            height: 52,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: _selectedAccount.isNotEmpty
                                                    ? _getAccountColor(_selectedAccount).withOpacity(0.5)
                                                    : const Color(0xFF334155),
                                                width: _selectedAccount.isNotEmpty ? 1.5 : 1,
                                              ),
                                            ),
                                            child: Center(
                                              child: AppIcon(
                                                iconId: _selectedAccount.isNotEmpty
                                                    ? _getAccountIconId(_selectedAccount)
                                                    : null,
                                                fallback: Icons.account_balance_wallet_outlined,
                                                size: 24,
                                                color: _selectedAccount.isNotEmpty
                                                    ? _getAccountColor(_selectedAccount)
                                                    : Colors.white54,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Category Icon Button
                                    Expanded(
                                      child: Material(
                                        color: const Color(0xFF1E293B),
                                        borderRadius: BorderRadius.circular(12),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(12),
                                          onTap: _showCategoryPicker,
                                          child: Container(
                                            height: 52,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: _selectedCategory.isNotEmpty
                                                    ? _getCategoryColor(_selectedCategory).withOpacity(0.5)
                                                    : const Color(0xFF334155),
                                                width: _selectedCategory.isNotEmpty ? 1.5 : 1,
                                              ),
                                            ),
                                            child: Center(
                                              child: AppIcon(
                                                iconId: _selectedCategory.isNotEmpty
                                                    ? _getCategoryIconId(_selectedCategory)
                                                    : null,
                                                fallback: Icons.category_outlined,
                                                size: 24,
                                                color: _selectedCategory.isNotEmpty
                                                    ? _getCategoryColor(_selectedCategory)
                                                    : Colors.white54,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Comment / Note Icon Button
                                    Expanded(
                                      child: Material(
                                        color: const Color(0xFF1E293B),
                                        borderRadius: BorderRadius.circular(12),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(12),
                                          onTap: _showNoteDialog,
                                          child: Container(
                                            height: 52,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: _noteController.text.trim().isNotEmpty
                                                    ? const Color(0xFF818CF8).withOpacity(0.6)
                                                    : const Color(0xFF334155),
                                                width: _noteController.text.trim().isNotEmpty ? 1.5 : 1,
                                              ),
                                            ),
                                            child: Center(
                                              child: Icon(
                                                _noteController.text.trim().isNotEmpty
                                                    ? Icons.chat_bubble
                                                    : Icons.chat_bubble_outline,
                                                size: 22,
                                                color: _noteController.text.trim().isNotEmpty
                                                    ? const Color(0xFF818CF8)
                                                    : Colors.white54,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 10),

                                // Numpad at the bottom
                                NumpadWidget(
                                  onKeyPress: _onNumpadPress,
                                  onDelete: _onNumpadDelete,
                                  onClear: _onNumpadClear,
                                ),

                                const SizedBox(height: 10),

                                // Submit Button (Larger height matching numpad buttons)
                                SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                                      elevation: 3,
                                    ),
                                    onPressed: _saveTransaction,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          _isExpense ? Icons.remove_circle_outline : Icons.add_circle_outline,
                                          size: 22,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _isEditing
                                              ? 'Зберегти зміни'
                                              : (_isExpense ? 'Записати витрату' : 'Записати прибуток'),
                                          style: const TextStyle(
                                            fontSize: 17.5,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.3,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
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
    );
  }
}
