import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../services/localization_service.dart';
import '../widgets/app_icon.dart';
import '../widgets/metal_background.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/numpad_widget.dart';
import '../widgets/vfd_display.dart';
import '../widgets/button_dot_grid.dart';
import '../widgets/custom_business_switch.dart';
import '../widgets/app_dialog.dart';
import '../widgets/sentence_capitalization_formatter.dart';
import '../services/app_haptics.dart';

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

class _AddTransactionScreenState extends State<AddTransactionScreen> with SingleTickerProviderStateMixin {
  bool get _isEditing => widget.initialTransaction != null;

  bool _isExpense = true;
  String _amountString = '';
  String _selectedAccount = '';
  String _selectedCategory = '';
  String _selectedSubcategory = '';
  final TextEditingController _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isBusiness = false;
  int _businessPercent = 100;

  List<CategoryModel> _categories = [];
  List<AccountModel> _accounts = [];
  bool _isLoading = true;

  late final AnimationController _blinkController;
  late final Animation<double> _blinkAnimation;
  bool _highlightAccount = false;
  bool _highlightCategory = false;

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
      if (tx.businessPercent != null) {
        _isBusiness = tx.businessPercent! > 0;
        _businessPercent = tx.businessPercent! > 0 ? tx.businessPercent! : 100;
      } else {
        _isBusiness = false;
        _businessPercent = 100;
      }
      final parsedDate = DateTime.tryParse(tx.date);
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
    } else {
      _isExpense = widget.initialIsExpense;
    }
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _blinkAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.2).chain(CurveTween(curve: Curves.easeInOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 0.2, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 25),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeIn)), weight: 25),
    ]).animate(_blinkController);
    _blinkController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            _highlightAccount = false;
            _highlightCategory = false;
          });
        }
      }
    });
    _loadData();
  }

  @override
  void dispose() {
    _blinkController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _triggerMissingHighlight({required bool account, required bool category}) {
    setState(() {
      _highlightAccount = account;
      _highlightCategory = category;
    });
    _blinkController.forward(from: 0.0);
  }

  MonthlyBudget? _monthlyBudget;

  Future<void> _loadData() async {
    final cats = await widget.repository.loadCategories();
    final accs = await widget.repository.loadAccounts();
    final monthId = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    MonthlyBudget? budget;
    try {
      budget = await widget.repository.loadMonth(monthId);
    } catch (_) {
      budget = null;
    }
    if (mounted) {
      setState(() {
        _categories = cats;
        _accounts = accs;
        _monthlyBudget = budget;
        _isLoading = false;
        if (_isEditing && widget.initialTransaction?.businessPercent == null) {
          final currentAcc = accs.firstWhere(
            (a) => a.name == _selectedAccount,
            orElse: () => AccountModel(name: _selectedAccount),
          );
          if (currentAcc.isBusiness) {
            _isBusiness = true;
          }
        }
      });
    }
  }

  void _onDateChanged(DateTime newDate) {
    final oldMonth = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}';
    final newMonth = '${newDate.year}-${newDate.month.toString().padLeft(2, '0')}';
    setState(() {
      _selectedDate = newDate;
    });
    if (oldMonth != newMonth) {
      widget.repository.loadMonth(newMonth).then((b) {
        if (mounted) {
          setState(() => _monthlyBudget = b);
        }
      }).catchError((_) {});
    }
  }

  double _getProjectedAccountBalance() {
    if (_selectedAccount.isEmpty) return 0.0;
    final balances = _monthlyBudget?.closingBalances ?? {};
    double baseBalance = balances[_selectedAccount] ?? 0.0;

    if (_isEditing && widget.initialTransaction != null) {
      if (widget.initialTransaction!.account == _selectedAccount) {
        baseBalance -= widget.initialTransaction!.amount;
      }
    }

    final double enteredAmount = double.tryParse(_amountString) ?? 0.0;
    final double delta = _isExpense ? -enteredAmount : enteredAmount;

    return baseBalance + delta;
  }

  String get _currencySymbol {
    return _currency == 'USD' ? '\$' : '€';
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
    return const Color(0xFF38BDF8);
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
    return _isExpense ? ColorCatalog.expenseColor : ColorCatalog.incomeColor;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      _onDateChanged(picked);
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
                          setState(() {
                            _selectedAccount = acc.name;
                            _highlightAccount = false;
                            if (!_isEditing) {
                              _isBusiness = acc.isBusiness;
                              if (acc.isBusiness) {
                                _businessPercent = 100;
                              }
                            }
                          });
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
            final displayedCategories = List<CategoryModel>.from(
              _categories.where((c) => c.isIncome == !_isExpense),
            );
            final bool isCustomCategory = _selectedCategory.isNotEmpty &&
                !displayedCategories.any((c) => c.name == _selectedCategory);

            if (isCustomCategory) {
              displayedCategories.insert(
                0,
                CategoryModel(
                  name: _selectedCategory,
                  isIncome: !_isExpense,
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
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: const [SentenceCapitalizationFormatter()],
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
                                                  _highlightCategory = false;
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
                                                      final subColor = catColor;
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
                                                            _highlightCategory = false;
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
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        title: Center(
          child: Text(
            'comment'.tr(),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: noteCtrl,
            autofocus: true,
            minLines: 5,
            maxLines: 5,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: const [SentenceCapitalizationFormatter()],
            style: const TextStyle(color: Colors.white, fontSize: 15),
            buildCounter: (context, {required currentLength, required isFocused, maxLength}) => Text(
              '$currentLength / $maxLength',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            decoration: AppDialog.inputDecoration(
              hintText: 'enter_comment'.tr(),
              focusedBorderColor: const Color(0xFF818CF8),
            ),
          ),
        ),
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx),
          ),
          AppDialog.primaryButton(
            text: 'done'.tr(),
            backgroundColor: const Color(0xFF818CF8),
            onPressed: () {
              final cleanText = noteCtrl.text.replaceAll('\r', '').replaceAll('\n', ' ').trim();
              setState(() => _noteController.text = cleanText);
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPercentButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          AppHaptics.buttonClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          height: 28,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF10B981) : const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? const Color(0xFF34D399) : const Color(0xFF334155),
              width: 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF10B981).withOpacity(0.35),
                      blurRadius: 4,
                      spreadRadius: 0.5,
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white70,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  void _showCustomPercentDialog() {
    final controller = TextEditingController(text: _businessPercent.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        title: const Center(
          child: Text(
            'Частка для бізнесу (%)',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          decoration: AppDialog.inputDecoration(
            hintText: 'Введіть % (1 - 100)',
            suffixText: '%',
            focusedBorderColor: AppDialog.businessColor,
          ),
          onSubmitted: (_) {
            final val = int.tryParse(controller.text.trim());
            if (val != null && val > 0 && val <= 100) {
              setState(() => _businessPercent = val);
            }
            Navigator.pop(ctx);
          },
        ),
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx),
          ),
          AppDialog.primaryButton(
            text: 'save'.tr(),
            backgroundColor: AppDialog.businessColor,
            onPressed: () {
              final val = int.tryParse(controller.text.trim());
              if (val != null && val > 0 && val <= 100) {
                setState(() => _businessPercent = val);
              }
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showQuickAddCategory() async {
    final catController = TextEditingController();
    final subcatController = TextEditingController();
    final currentColor = !_isExpense ? const Color(0xFF10B981) : const Color(0xFFEF4444);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        title: Center(
          child: Text(
            !_isExpense ? 'new_income_category'.tr() : 'new_expense_category'.tr(),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: catController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [SentenceCapitalizationFormatter()],
              style: const TextStyle(color: Colors.white, fontSize: 15),
              decoration: AppDialog.inputDecoration(
                hintText: 'category_name'.tr(),
                focusedBorderColor: currentColor,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: subcatController,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [SentenceCapitalizationFormatter()],
              style: const TextStyle(color: Colors.white, fontSize: 15),
              decoration: AppDialog.inputDecoration(
                hintText: 'subcategory_name'.tr(),
                focusedBorderColor: currentColor,
              ),
            ),
          ],
        ),
        actions: [
          AppDialog.cancelButton(
            onPressed: () => Navigator.pop(ctx),
          ),
          AppDialog.primaryButton(
            text: 'create'.tr(),
            backgroundColor: currentColor,
            onPressed: () async {
              final cat = catController.text.trim();
              final sub = subcatController.text.trim();
              if (cat.isNotEmpty) {
                final standardHex = ColorCatalog.hexForCategory(isIncome: !_isExpense);
                await widget.repository.registerCategory(
                  category: cat,
                  subcategory: sub.isNotEmpty ? sub : null,
                  icon: IconCatalog.suggestIconForName(cat),
                  color: standardHex,
                  subcategoryIcon: sub.isNotEmpty ? IconCatalog.suggestIconForName(sub) : null,
                  subcategoryColor: sub.isNotEmpty ? standardHex : null,
                  isIncome: !_isExpense,
                );
                await _loadData();
                setState(() {
                  _selectedCategory = cat;
                  _selectedSubcategory = sub;
                });
                if (mounted) Navigator.pop(ctx);
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteTransaction() async {
    final confirmed = await ConfirmDeleteDialog.show(
      context,
      title: 'delete_tx_confirm'.tr(),
    );

    if (confirmed == true && mounted) {
      await widget.repository.deleteTransaction(
        monthId: widget.currentMonthId,
        transactionIndex: widget.transactionIndex ?? 0,
        transaction: widget.initialTransaction!,
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  Future<void> _saveTransaction() async {
    final amountVal = double.tryParse(_amountString);
    if (amountVal == null || amountVal <= 0) {
      return;
    }

    final hasAccount = _selectedAccount.trim().isNotEmpty;
    final hasCategory = _selectedCategory.trim().isNotEmpty;

    if (!hasAccount || !hasCategory) {
      _triggerMissingHighlight(account: !hasAccount, category: !hasCategory);
      return;
    }

    final finalAmount = _isExpense ? -amountVal : amountVal;
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);

    final selectedAccModel = _accounts.firstWhere(
      (a) => a.name == _selectedAccount,
      orElse: () => AccountModel(name: _selectedAccount, currency: _currency),
    );

    final int? finalBusinessPercent;
    if (_isBusiness) {
      finalBusinessPercent = _businessPercent > 0 ? _businessPercent : 100;
    } else if (selectedAccModel.isBusiness ||
        (_isEditing &&
            ((widget.initialTransaction?.businessPercent != null && widget.initialTransaction!.businessPercent! > 0) ||
                _accounts.any((a) => a.name == widget.initialTransaction?.account && a.isBusiness)))) {
      finalBusinessPercent = 0;
    } else {
      finalBusinessPercent = null;
    }

    final tx = TransactionItem(
      date: dateStr,
      category: _selectedCategory,
      subcategory: _selectedSubcategory,
      note: _noteController.text.trim(),
      account: _selectedAccount,
      amount: finalAmount,
      currency: _currency,
      businessPercent: finalBusinessPercent,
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
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, false);
      },
      child: MetalBackground(
        child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, false),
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
                  padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 12.0),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final double projectedBalance = _getProjectedAccountBalance();
                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: IntrinsicHeight(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Top Date Selector Bar with Day Step Buttons
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.chevron_left),
                                      tooltip: 'Попередній день',
                                      onPressed: () {
                                        _onDateChanged(_selectedDate.subtract(const Duration(days: 1)));
                                      },
                                    ),
                                    InkWell(
                                      onTap: _pickDate,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.calendar_today_outlined, size: 18, color: Color(0xFF818CF8)),
                                            const SizedBox(width: 8),
                                            Text(
                                              _formatDate(_selectedDate),
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.chevron_right),
                                      tooltip: 'Наступний день',
                                      onPressed: () {
                                        _onDateChanged(_selectedDate.add(const Duration(days: 1)));
                                      },
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 6),

                                // Amount Display Card with Projected Account Balance
                                Card(
                                  elevation: 0,
                                  color: const Color(0xFF090D16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: (_isExpense
                                              ? const Color(0xFFEF4444)
                                              : const Color(0xFF10B981))
                                          .withOpacity(0.35),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: (_isExpense
                                                  ? const Color(0xFFEF4444)
                                                  : const Color(0xFF10B981))
                                              .withOpacity(0.12),
                                          blurRadius: 24,
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 30.0),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.center,
                                          child: VfdDisplay.fixed(
                                            value: _amountString,
                                            fontSize: 72,
                                            fontWeight: FontWeight.normal,
                                            letterSpacing: 2.0,
                                            alignment: Alignment.center,
                                            color: _isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        SizedBox(
                                          height: 28,
                                          child: Center(
                                            child: _selectedAccount.isEmpty
                                                ? InkWell(
                                                    onTap: _showAccountPicker,
                                                    borderRadius: BorderRadius.circular(6),
                                                    child: const Padding(
                                                      padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                                                      child: Text(
                                                        'Рахунок не обрано',
                                                        style: TextStyle(
                                                          color: Colors.white54,
                                                          fontSize: 17,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                : Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    crossAxisAlignment: CrossAxisAlignment.center,
                                                    children: [
                                                      Icon(
                                                        _isExpense ? Icons.south_east : Icons.north_east,
                                                        size: 20,
                                                        color: _isExpense
                                                            ? const Color(0xFFEF4444)
                                                            : const Color(0xFF10B981),
                                                        shadows: VfdDisplay.createSublineGlow(
                                                          _isExpense
                                                              ? const Color(0xFFEF4444)
                                                              : const Color(0xFF10B981),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        '${projectedBalance.toStringAsFixed(2)} $_currencySymbol',
                                                        style: TextStyle(
                                                          color: _isExpense
                                                              ? const Color(0xFFEF4444)
                                                              : const Color(0xFF10B981),
                                                          fontWeight: FontWeight.w700,
                                                          fontSize: 20,
                                                          shadows: VfdDisplay.createSublineGlow(
                                                            _isExpense
                                                                ? const Color(0xFFEF4444)
                                                                : const Color(0xFF10B981),
                                                          ),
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
                                      // Row 1: Selected Account (gentle red blink when missing)
                                      AnimatedBuilder(
                                        animation: _blinkAnimation,
                                        builder: (context, child) {
                                          final t = _highlightAccount ? _blinkAnimation.value : 0.0;
                                          final rowBg = t > 0
                                              ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                                              : Colors.transparent;
                                          final borderColor = t > 0
                                              ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                                              : Colors.transparent;
                                          return Container(
                                            decoration: BoxDecoration(
                                              color: rowBg,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: borderColor,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: child,
                                          );
                                        },
                                        child: InkWell(
                                          onTap: _showAccountPicker,
                                          borderRadius: BorderRadius.circular(8),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                                            child: Row(
                                              children: [
                                                AnimatedBuilder(
                                                  animation: _blinkAnimation,
                                                  builder: (context, _) {
                                                    final t = _highlightAccount ? _blinkAnimation.value : 0.0;
                                                    final fallbackColor = t > 0
                                                        ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                                        : const Color(0xFFFBBF24);
                                                    return AppIcon(
                                                      iconId: _selectedAccount.isNotEmpty
                                                          ? _getAccountIconId(_selectedAccount)
                                                          : null,
                                                      fallback: Icons.account_balance_wallet_outlined,
                                                      size: 24,
                                                      color: _selectedAccount.isNotEmpty
                                                          ? _getAccountColor(_selectedAccount)
                                                          : fallbackColor,
                                                    );
                                                  },
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: AnimatedBuilder(
                                                    animation: _blinkAnimation,
                                                    builder: (context, _) {
                                                      final t = _highlightAccount ? _blinkAnimation.value : 0.0;
                                                      final textColor = _selectedAccount.isNotEmpty
                                                          ? Colors.white
                                                          : (t > 0
                                                              ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                                              : const Color(0xFFFBBF24));
                                                      return Text(
                                                        _selectedAccount.isNotEmpty
                                                            ? _selectedAccount
                                                            : 'Оберіть рахунок',
                                                        style: TextStyle(
                                                          fontSize: 16.5,
                                                          fontWeight: _selectedAccount.isNotEmpty
                                                              ? FontWeight.w600
                                                              : FontWeight.bold,
                                                          color: textColor,
                                                        ),
                                                      );
                                                    },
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
                                      ),

                                      const Divider(color: Color(0xFF334155), height: 12),

                                      // Row 2: Selected Category (gentle red blink when missing)
                                      AnimatedBuilder(
                                        animation: _blinkAnimation,
                                        builder: (context, child) {
                                          final t = _highlightCategory ? _blinkAnimation.value : 0.0;
                                          final rowBg = t > 0
                                              ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)
                                              : Colors.transparent;
                                          final borderColor = t > 0
                                              ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.75), t)!
                                              : Colors.transparent;
                                          return Container(
                                            decoration: BoxDecoration(
                                              color: rowBg,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: borderColor,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: child,
                                          );
                                        },
                                        child: InkWell(
                                          onTap: _showCategoryPicker,
                                          borderRadius: BorderRadius.circular(8),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4.5, horizontal: 8),
                                            child: Row(
                                              children: [
                                                AnimatedBuilder(
                                                  animation: _blinkAnimation,
                                                  builder: (context, _) {
                                                    final t = _highlightCategory ? _blinkAnimation.value : 0.0;
                                                    final fallbackColor = t > 0
                                                        ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                                        : const Color(0xFFFBBF24);
                                                    return AppIcon(
                                                      iconId: _selectedCategory.isNotEmpty
                                                          ? _getCategoryIconId(_selectedCategory)
                                                          : null,
                                                      fallback: Icons.category_outlined,
                                                      size: 24,
                                                      color: _selectedCategory.isNotEmpty
                                                          ? _getCategoryColor(_selectedCategory)
                                                          : fallbackColor,
                                                    );
                                                  },
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Row(
                                                    children: [
                                                      Flexible(
                                                        child: AnimatedBuilder(
                                                          animation: _blinkAnimation,
                                                          builder: (context, _) {
                                                            final t = _highlightCategory ? _blinkAnimation.value : 0.0;
                                                            final textColor = _selectedCategory.isNotEmpty
                                                                ? Colors.white
                                                                : (t > 0
                                                                    ? Color.lerp(const Color(0xFFFBBF24), const Color(0xFFF87171), t)!
                                                                    : const Color(0xFFFBBF24));
                                                            return Text(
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
                                                                color: textColor,
                                                              ),
                                                            );
                                                          },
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
                                      ),

                                      // Row 3: Business Allocation (PRO)
                                      const Divider(color: Color(0xFF334155), height: 6, thickness: 1),
                                      Container(
                                        decoration: BoxDecoration(
                                          color: Colors.transparent,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.transparent, width: 1.5),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            InkWell(
                                              onTap: () {
                                                setState(() {
                                                  _isBusiness = !_isBusiness;
                                                  if (_isBusiness && _businessPercent == 0) _businessPercent = 100;
                                                });
                                              },
                                              borderRadius: BorderRadius.circular(8),
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 6),
                                                child: Row(
                                                  children: [
                                                    SizedBox(
                                                      width: 24,
                                                      height: 24,
                                                      child: Center(
                                                        child: Icon(
                                                          Icons.work_outline,
                                                          size: 20,
                                                          color: _isBusiness ? const Color(0xFF10B981) : Colors.white38,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: Text(
                                                        'Для бізнесу / податкової',
                                                        style: TextStyle(
                                                          fontSize: 14.5,
                                                          fontWeight: _isBusiness ? FontWeight.w600 : FontWeight.w500,
                                                          color: _isBusiness ? Colors.white : Colors.white60,
                                                        ),
                                                      ),
                                                    ),
                                                    CustomBusinessSwitch(
                                                      value: _isBusiness,
                                                      onChanged: (val) {
                                                        setState(() {
                                                          _isBusiness = val;
                                                          if (val && _businessPercent == 0) _businessPercent = 100;
                                                        });
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            if (_isBusiness) ...[
                                              const SizedBox(height: 6),
                                              Padding(
                                                padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                                                child: Center(
                                                  child: ConstrainedBox(
                                                    constraints: const BoxConstraints(maxWidth: 320),
                                                    child: Row(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      children: [
                                                        for (final pct in [100, 50, 30]) ...[
                                                          Expanded(
                                                            child: _buildPercentButton(
                                                              label: '$pct%',
                                                              isSelected: _businessPercent == pct,
                                                              onTap: () {
                                                                setState(() => _businessPercent = pct);
                                                              },
                                                            ),
                                                          ),
                                                          const SizedBox(width: 8),
                                                        ],
                                                        Expanded(
                                                          child: _buildPercentButton(
                                                            label: (_businessPercent != 100 && _businessPercent != 50 && _businessPercent != 30)
                                                                ? '$_businessPercent%'
                                                                : '...%',
                                                            isSelected: (_businessPercent != 100 && _businessPercent != 50 && _businessPercent != 30),
                                                            onTap: () => _showCustomPercentDialog(),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),

                                      // Row 4: Comment (Only if comment is added, always last!)
                                      if (_noteController.text.trim().isNotEmpty) ...[
                                        const Divider(color: Color(0xFF334155), height: 6, thickness: 1),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: Colors.transparent,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: Colors.transparent, width: 1.5),
                                          ),
                                          child: InkWell(
                                            onTap: _showNoteDialog,
                                            borderRadius: BorderRadius.circular(8),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 6),
                                              child: Row(
                                                children: [
                                                  const SizedBox(
                                                    width: 24,
                                                    height: 24,
                                                    child: Center(
                                                      child: Icon(
                                                        Icons.chat_bubble_outline,
                                                        size: 20,
                                                        color: Color(0xFF818CF8),
                                                      ),
                                                    ),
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
                                                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                                    onPressed: () => setState(() => _noteController.clear()),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                const Spacer(),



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
                                          child: AnimatedBuilder(
                                            animation: _blinkAnimation,
                                            builder: (context, _) {
                                              final t = _highlightAccount ? _blinkAnimation.value : 0.0;
                                              final borderColor = _selectedAccount.isNotEmpty
                                                  ? _getAccountColor(_selectedAccount).withOpacity(0.5)
                                                  : (t > 0.05
                                                      ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withOpacity(0.85), t)!
                                                      : const Color(0xFF334155));
                                              final bgColor = t > 0
                                                  ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)!
                                                  : Colors.transparent;

                                              return Container(
                                                height: 52,
                                                decoration: BoxDecoration(
                                                  color: bgColor,
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: borderColor,
                                                    width: _selectedAccount.isNotEmpty || t > 0.05 ? 1.5 : 1,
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
                                                        : (t > 0
                                                            ? Color.lerp(Colors.white54, const Color(0xFFF87171), t)!
                                                            : Colors.white54),
                                                  ),
                                                ),
                                              );
                                            },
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
                                          child: AnimatedBuilder(
                                            animation: _blinkAnimation,
                                            builder: (context, _) {
                                              final t = _highlightCategory ? _blinkAnimation.value : 0.0;
                                              final borderColor = _selectedCategory.isNotEmpty
                                                  ? _getCategoryColor(_selectedCategory).withOpacity(0.5)
                                                  : (t > 0.05
                                                      ? Color.lerp(const Color(0xFF334155), const Color(0xFFEF4444).withOpacity(0.85), t)!
                                                      : const Color(0xFF334155));
                                              final bgColor = t > 0
                                                  ? Color.lerp(Colors.transparent, const Color(0xFFEF4444).withOpacity(0.18), t)!
                                                  : Colors.transparent;

                                              return Container(
                                                height: 52,
                                                decoration: BoxDecoration(
                                                  color: bgColor,
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: borderColor,
                                                    width: _selectedCategory.isNotEmpty || t > 0.05 ? 1.5 : 1,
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
                                                        : (t > 0
                                                            ? Color.lerp(Colors.white54, const Color(0xFFF87171), t)!
                                                            : Colors.white54),
                                                  ),
                                                ),
                                              );
                                            },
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

                                // Submit Button (Disabled and grey until amount is entered)
                                Builder(
                                  builder: (context) {
                                    final amountVal = double.tryParse(_amountString);
                                    final bool canSubmit = amountVal != null && amountVal > 0;

                                    final buttonColor = _isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);
                                    final activeColor = canSubmit ? buttonColor : const Color(0xFF64748B);
                                    final borderColor = canSubmit ? buttonColor : const Color(0xFF334155);

                                    return SizedBox(
                                      width: double.infinity,
                                      height: 56,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(28),
                                          boxShadow: [
                                            if (canSubmit)
                                              BoxShadow(
                                                color: buttonColor.withOpacity(0.22),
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
                                            foregroundColor: activeColor,
                                            disabledBackgroundColor: const Color(0xFF090D16),
                                            disabledForegroundColor: activeColor,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(28),
                                              side: BorderSide(
                                                color: borderColor,
                                                width: 1.5,
                                              ),
                                            ),
                                            elevation: 0,
                                            shadowColor: Colors.transparent,
                                          ),
                                          onPressed: canSubmit ? _saveTransaction : null,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              ButtonDotGrid(
                                                color: buttonColor,
                                                maxAlpha: canSubmit ? 0.28 : 0.08,
                                              ),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    _isExpense ? Icons.south_east : Icons.north_east,
                                                    size: 22,
                                                    color: activeColor,
                                                    shadows: canSubmit
                                                        ? VfdDisplay.createButtonGlow(buttonColor, 22.0)
                                                        : null,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    _isEditing
                                                        ? 'Зберегти зміни'
                                                        : (_isExpense ? 'Записати витрату' : 'Записати прибуток'),
                                                    style: TextStyle(
                                                      fontSize: 17.5,
                                                      fontWeight: FontWeight.bold,
                                                      letterSpacing: 0.3,
                                                      color: activeColor,
                                                      shadows: canSubmit
                                                          ? VfdDisplay.createButtonGlow(buttonColor, 17.5)
                                                          : null,
                                                    ),
                                                  ),
                                                ],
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
                        ),
                      );
                    },
                  ),
              ),
            ),
        ),
      ),
    );
  }
}
