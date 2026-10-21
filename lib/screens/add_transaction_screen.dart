import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/transaction_item.dart';
import '../services/budget_repository_interface.dart';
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
  String _selectedAccount = 'DB Euro';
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
      _selectedAccount = tx.account.isNotEmpty ? tx.account : 'DB Euro';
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
      if (!_isEditing && _selectedCategory.isEmpty && _categories.isNotEmpty) {
        final defaultCat = _categories.firstWhere(
          (c) => _isExpense
              ? (c.name.contains('Харчові') || c.name.contains('Продукти'))
              : (c.name.contains('Дохід') || c.name.contains('Прибуток') || c.name.contains('Зарплата')),
          orElse: () => _categories.first,
        );
        _selectedCategory = defaultCat.name;
        if (defaultCat.subcategories.isNotEmpty) {
          _selectedSubcategory = defaultCat.subcategories.first;
        }
      }
      if (!_isEditing && _accounts.isNotEmpty && !_accounts.any((a) => a.name == _selectedAccount)) {
        _selectedAccount = _accounts.first.name;
      }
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

  IconData _getAccountIcon(String account) {
    if (account.contains('Гаманець')) return Icons.account_balance_wallet_outlined;
    if (account.contains('PayPal')) return Icons.payment_outlined;
    if (account.contains('Business')) return Icons.business_center_outlined;
    if (account.contains('USD')) return Icons.attach_money;
    return Icons.credit_card_outlined;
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

                    return Material(
                      color: isSelected
                          ? const Color(0xFF6366F1).withOpacity(0.2)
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
                                  ? const Color(0xFF6366F1)
                                  : (isCustom ? const Color(0xFFF59E0B) : const Color(0xFF334155)),
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _getAccountIcon(acc.name),
                                size: 22,
                                color: isSelected
                                    ? const Color(0xFF818CF8)
                                    : (isCustom ? const Color(0xFFF59E0B) : Colors.white70),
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

                                  return Container(
                                    decoration: BoxDecoration(
                                      color: isCatSelected
                                          ? const Color(0xFF312E81).withOpacity(0.4)
                                          : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isCatSelected
                                            ? const Color(0xFF6366F1)
                                            : const Color(0xFF334155),
                                        width: isCatSelected ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: Theme(
                                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                      child: ExpansionTile(
                                        initiallyExpanded: isCatSelected,
                                        leading: CircleAvatar(
                                          backgroundColor: isCatSelected
                                              ? const Color(0xFF6366F1)
                                              : const Color(0xFF1E293B),
                                          child: Icon(
                                            Icons.folder_outlined,
                                            size: 18,
                                            color: isCatSelected ? Colors.white : Colors.white70,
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
                                        children: cat.subcategories.isEmpty
                                            ? []
                                            : [
                                                Padding(
                                                  padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                                                  child: Wrap(
                                                    spacing: 8,
                                                    runSpacing: 6,
                                                    children: cat.subcategories.map((sub) {
                                                      final isSubSelected = isCatSelected && sub == _selectedSubcategory;
                                                      return ChoiceChip(
                                                        label: Text(sub),
                                                        selected: isSubSelected,
                                                        selectedColor: const Color(0xFF4F46E5),
                                                        backgroundColor: const Color(0xFF1E293B),
                                                        labelStyle: TextStyle(
                                                          fontSize: 12,
                                                          color: isSubSelected ? Colors.white : Colors.white70,
                                                          fontWeight: isSubSelected ? FontWeight.bold : FontWeight.normal,
                                                        ),
                                                        onSelected: (val) {
                                                          setState(() {
                                                            _selectedCategory = cat.name;
                                                            _selectedSubcategory = sub;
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
                await widget.repository.registerCategory(category: cat, subcategory: sub.isNotEmpty ? sub : null);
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

  Future<void> _saveTransaction() async {
    final amountVal = double.tryParse(_amountString);
    if (amountVal == null || amountVal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Будь ласка, введіть суму більше 0')),
      );
      return;
    }

    if (_selectedCategory.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Оберіть або створіть категорію')),
      );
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

  Widget _buildSelectorCard({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
    bool hasValue = true,
  }) {
    return Material(
      color: const Color(0xFF1E293B),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 62,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF334155)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Icon(icon, size: 14, color: const Color(0xFF818CF8)),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: const TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: hasValue ? Colors.white : Colors.white38,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoryDisplay = _selectedCategory.isEmpty
        ? 'Оберіть'
        : (_selectedSubcategory.isNotEmpty
            ? '$_selectedCategory • $_selectedSubcategory'
            : _selectedCategory);

    final noteDisplay = _noteController.text.trim().isEmpty
        ? 'Додати'
        : _noteController.text.trim();

    return Scaffold(
      appBar: AppBar(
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
                              // Compact Amount Display fitted snugly to font height (3x smaller height, enlarged font)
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

                              // Three Buttons Above Numpad: Account, Category, Comment
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildSelectorCard(
                                      icon: _getAccountIcon(_selectedAccount),
                                      label: 'Рахунок',
                                      value: _selectedAccount,
                                      onTap: _showAccountPicker,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildSelectorCard(
                                      icon: Icons.folder_outlined,
                                      label: 'Категорія',
                                      value: categoryDisplay,
                                      onTap: _showCategoryPicker,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildSelectorCard(
                                      icon: Icons.edit_note,
                                      label: 'Коментар',
                                      value: noteDisplay,
                                      hasValue: _noteController.text.trim().isNotEmpty,
                                      onTap: _showNoteDialog,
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

                              // Submit Button
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: _saveTransaction,
                                child: Text(
                                  _isEditing
                                      ? 'Зберегти зміни'
                                      : (_isExpense ? 'Записати витрату' : 'Записати прибуток'),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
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
    );
  }
}
