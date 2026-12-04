import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import '../models/account_model.dart';
import '../models/monthly_budget.dart';
import '../services/budget_repository_interface.dart';

/// Service responsible for exporting budget data into a formatted
/// multi-sheet Excel spreadsheet (.xlsx) using the open-source `excel` package.
class ExcelExportService {
  final IBudgetRepository repository;

  ExcelExportService({required this.repository});

  /// Helper to convert a 1-based column number into an Excel column letter (e.g. 1 -> 'A', 27 -> 'AA').
  static String getColumnLetter(int columnNumber) {
    var result = '';
    var col = columnNumber;
    while (col > 0) {
      col--;
      result = String.fromCharCode(65 + (col % 26)) + result;
      col ~/= 26;
    }
    return result;
  }

  /// Converts column letter (e.g. 'B') to 1-based index (e.g. 2).
  static int getColumnNumber(String columnLetter) {
    int col = 0;
    for (int i = 0; i < columnLetter.length; i++) {
      col = col * 26 + (columnLetter.codeUnitAt(i) - 64);
    }
    return col;
  }

  static ExcelColor _hexColor(String hex) {
    final clean = hex.replaceFirst('#', '').toUpperCase();
    return ExcelColor.fromHexString(clean.length == 6 ? 'FF$clean' : clean);
  }

  static CellIndex _idx(int row1, int col1) =>
      CellIndex.indexByColumnRow(columnIndex: col1 - 1, rowIndex: row1 - 1);

  static Border _thinBorder([String colorHex = '#D9D9D9']) => Border(
        borderStyle: BorderStyle.Thin,
        borderColorHex: _hexColor(colorHex),
      );

  static Border _doubleBorder([String colorHex = '#D9D9D9']) => Border(
        borderStyle: BorderStyle.Double,
        borderColorHex: _hexColor(colorHex),
      );

  static CellStyle _styled({
    String? fontFamily,
    int? fontSize,
    bool bold = false,
    bool italic = false,
    String fontColor = '#000000',
    String? backColor,
    HorizontalAlign hAlign = HorizontalAlign.Left,
    VerticalAlign vAlign = VerticalAlign.Center,
    TextWrapping? textWrapping,
    NumFormat numberFormat = NumFormat.standard_0,
    bool thinBorders = true,
    bool doubleBottom = false,
  }) {
    final thin = thinBorders ? _thinBorder() : Border();
    final bottom = doubleBottom ? _doubleBorder() : thin;
    return CellStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      bold: bold,
      italic: italic,
      fontColorHex: _hexColor(fontColor),
      backgroundColorHex: backColor != null ? _hexColor(backColor) : ExcelColor.none,
      horizontalAlign: hAlign,
      verticalAlign: vAlign,
      textWrapping: textWrapping,
      numberFormat: numberFormat,
      leftBorder: thin,
      rightBorder: thin,
      topBorder: thin,
      bottomBorder: bottom,
    );
  }

  static void _setText(
    Sheet sheet,
    int row1,
    int col1,
    String text, {
    CellStyle? style,
  }) {
    final cell = sheet.cell(_idx(row1, col1));
    cell.value = TextCellValue(text);
    if (style != null) cell.cellStyle = style;
  }

  static void _setNumber(
    Sheet sheet,
    int row1,
    int col1,
    double value, {
    CellStyle? style,
  }) {
    final cell = sheet.cell(_idx(row1, col1));
    cell.value = DoubleCellValue(value);
    if (style != null) cell.cellStyle = style;
  }

  static void _setFormula(
    Sheet sheet,
    int row1,
    int col1,
    String formula, {
    CellStyle? style,
  }) {
    final cell = sheet.cell(_idx(row1, col1));
    cell.value = FormulaCellValue(formula);
    if (style != null) cell.cellStyle = style;
  }

  static void _mergeAndStyle(
    Sheet sheet,
    int startRow1,
    int startCol1,
    int endRow1,
    int endCol1, {
    String? text,
    String? formula,
    required CellStyle style,
  }) {
    sheet.merge(_idx(startRow1, startCol1), _idx(endRow1, endCol1));
    for (int r = startRow1; r <= endRow1; r++) {
      for (int c = startCol1; c <= endCol1; c++) {
        sheet.cell(_idx(r, c)).cellStyle = style;
      }
    }
    if (text != null) {
      sheet.cell(_idx(startRow1, startCol1)).value = TextCellValue(text);
    } else if (formula != null) {
      sheet.cell(_idx(startRow1, startCol1)).value = FormulaCellValue(formula);
    }
  }

  /// Generates the complete Excel workbook bytes for the given list of month IDs.
  Future<Uint8List> generateExcelReport({
    required List<String> monthIds,
    required List<AccountModel> allAccounts,
  }) async {
    final sortedMonthIds = List<String>.from(monthIds)..sort();

    // 1. Load data for all selected months
    final loadedMonths = <MonthlyBudget>[];
    for (final mId in sortedMonthIds) {
      final budget = await repository.loadMonth(mId);
      if (budget != null) {
        loadedMonths.add(budget);
      }
    }

    if (loadedMonths.isEmpty) {
      throw Exception('No budget data found for the selected period.');
    }

    // 2. Discover active/used accounts in this period, preserving order
    final usedAccountNames = <String>{};
    for (final m in loadedMonths) {
      usedAccountNames.addAll(m.openingBalances.keys);
      for (final tr in m.transfers) {
        if (tr.fromAccount != '-' && tr.fromAccount.isNotEmpty) {
          usedAccountNames.add(tr.fromAccount);
        }
        if (tr.toAccount != '-' && tr.toAccount.isNotEmpty) {
          usedAccountNames.add(tr.toAccount);
        }
      }
      for (final tx in m.transactions) {
        if (tx.account.isNotEmpty) usedAccountNames.add(tx.account);
      }
    }

    // Sort accounts: configured accounts first, EUR before USD, then others
    final sortedAccounts = <AccountModel>[];
    for (final acc in allAccounts) {
      if (usedAccountNames.contains(acc.name)) {
        sortedAccounts.add(acc);
      }
    }
    for (final name in usedAccountNames) {
      if (!sortedAccounts.any((a) => a.name == name)) {
        sortedAccounts.add(AccountModel(name: name, currency: 'EUR'));
      }
    }

    final eurAccounts =
        sortedAccounts.where((a) => a.currency == 'EUR').map((a) => a.name).toList();
    final usdAccounts =
        sortedAccounts.where((a) => a.currency == 'USD').map((a) => a.name).toList();
    final otherAccounts = sortedAccounts
        .where((a) => a.currency != 'EUR' && a.currency != 'USD')
        .map((a) => a.name)
        .toList();

    if (eurAccounts.isEmpty && usdAccounts.isEmpty) {
      eurAccounts.add('Гаманець');
    }

    final columnAccounts = [...eurAccounts, ...usdAccounts, ...otherAccounts];

    // Colors matching app palette
    const colNavy = '#203764';
    const colEmerald = '#10B981';
    const colExpenseRed = '#EF4444';
    const colTransferBlue = '#3B82F6';
    const colIndigo = '#6366F1';

    const fillIncomeTotal = '#D1FAE5';
    const fontIncomeTotal = '#065F46';

    const fillExpenseTotal = '#FEE2E2';
    const fontExpenseTotal = '#991B1B';

    const fillNetTotal = '#DBEAFE';
    const fontNetTotal = '#1E40AF';

    const fillBalanceTotal = '#F1F5F9';
    const fontBalanceTotal = '#0F172A';

    const fillInitialBg = '#FFF2CC';
    const fillTransferRow = '#F0F7FF';
    const fillIncomeRow = '#F2FBF4';
    const fillSubtotalBg = '#EAEFF7';
    const fillTotalBg = '#D9E1F2';
    const fillKpiBg = '#F2F4F8';

    final fmtEur = CustomNumericNumFormat(formatCode: '#,##0.00 "€";[Red]-#,##0.00 "€";"-"');
    final fmtUsd = CustomNumericNumFormat(formatCode: '#,##0.00 "\$";[Red]-#,##0.00 "\$";"-"');
    final fmtPercent = CustomNumericNumFormat(formatCode: '0.0%');

    final workbook = Excel.createExcel();
    const summarySheetName = 'Загальний аналіз';
    final defaultSheet = workbook.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != summarySheetName) {
      workbook.rename(defaultSheet, summarySheetName);
    }
    final summarySheet = workbook[summarySheetName];

    // Map to keep track of row references in each monthly sheet for summary formulas
    final monthlySheetMeta = <String, Map<String, int>>{};

    // -------------------------------------------------------------------------
    // Build Monthly Sheets
    // -------------------------------------------------------------------------
    for (final month in loadedMonths) {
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
        backColor: colEmerald,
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
        style: _styled(bold: true, backColor: fillInitialBg),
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
            backColor: fillInitialBg,
            hAlign: HorizontalAlign.Right,
            numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
          ),
        );
      }

      if (eurAccounts.isNotEmpty) {
        final firstEurLetter = getColumnLetter(accColMap[eurAccounts.first]!);
        final lastEurLetter = getColumnLetter(accColMap[eurAccounts.last]!);
        _setFormula(
          mSheet,
          2,
          euroTotalCol,
          '=SUM(${firstEurLetter}2:${lastEurLetter}2)',
          style: _styled(
            bold: true,
            backColor: fillInitialBg,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
          ),
        );
      }

      if (usdAccounts.isNotEmpty) {
        final firstUsdLetter = getColumnLetter(accColMap[usdAccounts.first]!);
        final lastUsdLetter = getColumnLetter(accColMap[usdAccounts.last]!);
        _setFormula(
          mSheet,
          2,
          usdTotalCol,
          '=SUM(${firstUsdLetter}2:${lastUsdLetter}2)',
          style: _styled(
            bold: true,
            backColor: fillInitialBg,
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
        final rowFill = isTransfer ? fillTransferRow : (isIncome ? fillIncomeRow : null);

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
          final firstLetter = getColumnLetter(accColMap[eurAccounts.first]!);
          final lastLetter = getColumnLetter(accColMap[eurAccounts.last]!);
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
          final firstLetter = getColumnLetter(accColMap[usdAccounts.first]!);
          final lastLetter = getColumnLetter(accColMap[usdAccounts.last]!);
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
        style: _styled(bold: true, fontColor: fontIncomeTotal, backColor: fillIncomeTotal),
      );
      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        _setFormula(
          mSheet,
          incomeRow,
          3,
          '=SUM($fL$incomeRow:$lL$incomeRow)',
          style: _styled(
            bold: true,
            fontColor: fontIncomeTotal,
            backColor: fillIncomeTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
          ),
        );
      }
      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        _setFormula(
          mSheet,
          incomeRow,
          colIdx,
          '=SUMIFS($cLetter$firstTxRow:$cLetter$lastTxRow, $cLetter$firstTxRow:$cLetter$lastTxRow, ">0", B$firstTxRow:B$lastTxRow, "<>Трансфер коштів")',
          style: _styled(
            bold: true,
            fontColor: fontIncomeTotal,
            backColor: fillIncomeTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
          ),
        );
      }
      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        _setFormula(
          mSheet,
          incomeRow,
          euroTotalCol,
          '=SUM($fL$incomeRow:$lL$incomeRow)',
          style: _styled(
            bold: true,
            fontColor: fontIncomeTotal,
            backColor: fillIncomeTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
          ),
        );
      }
      if (usdAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[usdAccounts.first]!);
        final lL = getColumnLetter(accColMap[usdAccounts.last]!);
        _setFormula(
          mSheet,
          incomeRow,
          usdTotalCol,
          '=SUM($fL$incomeRow:$lL$incomeRow)',
          style: _styled(
            bold: true,
            fontColor: fontIncomeTotal,
            backColor: fillIncomeTotal,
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
        style: _styled(bold: true, fontColor: fontExpenseTotal, backColor: fillExpenseTotal),
      );
      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        _setFormula(
          mSheet,
          expenseRow,
          3,
          '=SUM($fL$expenseRow:$lL$expenseRow)',
          style: _styled(
            bold: true,
            fontColor: fontExpenseTotal,
            backColor: fillExpenseTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
          ),
        );
      }
      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        _setFormula(
          mSheet,
          expenseRow,
          colIdx,
          '=SUMIFS($cLetter$firstTxRow:$cLetter$lastTxRow, $cLetter$firstTxRow:$cLetter$lastTxRow, "<0", B$firstTxRow:B$lastTxRow, "<>Трансфер коштів")',
          style: _styled(
            bold: true,
            fontColor: fontExpenseTotal,
            backColor: fillExpenseTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
          ),
        );
      }
      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        _setFormula(
          mSheet,
          expenseRow,
          euroTotalCol,
          '=SUM($fL$expenseRow:$lL$expenseRow)',
          style: _styled(
            bold: true,
            fontColor: fontExpenseTotal,
            backColor: fillExpenseTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
          ),
        );
      }
      if (usdAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[usdAccounts.first]!);
        final lL = getColumnLetter(accColMap[usdAccounts.last]!);
        _setFormula(
          mSheet,
          expenseRow,
          usdTotalCol,
          '=SUM($fL$expenseRow:$lL$expenseRow)',
          style: _styled(
            bold: true,
            fontColor: fontExpenseTotal,
            backColor: fillExpenseTotal,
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
        style: _styled(bold: true, fontColor: fontNetTotal, backColor: fillNetTotal),
      );
      _setFormula(
        mSheet,
        netRow,
        3,
        '=C$incomeRow+C$expenseRow',
        style: _styled(
          bold: true,
          fontColor: fontNetTotal,
          backColor: fillNetTotal,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtEur,
        ),
      );
      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        _setFormula(
          mSheet,
          netRow,
          colIdx,
          '=SUM($cLetter$incomeRow:$cLetter$expenseRow)',
          style: _styled(
            bold: true,
            fontColor: fontNetTotal,
            backColor: fillNetTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
          ),
        );
      }
      final mLetter = getColumnLetter(euroTotalCol);
      _setFormula(
        mSheet,
        netRow,
        euroTotalCol,
        '=$mLetter$incomeRow+$mLetter$expenseRow',
        style: _styled(
          bold: true,
          fontColor: fontNetTotal,
          backColor: fillNetTotal,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtEur,
        ),
      );
      final oLetter = getColumnLetter(usdTotalCol);
      _setFormula(
        mSheet,
        netRow,
        usdTotalCol,
        '=$oLetter$incomeRow+$oLetter$expenseRow',
        style: _styled(
          bold: true,
          fontColor: fontNetTotal,
          backColor: fillNetTotal,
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
          fontColor: fontBalanceTotal,
          backColor: fillBalanceTotal,
          doubleBottom: true,
        ),
      );
      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        _setFormula(
          mSheet,
          balanceRow,
          3,
          '=SUM($fL$balanceRow:$lL$balanceRow)',
          style: _styled(
            bold: true,
            fontColor: fontBalanceTotal,
            backColor: fillBalanceTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
            doubleBottom: true,
          ),
        );
      }
      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        _setFormula(
          mSheet,
          balanceRow,
          colIdx,
          '=SUM(${cLetter}2:$cLetter$lastTxRow)',
          style: _styled(
            bold: true,
            fontColor: fontBalanceTotal,
            backColor: fillBalanceTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: usdAccounts.contains(accName) ? fmtUsd : fmtEur,
            doubleBottom: true,
          ),
        );
      }
      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        _setFormula(
          mSheet,
          balanceRow,
          euroTotalCol,
          '=SUM($fL$balanceRow:$lL$balanceRow)',
          style: _styled(
            bold: true,
            fontColor: fontBalanceTotal,
            backColor: fillBalanceTotal,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
            doubleBottom: true,
          ),
        );
      }
      if (usdAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[usdAccounts.first]!);
        final lL = getColumnLetter(accColMap[usdAccounts.last]!);
        _setFormula(
          mSheet,
          balanceRow,
          usdTotalCol,
          '=SUM($fL$balanceRow:$lL$balanceRow)',
          style: _styled(
            bold: true,
            fontColor: fontBalanceTotal,
            backColor: fillBalanceTotal,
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
          backColor: colEmerald,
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
            backColor: colNavy,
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
          backColor: colNavy,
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
          fillIncomeTotal,
          fontIncomeTotal,
          false,
        ),
        (
          'Загальні витрати',
          '=C$expenseRow',
          '=$oLetter$expenseRow',
          'Сума всіх списань та оплат по всіх рахунках',
          fillExpenseTotal,
          fontExpenseTotal,
          false,
        ),
        (
          'Чистий загальний прибуток (Сальдо)',
          '=C$netRow',
          '=$oLetter$netRow',
          'Чистий фінансовий результат (як на головному екрані додатку)',
          fillNetTotal,
          fontNetTotal,
          false,
        ),
        (
          'Загальний капітал (Залишок коштів)',
          '=C$balanceRow',
          '=$oLetter$balanceRow',
          'Фактичний залишок коштів на кінець звітного місяця',
          fillBalanceTotal,
          fontBalanceTotal,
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

    // -------------------------------------------------------------------------
    // Build SUMMARY SHEET: «Загальний аналіз»
    // -------------------------------------------------------------------------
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
        backColor: colNavy,
        hAlign: HorizontalAlign.Center,
        thinBorders: false,
      ),
    );

    // KPI Cards in rows 4-6
    final kpiCols = [
      (2, 3, 'Загальний дохід (EUR)', colEmerald, fillIncomeTotal, fontIncomeTotal, 'Сумарні надходження'),
      (4, 5, 'Загальні витрати (EUR)', colExpenseRed, fillExpenseTotal, fontExpenseTotal, 'Сумарні витрати'),
      (6, 7, 'Чистий результат (EUR)', colTransferBlue, fillNetTotal, fontNetTotal, 'Сальдо (Чистий потік)'),
      (8, 9, 'Рівень заощаджень', colIndigo, fillKpiBg, '#312E81', '% збережених коштів'),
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
      backColor: colNavy,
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

      final mEurColLetter = getColumnLetter(mMeta['totalEurCol']!);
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
          style: _styled(bold: true, backColor: fillSubtotalBg),
        );

        void styleSubtotal(int col1, String formula, NumFormat fmt) {
          _setFormula(
            summarySheet,
            sRow,
            col1,
            formula,
            style: _styled(
              bold: true,
              backColor: fillSubtotalBg,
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
      style: _styled(bold: true, backColor: fillTotalBg, doubleBottom: true),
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
          backColor: fillTotalBg,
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
        fontColor: fontIncomeTotal,
        backColor: fillIncomeTotal,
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
        fontColor: fontExpenseTotal,
        backColor: fillExpenseTotal,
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
        fontColor: fontNetTotal,
        backColor: fillNetTotal,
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
        backColor: fillKpiBg,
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
        backColor: colNavy,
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
      backColor: colTransferBlue,
      hAlign: HorizontalAlign.Center,
    );
    final t2NavyHdr = _styled(
      fontFamily: 'Arial',
      bold: true,
      fontColor: '#FFFFFF',
      backColor: colNavy,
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
        final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
        _setFormula(
          summarySheet,
          sRow,
          colIdx,
          "='${m.title}'!$mAccColLetter$balRow",
          style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtEur),
        );
      }

      if (eurAccounts.isNotEmpty) {
        final firstEurL = getColumnLetter(t2AccColMap[eurAccounts.first]!);
        final lastEurL = getColumnLetter(t2AccColMap[eurAccounts.last]!);
        _setFormula(
          summarySheet,
          sRow,
          t2TotalEurCol,
          '=SUM($firstEurL$sRow:$lastEurL$sRow)',
          style: _styled(
            bold: true,
            backColor: fillKpiBg,
            hAlign: HorizontalAlign.Right,
            numberFormat: fmtEur,
          ),
        );
      }

      for (final accName in usdAccounts) {
        final colIdx = t2AccColMap[accName]!;
        final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
        _setFormula(
          summarySheet,
          sRow,
          colIdx,
          "='${m.title}'!$mAccColLetter$balRow",
          style: _styled(hAlign: HorizontalAlign.Right, numberFormat: fmtUsd),
        );
      }

      if (usdAccounts.isNotEmpty && t2TotalUsdCol != null) {
        final firstUsdL = getColumnLetter(t2AccColMap[usdAccounts.first]!);
        final lastUsdL = getColumnLetter(t2AccColMap[usdAccounts.last]!);
        _setFormula(
          summarySheet,
          sRow,
          t2TotalUsdCol,
          '=SUM($firstUsdL$sRow:$lastUsdL$sRow)',
          style: _styled(
            bold: true,
            backColor: fillKpiBg,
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
      style: _styled(bold: true, backColor: fillSubtotalBg),
    );

    for (int col = 3; col < t2Col; col++) {
      final colL = getColumnLetter(col);
      final isUsdCol =
          usdAccounts.isNotEmpty && t2TotalUsdCol != null && col >= t2TotalEurCol + 1;
      _setFormula(
        summarySheet,
        finalBalRow,
        col,
        '=$colL$t2DataEndRow',
        style: _styled(
          bold: true,
          backColor: fillSubtotalBg,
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
      style: _styled(bold: true, backColor: fillTotalBg, doubleBottom: true),
    );

    for (final accName in eurAccounts) {
      final colIdx = t2AccColMap[accName]!;
      final colL = getColumnLetter(colIdx);
      final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
      _setFormula(
        summarySheet,
        deltaRow,
        colIdx,
        '=$colL$finalBalRow-\'${loadedMonths.first.title}\'!${mAccColLetter}2',
        style: _styled(
          bold: true,
          backColor: fillTotalBg,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtEur,
          doubleBottom: true,
        ),
      );
    }

    if (eurAccounts.isNotEmpty) {
      final firstEurL = getColumnLetter(t2AccColMap[eurAccounts.first]!);
      final lastEurL = getColumnLetter(t2AccColMap[eurAccounts.last]!);
      _setFormula(
        summarySheet,
        deltaRow,
        t2TotalEurCol,
        '=SUM($firstEurL$deltaRow:$lastEurL$deltaRow)',
        style: _styled(
          bold: true,
          backColor: fillTotalBg,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtEur,
          doubleBottom: true,
        ),
      );
    }

    for (final accName in usdAccounts) {
      final colIdx = t2AccColMap[accName]!;
      final colL = getColumnLetter(colIdx);
      final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
      _setFormula(
        summarySheet,
        deltaRow,
        colIdx,
        '=$colL$finalBalRow-\'${loadedMonths.first.title}\'!${mAccColLetter}2',
        style: _styled(
          bold: true,
          backColor: fillTotalBg,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtUsd,
          doubleBottom: true,
        ),
      );
    }

    if (usdAccounts.isNotEmpty && t2TotalUsdCol != null) {
      final firstUsdL = getColumnLetter(t2AccColMap[usdAccounts.first]!);
      final lastUsdL = getColumnLetter(t2AccColMap[usdAccounts.last]!);
      _setFormula(
        summarySheet,
        deltaRow,
        t2TotalUsdCol,
        '=SUM($firstUsdL$deltaRow:$lastUsdL$deltaRow)',
        style: _styled(
          bold: true,
          backColor: fillTotalBg,
          hAlign: HorizontalAlign.Right,
          numberFormat: fmtUsd,
          doubleBottom: true,
        ),
      );
    }

    final rawBytes = workbook.encode();
    if (rawBytes == null) {
      throw Exception('Failed to encode Excel workbook.');
    }

    return _cleanFormulasInZip(rawBytes);
  }

  /// Strips leading '=' inside OpenXML `<f>=` tags so spreadsheets open cleanly across all software.
  static Uint8List _cleanFormulasInZip(List<int> rawBytes) {
    final archive = ZipDecoder().decodeBytes(rawBytes);
    final newArchive = Archive();

    for (final file in archive) {
      if (file.isFile) {
        List<int> content = file.content as List<int>;
        if (file.name.startsWith('xl/worksheets/')) {
          final str = utf8.decode(content);
          if (str.contains('<f>=')) {
            final cleaned = str.replaceAll('<f>=', '<f>');
            content = utf8.encode(cleaned);
          }
        }
        newArchive.addFile(ArchiveFile(file.name, content.length, content));
      }
    }

    final encoded = ZipEncoder().encode(newArchive);
    if (encoded == null) {
      return Uint8List.fromList(rawBytes);
    }
    return Uint8List.fromList(encoded);
  }
}

enum _OpType { transaction, transfer }

class _ExportOperation {
  final String date;
  final _OpType type;
  final String category;
  final String note;
  final String? fromAccount;
  final String? toAccount;
  final String account;
  final double amount;
  final String currency;
  final double? toAmount;
  final String? toCurrency;

  _ExportOperation({
    required this.date,
    required this.type,
    required this.category,
    required this.note,
    this.fromAccount,
    this.toAccount,
    this.account = '',
    required this.amount,
    required this.currency,
    this.toAmount,
    this.toCurrency,
  });
}
