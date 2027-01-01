part of 'excel_export_service.dart';

/// Builds a single monthly worksheet and records its key row/column coordinates
/// inside [monthlySheetMeta] for cross-sheet summary formulas.
void _buildMonthlySheet({
  required Excel workbook,
  required MonthlyBudget month,
  required List<String> columnAccounts,
  required List<String> eurAccounts,
  required List<String> usdAccounts,
  required CustomNumericNumFormat fmtEur,
  required CustomNumericNumFormat fmtUsd,
  required Map<String, Map<String, int>> monthlySheetMeta,
}) {
  final mSheet = workbook[month.title];

  final accColMap = <String, int>{};
  int currentCol = 4;
  for (final accName in columnAccounts) {
    accColMap[accName] = currentCol;
    currentCol++;
  }

  final spacer1Col = currentCol;
  currentCol++;
  final euroTotalCol = currentCol;
  currentCol++;
  final spacer2Col = currentCol;
  currentCol++;
  final usdTotalCol = currentCol;

  // Row 1: Headers
  mSheet.setRowHeight(0, 20);
  final headerStyle = _styled(
    fontFamily: 'Arial',
    fontSize: 10,
    bold: true,
    fontColor: '#FFFFFF',
    backColor: _colEmerald,
    hAlign: HorizontalAlign.Center,
    vAlign: VerticalAlign.Center,
    textWrapping: TextWrapping.WrapText,
  );

  void setHeaderCell(int col1, String text, double widthChars) {
    _setText(mSheet, 1, col1, text, style: headerStyle);
    mSheet.setColumnWidth(col1 - 1, widthChars);
  }

  setHeaderCell(1, 'ДАТА', 14);
  setHeaderCell(2, 'НАЙМЕНУВАННЯ', 28);
  setHeaderCell(3, 'Примітка', 28);

  for (final accName in columnAccounts) {
    setHeaderCell(accColMap[accName]!, accName, 16);
  }

  mSheet.setColumnWidth(spacer1Col - 1, 4);
  setHeaderCell(euroTotalCol, 'EURO', 17);

  mSheet.setColumnWidth(spacer2Col - 1, 4);
  setHeaderCell(usdTotalCol, 'USD', 17);

  // Row 2: Початкова позиція (Opening Balances)
  mSheet.setRowHeight(1, 17);
  _setText(
    mSheet,
    2,
    2,
    'Початкова позиція',
    style: _styled(bold: true, backColor: _fillInitialBg),
  );
  mSheet.cell(_idx(2, 1)).cellStyle = _styled();
  mSheet.cell(_idx(2, 3)).cellStyle = _styled();

  for (final accName in columnAccounts) {
    final colIdx = accColMap[accName]!;
    final val = month.openingBalances[accName] ?? 0.0;
    _setNumber(
      mSheet,
      2,
      colIdx,
      val,
      style: _styled(
        bold: true,
        backColor: _fillInitialBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
      ),
    );
  }

  if (eurAccounts.isNotEmpty) {
    final firstEurLetter = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
    final lastEurLetter = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
    _setFormula(
      mSheet,
      2,
      euroTotalCol,
      '=SUM(${firstEurLetter}2:${lastEurLetter}2)',
      style: _styled(
        bold: true,
        backColor: _fillInitialBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
      ),
    );
  }

  if (usdAccounts.isNotEmpty) {
    final firstUsdLetter = ExcelExportService.getColumnLetter(accColMap[usdAccounts.first]!);
    final lastUsdLetter = ExcelExportService.getColumnLetter(accColMap[usdAccounts.last]!);
    _setFormula(
      mSheet,
      2,
      usdTotalCol,
      '=SUM(${firstUsdLetter}2:${lastUsdLetter}2)',
      style: _styled(
        bold: true,
        backColor: _fillInitialBg,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtUsd,
      ),
    );
  }

  // Build unified chronological operations list
  final operations = <_ExportOperation>[];

  for (final tr in month.transfers) {
    operations.add(_ExportOperation(
      date: tr.date,
      type: _OpType.transfer,
      category: 'Трансфер коштів',
      note: tr.description.toLowerCase().contains('трансфер')
          ? '${tr.fromAccount} ➔ ${tr.toAccount}'
          : tr.description,
      fromAccount: tr.fromAccount,
      toAccount: tr.toAccount,
      amount: tr.amount,
      currency: tr.currency,
      toAmount: tr.toAmount,
      toCurrency: tr.toCurrency,
    ));
  }

  for (final tx in month.transactions) {
    var note = tx.note;
    if (tx.subcategory.isNotEmpty && tx.subcategory != tx.category) {
      note = note.isNotEmpty ? '${tx.subcategory} — $note' : tx.subcategory;
    }
    operations.add(_ExportOperation(
      date: tx.date,
      type: _OpType.transaction,
      category: tx.category,
      note: note,
      account: tx.account,
      amount: tx.amount,
      currency: tx.currency,
    ));
  }

  operations.sort((a, b) => a.date.compareTo(b.date));

  int currentRow = 3;
  final firstTxRow = currentRow;
  String? lastDayStr;

  for (final op in operations) {
    mSheet.setRowHeight(currentRow - 1, 15);
    final dayStr = op.date.contains(' ') ? op.date.split(' ')[0] : op.date;

    final isTransfer = op.type == _OpType.transfer;
    final isIncome = op.type == _OpType.transaction && op.amount > 0;
    final rowFill = isTransfer ? _fillTransferRow : (isIncome ? _fillIncomeRow : null);

    // Apply base border/fill to all cells in row first
    final baseRowStyle = _styled(backColor: rowFill);
    for (int c = 1; c <= usdTotalCol; c++) {
      if (c == spacer1Col || c == spacer2Col) continue;
      mSheet.cell(_idx(currentRow, c)).cellStyle = baseRowStyle;
    }

    // Date column (Col 1)
    var displayDate = '';
    if (dayStr != lastDayStr) {
      final parts = dayStr.split('-');
      displayDate = parts.length == 3 ? '${parts[2]}.${parts[1]}.${parts[0]}' : dayStr;
      lastDayStr = dayStr;
    }
    _setText(
      mSheet,
      currentRow,
      1,
      displayDate,
      style: _styled(backColor: rowFill, hAlign: HorizontalAlign.Center),
    );

    // Category (Col 2) & Note (Col 3)
    _setText(mSheet, currentRow, 2, op.category, style: baseRowStyle);
    _setText(mSheet, currentRow, 3, op.note, style: baseRowStyle);

    // Accounts placement
    if (op.type == _OpType.transaction) {
      if (accColMap.containsKey(op.account)) {
        final colIdx = accColMap[op.account]!;
        _setNumber(
          mSheet,
          currentRow,
          colIdx,
          op.amount,
          style: _styled(
            backColor: rowFill,
            hAlign: HorizontalAlign.Right,
            numberFormat: op.currency == 'USD' ? fmtUsd : fmtEur,
          ),
        );
      }
    } else if (op.type == _OpType.transfer) {
      final amt = op.amount.abs();
      if (op.fromAccount != null && accColMap.containsKey(op.fromAccount!)) {
        final colIdx = accColMap[op.fromAccount!]!;
        _setNumber(
          mSheet,
          currentRow,
          colIdx,
          -amt,
          style: _styled(
            backColor: rowFill,
            hAlign: HorizontalAlign.Right,
            numberFormat: op.currency == 'USD' ? fmtUsd : fmtEur,
          ),
        );
      }
      if (op.toAccount != null && accColMap.containsKey(op.toAccount!)) {
        final colIdx = accColMap[op.toAccount!]!;
        final toAmt = op.toAmount ?? amt;
        final toCurr = op.toCurrency ?? op.currency;
        _setNumber(
          mSheet,
          currentRow,
          colIdx,
          toAmt,
          style: _styled(
            backColor: rowFill,
            hAlign: HorizontalAlign.Right,
            numberFormat: toCurr == 'USD' ? fmtUsd : fmtEur,
          ),
        );
      }
    }

    // Row total EUR
    if (eurAccounts.isNotEmpty) {
      final firstLetter = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
      final lastLetter = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
      _setFormula(
        mSheet,
        currentRow,
        euroTotalCol,
        '=SUM($firstLetter$currentRow:$lastLetter$currentRow)',
        style: _styled(
          backColor: rowFill,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtEur,
        ),
      );
    }

    // Row total USD
    if (usdAccounts.isNotEmpty) {
      final firstLetter = ExcelExportService.getColumnLetter(accColMap[usdAccounts.first]!);
      final lastLetter = ExcelExportService.getColumnLetter(accColMap[usdAccounts.last]!);
      _setFormula(
        mSheet,
        currentRow,
        usdTotalCol,
        '=SUM($firstLetter$currentRow:$lastLetter$currentRow)',
        style: _styled(
          backColor: rowFill,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtUsd,
        ),
      );
    }

    currentRow++;
  }

  final lastTxRow = currentRow > firstTxRow ? currentRow - 1 : firstTxRow;
  currentRow++; // Empty separator row

  // -----------------------------------------------------------------------
  // Account Breakdown Sub-header
  // -----------------------------------------------------------------------
  final accHdrRow = currentRow;
  mSheet.setRowHeight(accHdrRow - 1, 17);
  final subHdrLeft = _styled(bold: true);
  final subHdrRight = _styled(bold: true, hAlign: HorizontalAlign.Right);

  _setText(mSheet, accHdrRow, 2, 'ПІДСУМОК ПО РАХУНКАХ', style: subHdrLeft);
  _setText(mSheet, accHdrRow, 3, 'Всього EUR (€)', style: subHdrRight);
  for (final accName in columnAccounts) {
    _setText(mSheet, accHdrRow, accColMap[accName]!, accName, style: subHdrRight);
  }
  _setText(mSheet, accHdrRow, euroTotalCol, 'EURO', style: subHdrRight);
  _setText(mSheet, accHdrRow, usdTotalCol, 'USD', style: subHdrRight);

  currentRow++;

  // 1. ПРИБУТКИ (Income)
  final incomeRow = currentRow;
  mSheet.setRowHeight(incomeRow - 1, 17);
  _setText(
    mSheet,
    incomeRow,
    2,
    'ПРИБУТКИ',
    style: _styled(bold: true, fontColor: _fontIncomeTotal, backColor: _fillIncomeTotal),
  );
  if (eurAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
    _setFormula(
      mSheet,
      incomeRow,
      3,
      '=SUM($fL$incomeRow:$lL$incomeRow)',
      style: _styled(
        bold: true,
        fontColor: _fontIncomeTotal,
        backColor: _fillIncomeTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
      ),
    );
  }
  for (final accName in columnAccounts) {
    final colIdx = accColMap[accName]!;
    final cLetter = ExcelExportService.getColumnLetter(colIdx);
    _setFormula(
      mSheet,
      incomeRow,
      colIdx,
      '=SUMIFS($cLetter$firstTxRow:$cLetter$lastTxRow, $cLetter$firstTxRow:$cLetter$lastTxRow, ">0", B$firstTxRow:B$lastTxRow, "<>Трансфер коштів")',
      style: _styled(
        bold: true,
        fontColor: _fontIncomeTotal,
        backColor: _fillIncomeTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
      ),
    );
  }
  if (eurAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
    _setFormula(
      mSheet,
      incomeRow,
      euroTotalCol,
      '=SUM($fL$incomeRow:$lL$incomeRow)',
      style: _styled(
        bold: true,
        fontColor: _fontIncomeTotal,
        backColor: _fillIncomeTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
      ),
    );
  }
  if (usdAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[usdAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[usdAccounts.last]!);
    _setFormula(
      mSheet,
      incomeRow,
      usdTotalCol,
      '=SUM($fL$incomeRow:$lL$incomeRow)',
      style: _styled(
        bold: true,
        fontColor: _fontIncomeTotal,
        backColor: _fillIncomeTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtUsd,
      ),
    );
  }

  currentRow++;

  // 2. ВИТРАТИ (Expenses)
  final expenseRow = currentRow;
  mSheet.setRowHeight(expenseRow - 1, 17);
  _setText(
    mSheet,
    expenseRow,
    2,
    'ВИТРАТИ',
    style: _styled(bold: true, fontColor: _fontExpenseTotal, backColor: _fillExpenseTotal),
  );
  if (eurAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
    _setFormula(
      mSheet,
      expenseRow,
      3,
      '=SUM($fL$expenseRow:$lL$expenseRow)',
      style: _styled(
        bold: true,
        fontColor: _fontExpenseTotal,
        backColor: _fillExpenseTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
      ),
    );
  }
  for (final accName in columnAccounts) {
    final colIdx = accColMap[accName]!;
    final cLetter = ExcelExportService.getColumnLetter(colIdx);
    _setFormula(
      mSheet,
      expenseRow,
      colIdx,
      '=SUMIFS($cLetter$firstTxRow:$cLetter$lastTxRow, $cLetter$firstTxRow:$cLetter$lastTxRow, "<0", B$firstTxRow:B$lastTxRow, "<>Трансфер коштів")',
      style: _styled(
        bold: true,
        fontColor: _fontExpenseTotal,
        backColor: _fillExpenseTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
      ),
    );
  }
  if (eurAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
    _setFormula(
      mSheet,
      expenseRow,
      euroTotalCol,
      '=SUM($fL$expenseRow:$lL$expenseRow)',
      style: _styled(
        bold: true,
        fontColor: _fontExpenseTotal,
        backColor: _fillExpenseTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
      ),
    );
  }
  if (usdAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[usdAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[usdAccounts.last]!);
    _setFormula(
      mSheet,
      expenseRow,
      usdTotalCol,
      '=SUM($fL$expenseRow:$lL$expenseRow)',
      style: _styled(
        bold: true,
        fontColor: _fontExpenseTotal,
        backColor: _fillExpenseTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtUsd,
      ),
    );
  }

  currentRow++;

  // 3. ПІДСУМОК (Net Result / Saldo)
  final netRow = currentRow;
  mSheet.setRowHeight(netRow - 1, 17);
  _setText(
    mSheet,
    netRow,
    2,
    'ПІДСУМОК (Сальдо)',
    style: _styled(bold: true, fontColor: _fontNetTotal, backColor: _fillNetTotal),
  );
  _setFormula(
    mSheet,
    netRow,
    3,
    '=C$incomeRow+C$expenseRow',
    style: _styled(
      bold: true,
      fontColor: _fontNetTotal,
      backColor: _fillNetTotal,
      hAlign: HorizontalAlign.Right,
      numberFormat: fmtEur,
    ),
  );
  for (final accName in columnAccounts) {
    final colIdx = accColMap[accName]!;
    final cLetter = ExcelExportService.getColumnLetter(colIdx);
    _setFormula(
      mSheet,
      netRow,
      colIdx,
      '=SUM($cLetter$incomeRow:$cLetter$expenseRow)',
      style: _styled(
        bold: true,
        fontColor: _fontNetTotal,
        backColor: _fillNetTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
      ),
    );
  }
  final mLetter = ExcelExportService.getColumnLetter(euroTotalCol);
  _setFormula(
    mSheet,
    netRow,
    euroTotalCol,
    '=$mLetter$incomeRow+$mLetter$expenseRow',
    style: _styled(
      bold: true,
      fontColor: _fontNetTotal,
      backColor: _fillNetTotal,
      hAlign: HorizontalAlign.Right,
      numberFormat: fmtEur,
    ),
  );
  final oLetter = ExcelExportService.getColumnLetter(usdTotalCol);
  _setFormula(
    mSheet,
    netRow,
    usdTotalCol,
    '=$oLetter$incomeRow+$oLetter$expenseRow',
    style: _styled(
      bold: true,
      fontColor: _fontNetTotal,
      backColor: _fillNetTotal,
      hAlign: HorizontalAlign.Right,
      numberFormat: fmtUsd,
    ),
  );

  currentRow += 2;

  // 4. Залишок на кінець місяця (Closing Balance)
  final balanceRow = currentRow;
  mSheet.setRowHeight(balanceRow - 1, 18);
  _setText(
    mSheet,
    balanceRow,
    2,
    'Залишок на кінець місяця',
    style: _styled(
      bold: true,
      fontColor: _fontBalanceTotal,
      backColor: _fillBalanceTotal,
      doubleBottom: true,
    ),
  );
  if (eurAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
    _setFormula(
      mSheet,
      balanceRow,
      3,
      '=SUM($fL$balanceRow:$lL$balanceRow)',
      style: _styled(
        bold: true,
        fontColor: _fontBalanceTotal,
        backColor: _fillBalanceTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
        doubleBottom: true,
      ),
    );
  }
  for (final accName in columnAccounts) {
    final colIdx = accColMap[accName]!;
    final cLetter = ExcelExportService.getColumnLetter(colIdx);
    _setFormula(
      mSheet,
      balanceRow,
      colIdx,
      '=SUM(${cLetter}2:$cLetter$lastTxRow)',
      style: _styled(
        bold: true,
        fontColor: _fontBalanceTotal,
        backColor: _fillBalanceTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
        doubleBottom: true,
      ),
    );
  }
  if (eurAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[eurAccounts.last]!);
    _setFormula(
      mSheet,
      balanceRow,
      euroTotalCol,
      '=SUM($fL$balanceRow:$lL$balanceRow)',
      style: _styled(
        bold: true,
        fontColor: _fontBalanceTotal,
        backColor: _fillBalanceTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
        doubleBottom: true,
      ),
    );
  }
  if (usdAccounts.isNotEmpty) {
    final fL = ExcelExportService.getColumnLetter(accColMap[usdAccounts.first]!);
    final lL = ExcelExportService.getColumnLetter(accColMap[usdAccounts.last]!);
    _setFormula(
      mSheet,
      balanceRow,
      usdTotalCol,
      '=SUM($fL$balanceRow:$lL$balanceRow)',
      style: _styled(
        bold: true,
        fontColor: _fontBalanceTotal,
        backColor: _fillBalanceTotal,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtUsd,
        doubleBottom: true,
      ),
    );
  }

  currentRow += 2;

  // -----------------------------------------------------------------------
  // Dedicated Summary Card: ФІНАНСОВІ ПІДСУМКИ МІСЯЦЯ
  // -----------------------------------------------------------------------
  final cardTitleRow = currentRow;
  mSheet.setRowHeight(cardTitleRow - 1, 20);
  _mergeAndStyle(
    mSheet,
    cardTitleRow,
    2,
    cardTitleRow,
    6,
    text: 'ФІНАНСОВІ ПІДСУМКИ МІСЯЦЯ (${month.title.toUpperCase()})',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 11,
      bold: true,
      fontColor: '#FFFFFF',
      backColor: _colEmerald,
      hAlign: HorizontalAlign.Center,
    ),
  );

  currentRow++;

  final cardHdrRow = currentRow;
  mSheet.setRowHeight(cardHdrRow - 1, 17);

  void setCardHeader(int col1, String text, HorizontalAlign align) {
    _setText(
      mSheet,
      cardHdrRow,
      col1,
      text,
      style: _styled(
        fontFamily: 'Arial',
        fontSize: 10,
        bold: true,
        fontColor: '#FFFFFF',
        backColor: _colNavy,
        hAlign: align,
      ),
    );
  }

  setCardHeader(2, 'ФІНАНСОВИЙ ПОКАЗНИК', HorizontalAlign.Left);
  setCardHeader(3, 'СУМА В ЄВРО (€)', HorizontalAlign.Right);
  setCardHeader(4, 'СУМА В ДОЛАРАХ (\$)', HorizontalAlign.Right);

  _mergeAndStyle(
    mSheet,
    cardHdrRow,
    5,
    cardHdrRow,
    6,
    text: 'ОПИС / ПРИМІТКА ДЛЯ ДОДАТКУ',
    style: _styled(
      fontFamily: 'Arial',
      fontSize: 10,
      bold: true,
      fontColor: '#FFFFFF',
      backColor: _colNavy,
      hAlign: HorizontalAlign.Center,
    ),
  );

  currentRow++;

  final cardRows = [
    (
      'Загальний дохід (Прибутки)',
      '=C$incomeRow',
      '=$oLetter$incomeRow',
      'Сума всіх надходжень по всіх рахунках за місяць',
      _fillIncomeTotal,
      _fontIncomeTotal,
      false,
    ),
    (
      'Загальні витрати',
      '=C$expenseRow',
      '=$oLetter$expenseRow',
      'Сума всіх списань та оплат по всіх рахунках',
      _fillExpenseTotal,
      _fontExpenseTotal,
      false,
    ),
    (
      'Чистий загальний прибуток (Сальдо)',
      '=C$netRow',
      '=$oLetter$netRow',
      'Чистий фінансовий результат (як на головному екрані додатку)',
      _fillNetTotal,
      _fontNetTotal,
      false,
    ),
    (
      'Загальний капітал (Залишок коштів)',
      '=C$balanceRow',
      '=$oLetter$balanceRow',
      'Фактичний залишок коштів на кінець звітного місяця',
      _fillBalanceTotal,
      _fontBalanceTotal,
      true,
    ),
  ];

  for (final item in cardRows) {
    mSheet.setRowHeight(currentRow - 1, 18);
    _setText(
      mSheet,
      currentRow,
      2,
      item.$1,
      style: _styled(
        bold: true,
        fontColor: item.$6,
        backColor: item.$5,
        doubleBottom: item.$7,
      ),
    );
    _setFormula(
      mSheet,
      currentRow,
      3,
      item.$2,
      style: _styled(
        bold: true,
        fontColor: item.$6,
        backColor: item.$5,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtEur,
        doubleBottom: item.$7,
      ),
    );
    _setFormula(
      mSheet,
      currentRow,
      4,
      item.$3,
      style: _styled(
        bold: true,
        fontColor: item.$6,
        backColor: item.$5,
        hAlign: HorizontalAlign.Right,
        numberFormat: fmtUsd,
        doubleBottom: item.$7,
      ),
    );
    _mergeAndStyle(
      mSheet,
      currentRow,
      5,
      currentRow,
      6,
      text: item.$4,
      style: _styled(
        italic: true,
        fontSize: 9,
        fontColor: '#333333',
        backColor: item.$5,
        doubleBottom: item.$7,
      ),
    );
    currentRow++;
  }

  monthlySheetMeta[month.monthId] = {
    'income': incomeRow,
    'expense': expenseRow,
    'net': netRow,
    'balance': balanceRow,
    'totalEurCol': euroTotalCol,
    'totalUsdCol': usdTotalCol,
  };
}
