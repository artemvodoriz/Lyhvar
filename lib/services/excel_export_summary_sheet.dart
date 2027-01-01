part of 'excel_export_service.dart';

/// Builds the aggregated «Загальний аналіз» summary worksheet using formulas
/// referencing the coordinates recorded in [monthlySheetMeta].
void _buildSummarySheet({
  required Sheet summarySheet,
  required List<MonthlyBudget> loadedMonths,
  required List<String> columnAccounts,
  required List<String> eurAccounts,
  required List<String> usdAccounts,
  required CustomNumericNumFormat fmtEur,
  required CustomNumericNumFormat fmtUsd,
  required CustomNumericNumFormat fmtPercent,
  required Map<String, Map<String, int>> monthlySheetMeta,
}) {
  final firstMonthTitle = loadedMonths.first.title;
  final lastMonthTitle = loadedMonths.last.title;
  final periodTitle = loadedMonths.length == 1
      ? firstMonthTitle.toUpperCase()
      : '${firstMonthTitle.toUpperCase()} — ${lastMonthTitle.toUpperCase()}';

  summarySheet.setRowHeight(1, 27);
  _mergeAndStyle(
    summarySheet,
    2,
    2,
    2,
    8,
    text: 'ФІНАНСОВИЙ АНАЛІЗ ТА ЗВЕДЕНИЙ БЮДЖЕТ ($periodTitle)',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 12,
      bold: true,
      fontColor: '#FFFFFF',
      backColor: _colNavy,
      hAlign: HorizontalAlign.Center,
      thinBorders: false,
    ),
  );

  // KPI Cards in rows 4-6
  final kpiCols = [
    (2, 3, 'Загальний дохід (EUR)', _colEmerald, _fillIncomeTotal, _fontIncomeTotal, 'Сумарні надходження'),
    (4, 5, 'Загальні витрати (EUR)', _colExpenseRed, _fillExpenseTotal, _fontExpenseTotal, 'Сумарні витрати'),
    (6, 7, 'Чистий результат (EUR)', _colTransferBlue, _fillNetTotal, _fontNetTotal, 'Сальдо (Чистий потік)'),
    (8, 9, 'Рівень заощаджень', _colIndigo, _fillKpiBg, '#312E81', '% збережених коштів'),
  ];

  for (final kpi in kpiCols) {
    _mergeAndStyle(
      summarySheet,
      4,
      kpi.$1,
      4,
      kpi.$2,
      text: kpi.$3,
      style: _styled(
        fontFamily: 'Arial',
        fontSize: 10,
        bold: true,
        fontColor: '#FFFFFF',
        backColor: kpi.$4,
        hAlign: HorizontalAlign.Center,
      ),
    );
    _mergeAndStyle(
      summarySheet,
      5,
      kpi.$1,
      5,
      kpi.$2,
      style: _styled(
        fontFamily: 'Arial',
        fontSize: 13,
        bold: true,
        fontColor: kpi.$6,
        backColor: kpi.$5,
        hAlign: HorizontalAlign.Center,
      ),
    );
    _mergeAndStyle(
      summarySheet,
      6,
      kpi.$1,
      6,
      kpi.$2,
      text: kpi.$7,
      style: _styled(
        fontFamily: 'Arial',
        fontSize: 9,
        italic: true,
        fontColor: '#666666',
        backColor: kpi.$5,
        hAlign: HorizontalAlign.Center,
      ),
    );
  }

  summarySheet.setRowHeight(3, 15);
  summarySheet.setRowHeight(4, 20);
  summarySheet.setRowHeight(5, 14);

  // Table 1: Dynamic across months (Row 8)
  final t1Headers = [
    (2, 'Період / Місяць', 19.0),
    (3, 'Доходи (€)', 15.0),
    (4, 'Витрати (€)', 15.0),
    (5, 'Чистий результат (€)', 18.0),
    (6, 'Накопичувальний баланс (€)', 20.0),
    (7, '% Витрат до доходу', 16.0),
  ];

  final t1HeaderStyle = _styled(
    fontFamily: 'Arial',
    fontSize: 10,
    bold: true,
    fontColor: '#FFFFFF',
    backColor: _colNavy,
    hAlign: HorizontalAlign.Center,
    textWrapping: TextWrapping.WrapText,
  );

  for (final h in t1Headers) {
    _setText(summarySheet, 8, h.$1, h.$2, style: t1HeaderStyle);
    summarySheet.setColumnWidth(h.$1 - 1, h.$3);
  }
  summarySheet.setRowHeight(7, 20);

  int sRow = 9;
  final quarterSummaryRows = <int>[];

  for (int i = 0; i < loadedMonths.length; i++) {
    final m = loadedMonths[i];
    final mMeta = monthlySheetMeta[m.monthId]!;
    final mTitle = m.title;

    summarySheet.setRowHeight(sRow - 1, 15);
    _setText(summarySheet, sRow, 2, mTitle, style: _styled());

    final mEurColLetter = ExcelExportService.getColumnLetter(mMeta['totalEurCol']!);
    _setFormula(
      summarySheet,
      sRow,
      3,
      "='$mTitle'!$mEurColLetter${mMeta['income']}",
      style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtEur),
    );
    _setFormula(
      summarySheet,
      sRow,
      4,
      "='$mTitle'!$mEurColLetter${mMeta['expense']}",
      style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtEur),
    );
    _setFormula(
      summarySheet,
      sRow,
      5,
      '=C$sRow+D$sRow',
      style: _styled(bold: true, hAlign: HorizontalAlign.Right, numberFormat: fmtEur),
    );
    _setFormula(
      summarySheet,
      sRow,
      6,
      "='$mTitle'!$mEurColLetter${mMeta['balance']}",
      style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtEur),
    );
    _setFormula(
      summarySheet,
      sRow,
      7,
      '=IF(C$sRow>0, ABS(D$sRow)/C$sRow, 0)',
      style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtPercent),
    );

    sRow++;

    if (loadedMonths.length >= 3 && (i + 1) % 3 == 0) {
      final qNum = (i + 1) ~/ 3;
      final qStart = sRow - 3;
      final qEnd = sRow - 1;

      summarySheet.setRowHeight(sRow - 1, 17);
      _setText(
        summarySheet,
        sRow,
        2,
        'Підсумок Q$qNum',
        style: _styled(bold: true, backColor: _fillSubtotalBg),
      );

      void styleSubtotal(int col1, String formula, NumFormat fmt) {
        _setFormula(
          summarySheet,
          sRow,
          col1,
          formula,
          style: _styled(
            bold: true,
            backColor: _fillSubtotalBg,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmt,
          ),
        );
      }

      styleSubtotal(3, '=SUM(C$qStart:C$qEnd)', fmtEur);
      styleSubtotal(4, '=SUM(D$qStart:D$qEnd)', fmtEur);
      styleSubtotal(5, '=SUM(E$qStart:E$qEnd)', fmtEur);
      styleSubtotal(6, '=F$qEnd', fmtEur);
      styleSubtotal(7, '=IF(C$sRow>0, ABS(D$sRow)/C$sRow, 0)', fmtPercent);

      quarterSummaryRows.add(sRow);
      sRow++;
    }
  }

  // Grand total row
  final grandTotalRow = sRow;
  summarySheet.setRowHeight(grandTotalRow - 1, 18);
  _setText(
    summarySheet,
    grandTotalRow,
    2,
    'РАЗОМ ЗА ПЕРІОД',
    style: _styled(bold: true, backColor: _fillTotalBg, doubleBottom: true),
  );

  String sumFormula(String colLetter) {
    if (quarterSummaryRows.isNotEmpty && quarterSummaryRows.length * 3 == loadedMonths.length) {
      final qCells = quarterSummaryRows.map((r) => '$colLetter$r').join(',');
      return '=SUM($qCells)';
    } else {
      const firstR = 9;
      final lastR = grandTotalRow - 1;
      return '=SUM($colLetter$firstR:$colLetter$lastR)';
    }
  }

  void styleGrandTotal(int col1, String formula, NumFormat fmt) {
    _setFormula(
      summarySheet,
      grandTotalRow,
      col1,
      formula,
      style: _styled(
        bold: true,
        backColor: _fillTotalBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmt,
        doubleBottom: true,
      ),
    );
  }

  styleGrandTotal(3, sumFormula('C'), fmtEur);
  styleGrandTotal(4, sumFormula('D'), fmtEur);
  styleGrandTotal(5, sumFormula('E'), fmtEur);

  final lastMonthRow = grandTotalRow - (quarterSummaryRows.isNotEmpty ? 2 : 1);
  styleGrandTotal(6, '=F$lastMonthRow', fmtEur);
  styleGrandTotal(7, '=IF(C$grandTotalRow>0, ABS(D$grandTotalRow)/C$grandTotalRow, 0)', fmtPercent);

  // Update KPI card formula values linking to Grand Total Row
  _mergeAndStyle(
    summarySheet,
    5,
    2,
    5,
    3,
    formula: '=C$grandTotalRow',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 13,
      bold: true,
      fontColor: _fontIncomeTotal,
      backColor: _fillIncomeTotal,
      hAlign: HorizontalAlign.Center,
      numberFormat: fmtEur,
    ),
  );
  _mergeAndStyle(
    summarySheet,
    5,
    4,
    5,
    5,
    formula: '=D$grandTotalRow',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 13,
      bold: true,
      fontColor: _fontExpenseTotal,
      backColor: _fillExpenseTotal,
      hAlign: HorizontalAlign.Center,
      numberFormat: fmtEur,
    ),
  );
  _mergeAndStyle(
    summarySheet,
    5,
    6,
    5,
    7,
    formula: '=E$grandTotalRow',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 13,
      bold: true,
      fontColor: _fontNetTotal,
      backColor: _fillNetTotal,
      hAlign: HorizontalAlign.Center,
      numberFormat: fmtEur,
    ),
  );
  _mergeAndStyle(
    summarySheet,
    5,
    8,
    5,
    9,
    formula: '=IF(C$grandTotalRow>0, E$grandTotalRow/C$grandTotalRow, 0)',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 13,
      bold: true,
      fontColor: '#312E81',
      backColor: _fillKpiBg,
      hAlign: HorizontalAlign.Center,
      numberFormat: fmtPercent,
    ),
  );

  // -------------------------------------------------------------------------
  // Table 2: Account Balances Dynamic across months
  // -------------------------------------------------------------------------
  sRow += 3;
  final t2TitleRow = sRow;
  summarySheet.setRowHeight(t2TitleRow - 1, 18);
  _mergeAndStyle(
    summarySheet,
    t2TitleRow,
    2,
    t2TitleRow,
    9,
    text: 'ДИНАМІКА ТА СТАН ЗАЛИШКІВ НА РАХУНКАХ ЗА ПЕРІОД',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 11,
      bold: true,
      fontColor: '#FFFFFF',
      backColor: _colNavy,
      hAlign: HorizontalAlign.Center,
      thinBorders: false,
    ),
  );

  sRow++;
  final t2HdrRow = sRow;
  summarySheet.setRowHeight(t2HdrRow - 1, 17);

  final t2BlueHdr = _styled(
    fontFamily: 'Arial',
    bold: true,
    fontColor: '#FFFFFF',
    backColor: _colTransferBlue,
    hAlign: HorizontalAlign.Center,
  );
  final t2NavyHdr = _styled(
    fontFamily: 'Arial',
    bold: true,
    fontColor: '#FFFFFF',
    backColor: _colNavy,
    hAlign: HorizontalAlign.Center,
  );

  _setText(summarySheet, t2HdrRow, 2, 'Місяць', style: t2BlueHdr);

  int t2Col = 3;
  final t2AccColMap = <String, int>{};

  for (final accName in eurAccounts) {
    t2AccColMap[accName] = t2Col;
    _setText(summarySheet, t2HdrRow, t2Col, '$accName (€)', style: t2BlueHdr);
    summarySheet.setColumnWidth(t2Col - 1, 16);
    t2Col++;
  }

  final t2TotalEurCol = t2Col;
  _setText(summarySheet, t2HdrRow, t2TotalEurCol, 'Всього EUR (€)', style: t2NavyHdr);
  summarySheet.setColumnWidth(t2TotalEurCol - 1, 17);
  t2Col++;

  for (final accName in usdAccounts) {
    t2AccColMap[accName] = t2Col;
    _setText(summarySheet, t2HdrRow, t2Col, '$accName (\$)', style: t2BlueHdr);
    summarySheet.setColumnWidth(t2Col - 1, 16);
    t2Col++;
  }

  int? t2TotalUsdCol;
  if (usdAccounts.isNotEmpty) {
    t2TotalUsdCol = t2Col;
    _setText(summarySheet, t2HdrRow, t2TotalUsdCol, 'Всього USD (\$)', style: t2NavyHdr);
    summarySheet.setColumnWidth(t2TotalUsdCol - 1, 17);
    t2Col++;
  }

  sRow++;

  for (final m in loadedMonths) {
    summarySheet.setRowHeight(sRow - 1, 15);
    _setText(summarySheet, sRow, 2, m.title, style: _styled());

    final mMeta = monthlySheetMeta[m.monthId]!;
    final balRow = mMeta['balance']!;

    for (final accName in eurAccounts) {
      final colIdx = t2AccColMap[accName]!;
      final mAccColLetter = ExcelExportService.getColumnLetter(4 + columnAccounts.indexOf(accName));
      _setFormula(
        summarySheet,
        sRow,
        colIdx,
        "='${m.title}'!$mAccColLetter$balRow",
        style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtEur),
      );
    }

    if (eurAccounts.isNotEmpty) {
      final firstEurL = ExcelExportService.getColumnLetter(t2AccColMap[eurAccounts.first]!);
      final lastEurL = ExcelExportService.getColumnLetter(t2AccColMap[eurAccounts.last]!);
      _setFormula(
        summarySheet,
        sRow,
        t2TotalEurCol,
        '=SUM($firstEurL$sRow:$lastEurL$sRow)',
        style: _styled(
          bold: true,
          backColor: _fillKpiBg,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtEur,
        ),
      );
    }

    for (final accName in usdAccounts) {
      final colIdx = t2AccColMap[accName]!;
      final mAccColLetter = ExcelExportService.getColumnLetter(4 + columnAccounts.indexOf(accName));
      _setFormula(
        summarySheet,
        sRow,
        colIdx,
        "='${m.title}'!$mAccColLetter$balRow",
        style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtUsd),
      );
    }

    if (usdAccounts.isNotEmpty && t2TotalUsdCol != null) {
      final firstUsdL = ExcelExportService.getColumnLetter(t2AccColMap[usdAccounts.first]!);
      final lastUsdL = ExcelExportService.getColumnLetter(t2AccColMap[usdAccounts.last]!);
      _setFormula(
        summarySheet,
        sRow,
        t2TotalUsdCol,
        '=SUM($firstUsdL$sRow:$lastUsdL$sRow)',
        style: _styled(
          bold: true,
          backColor: _fillKpiBg,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtUsd,
        ),
      );
    }

    sRow++;
  }

  final t2DataEndRow = sRow - 1;

  // Final balance row
  final finalBalRow = sRow;
  summarySheet.setRowHeight(finalBalRow - 1, 17);
  _setText(
    summarySheet,
    finalBalRow,
    2,
    'Кінцевий залишок (${loadedMonths.last.title})',
    style: _styled(bold: true, backColor: _fillSubtotalBg),
  );

  for (int col = 3; col < t2Col; col++) {
    final colL = ExcelExportService.getColumnLetter(col);
    final isUsdCol =
        usdAccounts.isNotEmpty && t2TotalUsdCol != null && col >= t2TotalEurCol + 1;
    _setFormula(
      summarySheet,
      finalBalRow,
      col,
      '=$colL$t2DataEndRow',
      style: _styled(
        bold: true,
        backColor: _fillSubtotalBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: isUsdCol ? fmtUsd : fmtEur,
      ),
    );
  }

  sRow++;

  // Delta row (Change for period)
  final deltaRow = sRow;
  summarySheet.setRowHeight(deltaRow - 1, 18);
  _setText(
    summarySheet,
    deltaRow,
    2,
    'Зміна за період (Δ)',
    style: _styled(bold: true, backColor: _fillTotalBg, doubleBottom: true),
  );

  for (final accName in eurAccounts) {
    final colIdx = t2AccColMap[accName]!;
    final colL = ExcelExportService.getColumnLetter(colIdx);
    final mAccColLetter = ExcelExportService.getColumnLetter(4 + columnAccounts.indexOf(accName));
    _setFormula(
      summarySheet,
      deltaRow,
      colIdx,
      '=$colL$finalBalRow-\'${loadedMonths.first.title}\'!${mAccColLetter}2',
      style: _styled(
        bold: true,
        backColor: _fillTotalBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
        doubleBottom: true,
      ),
    );
  }

  if (eurAccounts.isNotEmpty) {
    final firstEurL = ExcelExportService.getColumnLetter(t2AccColMap[eurAccounts.first]!);
    final lastEurL = ExcelExportService.getColumnLetter(t2AccColMap[eurAccounts.last]!);
    _setFormula(
      summarySheet,
      deltaRow,
      t2TotalEurCol,
      '=SUM($firstEurL$deltaRow:$lastEurL$deltaRow)',
      style: _styled(
        bold: true,
        backColor: _fillTotalBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
        doubleBottom: true,
      ),
    );
  }

  for (final accName in usdAccounts) {
    final colIdx = t2AccColMap[accName]!;
    final colL = ExcelExportService.getColumnLetter(colIdx);
    final mAccColLetter = ExcelExportService.getColumnLetter(4 + columnAccounts.indexOf(accName));
    _setFormula(
      summarySheet,
      deltaRow,
      colIdx,
      '=$colL$finalBalRow-\'${loadedMonths.first.title}\'!${mAccColLetter}2',
      style: _styled(
        bold: true,
        backColor: _fillTotalBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtUsd,
        doubleBottom: true,
      ),
    );
  }

  if (usdAccounts.isNotEmpty && t2TotalUsdCol != null) {
    final firstUsdL = ExcelExportService.getColumnLetter(t2AccColMap[usdAccounts.first]!);
    final lastUsdL = ExcelExportService.getColumnLetter(t2AccColMap[usdAccounts.last]!);
    _setFormula(
      summarySheet,
      deltaRow,
      t2TotalUsdCol,
      '=SUM($firstUsdL$deltaRow:$lastUsdL$deltaRow)',
      style: _styled(
        bold: true,
        backColor: _fillTotalBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtUsd,
        doubleBottom: true,
      ),
    );
  }
}
