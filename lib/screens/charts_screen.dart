import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../services/app_haptics.dart';
import '../services/budget_repository_interface.dart';
import '../services/budget_summary_service.dart';
import '../services/currency_catalog.dart';
import '../services/currency_rate_service.dart';
import '../services/localization_service.dart';
import '../services/month_helper.dart';
import '../widgets/app_icon.dart';
import '../widgets/confirm_month_create_dialog.dart';
import '../widgets/metal_background.dart';

/// Screen for visualizing annual financial trends and monthly expense breakdown.
class ChartsScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String currentMonthId;
  final bool isEmbedded;
  final String? selectedCategoryName;
  final ValueChanged<String>? onCategorySelected;
  final ValueChanged<String>? onMonthChanged;

  const ChartsScreen({
    super.key,
    required this.repository,
    required this.currentMonthId,
    this.isEmbedded = false,
    this.selectedCategoryName,
    this.onCategorySelected,
    this.onMonthChanged,
  });

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  late String _selectedYear;
  late String _selectedMonthId;

  List<String> _availableMonths = [];
  List<String> _availableYears = [];
  final Map<String, MonthlyBudget?> _yearBudgets = {};
  List<CategoryModel> _categories = [];
  Map<String, AccountModel> _accountMap = {};

  bool _isLoading = true;
  int? _selectedChartMonthIndex; // 0..11 for hovering/tapping on line chart

  List<String> get _monthNamesShort =>
      List.generate(12, (i) => 'month_short_${i + 1}'.tr());

  String _getMonthNameFull(int monthNum) => 'month_$monthNum'.tr();

  static const List<Color> _piePalette = [
    Color(0xFFEF4444), // Red
    Color(0xFF3B82F6), // Blue
    Color(0xFF10B981), // Green
    Color(0xFFF59E0B), // Amber
    Color(0xFF8B5CF6), // Purple
    Color(0xFFEC4899), // Pink
    Color(0xFF06B6D4), // Cyan
    Color(0xFF84CC16), // Lime
    Color(0xFFF97316), // Orange
    Color(0xFF14B8A6), // Teal
    Color(0xFF6366F1), // Indigo
    Color(0xFFA855F7), // Violet
    Color(0xFFE11D48), // Rose
    Color(0xFF64748B), // Slate
  ];

  @override
  void initState() {
    super.initState();
    CurrencyRateService.instance.addListener(_onCurrencyUpdate);
    _selectedMonthId = widget.currentMonthId;
    final parts = widget.currentMonthId.split('-');
    _selectedYear = parts.isNotEmpty ? parts[0] : DateTime.now().year.toString();
    _initData();
  }

  @override
  void dispose() {
    CurrencyRateService.instance.removeListener(_onCurrencyUpdate);
    super.dispose();
  }

  void _onCurrencyUpdate() {
    if (mounted) setState(() {});
  }

  String _resolveTxCurrency(TransactionItem tx) {
    if (tx.currency.isNotEmpty) return tx.currency;
    return _accountMap[tx.account]?.currency ?? 'EUR';
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    try {
      _availableMonths = await widget.repository.listAvailableMonths();
      _categories = await widget.repository.loadCategories();
      try {
        final accounts = await widget.repository.loadAccounts();
        _accountMap = {for (final a in accounts) a.name: a};
      } catch (_) {
        _accountMap = {};
      }

      final yearSet = <String>{};
      for (final m in _availableMonths) {
        final y = m.split('-')[0];
        if (y.isNotEmpty) yearSet.add(y);
      }
      _availableYears = yearSet.toList()..sort((a, b) => b.compareTo(a));

      if (!_availableYears.contains(_selectedYear) && _availableYears.isNotEmpty) {
        _selectedYear = _availableYears.first;
      }

      await _loadYearBudgets();
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadYearBudgets() async {
    _yearBudgets.clear();
    final availableSet = _availableMonths.toSet();
    final monthIds = [
      for (int m = 1; m <= 12; m++) '$_selectedYear-${m.toString().padLeft(2, '0')}',
    ];

    final loaded = await Future.wait(
      monthIds.map((mId) async {
        if (!availableSet.contains(mId)) return null;
        try {
          return await widget.repository.loadMonth(mId);
        } catch (_) {
          return null;
        }
      }),
    );

    for (int i = 0; i < monthIds.length; i++) {
      _yearBudgets[monthIds[i]] = loaded[i];
    }

    // Default chart hover to current selected month if in this year
    if (_selectedMonthId.startsWith(_selectedYear)) {
      final monthNum = int.tryParse(_selectedMonthId.split('-')[1]) ?? 1;
      _selectedChartMonthIndex = monthNum - 1;
    } else {
      _selectedChartMonthIndex = DateTime.now().month - 1;
    }
  }

  Future<void> _onMonthChanged(String newMonthId) async {
    final parts = newMonthId.split('-');
    final newYear = parts.length == 2 ? parts[0] : _selectedYear;
    final monthNum = parts.length == 2 ? (int.tryParse(parts[1]) ?? 1) : 1;
    final yearChanged = newYear != _selectedYear;

    setState(() {
      _selectedMonthId = newMonthId;
      _selectedChartMonthIndex = (monthNum - 1).clamp(0, 11);
      if (yearChanged) {
        _selectedYear = newYear;
        if (!_availableYears.contains(newYear)) {
          _availableYears.add(newYear);
          _availableYears.sort((a, b) => b.compareTo(a));
        }
      }
    });
    widget.onMonthChanged?.call(_selectedMonthId);

    if (yearChanged) {
      await _loadYearBudgets();
      if (mounted) setState(() {});
    }
  }

  Future<void> _createAndSelectMonth(String monthId) async {
    setState(() => _isLoading = true);
    try {
      await widget.repository.createEmptyMonth(monthId);
      final months = await widget.repository.listAvailableMonths();
      if (mounted) {
        final parts = monthId.split('-');
        final newYear = parts.length == 2 ? parts[0] : _selectedYear;
        final monthNum = parts.length == 2 ? (int.tryParse(parts[1]) ?? 1) : 1;
        setState(() {
          _availableMonths = months;
          _availableYears = months
              .map((m) => m.split('-')[0])
              .toSet()
              .toList()
            ..sort((a, b) => b.compareTo(a));
          _selectedMonthId = monthId;
          _selectedYear = newYear;
          _selectedChartMonthIndex = (monthNum - 1).clamp(0, 11);
        });
        widget.onMonthChanged?.call(_selectedMonthId);
        await _loadYearBudgets();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 3),
            content: Text('month_created_msg'.tr(params: {'month': MonthHelper.getMonthTitle(monthId)})),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text('month_create_error'.tr(params: {'error': '$e'})),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocalizationService.instance,
        CurrencyRateService.instance,
      ]),
      builder: (context, _) {
        final content = _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                key: const PageStorageKey('charts_scroll_view_key'),
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Top Unified Month Selector Bar (auto-syncs annual chart year)
                    _buildMonthSelectorBar(),
                    const SizedBox(height: 12),

                    // 2. Annual 12-Month Multi-Line Trend Chart
                    _buildAnnualTrendCard(),
                    const SizedBox(height: 16),

                    // 3. Monthly Expense Breakdown Pie Chart
                    _buildMonthlyExpenseCard(),
                    const SizedBox(height: 24),
                  ],
                ),
              );

        if (widget.isEmbedded) {
          return SizedBox.expand(child: content);
        }

        return MetalBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text('charts_analytics'.tr()),
              centerTitle: true,
            ),
            body: content,
          ),
        );
      },
  );
  }

  // --- Annual Trend Card (3-Line Chart) ---
  Widget _buildAnnualTrendCard() {
    final targetCurrency = CurrencyRateService.instance.mainCurrency;
    final currencySymbol = CurrencyCatalog.getSymbol(targetCurrency);

    double totalIncome = 0.0;
    double totalExpense = 0.0;

    final List<double> monthlyIncomes = List.filled(12, 0.0);
    final List<double> monthlyExpenses = List.filled(12, 0.0);
    final List<double> monthlyNets = List.filled(12, 0.0);

    for (int m = 1; m <= 12; m++) {
      final mId = '$_selectedYear-${m.toString().padLeft(2, '0')}';
      final b = _yearBudgets[mId];
      if (b != null) {
        final inc = BudgetSummaryService.calculateTotalIncomeInCurrency(
          b,
          _accountMap,
          targetCurrency: targetCurrency,
        );
        final exp = BudgetSummaryService.calculateTotalExpenseInCurrency(
          b,
          _accountMap,
          targetCurrency: targetCurrency,
        );

        final net = inc - exp;

        monthlyIncomes[m - 1] = inc;
        monthlyExpenses[m - 1] = exp;
        monthlyNets[m - 1] = net;

        totalIncome += inc;
        totalExpense += exp;
      }
    }

    final totalNet = totalIncome - totalExpense;

    return Card(
      color: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Card Title & Year Net Summary
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'year_dynamics'.tr(),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _selectedYear,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${totalNet >= 0 ? '+' : ''}${totalNet.toStringAsFixed(2)} $currencySymbol',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: totalNet >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Legend Row
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _buildLegendItem('income'.tr(), const Color(0xFF10B981)),
                _buildLegendItem('expenses'.tr(), const Color(0xFFEF4444)),
                _buildLegendItem('net_profit'.tr(), const Color(0xFFF97316)),
              ],
            ),
            const SizedBox(height: 16),

            // Interactive Month Details Banner (if month selected)
            if (_selectedChartMonthIndex != null)
              _buildSelectedMonthBanner(
                monthIdx: _selectedChartMonthIndex!,
                income: monthlyIncomes[_selectedChartMonthIndex!],
                expense: monthlyExpenses[_selectedChartMonthIndex!],
                net: monthlyNets[_selectedChartMonthIndex!],
              ),
            const SizedBox(height: 10),

            // Custom Painted Line Chart
            LayoutBuilder(
              builder: (context, constraints) {
                const chartHeight = 220.0;
                return GestureDetector(
                  onTapDown: (details) {
                    final boxWidth = constraints.maxWidth;
                    const paddingLeft = 40.0;
                    const paddingRight = 16.0;
                    final plotWidth = boxWidth - paddingLeft - paddingRight;
                    final dx = details.localPosition.dx - paddingLeft;
                    final monthIdx = (dx / (plotWidth / 11)).round().clamp(0, 11);
                    setState(() {
                      _selectedChartMonthIndex = monthIdx;
                      final targetMonthId = '$_selectedYear-${(monthIdx + 1).toString().padLeft(2, '0')}';
                      _selectedMonthId = targetMonthId;
                    });
                    widget.onMonthChanged?.call(_selectedMonthId);
                  },
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, chartHeight),
                    painter: _AnnualTrendPainter(
                      incomes: monthlyIncomes,
                      expenses: monthlyExpenses,
                      nets: monthlyNets,
                      selectedMonthIndex: _selectedChartMonthIndex,
                      monthLabels: _monthNamesShort,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String title, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildSelectedMonthBanner({
    required int monthIdx,
    required double income,
    required double expense,
    required double net,
  }) {
    final currencySymbol = CurrencyCatalog.getSymbol(CurrencyRateService.instance.mainCurrency);
    final monthName = _getMonthNameFull(monthIdx + 1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              '$monthName $_selectedYear',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            children: [
              Text(
                '+${income.toStringAsFixed(0)} $currencySymbol',
                style: const TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Text(
                '-${expense.toStringAsFixed(0)} $currencySymbol',
                style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Text(
                '${net >= 0 ? '+' : ''}${net.toStringAsFixed(0)} $currencySymbol',
                style: const TextStyle(color: Color(0xFFF97316), fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Month Selector Bar for Expense Breakdown ---
  Widget _buildMonthSelectorBar() {
    final prevMonthId = MonthHelper.getPreviousMonthId(_selectedMonthId);
    final nextMonthId = MonthHelper.getNextMonthId(_selectedMonthId);
    final hasPrev = _availableMonths.contains(prevMonthId);
    final hasNext = _availableMonths.contains(nextMonthId);

    String displayTitle = _selectedMonthId;
    final parts = _selectedMonthId.split('-');
    if (parts.length == 2) {
      final monthNum = int.tryParse(parts[1]) ?? 1;
      final yearNum = parts[0];
      if (monthNum >= 1 && monthNum <= 12) {
        displayTitle = '${_getMonthNameFull(monthNum)} $yearNum';
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(
              hasPrev ? Icons.chevron_left : Icons.add,
              color: hasPrev ? Colors.white70 : Colors.white,
            ),
            tooltip: hasPrev
                ? 'previous_month'.tr()
                : 'create_month_tooltip'.tr(params: {'month': MonthHelper.getMonthTitle(prevMonthId)}),
            onPressed: () async {
              if (hasPrev) {
                _onMonthChanged(prevMonthId);
              } else {
                final confirmed = await ConfirmMonthCreateDialog.show(context, isNext: false);
                if (confirmed == true) {
                  _createAndSelectMonth(prevMonthId);
                }
              }
            },
          ),
          InkWell(
            onTap: _showMonthPicker,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.arrow_drop_down, color: Colors.white70, size: 22),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              hasNext ? Icons.chevron_right : Icons.add,
              color: hasNext ? Colors.white70 : Colors.white,
            ),
            tooltip: hasNext
                ? 'next_month'.tr()
                : 'create_month_tooltip'.tr(params: {'month': MonthHelper.getMonthTitle(nextMonthId)}),
            onPressed: () async {
              if (hasNext) {
                _onMonthChanged(nextMonthId);
              } else {
                final confirmed = await ConfirmMonthCreateDialog.show(context, isNext: true);
                if (confirmed == true) {
                  _createAndSelectMonth(nextMonthId);
                }
              }
            },
          ),
        ],
      ),
    );
  }

  void _showMonthPicker() {
    String filterYear = _selectedYear;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredMonths = _availableYears.length > 1
                ? _availableMonths.where((m) => m.startsWith('$filterYear-')).toList()
                : _availableMonths;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Text(
                      'select_month'.tr(),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    if (_availableYears.length > 1) ...[
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: _availableYears.map((y) {
                            final isYearSelected = y == filterYear;
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: ChoiceChip(
                                label: Text(y),
                                selected: isYearSelected,
                                onSelected: (_) {
                                  setModalState(() => filterYear = y);
                                },
                                selectedColor: const Color(0xFF38BDF8).withValues(alpha: 0.25),
                                backgroundColor: const Color(0xFF0F172A),
                                labelStyle: TextStyle(
                                  color: isYearSelected ? const Color(0xFF38BDF8) : Colors.white70,
                                  fontWeight: isYearSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                                side: BorderSide(
                                  color: isYearSelected ? const Color(0xFF38BDF8) : Colors.white12,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: filteredMonths.length,
                        itemBuilder: (context, index) {
                          final mId = filteredMonths[index];
                          final isSelected = mId == _selectedMonthId;

                          String mTitle = mId;
                          final p = mId.split('-');
                          if (p.length == 2) {
                            final num = int.tryParse(p[1]) ?? 1;
                            if (num >= 1 && num <= 12) {
                              mTitle = '${_getMonthNameFull(num)} ${p[0]}';
                            }
                          }

                          return ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            tileColor: isSelected ? const Color(0xFF38BDF8).withValues(alpha: 0.15) : null,
                            title: Text(
                              mTitle,
                              style: TextStyle(
                                color: isSelected ? const Color(0xFF38BDF8) : Colors.white,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            trailing: isSelected ? const Icon(Icons.check, color: Color(0xFF38BDF8)) : null,
                            onTap: () {
                              Navigator.pop(ctx);
                              _onMonthChanged(mId);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --- Monthly Expense Breakdown (Pie Chart + Category List) ---
  Widget _buildMonthlyExpenseCard() {
    final targetCurrency = CurrencyRateService.instance.mainCurrency;
    final currencySymbol = CurrencyCatalog.getSymbol(targetCurrency);

    final budget = _yearBudgets[_selectedMonthId];
    final Map<String, double> categorySums = {};
    double totalExpense = 0.0;

    if (budget != null) {
      for (final tx in budget.transactions) {
        if (tx.isExpense) {
          final curr = _resolveTxCurrency(tx);
          final converted = CurrencyRateService.instance.convert(tx.amount.abs(), from: curr, to: targetCurrency);
          categorySums[tx.category] = (categorySums[tx.category] ?? 0.0) + converted;
          totalExpense += converted;
        }
      }
    }

    final sortedEntries = categorySums.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final List<_PieSliceData> slices = [];
    for (int i = 0; i < sortedEntries.length; i++) {
      final entry = sortedEntries[i];
      final catName = entry.key;
      final amt = entry.value;

      CategoryModel? catModel;
      try {
        catModel = _categories.firstWhere(
          (c) => c.name == catName && !c.isIncome && !c.isTransfer,
          orElse: () => _categories.firstWhere((c) => c.name == catName),
        );
      } catch (_) {}

      final sliceColor = _piePalette[i % _piePalette.length];
      slices.add(_PieSliceData(
        categoryName: catName,
        amount: amt,
        percentage: totalExpense > 0 ? (amt / totalExpense) * 100 : 0.0,
        color: sliceColor,
        iconId: catModel?.icon,
      ));
    }

    return Card(
      color: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'expense_structure'.tr(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${totalExpense.toStringAsFixed(2)} $currencySymbol',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFEF4444),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (slices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40.0),
                child: Center(
                  child: Text(
                    'no_expenses_this_month'.tr(),
                    style: const TextStyle(color: Colors.white54, fontSize: 15),
                  ),
                ),
              )
            else ...[
              // Donut Chart with Total in Center
              Center(
                child: SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(220, 220),
                        painter: _MonthlyExpensePiePainter(
                          slices: slices,
                          selectedIndex: null,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'total_expenses'.tr(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.white60),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${totalExpense.toStringAsFixed(0)} $currencySymbol',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Category Breakdown List
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: slices.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final slice = slices[index];
                  final isSelected = widget.selectedCategoryName == slice.categoryName;

                  return Container(
                    decoration: BoxDecoration(
                      color: isSelected ? slice.color.withValues(alpha: 0.14) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: isSelected
                          ? Border.all(color: slice.color.withValues(alpha: 0.7), width: 1.2)
                          : null,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        onTap: () {
                          AppHaptics.buttonClick();
                          if (widget.onCategorySelected != null) {
                            widget.onCategorySelected!(slice.categoryName);
                          } else {
                            _showCategoryTransactions(slice);
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 13,
                                  backgroundColor: slice.color.withValues(alpha: 0.2),
                                  child: slice.iconId != null && slice.iconId!.isNotEmpty
                                      ? AppIcon(iconId: slice.iconId!, size: 14, color: slice.color)
                                      : Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(color: slice.color, shape: BoxShape.circle),
                                        ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    slice.categoryName,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${slice.amount.toStringAsFixed(2)} $currencySymbol',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 44,
                                  child: Text(
                                    '${slice.percentage.toStringAsFixed(1)}%',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(color: slice.color, fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.chevron_right, size: 16, color: Colors.white38),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: (slice.percentage / 100.0).clamp(0.0, 1.0),
                                minHeight: 3,
                                backgroundColor: Colors.white.withValues(alpha: 0.05),
                                valueColor: AlwaysStoppedAnimation<Color>(slice.color),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Displays a modal bottom sheet with all expense transactions for the tapped category.
  void _showCategoryTransactions(_PieSliceData slice) {
    final budget = _yearBudgets[_selectedMonthId];
    final categoryTxs = (budget?.transactions ?? [])
        .where((tx) => tx.isExpense && tx.category == slice.categoryName)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    String monthLabel = _selectedMonthId;
    final p = _selectedMonthId.split('-');
    if (p.length == 2) {
      final num = int.tryParse(p[1]) ?? 1;
      if (num >= 1 && num <= 12) {
        monthLabel = '${_getMonthNameFull(num)} ${p[0]}';
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.75,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: slice.color.withValues(alpha: 0.2),
                        child: slice.iconId != null && slice.iconId!.isNotEmpty
                            ? AppIcon(iconId: slice.iconId!, size: 22, color: slice.color)
                            : Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(color: slice.color, shape: BoxShape.circle),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              slice.categoryName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$monthLabel • ${'records_count'.tr(params: {'count': categoryTxs.length.toString()})}',
                              style: const TextStyle(color: Colors.white60, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '-${slice.amount.toStringAsFixed(2)} ${CurrencyCatalog.getSymbol(CurrencyRateService.instance.mainCurrency)}',
                            style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${slice.percentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: slice.color,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white60, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: Colors.white12, height: 1),
                if (categoryTxs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40.0),
                    child: Center(
                      child: Text(
                        'no_transactions'.tr(),
                        style: const TextStyle(color: Colors.white54, fontSize: 15),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      shrinkWrap: true,
                      itemCount: categoryTxs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final tx = categoryTxs[index];
                        return _buildCategoryTransactionItem(tx, slice);
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Builds a styled list card for a category transaction.
  Widget _buildCategoryTransactionItem(TransactionItem tx, _PieSliceData slice) {
    final targetCurrency = CurrencyRateService.instance.mainCurrency;
    final targetSymbol = CurrencyCatalog.getSymbol(targetCurrency);
    final txCurrency = _resolveTxCurrency(tx);
    final curr = CurrencyCatalog.getSymbol(txCurrency);
    final isDifferentCurrency = txCurrency != targetCurrency;
    final convertedAmount = CurrencyRateService.instance.convert(tx.amount.abs(), from: txCurrency, to: targetCurrency);

    CategoryModel? cat;
    try {
      cat = _categories.firstWhere(
        (c) => c.name == tx.category && c.isIncome == tx.isIncome && !c.isTransfer,
        orElse: () => _categories.firstWhere((c) => c.name == tx.category),
      );
    } catch (_) {}

    SubcategoryModel? subcat;
    if (cat != null && tx.subcategory.isNotEmpty) {
      try {
        subcat = cat.subcategoryItems.firstWhere((s) => s.name == tx.subcategory);
      } catch (_) {}
    }

    final txIconId = (subcat?.icon != null && subcat!.icon!.isNotEmpty)
        ? subcat.icon!
        : (cat?.icon != null && cat!.icon!.isNotEmpty
            ? cat.icon!
            : (slice.iconId != null && slice.iconId!.isNotEmpty ? slice.iconId! : 'arrow-down'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: slice.color.withValues(alpha: 0.15),
            child: AppIcon(
              iconId: txIconId,
              color: slice.color,
              size: 16,
              fallback: Icons.arrow_downward,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.subcategory.isNotEmpty ? tx.subcategory : tx.category,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      tx.displayDate,
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    if (tx.account.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          tx.account,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    ],
                  ],
                ),
                if (tx.note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    tx.note,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '-${tx.amount.abs().toStringAsFixed(2)} $curr',
                style: const TextStyle(
                  color: Color(0xFFEF4444),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              if (isDifferentCurrency) ...[
                const SizedBox(height: 2),
                Text(
                  '≈ ${convertedAmount.toStringAsFixed(2)} $targetSymbol',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// --- Data Model for Pie Slices ---
class _PieSliceData {
  final String categoryName;
  final double amount;
  final double percentage;
  final Color color;
  final String? iconId;

  const _PieSliceData({
    required this.categoryName,
    required this.amount,
    required this.percentage,
    required this.color,
    this.iconId,
  });
}

// --- Custom Painter for Annual Trend Chart (3 Lines) ---
class _AnnualTrendPainter extends CustomPainter {
  final List<double> incomes;
  final List<double> expenses;
  final List<double> nets;
  final int? selectedMonthIndex;
  final List<String> monthLabels;

  _AnnualTrendPainter({
    required this.incomes,
    required this.expenses,
    required this.nets,
    required this.selectedMonthIndex,
    required this.monthLabels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padding = EdgeInsets.fromLTRB(40.0, 16.0, 16.0, 26.0);
    final plotW = size.width - padding.left - padding.right;
    final plotH = size.height - padding.top - padding.bottom;

    if (plotW <= 0 || plotH <= 0) return;

    // Find min and max for scaling
    double maxVal = 100.0;
    double minVal = 0.0;

    for (int i = 0; i < 12; i++) {
      maxVal = math.max(maxVal, math.max(incomes[i], math.max(expenses[i], nets[i])));
      minVal = math.min(minVal, nets[i]);
    }

    // Add 12% headroom
    final double range = (maxVal - minVal) * 1.15;
    final double safeRange = range <= 0.0001 ? 100.0 : range;

    double getY(double val) {
      final norm = (val - minVal) / safeRange;
      return padding.top + plotH - (norm * plotH);
    }

    double getX(int idx) {
      return padding.left + (plotW / 11) * idx;
    }

    // 1. Draw horizontal grid lines & Y labels
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    const gridLines = 4;
    for (int i = 0; i <= gridLines; i++) {
      final v = minVal + (safeRange / gridLines) * i;
      final y = getY(v);

      canvas.drawLine(Offset(padding.left, y), Offset(size.width - padding.right, y), gridPaint);

      // Y Label
      final span = TextSpan(
        text: _formatYValue(v),
        style: const TextStyle(fontSize: 10, color: Colors.white38),
      );
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(padding.left - tp.width - 6, y - tp.height / 2));
    }

    // 2. Draw Zero baseline if minVal < 0
    if (minVal < 0) {
      final zeroY = getY(0.0);
      final zeroPaint = Paint()
        ..color = Colors.white24
        ..strokeWidth = 1.2;
      canvas.drawLine(Offset(padding.left, zeroY), Offset(size.width - padding.right, zeroY), zeroPaint);
    }

    // 3. Highlight column for selected month
    if (selectedMonthIndex != null && selectedMonthIndex! >= 0 && selectedMonthIndex! < 12) {
      final selX = getX(selectedMonthIndex!);
      final highlightPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..strokeWidth = plotW / 12;
      canvas.drawLine(
        Offset(selX, padding.top),
        Offset(selX, padding.top + plotH),
        highlightPaint,
      );

      final lineIndicator = Paint()
        ..color = Colors.white24
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(selX, padding.top),
        Offset(selX, padding.top + plotH),
        lineIndicator,
      );
    }

    // 4. Draw Incomes curve (Green)
    _drawCurve(
      canvas: canvas,
      values: incomes,
      color: const Color(0xFF10B981),
      strokeWidth: 2.2,
      getX: getX,
      getY: getY,
      plotH: plotH,
      paddingTop: padding.top,
      showGradient: true,
    );

    // 5. Draw Expenses curve (Red)
    _drawCurve(
      canvas: canvas,
      values: expenses,
      color: const Color(0xFFEF4444),
      strokeWidth: 2.2,
      getX: getX,
      getY: getY,
      plotH: plotH,
      paddingTop: padding.top,
      showGradient: true,
    );

    // 6. Draw Net profit curve (Orange)
    _drawCurve(
      canvas: canvas,
      values: nets,
      color: const Color(0xFFF97316),
      strokeWidth: 2.8,
      getX: getX,
      getY: getY,
      plotH: plotH,
      paddingTop: padding.top,
      showGradient: false,
    );

    // 7. Draw X Axis Month Labels
    for (int i = 0; i < 12; i++) {
      final x = getX(i);
      final isSel = selectedMonthIndex == i;
      final span = TextSpan(
        text: monthLabels[i],
        style: TextStyle(
          fontSize: 10.5,
          color: isSel ? Colors.white : Colors.white54,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
      );
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - padding.bottom + 6));
    }
  }

  void _drawCurve({
    required Canvas canvas,
    required List<double> values,
    required Color color,
    required double strokeWidth,
    required double Function(int) getX,
    required double Function(double) getY,
    required double plotH,
    required double paddingTop,
    required bool showGradient,
  }) {
    final path = Path();
    final points = <Offset>[];

    for (int i = 0; i < 12; i++) {
      points.add(Offset(getX(i), getY(values[i])));
    }

    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX1 = p0.dx + (p1.dx - p0.dx) / 2;
      final controlY1 = p0.dy;
      final controlX2 = p0.dx + (p1.dx - p0.dx) / 2;
      final controlY2 = p1.dy;
      path.cubicTo(controlX1, controlY1, controlX2, controlY2, p1.dx, p1.dy);
    }

    // Gradient fill under curve
    if (showGradient) {
      final fillPath = Path.from(path)
        ..lineTo(points.last.dx, paddingTop + plotH)
        ..lineTo(points.first.dx, paddingTop + plotH)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(points.first.dx, paddingTop, points.last.dx - points.first.dx, plotH))
        ..style = PaintingStyle.fill;

      canvas.drawPath(fillPath, fillPaint);
    }

    // Stroke line
    final strokePaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, strokePaint);

    // Draw dots at points
    final dotPaint = Paint()..color = color;
    final dotBorderPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < points.length; i++) {
      final pt = points[i];
      final isSel = selectedMonthIndex == i;
      final radius = isSel ? 5.5 : 3.0;

      canvas.drawCircle(pt, radius, dotPaint);
      canvas.drawCircle(pt, radius, dotBorderPaint);
    }
  }

  String _formatYValue(double val) {
    if (val.abs() >= 1000) {
      return '${(val / 1000).toStringAsFixed(1)}k';
    }
    return val.toStringAsFixed(0);
  }

  @override
  bool shouldRepaint(covariant _AnnualTrendPainter oldDelegate) {
    return oldDelegate.selectedMonthIndex != selectedMonthIndex ||
        oldDelegate.incomes != incomes ||
        oldDelegate.expenses != expenses ||
        oldDelegate.nets != nets;
  }
}

// --- Custom Painter for Donut Pie Chart ---
class _MonthlyExpensePiePainter extends CustomPainter {
  final List<_PieSliceData> slices;
  final int? selectedIndex;

  _MonthlyExpensePiePainter({
    required this.slices,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2 - 8;
    final innerRadius = outerRadius * 0.58;

    double total = 0.0;
    for (final s in slices) {
      total += s.amount;
    }
    if (total <= 0.0001) return;

    double startAngle = -math.pi / 2;

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final sweepAngle = (slice.amount / total) * 2 * math.pi;
      final isSelected = selectedIndex == i;

      final currentOuter = isSelected ? outerRadius + 5.0 : outerRadius;
      final currentInner = isSelected ? innerRadius - 2.0 : innerRadius;

      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.fill;

      // Build donut slice path
      final path = Path()
        ..arcTo(
          Rect.fromCircle(center: center, radius: currentOuter),
          startAngle + 0.015,
          sweepAngle - 0.03,
          false,
        )
        ..arcTo(
          Rect.fromCircle(center: center, radius: currentInner),
          startAngle + sweepAngle - 0.015,
          -(sweepAngle - 0.03),
          false,
        )
        ..close();

      canvas.drawPath(path, paint);

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyExpensePiePainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex || oldDelegate.slices != slices;
  }
}
