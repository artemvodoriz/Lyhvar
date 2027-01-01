import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../services/app_haptics.dart';
import '../services/budget_repository_interface.dart';
import '../services/currency_catalog.dart';
import '../services/currency_rate_service.dart';
import '../services/localization_service.dart';
import '../services/month_helper.dart';
import '../widgets/app_icon.dart';
import '../widgets/confirm_month_create_dialog.dart';
import '../widgets/metal_background.dart';

part 'charts_month_picker.dart';
part 'charts_category_sheet.dart';
part 'charts_painters.dart';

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
  List<MonthlyCurrencyTotal> _yearTotals = [];
  MonthlyBudget? _selectedMonthBudget;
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

  Future<List<MonthlyCurrencyTotal>> _loadYearTotalsFallback(String year) async {
    final availableSet = _availableMonths.toSet();
    final monthIds = [
      for (int m = 1; m <= 12; m++) '$year-${m.toString().padLeft(2, '0')}',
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

    final totals = <MonthlyCurrencyTotal>[];
    for (int i = 0; i < monthIds.length; i++) {
      final b = loaded[i];
      if (b == null) continue;
      final grouped = <String, double>{};
      for (final tx in b.transactions) {
        if (tx.amount == 0) continue;
        final isInc = tx.amount > 0;
        final curr = _resolveTxCurrency(tx);
        final key = '${isInc ? 1 : 0}|$curr';
        grouped[key] = (grouped[key] ?? 0.0) + tx.amount.abs();
      }
      for (final entry in grouped.entries) {
        final sep = entry.key.indexOf('|');
        totals.add(MonthlyCurrencyTotal(
          monthId: monthIds[i],
          currency: entry.key.substring(sep + 1),
          isIncome: entry.key.startsWith('1|'),
          total: entry.value,
        ));
      }
    }
    return totals;
  }

  Future<void> _loadSelectedMonthBudget(String monthId) async {
    MonthlyBudget? budget;
    if (_availableMonths.contains(monthId)) {
      try {
        budget = await widget.repository.loadMonth(monthId);
      } catch (_) {
        budget = null;
      }
    }
    if (mounted && _selectedMonthId == monthId) {
      setState(() => _selectedMonthBudget = budget);
    }
  }

  Future<void> _loadYearBudgets() async {
    final repo = widget.repository;
    final targetYear = _selectedYear;
    final targetMonthId = _selectedMonthId;

    final totalsFuture = repo is IAnnualSummaryRepository
        ? (repo as IAnnualSummaryRepository).loadYearCurrencyTotals(targetYear)
        : _loadYearTotalsFallback(targetYear);

    final selectedFuture = _availableMonths.contains(targetMonthId)
        ? repo.loadMonth(targetMonthId).catchError((_) => null)
        : Future<MonthlyBudget?>.value(null);

    final totals = await totalsFuture;
    final selectedBudget = await selectedFuture;

    if (mounted) {
      if (_selectedYear == targetYear) {
        _yearTotals = totals;
      }
      if (_selectedMonthId == targetMonthId) {
        _selectedMonthBudget = selectedBudget;
      }
    } else {
      _yearTotals = totals;
      _selectedMonthBudget = selectedBudget;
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
    } else {
      await _loadSelectedMonthBudget(newMonthId);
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
    final yearPrefix = '$_selectedYear-';

    for (final row in _yearTotals) {
      if (!row.monthId.startsWith(yearPrefix)) continue;
      final parts = row.monthId.split('-');
      if (parts.length != 2) continue;
      final monthNum = int.tryParse(parts[1]);
      if (monthNum == null || monthNum < 1 || monthNum > 12) continue;
      final converted = CurrencyRateService.instance.convert(
        row.total,
        from: row.currency,
        to: targetCurrency,
      );
      if (row.isIncome) {
        monthlyIncomes[monthNum - 1] += converted;
        totalIncome += converted;
      } else {
        monthlyExpenses[monthNum - 1] += converted;
        totalExpense += converted;
      }
    }

    for (int i = 0; i < 12; i++) {
      monthlyNets[i] = monthlyIncomes[i] - monthlyExpenses[i];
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
                    final targetMonthId = '$_selectedYear-${(monthIdx + 1).toString().padLeft(2, '0')}';
                    setState(() {
                      _selectedChartMonthIndex = monthIdx;
                      _selectedMonthId = targetMonthId;
                    });
                    widget.onMonthChanged?.call(_selectedMonthId);
                    _loadSelectedMonthBudget(targetMonthId);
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


  // --- Monthly Expense Breakdown (Pie Chart + Category List) ---
  Widget _buildMonthlyExpenseCard() {
    final targetCurrency = CurrencyRateService.instance.mainCurrency;
    final currencySymbol = CurrencyCatalog.getSymbol(targetCurrency);

    final budget = _selectedMonthBudget;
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

}
