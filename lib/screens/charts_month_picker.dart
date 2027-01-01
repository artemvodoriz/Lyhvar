part of 'charts_screen.dart';

/// Month selector header and year/month picker sheet for [_ChartsScreenState].
extension _ChartsMonthPicker on _ChartsScreenState {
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
}
