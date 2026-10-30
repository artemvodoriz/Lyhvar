import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/monthly_budget.dart';
import '../models/tax_allowance_item.dart';
import '../models/transaction_item.dart';
import '../services/app_haptics.dart';
import '../services/budget_repository_interface.dart';
import '../services/business_report_service.dart';
import '../services/localization_service.dart';
import '../widgets/metal_background.dart';
import '../widgets/vfd_display.dart';
import '../widgets/app_dialog.dart';
import 'add_transaction_screen.dart';

/// Standalone PRO hub for business accounting, asset depreciation (AfA),
/// tax allowances (Home-Office, mileage), and clean P&L reporting.
class BusinessHubScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String initialMonthId;

  const BusinessHubScreen({
    super.key,
    required this.repository,
    required this.initialMonthId,
  });

  @override
  State<BusinessHubScreen> createState() => _BusinessHubScreenState();
}

class _BusinessHubScreenState extends State<BusinessHubScreen> with SingleTickerProviderStateMixin {
  late String _currentMonthId;
  MonthlyBudget? _budget;
  List<BusinessAsset> _assets = [];
  List<AccountModel> _accounts = [];
  bool _isLoading = true;

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _currentMonthId = widget.initialMonthId;
    _tabController = TabController(length: 4, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final b = await widget.repository.loadMonth(_currentMonthId);
      final asts = await widget.repository.loadAssets();
      final accs = await widget.repository.loadAccounts();

      if (mounted) {
        setState(() {
          _budget = b;
          _assets = asts;
          _accounts = accs;
          _isLoading = false;
        });
      }

      // Automatically sync markdown business companion file
      if (b != null) {
        await widget.repository.syncBusinessReport(_currentMonthId);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _changeMonth(int offset) async {
    final parts = _currentMonthId.split('-');
    if (parts.length != 2) return;
    int year = int.tryParse(parts[0]) ?? DateTime.now().year;
    int month = int.tryParse(parts[1]) ?? DateTime.now().month;

    month += offset;
    if (month > 12) {
      month = 1;
      year++;
    } else if (month < 1) {
      month = 12;
      year--;
    }

    final newMonthId = '$year-${month.toString().padLeft(2, '0')}';
    setState(() => _currentMonthId = newMonthId);
    await _loadData();
  }

  // --- Calculations ---

  Map<String, AccountModel> get _accountMap => {for (final a in _accounts) a.name: a};

  List<TransactionItem> get _businessTransactions {
    if (_budget == null) return [];
    return _budget!.transactions
        .where((tx) => BusinessReportService.isTransactionBusiness(tx, _accountMap))
        .toList();
  }

  double get _grossRevenueEur {
    if (_budget == null) return 0.0;
    double sum = 0.0;
    for (final tx in _businessTransactions.where((t) => t.isIncome)) {
      final pct = BusinessReportService.getEffectiveBusinessPercent(tx, _accountMap);
      final amt = tx.amount * (pct / 100.0);
      sum += tx.currency == 'EUR' ? amt : amt * _budget!.exchangeRateUsdEur;
    }
    return sum;
  }

  double get _operatingExpensesEur {
    if (_budget == null) return 0.0;
    double sum = 0.0;
    for (final tx in _businessTransactions.where((t) => t.isExpense)) {
      final pct = BusinessReportService.getEffectiveBusinessPercent(tx, _accountMap);
      final amt = tx.amount * (pct / 100.0);
      sum += tx.currency == 'EUR' ? amt : amt * _budget!.exchangeRateUsdEur;
    }
    return sum.abs();
  }

  double get _monthlyDepreciationEur {
    if (_budget == null) return 0.0;
    double sum = 0.0;
    for (final asset in _assets.where((a) => a.isDepreciableInMonth(_currentMonthId))) {
      final dep = asset.depreciationForMonth(_currentMonthId);
      sum += asset.currency == 'EUR' ? dep : dep * _budget!.exchangeRateUsdEur;
    }
    return sum;
  }

  double get _totalAllowancesEur {
    if (_budget == null) return 0.0;
    double sum = 0.0;
    for (final item in _budget!.taxAllowances) {
      final amt = item.amount.abs();
      sum += item.currency == 'EUR' ? amt : amt * _budget!.exchangeRateUsdEur;
    }
    return sum;
  }

  double get _netBusinessProfitEur {
    return _grossRevenueEur - _operatingExpensesEur - _monthlyDepreciationEur - _totalAllowancesEur;
  }

  // --- Dialogs ---

  /// Opens dialog to input flat allowances or per-unit (home-office days, mileage, hours).
  Future<void> _showAddAllowanceDialog() async {
    final titleCtrl = TextEditingController(text: 'Home-Office');
    final qtyCtrl = TextEditingController(text: '18');
    final rateCtrl = TextEditingController(text: '6.00');
    String selectedUnit = 'days'; // days, distance, hours, flat, custom
    String unitLabel = 'дні';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final qty = double.tryParse(qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
          final rate = double.tryParse(rateCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
          final total = selectedUnit == 'flat' ? rate : (qty * rate);

          return AlertDialog(
            backgroundColor: AppDialog.backgroundColor,
            shape: AppDialog.shape,
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            actionsAlignment: MainAxisAlignment.center,
            title: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.home_work_outlined, color: AppDialog.businessColor, size: 22),
                  SizedBox(width: 8),
                  Text('Податкове нарахування', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Назва статті / призначення:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: titleCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Тип розрахунку:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: selectedUnit,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'days', child: Text('Дні (Home-Office, добові)')),
                      DropdownMenuItem(value: 'distance', child: Text('Кілометри / Милі (Транспорт)')),
                      DropdownMenuItem(value: 'hours', child: Text('Години (Оренда / сервіс)')),
                      DropdownMenuItem(value: 'flat', child: Text('Фіксована сума (Інтернет/Зв\'язок)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDlg(() {
                          selectedUnit = val;
                          if (val == 'days') {
                            unitLabel = 'дні';
                            if (titleCtrl.text.isEmpty) titleCtrl.text = 'Home-Office';
                          } else if (val == 'distance') {
                            unitLabel = 'км';
                            if (titleCtrl.text == 'Home-Office') titleCtrl.text = 'Робочі поїздки';
                          } else if (val == 'hours') {
                            unitLabel = 'год';
                          } else if (val == 'flat') {
                            unitLabel = 'фікс';
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  if (selectedUnit != 'flat') ...[
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Кількість ($unitLabel):', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 4),
                              TextField(
                                controller: qtyCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                onChanged: (_) => setDlg(() {}),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: const Color(0xFF0F172A),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Ставка за 1 од. (€):', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 4),
                              TextField(
                                controller: rateCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                onChanged: (_) => setDlg(() {}),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: const Color(0xFF0F172A),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Фіксована сума списання (€):', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 4),
                        TextField(
                          controller: rateCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: const TextStyle(color: Colors.white, fontSize: 15),
                          onChanged: (_) => setDlg(() {}),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFF0F172A),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Сума до вирахування:', style: TextStyle(color: Colors.white70)),
                        Text(
                          '-${total.toStringAsFixed(2)} €',
                          style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              AppDialog.cancelButton(
                onPressed: () => Navigator.pop(ctx),
              ),
              AppDialog.primaryButton(
                text: 'Додати',
                backgroundColor: AppDialog.businessColor,
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  final item = TaxAllowanceItem(
                    id: '${_currentMonthId}_${DateTime.now().millisecondsSinceEpoch}',
                    monthId: _currentMonthId,
                    title: titleCtrl.text.trim(),
                    unitType: selectedUnit,
                    unitLabel: unitLabel,
                    quantity: selectedUnit == 'flat' ? 1.0 : qty,
                    ratePerUnit: rate,
                    amount: -total.abs(),
                    currency: 'EUR',
                  );

                  if (_budget != null) {
                    final updatedAllowances = List<TaxAllowanceItem>.from(_budget!.taxAllowances)..add(item);
                    final updatedBudget = MonthlyBudget(
                      monthId: _budget!.monthId,
                      title: _budget!.title,
                      exchangeRateUsdEur: _budget!.exchangeRateUsdEur,
                      openingBalances: _budget!.openingBalances,
                      transfers: _budget!.transfers,
                      transactions: _budget!.transactions,
                      taxAllowances: updatedAllowances,
                    );
                    await widget.repository.saveMonth(updatedBudget);
                    await _loadData();
                  }
                  Navigator.pop(ctx);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  /// Opens dialog to add business equipment subject to depreciation (AfA).
  Future<void> _showAddAssetDialog() async {
    final nameCtrl = TextEditingController(text: 'MacBook Pro');
    final costCtrl = TextEditingController(text: '3200.00');
    final monthsCtrl = TextEditingController(text: '36');
    final percentCtrl = TextEditingController(text: '100');
    DateTime purchaseDate = DateTime.now();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final cost = double.tryParse(costCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
          final months = int.tryParse(monthsCtrl.text.trim()) ?? 36;
          final pct = int.tryParse(percentCtrl.text.trim()) ?? 100;
          final monthlyDep = months > 0 ? (cost * (pct / 100.0)) / months : 0.0;

          return AlertDialog(
            backgroundColor: AppDialog.backgroundColor,
            shape: AppDialog.shape,
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            actionsAlignment: MainAxisAlignment.center,
            title: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.devices, color: AppDialog.warningColor, size: 22),
                  SizedBox(width: 8),
                  Text('Додати актив (AfA)', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Назва обладнання:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'напр. MacBook Pro M3',
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Початкова ціна (€):', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: costCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              onChanged: (_) => setDlg(() {}),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Строк (міс):', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: monthsCtrl,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              onChanged: (_) => setDlg(() {}),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Частка бізнесу (%):', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 4),
                            TextField(
                              controller: percentCtrl,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              onChanged: (_) => setDlg(() {}),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Дата покупки:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 4),
                            InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: purchaseDate,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null) {
                                  setDlg(() => purchaseDate = picked);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F172A),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.white12),
                                ),
                                child: Text(
                                  DateFormat('yyyy-MM-dd').format(purchaseDate),
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Щомісячне списання (AfA):', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        Text(
                          '-${monthlyDep.toStringAsFixed(2)} € / міс',
                          style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              AppDialog.cancelButton(
                onPressed: () => Navigator.pop(ctx),
              ),
              AppDialog.primaryButton(
                text: 'Зберегти',
                backgroundColor: AppDialog.warningColor,
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty || cost <= 0) return;
                  final asset = BusinessAsset(
                    id: 'asset_${DateTime.now().millisecondsSinceEpoch}',
                    name: nameCtrl.text.trim(),
                    purchaseDate: DateFormat('yyyy-MM-dd').format(purchaseDate),
                    initialCost: cost,
                    usefulLifeMonths: months,
                    businessPercent: pct,
                  );
                  await widget.repository.addAsset(asset);
                  await _loadData();
                  Navigator.pop(ctx);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  // --- Main Build ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090D16),
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.work_outline, color: Color(0xFF38BDF8), size: 20),
            const SizedBox(width: 8),
            const Text(
              'Бізнес та Податки',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFF59E0B), width: 1),
              ),
              child: const Text(
                'PRO',
                style: TextStyle(color: Color(0xFFF59E0B), fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            tooltip: 'Оновити дані',
            onPressed: _loadData,
          ),
        ],
      ),
      body: MetalBackground(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Column(
                  children: [
                    // Month Navigation Bar
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left, color: Colors.white70),
                            onPressed: () => _changeMonth(-1),
                          ),
                          Text(
                            _budget?.title ?? _currentMonthId,
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right, color: Colors.white70),
                            onPressed: () => _changeMonth(1),
                          ),
                        ],
                      ),
                    ),

                    // Top VFD Dashboard Card (P&L figures)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _buildVfdPnLCard(),
                    ),

                    const SizedBox(height: 12),

                    // Action buttons (Add Home-Office, Add Asset, Open MD)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF38BDF8),
                                side: const BorderSide(color: Color(0xFF38BDF8), width: 1.2),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              icon: const Icon(Icons.home_work_outlined, size: 16),
                              label: const Text('Home-Office', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: _showAddAllowanceDialog,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFF59E0B),
                                side: const BorderSide(color: Color(0xFFF59E0B), width: 1.2),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              icon: const Icon(Icons.devices, size: 16),
                              label: const Text('+ Актив (AfA)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: _showAddAssetDialog,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Tab Bar
                    Container(
                      color: const Color(0xFF1E293B),
                      child: TabBar(
                        controller: _tabController,
                        indicatorColor: const Color(0xFF38BDF8),
                        labelColor: const Color(0xFF38BDF8),
                        unselectedLabelColor: Colors.white60,
                        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        tabs: const [
                          Tab(text: 'Транзакції'),
                          Tab(text: 'Активи (AfA)'),
                          Tab(text: 'Норми'),
                          Tab(text: 'Річна довідка'),
                        ],
                      ),
                    ),

                    // Tab Views
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildTransactionsTab(),
                          _buildAssetsTab(),
                          _buildAllowancesTab(),
                          _buildAnnualInfoTab(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  // --- Widget Builders ---

  Widget _buildVfdPnLCard() {
    return Card(
      elevation: 0,
      color: const Color(0xFF090D16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: const Color(0xFF38BDF8).withOpacity(0.35), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'ЧИСТИЙ ПРИБУТОК (EÜR / P&L)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                    color: Color(0xFF38BDF8),
                  ),
                ),
                Text(
                  '${_netBusinessProfitEur >= 0 ? "+" : ""}${_netBusinessProfitEur.toStringAsFixed(2)} €',
                  style: TextStyle(
                    color: _netBusinessProfitEur >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(color: Colors.white12, height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildPnLMiniItem('Валовий дохід', '+${_grossRevenueEur.toStringAsFixed(2)} €', const Color(0xFF10B981)),
                _buildPnLMiniItem('Витрати (%)', '-${_operatingExpensesEur.toStringAsFixed(2)} €', const Color(0xFFEF4444)),
                _buildPnLMiniItem('Амортизація', '-${_monthlyDepreciationEur.toStringAsFixed(2)} €', const Color(0xFFF59E0B)),
                _buildPnLMiniItem('Норми', '-${_totalAllowancesEur.toStringAsFixed(2)} €', const Color(0xFFA78BFA)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPnLMiniItem(String title, String val, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        const SizedBox(height: 2),
        Text(val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _buildTransactionsTab() {
    final txs = _businessTransactions;
    if (txs.isEmpty) {
      return const Center(
        child: Text('Немає бізнес-транзакцій за цей місяць.', style: TextStyle(color: Colors.white54)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: txs.length,
      itemBuilder: (ctx, i) {
        final tx = txs[i];
        final pct = BusinessReportService.getEffectiveBusinessPercent(tx, _accountMap);
        final taxAmt = tx.amount * (pct / 100.0);

        return Card(
          color: const Color(0xFF1E293B),
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: Icon(
              tx.isIncome ? Icons.north_east : Icons.south_east,
              color: tx.isIncome ? const Color(0xFF10B981) : const Color(0xFFEF4444),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    tx.category + (tx.subcategory.isNotEmpty ? ' - ${tx.subcategory}' : ''),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('$pct%', style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            subtitle: Text(
              '${tx.displayDate} • ${tx.account}${tx.note.isNotEmpty ? ' • ${tx.note}' : ''}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${taxAmt >= 0 ? "+" : ""}${taxAmt.toStringAsFixed(2)} ${tx.currency}',
                  style: TextStyle(
                    color: tx.isIncome ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                if (pct < 100)
                  Text(
                    'чек: ${tx.amount.toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAssetsTab() {
    if (_assets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Немає доданої техніки чи обладнання.', style: TextStyle(color: Colors.white54)),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
              icon: const Icon(Icons.add, color: Colors.black),
              label: const Text('Додати актив (AfA)', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              onPressed: _showAddAssetDialog,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _assets.length,
      itemBuilder: (ctx, i) {
        final asset = _assets[i];
        final isActive = asset.isDepreciableInMonth(_currentMonthId);
        final depMonth = asset.depreciationForMonth(_currentMonthId);
        final remaining = asset.remainingValueAt(_currentMonthId);

        return Card(
          color: const Color(0xFF1E293B),
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(asset.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () async {
                        await widget.repository.deleteAsset(asset.id);
                        await _loadData();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Куплено: ${asset.purchaseDate} • Ціна: ${asset.initialCost.toStringAsFixed(2)} € • Строк: ${asset.usefulLifeMonths} міс (${asset.businessPercent}%)',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                const Divider(color: Colors.white12, height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Амортизація за місяць:', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        Text(
                          isActive ? '-${depMonth.toStringAsFixed(2)} €' : 'Списано',
                          style: TextStyle(
                            color: isActive ? const Color(0xFFF59E0B) : Colors.white38,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Залишкова вартість:', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        Text(
                          '${remaining.toStringAsFixed(2)} €',
                          style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 13),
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
    );
  }

  Widget _buildAllowancesTab() {
    final allowances = _budget?.taxAllowances ?? [];
    if (allowances.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Немає податкових нарахувань за цей місяць.', style: TextStyle(color: Colors.white54)),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF38BDF8)),
              icon: const Icon(Icons.add, color: Colors.black),
              label: const Text('Внести Home-Office / Дні', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              onPressed: _showAddAllowanceDialog,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: allowances.length,
      itemBuilder: (ctx, i) {
        final item = allowances[i];
        return Card(
          color: const Color(0xFF1E293B),
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: const Icon(Icons.home_work_outlined, color: Color(0xFF38BDF8)),
            title: Text(item.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            subtitle: Text(
              '${item.quantity % 1 == 0 ? item.quantity.toInt() : item.quantity} ${item.unitLabel} × ${item.ratePerUnit.toStringAsFixed(2)} ${item.currency}',
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${item.amount.toStringAsFixed(2)} ${item.currency}',
                  style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 15),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                  onPressed: () async {
                    if (_budget != null) {
                      final updated = List<TaxAllowanceItem>.from(_budget!.taxAllowances)..removeAt(i);
                      final updatedBudget = MonthlyBudget(
                        monthId: _budget!.monthId,
                        title: _budget!.title,
                        exchangeRateUsdEur: _budget!.exchangeRateUsdEur,
                        openingBalances: _budget!.openingBalances,
                        transfers: _budget!.transfers,
                        transactions: _budget!.transactions,
                        taxAllowances: updated,
                      );
                      await widget.repository.saveMonth(updatedBudget);
                      await _loadData();
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnnualInfoTab() {
    if (_budget == null) return const SizedBox();

    final healthTxs = _budget!.transactions.where((t) => BusinessReportService.isHealthInsurance(t)).toList();
    final childTxs = _budget!.transactions.where((t) => BusinessReportService.isChildBenefit(t)).toList();

    final healthSum = healthTxs.fold(0.0, (s, t) => s + t.amount.abs());
    final childSum = childTxs.fold(0.0, (s, t) => s + t.amount.abs());

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Особисті показники для річної декларації',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Ці суми не зменшують операційний прибуток бізнесу, але потрібні для подачі річного звіту (Einkommensteuererklärung тощо).',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Card(
            color: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.medical_services_outlined, color: Color(0xFFEF4444)),
              title: const Text('Медичне страхування (Krankenversicherung)', style: TextStyle(color: Colors.white, fontSize: 14)),
              subtitle: Text('${healthTxs.length} платежів за цей місяць', style: const TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: Text(
                healthSum > 0 ? '-${healthSum.toStringAsFixed(2)} €' : '0.00 €',
                style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: const Icon(Icons.child_care_outlined, color: Color(0xFF10B981)),
              title: const Text('Допомога на дітей (Kindergeld)', style: TextStyle(color: Colors.white, fontSize: 14)),
              subtitle: Text('${childTxs.length} надходжень за цей місяць', style: const TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: Text(
                '+${childSum.toStringAsFixed(2)} €',
                style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                const Icon(Icons.folder_outlined, color: Color(0xFF38BDF8), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Файл бізнес-звіту збережено в:\nbudget_data/business/$_currentMonthId.md',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

