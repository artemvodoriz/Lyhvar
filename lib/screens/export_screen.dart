import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../models/monthly_budget.dart';
import '../services/app_haptics.dart';
import '../services/budget_repository_interface.dart';
import '../services/business_feature_service.dart';
import '../services/currency_catalog.dart';
import '../services/currency_rate_service.dart';
import '../services/excel_export_service.dart';
import '../services/localization_service.dart';
import '../widgets/metal_background.dart';

/// Monthly breakdown row displayed in the dual-pane export live preview.
class ExportMonthPreviewRow {
  final String monthId;
  final int operationsCount;
  final double incomeMain;
  final double expenseMain;

  const ExportMonthPreviewRow({
    required this.monthId,
    required this.operationsCount,
    required this.incomeMain,
    required this.expenseMain,
  });

  double get netMain => incomeMain - expenseMain;
}

/// Summary payload emitted by [ExportScreen] for dual-pane live report preview.
class ExportPreviewSummary {
  final String startMonthId;
  final String endMonthId;
  final int monthsCount;
  final int operationsCount;
  final int accountsCount;
  final String mainCurrencySymbol;
  final bool includeBusinessSheet;
  final List<ExportMonthPreviewRow> rows;

  const ExportPreviewSummary({
    required this.startMonthId,
    required this.endMonthId,
    required this.monthsCount,
    required this.operationsCount,
    required this.accountsCount,
    required this.mainCurrencySymbol,
    required this.includeBusinessSheet,
    required this.rows,
  });
}

/// Screen for selecting reporting periods and exporting budget data to Excel.
class ExportScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final String currentMonthId;
  final bool isEmbedded;
  final ValueChanged<ExportPreviewSummary>? onPreviewUpdated;

  const ExportScreen({
    super.key,
    required this.repository,
    required this.currentMonthId,
    this.isEmbedded = false,
    this.onPreviewUpdated,
  });

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

enum _ExportPreset { currentMonth, last3Months, thisYear, allTime, custom }

enum _ExportFormat { excel, markdown }

class _ExportScreenState extends State<ExportScreen> {
  List<String> _availableMonths = [];
  List<AccountModel> _accounts = [];

  late String _startMonthId;
  late String _endMonthId;
  _ExportPreset _activePreset = _ExportPreset.thisYear;
  _ExportFormat _exportFormat = _ExportFormat.excel;

  bool _isLoading = true;
  bool _isExporting = false;

  // Cached preview statistics
  int _previewMonthsCount = 0;
  int _previewOperationsCount = 0;
  int _previewAccountsCount = 0;

  @override
  void initState() {
    super.initState();
    _startMonthId = widget.currentMonthId;
    _endMonthId = widget.currentMonthId;
    _initData();
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    try {
      final months = await widget.repository.listAvailableMonths();
      // Ensure sorted chronologically (ascending: e.g. 2026-01 ... 2026-10)
      _availableMonths = List<String>.from(months)..sort();
      _accounts = await widget.repository.loadAccounts();

      if (_availableMonths.isNotEmpty) {
        // Default to "This Year" or available range
        _applyPreset(_ExportPreset.thisYear, recalculateStats: false);
      }
      await _updatePreviewStats();
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _applyPreset(_ExportPreset preset, {bool recalculateStats = true}) {
    if (_availableMonths.isEmpty) return;

    final targetMonth = widget.currentMonthId.isNotEmpty ? widget.currentMonthId : _availableMonths.last;
    final currentYear = targetMonth.split('-')[0];

    switch (preset) {
      case _ExportPreset.currentMonth:
        _startMonthId = targetMonth;
        _endMonthId = targetMonth;
        break;

      case _ExportPreset.last3Months:
        final idx = _availableMonths.indexOf(targetMonth);
        if (idx != -1) {
          final startIdx = (idx - 2).clamp(0, _availableMonths.length - 1);
          _startMonthId = _availableMonths[startIdx];
          _endMonthId = targetMonth;
        } else {
          final startIdx = (_availableMonths.length - 3).clamp(0, _availableMonths.length - 1);
          _startMonthId = _availableMonths[startIdx];
          _endMonthId = _availableMonths.last;
        }
        break;

      case _ExportPreset.thisYear:
        final yearMonths = _availableMonths.where((m) => m.startsWith(currentYear)).toList();
        if (yearMonths.isNotEmpty) {
          _startMonthId = yearMonths.first;
          _endMonthId = yearMonths.last;
        } else {
          _startMonthId = _availableMonths.first;
          _endMonthId = _availableMonths.last;
        }
        break;

      case _ExportPreset.allTime:
        _startMonthId = _availableMonths.first;
        _endMonthId = _availableMonths.last;
        break;

      case _ExportPreset.custom:
        break;
    }

    _activePreset = preset;
    if (recalculateStats) {
      _updatePreviewStats();
    }
  }

  List<String> _getSelectedMonthIds() {
    final startIdx = _availableMonths.indexOf(_startMonthId);
    final endIdx = _availableMonths.indexOf(_endMonthId);

    if (startIdx == -1 || endIdx == -1) return [];

    final minIdx = startIdx <= endIdx ? startIdx : endIdx;
    final maxIdx = startIdx <= endIdx ? endIdx : startIdx;

    return _availableMonths.sublist(minIdx, maxIdx + 1);
  }

  Future<void> _updatePreviewStats() async {
    final selectedIds = _getSelectedMonthIds();
    int opCount = 0;
    final activeAccNames = <String>{};
    final mainCurrency = CurrencyRateService.instance.mainCurrency;
    final mainSymbol = CurrencyCatalog.getSymbol(mainCurrency);
    final rows = <ExportMonthPreviewRow>[];

    for (final mId in selectedIds) {
      final MonthlyBudget? budget = await widget.repository.loadMonth(mId);
      double monthIncome = 0.0;
      double monthExpense = 0.0;
      int monthOps = 0;

      if (budget != null) {
        monthOps = budget.transactions.length + budget.transfers.length;
        opCount += monthOps;
        activeAccNames.addAll(budget.openingBalances.keys);
        for (final tx in budget.transactions) {
          if (tx.account.isNotEmpty) activeAccNames.add(tx.account);
          final converted = CurrencyRateService.instance.convert(
            tx.amount.abs(),
            from: tx.currency,
            to: mainCurrency,
          );
          if (tx.amount > 0) {
            monthIncome += converted;
          } else if (tx.amount < 0) {
            monthExpense += converted;
          }
        }
        for (final tr in budget.transfers) {
          if (tr.fromAccount != '-' && tr.fromAccount.isNotEmpty) activeAccNames.add(tr.fromAccount);
          if (tr.toAccount != '-' && tr.toAccount.isNotEmpty) activeAccNames.add(tr.toAccount);
        }
      }

      rows.add(ExportMonthPreviewRow(
        monthId: mId,
        operationsCount: monthOps,
        incomeMain: monthIncome,
        expenseMain: monthExpense,
      ));
    }

    if (mounted) {
      setState(() {
        _previewMonthsCount = selectedIds.length;
        _previewOperationsCount = opCount;
        _previewAccountsCount = activeAccNames.length;
      });
      widget.onPreviewUpdated?.call(ExportPreviewSummary(
        startMonthId: selectedIds.isNotEmpty ? selectedIds.first : _startMonthId,
        endMonthId: selectedIds.isNotEmpty ? selectedIds.last : _endMonthId,
        monthsCount: selectedIds.length,
        operationsCount: opCount,
        accountsCount: activeAccNames.length,
        mainCurrencySymbol: mainSymbol,
        includeBusinessSheet: BusinessFeatureService.isEnabled.value,
        rows: rows,
      ));
    }
  }

  String _formatMonthTitle(String monthId) {
    final parts = monthId.split('-');
    if (parts.length != 2) return monthId;
    final mNum = int.tryParse(parts[1]) ?? 1;
    final mName = 'month_$mNum'.tr();
    return '$mName ${parts[0]}';
  }

  Future<void> _handleExport() async {
    final selectedMonthIds = _getSelectedMonthIds();
    if (selectedMonthIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('export_no_data'.tr()),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isExporting = true);
    await AppHaptics.buttonClick();

    try {
      if (_exportFormat == _ExportFormat.markdown) {
        final res = await widget.repository.exportMarkdownBackup(
          monthIds: selectedMonthIds,
        );
        if (!mounted) return;
        if (res['cancelled'] == true) return;

        if (res['success'] == true) {
          final count = res['exportedCount'] ?? selectedMonthIds.length;
          await AppHaptics.buttonClick();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Color(0xFF38BDF8), size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${'export_md_success'.tr()}$count')),
                  ],
                ),
                backgroundColor: const Color(0xFF1E293B),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        } else {
          final err = res['error'] ?? 'export_failed'.tr();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${'export_failed'.tr()}: $err'),
                backgroundColor: const Color(0xFFEF4444),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
        return;
      }

      final exportService = ExcelExportService(repository: widget.repository);
      final bytes = await exportService.generateExcelReport(
        monthIds: selectedMonthIds,
        allAccounts: _accounts,
      );

      final cleanStart = _startMonthId.replaceAll('-', '_');
      final cleanEnd = _endMonthId.replaceAll('-', '_');
      final defaultFileName = '${'export_file_default_name'.tr()}_$cleanStart-$cleanEnd.xlsx';

      final res = await widget.repository.saveExportedFile(
        bytes: bytes,
        fileName: defaultFileName,
      );

      if (!mounted) return;
      if (res['cancelled'] == true) return;

      if (res['success'] == true) {
        final savedName = res['fileName'] ?? defaultFileName;
        await AppHaptics.buttonClick();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: Color(0xFF10B981), size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${'export_success'.tr()}: $savedName')),
                ],
              ),
              backgroundColor: const Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        final err = res['error'] ?? 'export_failed'.tr();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${'export_failed'.tr()}: $err'),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${'export_failed'.tr()}: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  void _showMonthPicker({required bool isStart}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final currentSelection = isStart ? _startMonthId : _endMonthId;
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
                  isStart ? 'export_period_start'.tr() : 'export_period_end'.tr(),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _availableMonths.length,
                    itemBuilder: (context, index) {
                      final mId = _availableMonths[index];
                      final isSelected = mId == currentSelection;
                      return ListTile(
                        title: Text(
                          _formatMonthTitle(mId),
                          style: TextStyle(
                            color: isSelected ? const Color(0xFF10B981) : Colors.white,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        trailing: isSelected ? const Icon(Icons.check, color: Color(0xFF10B981)) : null,
                        onTap: () {
                          AppHaptics.selectionTick();
                          Navigator.pop(ctx);
                          setState(() {
                            if (isStart) {
                              _startMonthId = mId;
                              // If start becomes greater than end, sync end with start
                              if (_availableMonths.indexOf(_startMonthId) > _availableMonths.indexOf(_endMonthId)) {
                                _endMonthId = _startMonthId;
                              }
                            } else {
                              _endMonthId = mId;
                              // If end becomes less than start, sync start with end
                              if (_availableMonths.indexOf(_endMonthId) < _availableMonths.indexOf(_startMonthId)) {
                                _startMonthId = _endMonthId;
                              }
                            }
                            _activePreset = _ExportPreset.custom;
                          });
                          _updatePreviewStats();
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
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        final content = _isLoading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // SECTION 0: Export Format Selector
                    _buildFormatSection(),
                    const SizedBox(height: 16),

                    // SECTION 1: Reporting Period Card
                    _buildPeriodCard(),
                    const SizedBox(height: 14),

                    // SECTION 2: Quick Preset Chips
                    _buildPresetsSection(),
                    const SizedBox(height: 20),

                    // SECTION 3: Summary / Preview Stats Card
                    _buildStatsCard(),
                    const SizedBox(height: 28),

                    // SECTION 4: Export Action Button
                    _buildExportButton(),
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
              title: Text('export_screen_title'.tr()),
              centerTitle: true,
            ),
            body: content,
          ),
        );
      },
    );
  }

  Widget _buildPeriodCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 16, color: Color(0xFF10B981)),
              const SizedBox(width: 8),
              Text(
                'export_period_section'.tr(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  color: Color(0xFF818CF8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              // Start Month Picker
              Expanded(
                child: _buildMonthSelector(
                  label: 'export_period_start'.tr(),
                  monthId: _startMonthId,
                  onTap: () => _showMonthPicker(isStart: true),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward_rounded, color: Colors.white30, size: 18),
              ),
              // End Month Picker
              Expanded(
                child: _buildMonthSelector(
                  label: 'export_period_end'.tr(),
                  monthId: _endMonthId,
                  onTap: () => _showMonthPicker(isStart: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMonthSelector({
    required String label,
    required String monthId,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.white60),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _formatMonthTitle(monthId),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white60, size: 18),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetsSection() {
    final presets = [
      (_ExportPreset.currentMonth, 'export_preset_current_month'.tr()),
      (_ExportPreset.last3Months, 'export_preset_last_3_months'.tr()),
      (_ExportPreset.thisYear, 'export_preset_this_year'.tr()),
      (_ExportPreset.allTime, 'export_preset_all_time'.tr()),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: presets.map((p) {
        final isSelected = _activePreset == p.$1;
        return InkWell(
          onTap: () {
            AppHaptics.selectionTick();
            setState(() {
              _applyPreset(p.$1);
            });
          },
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF10B981).withValues(alpha: 0.18) : const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFF10B981) : const Color(0xFF334155),
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Text(
              p.$2,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF34D399) : Colors.white70,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStatsCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_outlined, size: 16, color: Color(0xFF38BDF8)),
              const SizedBox(width: 8),
              Text(
                'export_preview_section'.tr(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  color: Colors.white38,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  icon: Icons.date_range_rounded,
                  iconColor: const Color(0xFF10B981),
                  count: '$_previewMonthsCount',
                  label: 'export_badge_months'.tr(),
                ),
              ),
              Container(width: 1, height: 36, color: Colors.white10),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.receipt_long_rounded,
                  iconColor: const Color(0xFF38BDF8),
                  count: '$_previewOperationsCount',
                  label: 'export_badge_operations'.tr(),
                ),
              ),
              Container(width: 1, height: 36, color: Colors.white10),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: const Color(0xFFA855F7),
                  count: '$_previewAccountsCount',
                  label: 'export_badge_accounts'.tr(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required Color iconColor,
    required String count,
    required String label,
  }) {
    return Column(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(height: 4),
        Text(
          count,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.white60,
          ),
        ),
      ],
    );
  }

  Widget _buildFormatSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'export_format_section'.tr(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: Colors.white38,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildFormatOptionTile(
                  format: _ExportFormat.excel,
                  icon: Icons.table_chart_outlined,
                  label: 'export_format_excel'.tr(),
                  accentColor: const Color(0xFF10B981),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildFormatOptionTile(
                  format: _ExportFormat.markdown,
                  icon: Icons.description_outlined,
                  label: 'export_format_markdown'.tr(),
                  accentColor: const Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormatOptionTile({
    required _ExportFormat format,
    required IconData icon,
    required String label,
    required Color accentColor,
  }) {
    final isSelected = _exportFormat == format;
    return InkWell(
      onTap: _isExporting
          ? null
          : () {
              AppHaptics.selectionTick();
              setState(() => _exportFormat = format);
            },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withValues(alpha: 0.16) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? accentColor : Colors.white12,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: isSelected ? accentColor : Colors.white54),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : Colors.white70,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExportButton() {
    final isMarkdown = _exportFormat == _ExportFormat.markdown;
    final gradientColors = isMarkdown
        ? const [Color(0xFF0284C7), Color(0xFF0369A1)]
        : const [Color(0xFF10B981), Color(0xFF059669)];
    final shadowColor = isMarkdown ? const Color(0xFF38BDF8) : const Color(0xFF10B981);
    final buttonText = isMarkdown ? 'export_action_button_md'.tr() : 'export_action_button'.tr();
    final buttonIcon = isMarkdown ? Icons.folder_open_rounded : Icons.file_download_outlined;

    return Container(
      height: 52,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: _isExporting ? null : _handleExport,
        child: _isExporting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(buttonIcon, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      buttonText,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
