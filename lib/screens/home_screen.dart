import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import '../services/budget_repository_interface.dart';
import '../services/color_catalog.dart';
import '../services/icon_catalog.dart';
import '../widgets/app_icon.dart';
import 'accounts_screen.dart';
import 'add_transaction_screen.dart';
import 'add_transfer_screen.dart';
import 'categories_screen.dart';
import 'settings_dialog.dart';

class _AccountDisplayItem {
  final String name;
  final double balance;
  final String currency;
  final String? icon;
  final String? color;

  _AccountDisplayItem({
    required this.name,
    required this.balance,
    required this.currency,
    this.icon,
    this.color,
  });
}

abstract class _FeedItem {
  String get date;
}

class _TransactionFeedItem extends _FeedItem {
  final TransactionItem transaction;
  final int index;
  _TransactionFeedItem(this.transaction, this.index);
  @override
  String get date => transaction.date;
}

class _TransferFeedItem extends _FeedItem {
  final TransferItem transfer;
  final int index;
  _TransferFeedItem(this.transfer, this.index);
  @override
  String get date => transfer.date;
}

/// Main Dashboard screen displaying monthly overview, account balances, and transaction history.
class HomeScreen extends StatefulWidget {
  final IBudgetRepository repository;

  const HomeScreen({super.key, required this.repository});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<String> _availableMonths = [];
  String _selectedMonthId = '2026-10';
  MonthlyBudget? _currentBudget;
  List<AccountModel> _userAccounts = [];
  List<CategoryModel> _userCategories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  String _formatMonthDisplay(String monthId) {
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    final year = parts[0];
    final monthNum = int.tryParse(parts[1]) ?? 0;
    const monthNames = [
      '',
      'Січень',
      'Лютий',
      'Березень',
      'Квітень',
      'Травень',
      'Червень',
      'Липень',
      'Серпень',
      'Вересень',
      'Жовтень',
      'Листопад',
      'Грудень',
    ];
    if (monthNum >= 1 && monthNum <= 12) {
      return '${monthNames[monthNum]} $year';
    }
    return monthId;
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    final months = await widget.repository.listAvailableMonths();
    final accounts = await widget.repository.loadAccounts();
    final categories = await widget.repository.loadCategories();
    final customIcons = await widget.repository.loadCustomIcons();
    IconCatalog.registerCustomIcons(customIcons);

    setState(() {
      _availableMonths = months;
      _userAccounts = accounts;
      _userCategories = categories;
      if (_availableMonths.isNotEmpty && !_availableMonths.contains(_selectedMonthId)) {
        _selectedMonthId = _availableMonths.first;
      }
    });
    await _loadMonthData(_selectedMonthId);
  }

  Future<void> _loadMonthData(String monthId) async {
    setState(() => _isLoading = true);
    final budget = await widget.repository.loadMonth(monthId);
    final accounts = await widget.repository.loadAccounts();
    final categories = await widget.repository.loadCategories();
    final customIcons = await widget.repository.loadCustomIcons();
    IconCatalog.registerCustomIcons(customIcons);

    setState(() {
      _selectedMonthId = monthId;
      _currentBudget = budget;
      _userAccounts = accounts;
      _userCategories = categories;
      _isLoading = false;
    });
  }

  void _nextMonth() {
    final idx = _availableMonths.indexOf(_selectedMonthId);
    if (idx > 0) {
      _loadMonthData(_availableMonths[idx - 1]);
    }
  }

  void _prevMonth() {
    final idx = _availableMonths.indexOf(_selectedMonthId);
    if (idx != -1 && idx < _availableMonths.length - 1) {
      _loadMonthData(_availableMonths[idx + 1]);
    }
  }

  List<_AccountDisplayItem> _getOrderedAccountBalances(MonthlyBudget budget) {
    final closing = budget.closingBalances;
    final list = <_AccountDisplayItem>[];
    final addedNames = <String>{};

    // 1. Add configured accounts in order specified in accounts.json
    for (final acc in _userAccounts) {
      final bal = closing[acc.name] ?? 0.0;
      list.add(_AccountDisplayItem(
        name: acc.name,
        balance: bal,
        currency: acc.currency,
        icon: acc.icon,
        color: acc.color,
      ));
      addedNames.add(acc.name);
    }

    // 2. Add any other accounts present in closingBalances from md history
    for (final entry in closing.entries) {
      if (!addedNames.contains(entry.key)) {
        list.add(_AccountDisplayItem(
          name: entry.key,
          balance: entry.value,
          currency: entry.key.contains('USD') ? 'USD' : 'EUR',
        ));
      }
    }

    return list;
  }

  Future<void> _openAddTransaction({required bool isExpense}) async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (ctx) => AddTransactionScreen(
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
          initialIsExpense: isExpense,
        ),
      ),
    );
    if (added == true) {
      _initData();
    }
  }

  String _selectedFilter = 'all';

  Future<void> _openAddTransfer() async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (ctx) => AddTransferScreen(
          repository: widget.repository,
          currentMonthId: _selectedMonthId,
        ),
      ),
    );
    if (added == true) {
      _initData();
    }
  }

  List<_FeedItem> _buildFeedItems(MonthlyBudget budget) {
    final items = <_FeedItem>[];

    if (_selectedFilter == 'all' || _selectedFilter == 'expenses') {
      for (int i = 0; i < budget.transactions.length; i++) {
        final tx = budget.transactions[i];
        if (_selectedFilter == 'all' || tx.isExpense) {
          items.add(_TransactionFeedItem(tx, i));
        }
      }
    } else if (_selectedFilter == 'incomes') {
      for (int i = 0; i < budget.transactions.length; i++) {
        final tx = budget.transactions[i];
        if (tx.isIncome) {
          items.add(_TransactionFeedItem(tx, i));
        }
      }
    }

    if (_selectedFilter == 'all' || _selectedFilter == 'transfers') {
      for (int i = 0; i < budget.transfers.length; i++) {
        items.add(_TransferFeedItem(budget.transfers[i], i));
      }
    }

    // Sort descending by date (newest first)
    items.sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  Widget _buildFilterChip(String filterKey, String label, {Color? color}) {
    final isSelected = _selectedFilter == filterKey;
    return ChoiceChip(
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Colors.white : Colors.white70,
      ),
      selected: isSelected,
      selectedColor: color ?? const Color(0xFF6366F1),
      backgroundColor: const Color(0xFF1E293B),
      side: BorderSide(
        color: isSelected ? (color ?? const Color(0xFF6366F1)) : Colors.white12,
      ),
      onSelected: (val) {
        if (val) {
          setState(() => _selectedFilter = filterKey);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final budget = _currentBudget;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFF6366F1)),
            const SizedBox(width: 10),
            const Text('Лихвар', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_balance_outlined),
            tooltip: 'Керування рахунками',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (ctx) => AccountsScreen(
                    repository: widget.repository,
                    currentMonthId: _selectedMonthId,
                  ),
                ),
              );
              _loadMonthData(_selectedMonthId);
            },
          ),
          IconButton(
            icon: const Icon(Icons.category_outlined),
            tooltip: 'Керування категоріями та рефакторинг',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (ctx) => CategoriesScreen(repository: widget.repository),
                ),
              );
              _loadMonthData(_selectedMonthId);
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Оновити дані з файлів',
            onPressed: () => _loadMonthData(_selectedMonthId),
          ),
          IconButton(
            icon: const Icon(Icons.folder_special_outlined),
            tooltip: 'Папка даних та налаштування',
            onPressed: () async {
              final changed = await SettingsDialog.show(context, repository: widget.repository);
              if (changed == true) {
                await _initData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: Color(0xFF10B981),
                      content: Text('Папку з даними успішно змінено та оновлено!'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : budget == null
              ? const Center(child: Text('Дані місяця відсутні'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Fixed Top Section (Month Selector, Net Card, Accounts, Header, Filters)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16.0, 6.0, 16.0, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Month Selector Bar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left),
                                onPressed: _availableMonths.indexOf(_selectedMonthId) < _availableMonths.length - 1
                                    ? _prevMonth
                                    : null,
                              ),
                              DropdownButton<String>(
                                value: _selectedMonthId,
                                underline: const SizedBox(),
                                dropdownColor: const Color(0xFF1E293B),
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                                items: _availableMonths.map((m) {
                                  return DropdownMenuItem(
                                    value: m,
                                    child: Text(_formatMonthDisplay(m)),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) _loadMonthData(val);
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right),
                                onPressed: _availableMonths.indexOf(_selectedMonthId) > 0 ? _nextMonth : null,
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          // Monthly Net & In/Out Card
                          Builder(
                            builder: (context) {
                              final accountItems = _getOrderedAccountBalances(budget);
                              final totalEurAccounts = accountItems
                                  .where((a) => a.currency == 'EUR')
                                  .fold(0.0, (sum, a) => sum + a.balance);
                              final totalUsdAccounts = accountItems
                                  .where((a) => a.currency == 'USD')
                                  .fold(0.0, (sum, a) => sum + a.balance);
                              final hasUsd = accountItems.any((a) => a.currency == 'USD') && totalUsdAccounts.abs() > 0.001;

                              return Card(
                                elevation: 2,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      // Left: Larger Net Total (no date duplication) + Total accounts balances
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Чистий підсумок',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.white60,
                                                fontWeight: FontWeight.w500,
                                                letterSpacing: 0.3,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                '${budget.netResultEur >= 0 ? '+' : ''}${budget.netResultEur.toStringAsFixed(2)} €',
                                                style: TextStyle(
                                                  fontSize: 48,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -1.0,
                                                  color: budget.netResultEur >= 0
                                                      ? const Color(0xFF10B981)
                                                      : const Color(0xFFEF4444),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerLeft,
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Text(
                                                    'Всього: ',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.white54,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${totalEurAccounts.toStringAsFixed(2)} €',
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w700,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  if (hasUsd) ...[
                                                    const Text(
                                                      '  •  ',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.white38,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                    Text(
                                                      '${totalUsdAccounts.toStringAsFixed(2)} \$',
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w700,
                                                        color: Color(0xFF60A5FA),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  const SizedBox(width: 16),
                                  // Right: Income and Expense stacked vertically
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          const Text(
                                            'Доходи',
                                            style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w500),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '+${budget.totalIncomeEur.toStringAsFixed(2)} €',
                                            style: const TextStyle(
                                              color: Color(0xFF10B981),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          const Text(
                                            'Витрати',
                                            style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w500),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${budget.totalExpenseEur.toStringAsFixed(2)} €',
                                            style: const TextStyle(
                                              color: Color(0xFFEF4444),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                          const SizedBox(height: 12),

                          // Account Balances (4 Columns Grid, uniform compact size, in configured order)
                          const Text(
                            'Залишки на рахунках:',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.white70),
                          ),
                          const SizedBox(height: 6),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final items = _getOrderedAccountBalances(budget);
                              const crossAxisCount = 4;
                              const spacing = 8.0;
                              final totalSpacing = (crossAxisCount - 1) * spacing;
                              final itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;
                              const targetHeight = 56.0;
                              final childAspectRatio = (itemWidth / targetHeight).clamp(0.5, 10.0);

                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: items.length,
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: spacing,
                                  mainAxisSpacing: spacing,
                                  childAspectRatio: childAspectRatio,
                                ),
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  final currSymbol = item.currency == 'USD' ? '\$' : '€';
                                  final accColor = item.color != null && item.color!.isNotEmpty
                                      ? ColorCatalog.fromHex(item.color)
                                      : ColorCatalog.suggestColorForAccount(item.name);
                                  final accIconId = item.icon != null && item.icon!.isNotEmpty
                                      ? item.icon!
                                      : IconCatalog.suggestIconForName(item.name);

                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E293B),
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(color: accColor.withOpacity(0.28)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Row(
                                          children: [
                                            AppIcon(iconId: accIconId, size: 12.5, color: accColor),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                item.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: Colors.white70,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            '${item.balance.toStringAsFixed(2)} $currSymbol',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12.5,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),

                          const SizedBox(height: 12),

                          // Feed Header & Filters
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Записи (${budget.transactions.length + budget.transfers.length})',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: Colors.white),
                              ),
                              Text(
                                'Файл: ${budget.monthId}.md',
                                style: const TextStyle(fontSize: 11.5, color: Colors.white54),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),

                          // Filter chips
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildFilterChip('all', 'Всі (${budget.transactions.length + budget.transfers.length})'),
                                const SizedBox(width: 6),
                                _buildFilterChip(
                                  'expenses',
                                  'Витрати (${budget.transactions.where((t) => t.isExpense).length})',
                                  color: const Color(0xFFEF4444),
                                ),
                                const SizedBox(width: 6),
                                _buildFilterChip(
                                  'incomes',
                                  'Прибутки (${budget.transactions.where((t) => t.isIncome).length})',
                                  color: const Color(0xFF10B981),
                                ),
                                const SizedBox(width: 6),
                                _buildFilterChip(
                                  'transfers',
                                  'Трансфери (${budget.transfers.length})',
                                  color: const Color(0xFF3B82F6),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ),
                    ),

                    // Scrollable Feed List
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () => _loadMonthData(_selectedMonthId),
                        child: Builder(
                          builder: (context) {
                            final feedItems = _buildFeedItems(budget);

                            if (feedItems.isEmpty) {
                              return ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  Padding(
                                    padding: EdgeInsets.symmetric(vertical: 40.0, horizontal: 16.0),
                                    child: Center(
                                      child: Text(
                                        'Записів для обраного фільтра ще немає.\nНатисніть кнопку нижче, щоб додати!',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: Colors.white54),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }

                            return ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16.0, 2.0, 16.0, 16.0),
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: feedItems.length,
                              itemBuilder: (context, index) {
                                final item = feedItems[index];
                                if (item is _TransactionFeedItem) {
                                  return _buildTransactionCard(item.transaction, item.index);
                                } else if (item is _TransferFeedItem) {
                                  return _buildTransferCard(item.transfer, item.index);
                                }
                                return const SizedBox();
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
      bottomNavigationBar: SafeArea(
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
          decoration: const BoxDecoration(
            color: Color(0xFF0F172A),
            border: Border(
              top: BorderSide(color: Color(0xFF1E293B), width: 1.5),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Add Expense button (Left, Red - 50% width, rounded left)
              Expanded(
                flex: 2,
                child: Tooltip(
                  message: 'Додати витрату',
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(28),
                          bottomLeft: Radius.circular(28),
                          topRight: Radius.circular(8),
                          bottomRight: Radius.circular(8),
                        ),
                      ),
                      elevation: 3,
                    ),
                    onPressed: () => _openAddTransaction(isExpense: true),
                    child: const Icon(Icons.remove_circle_outline, size: 28, color: Colors.white),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Add Income button (Middle, Green - 25% width)
              Expanded(
                flex: 1,
                child: Tooltip(
                  message: 'Додати прибуток',
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 3,
                    ),
                    onPressed: () => _openAddTransaction(isExpense: false),
                    child: const Icon(Icons.add_circle_outline, size: 28, color: Colors.white),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Add Transfer button (Right, Blue - 25% width, rounded right)
              Expanded(
                flex: 1,
                child: Tooltip(
                  message: 'Додати трансфер',
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(8),
                          bottomLeft: Radius.circular(8),
                          topRight: Radius.circular(28),
                          bottomRight: Radius.circular(28),
                        ),
                      ),
                      elevation: 3,
                    ),
                    onPressed: _openAddTransfer,
                    child: const Icon(Icons.sync_alt, size: 28, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTransferCard(TransferItem tr, int index) {
    final curr = tr.currency == 'USD' ? '\$' : '€';

    final fromAcc = _userAccounts.firstWhere(
      (a) => a.name == tr.fromAccount,
      orElse: () => AccountModel(name: tr.fromAccount, currency: tr.currency),
    );
    final toAcc = _userAccounts.firstWhere(
      (a) => a.name == tr.toAccount,
      orElse: () => AccountModel(name: tr.toAccount, currency: tr.currency),
    );

    final fromColor = fromAcc.color != null && fromAcc.color!.isNotEmpty
        ? ColorCatalog.fromHex(fromAcc.color)
        : const Color(0xFF60A5FA);
    final fromIconId = fromAcc.icon != null && fromAcc.icon!.isNotEmpty
        ? fromAcc.icon!
        : IconCatalog.suggestIconForName(fromAcc.name);

    final toColor = toAcc.color != null && toAcc.color!.isNotEmpty
        ? ColorCatalog.fromHex(toAcc.color)
        : const Color(0xFF60A5FA);
    final toIconId = toAcc.icon != null && toAcc.icon!.isNotEmpty
        ? toAcc.icon!
        : IconCatalog.suggestIconForName(toAcc.name);

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: const Color(0xFF3B82F6).withOpacity(0.35),
          width: 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        onTap: () async {
          final updated = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (ctx) => AddTransferScreen(
                repository: widget.repository,
                currentMonthId: _selectedMonthId,
                initialTransfer: tr,
                transferIndex: index,
              ),
            ),
          );
          if (updated == true) {
            _initData();
          }
        },
        minLeadingWidth: 36,
        leading: const SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: Icon(
              Icons.sync_alt,
              color: Color(0xFF60A5FA),
              size: 28,
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  AppIcon(iconId: fromIconId, size: 13, color: fromColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      tr.fromAccount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.white),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5.0),
                    child: Icon(Icons.arrow_forward, size: 14, color: Color(0xFF60A5FA)),
                  ),
                  if (tr.toAccount == '-')
                    const Icon(Icons.block, size: 13, color: Colors.amberAccent)
                  else
                    AppIcon(iconId: toIconId, size: 13, color: toColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      tr.toAccount == '-' ? '(без рахунку)' : tr.toAccount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: tr.toAccount == '-' ? Colors.amberAccent : Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${tr.amount.abs().toStringAsFixed(2)} $curr',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Color(0xFF60A5FA),
              ),
            ),
          ],
        ),
        subtitle: Row(
          children: [
            Text(tr.date, style: const TextStyle(fontSize: 12, color: Colors.white54)),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A).withOpacity(0.4),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFF3B82F6).withOpacity(0.3)),
              ),
              child: const Text(
                'Трансфер',
                style: TextStyle(fontSize: 10.5, color: Color(0xFF93C5FD), fontWeight: FontWeight.w600),
              ),
            ),
            if (tr.description.isNotEmpty) ...[
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '• ${tr.description}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionCard(TransactionItem tx, int index) {
    final curr = tx.currency == 'USD' ? '\$' : '€';
    final isExpense = tx.isExpense;

    final category = _userCategories.firstWhere(
      (c) => c.name == tx.category,
      orElse: () => CategoryModel(name: tx.category),
    );
    final subcategory = category.subcategoryItems.firstWhere(
      (s) => s.name == tx.subcategory,
      orElse: () => SubcategoryModel(name: tx.subcategory),
    );
    final account = _userAccounts.firstWhere(
      (a) => a.name == tx.account,
      orElse: () => AccountModel(name: tx.account, currency: tx.currency),
    );

    final hasSubColor = subcategory.color != null && subcategory.color!.isNotEmpty;
    final hasCatColor = category.color != null && category.color!.isNotEmpty;
    final iconColor = hasSubColor
        ? ColorCatalog.fromHex(subcategory.color)
        : hasCatColor
            ? ColorCatalog.fromHex(category.color)
            : ColorCatalog.suggestColorForName(tx.subcategory.isNotEmpty ? tx.subcategory : category.name);

    final hasSubIcon = subcategory.icon != null && subcategory.icon!.isNotEmpty;
    final hasCatIcon = category.icon != null && category.icon!.isNotEmpty;
    final txIconId = hasSubIcon
        ? subcategory.icon!
        : hasCatIcon
            ? category.icon!
            : IconCatalog.suggestIconForName(tx.subcategory.isNotEmpty ? tx.subcategory : category.name);

    final accColor = account.color != null && account.color!.isNotEmpty
        ? ColorCatalog.fromHex(account.color)
        : ColorCatalog.suggestColorForAccount(account.name);
    final accIconId = account.icon != null && account.icon!.isNotEmpty
        ? account.icon!
        : IconCatalog.suggestIconForName(account.name);

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        onTap: () async {
          final updated = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (ctx) => AddTransactionScreen(
                repository: widget.repository,
                currentMonthId: _selectedMonthId,
                initialTransaction: tx,
                transactionIndex: index,
              ),
            ),
          );
          if (updated == true) {
            _initData();
          }
        },
        minLeadingWidth: 36,
        leading: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: AppIcon(
              iconId: txIconId,
              color: iconColor,
              size: 30,
              fallback: (isExpense ? Icons.arrow_downward : Icons.arrow_upward),
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                tx.category,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
            ),
            Text(
              '${isExpense ? '' : '+'}${tx.amount.toStringAsFixed(2)} $curr',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981),
              ),
            ),
          ],
        ),
        subtitle: Row(
          children: [
            Text(tx.date, style: const TextStyle(fontSize: 12, color: Colors.white54)),
            if (tx.subcategory.isNotEmpty) ...[
              const SizedBox(width: 6),
              () {
                final subColor = subcategory.color != null && subcategory.color!.isNotEmpty
                    ? ColorCatalog.fromHex(subcategory.color)
                    : iconColor.withOpacity(0.85);
                final subIconId = subcategory.icon;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: subColor.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: subColor.withOpacity(0.45)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (subIconId != null && subIconId.isNotEmpty) ...[
                        AppIcon(iconId: subIconId, size: 11, color: subColor),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        tx.subcategory,
                        style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.9), fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                );
              }(),
            ],
            if (tx.note.isNotEmpty) ...[
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '• ${tx.note}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
            ],
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: accColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: accColor.withOpacity(0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(iconId: accIconId, size: 11, color: accColor),
                  const SizedBox(width: 4),
                  Text(
                    tx.account,
                    style: TextStyle(fontSize: 10.5, color: Colors.white.withOpacity(0.9), fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
