import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart';
import '../models/account_model.dart';
import '../models/monthly_budget.dart';
import '../services/budget_repository_interface.dart';

/// Service responsible for exporting budget data into a beautifully formatted
/// multi-sheet Excel spreadsheet (.xlsx).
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

  /// Generates the complete Excel workbook bytes for the given list of month IDs.
  Future<Uint8List> generateExcelReport({
    required List<String> monthIds,
    required List<AccountModel> allAccounts,
  }) async {
    // Sort month IDs chronologically (e.g. 2026-01, 2026-02...)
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
        if (tr.fromAccount != '-' && tr.fromAccount.isNotEmpty) usedAccountNames.add(tr.fromAccount);
        if (tr.toAccount != '-' && tr.toAccount.isNotEmpty) usedAccountNames.add(tr.toAccount);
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
    // Any remaining accounts not in allAccounts list
    for (final name in usedAccountNames) {
      if (!sortedAccounts.any((a) => a.name == name)) {
        sortedAccounts.add(AccountModel(name: name, currency: 'EUR'));
      }
    }

    // Separate accounts into EUR and USD
    final eurAccounts = sortedAccounts.where((a) => a.currency == 'EUR').map((a) => a.name).toList();
    final usdAccounts = sortedAccounts.where((a) => a.currency == 'USD').map((a) => a.name).toList();
    final otherAccounts = sortedAccounts
        .where((a) => a.currency != 'EUR' && a.currency != 'USD')
        .map((a) => a.name)
        .toList();

    // Default fallback if empty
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

    const fmtEur = '#,##0.00 "€";[Red]-#,##0.00 "€";"-"';
    const fmtUsd = '#,##0.00 "\$";[Red]-#,##0.00 "\$";"-"';
    const fmtPercent = '0.0%';

    final workbook = Workbook();
    // Default sheet becomes the summary sheet
    final summarySheet = workbook.worksheets[0];
    summarySheet.name = 'Загальний аналіз';
    summarySheet.showGridlines = true;

    // Map to keep track of row references in each monthly sheet for summary formulas
    final monthlySheetMeta = <String, Map<String, int>>{};

    // -------------------------------------------------------------------------
    // Build Monthly Sheets
    // -------------------------------------------------------------------------
    for (final month in loadedMonths) {
      final mSheet = workbook.worksheets.addWithName(month.title);
      mSheet.showGridlines = true;

      // Define columns:
      // Col 1 (A): ДАТА
      // Col 2 (B): НАЙМЕНУВАННЯ
      // Col 3 (C): Примітка
      // Col 4.. : Account columns
      final accColMap = <String, int>{};
      int currentCol = 4;
      for (final accName in columnAccounts) {
        accColMap[accName] = currentCol;
        currentCol++;
      }

      // Spacer col
      final spacer1Col = currentCol;
      currentCol++;

      // EURO total col
      final euroTotalCol = currentCol;
      currentCol++;

      // Spacer col
      final spacer2Col = currentCol;
      currentCol++;

      // USD total col
      final usdTotalCol = currentCol;

      // Set headers in Row 1
      mSheet.setRowHeightInPixels(1, 26);

      void setHeaderCell(int col, String text, int width) {
        final r = mSheet.getRangeByIndex(1, col);
        r.setText(text);
        r.cellStyle.fontName = 'Arial';
        r.cellStyle.fontSize = 10;
        r.cellStyle.bold = true;
        r.cellStyle.fontColor = '#FFFFFF';
        r.cellStyle.backColor = colEmerald;
        r.cellStyle.hAlign = HAlignType.center;
        r.cellStyle.vAlign = VAlignType.center;
        r.cellStyle.wrapText = true;
        r.cellStyle.borders.all.lineStyle = LineStyle.thin;
        r.cellStyle.borders.all.color = '#D9D9D9';
        mSheet.setColumnWidthInPixels(col, width);
      }

      setHeaderCell(1, 'ДАТА', 110);
      setHeaderCell(2, 'НАЙМЕНУВАННЯ', 220);
      setHeaderCell(3, 'Примітка', 220);

      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        setHeaderCell(colIdx, accName, 120);
      }

      mSheet.setColumnWidthInPixels(spacer1Col, 30);
      setHeaderCell(euroTotalCol, 'EURO', 130);

      mSheet.setColumnWidthInPixels(spacer2Col, 30);
      setHeaderCell(usdTotalCol, 'USD', 130);

      // Row 2: Початкова позиція (Opening Balances)
      mSheet.setRowHeightInPixels(2, 22);
      final opLabel = mSheet.getRangeByIndex(2, 2);
      opLabel.setText('Початкова позиція');
      opLabel.cellStyle.bold = true;
      opLabel.cellStyle.backColor = fillInitialBg;
      opLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
      opLabel.cellStyle.borders.all.color = '#D9D9D9';

      mSheet.getRangeByIndex(2, 1).cellStyle.borders.all.lineStyle = LineStyle.thin;
      mSheet.getRangeByIndex(2, 3).cellStyle.borders.all.lineStyle = LineStyle.thin;

      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final val = month.openingBalances[accName] ?? 0.0;
        final cell = mSheet.getRangeByIndex(2, colIdx);
        cell.setNumber(val);
        cell.numberFormat = usdAccounts.contains(accName) ? fmtUsd : fmtEur;
        cell.cellStyle.bold = true;
        cell.cellStyle.backColor = fillInitialBg;
        cell.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cell.cellStyle.borders.all.color = '#D9D9D9';
      }

      // Initial EUR total
      if (eurAccounts.isNotEmpty) {
        final firstEurLetter = getColumnLetter(accColMap[eurAccounts.first]!);
        final lastEurLetter = getColumnLetter(accColMap[eurAccounts.last]!);
        final eurTotalCell = mSheet.getRangeByIndex(2, euroTotalCol);
        eurTotalCell.setFormula('=SUM(${firstEurLetter}2:${lastEurLetter}2)');
        eurTotalCell.numberFormat = fmtEur;
        eurTotalCell.cellStyle.bold = true;
        eurTotalCell.cellStyle.backColor = fillInitialBg;
        eurTotalCell.cellStyle.borders.all.lineStyle = LineStyle.thin;
        eurTotalCell.cellStyle.borders.all.color = '#D9D9D9';
      }

      // Initial USD total
      if (usdAccounts.isNotEmpty) {
        final firstUsdLetter = getColumnLetter(accColMap[usdAccounts.first]!);
        final lastUsdLetter = getColumnLetter(accColMap[usdAccounts.last]!);
        final usdTotalCell = mSheet.getRangeByIndex(2, usdTotalCol);
        usdTotalCell.setFormula('=SUM(${firstUsdLetter}2:${lastUsdLetter}2)');
        usdTotalCell.numberFormat = fmtUsd;
        usdTotalCell.cellStyle.bold = true;
        usdTotalCell.cellStyle.backColor = fillInitialBg;
        usdTotalCell.cellStyle.borders.all.lineStyle = LineStyle.thin;
        usdTotalCell.cellStyle.borders.all.color = '#D9D9D9';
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

      // Sort strictly by date string (YYYY-MM-DD HH:mm)
      operations.sort((a, b) => a.date.compareTo(b.date));

      int currentRow = 3;
      final firstTxRow = currentRow;
      String? lastDayStr;

      for (final op in operations) {
        mSheet.setRowHeightInPixels(currentRow, 20);
        final dayStr = op.date.contains(' ') ? op.date.split(' ')[0] : op.date;

        final isTransfer = op.type == _OpType.transfer;
        final isIncome = op.type == _OpType.transaction && op.amount > 0;
        final rowFill = isTransfer ? fillTransferRow : (isIncome ? fillIncomeRow : null);

        // Date column (Col 1)
        final dateCell = mSheet.getRangeByIndex(currentRow, 1);
        if (dayStr != lastDayStr) {
          final parts = dayStr.split('-');
          final displayDate = parts.length == 3 ? '${parts[2]}.${parts[1]}.${parts[0]}' : dayStr;
          dateCell.setText(displayDate);
          lastDayStr = dayStr;
        }
        dateCell.cellStyle.hAlign = HAlignType.center;
        dateCell.cellStyle.vAlign = VAlignType.center;

        // Category (Col 2)
        final catCell = mSheet.getRangeByIndex(currentRow, 2);
        catCell.setText(op.category);
        catCell.cellStyle.vAlign = VAlignType.center;

        // Note (Col 3)
        final noteCell = mSheet.getRangeByIndex(currentRow, 3);
        noteCell.setText(op.note);
        noteCell.cellStyle.vAlign = VAlignType.center;

        // Accounts placement
        if (op.type == _OpType.transaction) {
          if (accColMap.containsKey(op.account)) {
            final colIdx = accColMap[op.account]!;
            final c = mSheet.getRangeByIndex(currentRow, colIdx);
            c.setNumber(op.amount);
            c.numberFormat = op.currency == 'USD' ? fmtUsd : fmtEur;
            c.cellStyle.hAlign = HAlignType.right;
            c.cellStyle.vAlign = VAlignType.center;
          }
        } else if (op.type == _OpType.transfer) {
          final amt = op.amount.abs();
          if (op.fromAccount != null && accColMap.containsKey(op.fromAccount!)) {
            final colIdx = accColMap[op.fromAccount!]!;
            final c = mSheet.getRangeByIndex(currentRow, colIdx);
            c.setNumber(-amt);
            c.numberFormat = op.currency == 'USD' ? fmtUsd : fmtEur;
            c.cellStyle.hAlign = HAlignType.right;
            c.cellStyle.vAlign = VAlignType.center;
          }
          if (op.toAccount != null && accColMap.containsKey(op.toAccount!)) {
            final colIdx = accColMap[op.toAccount!]!;
            final c = mSheet.getRangeByIndex(currentRow, colIdx);
            final toAmt = op.toAmount ?? amt;
            c.setNumber(toAmt);
            final toCurr = op.toCurrency ?? op.currency;
            c.numberFormat = toCurr == 'USD' ? fmtUsd : fmtEur;
            c.cellStyle.hAlign = HAlignType.right;
            c.cellStyle.vAlign = VAlignType.center;
          }
        }

        // Row total EUR
        if (eurAccounts.isNotEmpty) {
          final firstLetter = getColumnLetter(accColMap[eurAccounts.first]!);
          final lastLetter = getColumnLetter(accColMap[eurAccounts.last]!);
          final eurCell = mSheet.getRangeByIndex(currentRow, euroTotalCol);
          eurCell.setFormula('=SUM($firstLetter$currentRow:$lastLetter$currentRow)');
          eurCell.numberFormat = fmtEur;
          eurCell.cellStyle.hAlign = HAlignType.right;
          eurCell.cellStyle.vAlign = VAlignType.center;
        }

        // Row total USD
        if (usdAccounts.isNotEmpty) {
          final firstLetter = getColumnLetter(accColMap[usdAccounts.first]!);
          final lastLetter = getColumnLetter(accColMap[usdAccounts.last]!);
          final usdCell = mSheet.getRangeByIndex(currentRow, usdTotalCol);
          usdCell.setFormula('=SUM($firstLetter$currentRow:$lastLetter$currentRow)');
          usdCell.numberFormat = fmtUsd;
          usdCell.cellStyle.hAlign = HAlignType.right;
          usdCell.cellStyle.vAlign = VAlignType.center;
        }

        // Border and fill for all cells in row
        for (int c = 1; c <= usdTotalCol; c++) {
          if (c == spacer1Col || c == spacer2Col) continue;
          final cell = mSheet.getRangeByIndex(currentRow, c);
          cell.cellStyle.borders.all.lineStyle = LineStyle.thin;
          cell.cellStyle.borders.all.color = '#D9D9D9';
          if (rowFill != null) {
            cell.cellStyle.backColor = rowFill;
          }
        }

        currentRow++;
      }

      final lastTxRow = currentRow > firstTxRow ? currentRow - 1 : firstTxRow;

      // Empty separator row
      currentRow++;

      // -----------------------------------------------------------------------
      // Account Breakdown Sub-header
      // -----------------------------------------------------------------------
      final accHdrRow = currentRow;
      mSheet.setRowHeightInPixels(accHdrRow, 22);

      final lblBreakdown = mSheet.getRangeByIndex(accHdrRow, 2);
      lblBreakdown.setText('ПІДСУМОК ПО РАХУНКАХ');
      lblBreakdown.cellStyle.bold = true;
      lblBreakdown.cellStyle.borders.all.lineStyle = LineStyle.thin;
      lblBreakdown.cellStyle.borders.all.color = '#D9D9D9';

      final lblTotalEur = mSheet.getRangeByIndex(accHdrRow, 3);
      lblTotalEur.setText('Всього EUR (€)');
      lblTotalEur.cellStyle.bold = true;
      lblTotalEur.cellStyle.hAlign = HAlignType.right;
      lblTotalEur.cellStyle.borders.all.lineStyle = LineStyle.thin;
      lblTotalEur.cellStyle.borders.all.color = '#D9D9D9';

      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final c = mSheet.getRangeByIndex(accHdrRow, colIdx);
        c.setText(accName);
        c.cellStyle.bold = true;
        c.cellStyle.hAlign = HAlignType.right;
        c.cellStyle.borders.all.lineStyle = LineStyle.thin;
        c.cellStyle.borders.all.color = '#D9D9D9';
      }

      final cEuroHdr = mSheet.getRangeByIndex(accHdrRow, euroTotalCol);
      cEuroHdr.setText('EURO');
      cEuroHdr.cellStyle.bold = true;
      cEuroHdr.cellStyle.hAlign = HAlignType.right;
      cEuroHdr.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cEuroHdr.cellStyle.borders.all.color = '#D9D9D9';

      final cUsdHdr = mSheet.getRangeByIndex(accHdrRow, usdTotalCol);
      cUsdHdr.setText('USD');
      cUsdHdr.cellStyle.bold = true;
      cUsdHdr.cellStyle.hAlign = HAlignType.right;
      cUsdHdr.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cUsdHdr.cellStyle.borders.all.color = '#D9D9D9';

      currentRow++;

      // 1. ПРИБУТКИ (Income)
      final incomeRow = currentRow;
      mSheet.setRowHeightInPixels(incomeRow, 22);

      final rIncLabel = mSheet.getRangeByIndex(incomeRow, 2);
      rIncLabel.setText('ПРИБУТКИ');
      rIncLabel.cellStyle.bold = true;
      rIncLabel.cellStyle.fontColor = fontIncomeTotal;
      rIncLabel.cellStyle.backColor = fillIncomeTotal;
      rIncLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rIncLabel.cellStyle.borders.all.color = '#D9D9D9';

      // Total EUR immediately in Col C
      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        final rIncEur = mSheet.getRangeByIndex(incomeRow, 3);
        rIncEur.setFormula('=SUM($fL$incomeRow:$lL$incomeRow)');
        rIncEur.numberFormat = fmtEur;
        rIncEur.cellStyle.bold = true;
        rIncEur.cellStyle.fontColor = fontIncomeTotal;
        rIncEur.cellStyle.backColor = fillIncomeTotal;
        rIncEur.cellStyle.hAlign = HAlignType.right;
        rIncEur.cellStyle.borders.all.lineStyle = LineStyle.thin;
        rIncEur.cellStyle.borders.all.color = '#D9D9D9';
      }

      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        final cell = mSheet.getRangeByIndex(incomeRow, colIdx);
        cell.setFormula(
            '=SUMIFS($cLetter$firstTxRow:$cLetter$lastTxRow, $cLetter$firstTxRow:$cLetter$lastTxRow, ">0", B$firstTxRow:B$lastTxRow, "<>Трансфер коштів")');
        cell.numberFormat = usdAccounts.contains(accName) ? fmtUsd : fmtEur;
        cell.cellStyle.bold = true;
        cell.cellStyle.fontColor = fontIncomeTotal;
        cell.cellStyle.backColor = fillIncomeTotal;
        cell.cellStyle.hAlign = HAlignType.right;
        cell.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cell.cellStyle.borders.all.color = '#D9D9D9';
      }

      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        final cellM = mSheet.getRangeByIndex(incomeRow, euroTotalCol);
        cellM.setFormula('=SUM($fL$incomeRow:$lL$incomeRow)');
        cellM.numberFormat = fmtEur;
        cellM.cellStyle.bold = true;
        cellM.cellStyle.fontColor = fontIncomeTotal;
        cellM.cellStyle.backColor = fillIncomeTotal;
        cellM.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cellM.cellStyle.borders.all.color = '#D9D9D9';
      }

      if (usdAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[usdAccounts.first]!);
        final lL = getColumnLetter(accColMap[usdAccounts.last]!);
        final cellO = mSheet.getRangeByIndex(incomeRow, usdTotalCol);
        cellO.setFormula('=SUM($fL$incomeRow:$lL$incomeRow)');
        cellO.numberFormat = fmtUsd;
        cellO.cellStyle.bold = true;
        cellO.cellStyle.fontColor = fontIncomeTotal;
        cellO.cellStyle.backColor = fillIncomeTotal;
        cellO.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cellO.cellStyle.borders.all.color = '#D9D9D9';
      }

      currentRow++;

      // 2. ВИТРАТИ (Expenses)
      final expenseRow = currentRow;
      mSheet.setRowHeightInPixels(expenseRow, 22);

      final rExpLabel = mSheet.getRangeByIndex(expenseRow, 2);
      rExpLabel.setText('ВИТРАТИ');
      rExpLabel.cellStyle.bold = true;
      rExpLabel.cellStyle.fontColor = fontExpenseTotal;
      rExpLabel.cellStyle.backColor = fillExpenseTotal;
      rExpLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rExpLabel.cellStyle.borders.all.color = '#D9D9D9';

      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        final rExpEur = mSheet.getRangeByIndex(expenseRow, 3);
        rExpEur.setFormula('=SUM($fL$expenseRow:$lL$expenseRow)');
        rExpEur.numberFormat = fmtEur;
        rExpEur.cellStyle.bold = true;
        rExpEur.cellStyle.fontColor = fontExpenseTotal;
        rExpEur.cellStyle.backColor = fillExpenseTotal;
        rExpEur.cellStyle.hAlign = HAlignType.right;
        rExpEur.cellStyle.borders.all.lineStyle = LineStyle.thin;
        rExpEur.cellStyle.borders.all.color = '#D9D9D9';
      }

      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        final cell = mSheet.getRangeByIndex(expenseRow, colIdx);
        cell.setFormula(
            '=SUMIFS($cLetter$firstTxRow:$cLetter$lastTxRow, $cLetter$firstTxRow:$cLetter$lastTxRow, "<0", B$firstTxRow:B$lastTxRow, "<>Трансфер коштів")');
        cell.numberFormat = usdAccounts.contains(accName) ? fmtUsd : fmtEur;
        cell.cellStyle.bold = true;
        cell.cellStyle.fontColor = fontExpenseTotal;
        cell.cellStyle.backColor = fillExpenseTotal;
        cell.cellStyle.hAlign = HAlignType.right;
        cell.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cell.cellStyle.borders.all.color = '#D9D9D9';
      }

      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        final cellM = mSheet.getRangeByIndex(expenseRow, euroTotalCol);
        cellM.setFormula('=SUM($fL$expenseRow:$lL$expenseRow)');
        cellM.numberFormat = fmtEur;
        cellM.cellStyle.bold = true;
        cellM.cellStyle.fontColor = fontExpenseTotal;
        cellM.cellStyle.backColor = fillExpenseTotal;
        cellM.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cellM.cellStyle.borders.all.color = '#D9D9D9';
      }

      if (usdAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[usdAccounts.first]!);
        final lL = getColumnLetter(accColMap[usdAccounts.last]!);
        final cellO = mSheet.getRangeByIndex(expenseRow, usdTotalCol);
        cellO.setFormula('=SUM($fL$expenseRow:$lL$expenseRow)');
        cellO.numberFormat = fmtUsd;
        cellO.cellStyle.bold = true;
        cellO.cellStyle.fontColor = fontExpenseTotal;
        cellO.cellStyle.backColor = fillExpenseTotal;
        cellO.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cellO.cellStyle.borders.all.color = '#D9D9D9';
      }

      currentRow++;

      // 3. ПІДСУМОК (Net Result / Saldo)
      final netRow = currentRow;
      mSheet.setRowHeightInPixels(netRow, 22);

      final rNetLabel = mSheet.getRangeByIndex(netRow, 2);
      rNetLabel.setText('ПІДСУМОК (Сальдо)');
      rNetLabel.cellStyle.bold = true;
      rNetLabel.cellStyle.fontColor = fontNetTotal;
      rNetLabel.cellStyle.backColor = fillNetTotal;
      rNetLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rNetLabel.cellStyle.borders.all.color = '#D9D9D9';

      final rNetEur = mSheet.getRangeByIndex(netRow, 3);
      rNetEur.setFormula('=C$incomeRow+C$expenseRow');
      rNetEur.numberFormat = fmtEur;
      rNetEur.cellStyle.bold = true;
      rNetEur.cellStyle.fontColor = fontNetTotal;
      rNetEur.cellStyle.backColor = fillNetTotal;
      rNetEur.cellStyle.hAlign = HAlignType.right;
      rNetEur.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rNetEur.cellStyle.borders.all.color = '#D9D9D9';

      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        final cell = mSheet.getRangeByIndex(netRow, colIdx);
        cell.setFormula('=SUM($cLetter$incomeRow:$cLetter$expenseRow)');
        cell.numberFormat = usdAccounts.contains(accName) ? fmtUsd : fmtEur;
        cell.cellStyle.bold = true;
        cell.cellStyle.fontColor = fontNetTotal;
        cell.cellStyle.backColor = fillNetTotal;
        cell.cellStyle.hAlign = HAlignType.right;
        cell.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cell.cellStyle.borders.all.color = '#D9D9D9';
      }

      final cellNetM = mSheet.getRangeByIndex(netRow, euroTotalCol);
      final mLetter = getColumnLetter(euroTotalCol);
      cellNetM.setFormula('=$mLetter$incomeRow+$mLetter$expenseRow');
      cellNetM.numberFormat = fmtEur;
      cellNetM.cellStyle.bold = true;
      cellNetM.cellStyle.fontColor = fontNetTotal;
      cellNetM.cellStyle.backColor = fillNetTotal;
      cellNetM.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cellNetM.cellStyle.borders.all.color = '#D9D9D9';

      final cellNetO = mSheet.getRangeByIndex(netRow, usdTotalCol);
      final oLetter = getColumnLetter(usdTotalCol);
      cellNetO.setFormula('=$oLetter$incomeRow+$oLetter$expenseRow');
      cellNetO.numberFormat = fmtUsd;
      cellNetO.cellStyle.bold = true;
      cellNetO.cellStyle.fontColor = fontNetTotal;
      cellNetO.cellStyle.backColor = fillNetTotal;
      cellNetO.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cellNetO.cellStyle.borders.all.color = '#D9D9D9';

      currentRow += 2;

      // 4. Залишок на кінець місяця (Closing Balance)
      final balanceRow = currentRow;
      mSheet.setRowHeightInPixels(balanceRow, 24);

      final rBalLabel = mSheet.getRangeByIndex(balanceRow, 2);
      rBalLabel.setText('Залишок на кінець місяця');
      rBalLabel.cellStyle.bold = true;
      rBalLabel.cellStyle.fontColor = fontBalanceTotal;
      rBalLabel.cellStyle.backColor = fillBalanceTotal;
      rBalLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rBalLabel.cellStyle.borders.all.color = '#D9D9D9';
      rBalLabel.cellStyle.borders.bottom.lineStyle = LineStyle.double;

      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        final rBalEur = mSheet.getRangeByIndex(balanceRow, 3);
        rBalEur.setFormula('=SUM($fL$balanceRow:$lL$balanceRow)');
        rBalEur.numberFormat = fmtEur;
        rBalEur.cellStyle.bold = true;
        rBalEur.cellStyle.fontColor = fontBalanceTotal;
        rBalEur.cellStyle.backColor = fillBalanceTotal;
        rBalEur.cellStyle.hAlign = HAlignType.right;
        rBalEur.cellStyle.borders.all.lineStyle = LineStyle.thin;
        rBalEur.cellStyle.borders.all.color = '#D9D9D9';
        rBalEur.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      }

      for (final accName in columnAccounts) {
        final colIdx = accColMap[accName]!;
        final cLetter = getColumnLetter(colIdx);
        final cell = mSheet.getRangeByIndex(balanceRow, colIdx);
        cell.setFormula('=SUM(${cLetter}2:$cLetter$lastTxRow)');
        cell.numberFormat = usdAccounts.contains(accName) ? fmtUsd : fmtEur;
        cell.cellStyle.bold = true;
        cell.cellStyle.fontColor = fontBalanceTotal;
        cell.cellStyle.backColor = fillBalanceTotal;
        cell.cellStyle.hAlign = HAlignType.right;
        cell.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cell.cellStyle.borders.all.color = '#D9D9D9';
        cell.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      }

      if (eurAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[eurAccounts.first]!);
        final lL = getColumnLetter(accColMap[eurAccounts.last]!);
        final cellM = mSheet.getRangeByIndex(balanceRow, euroTotalCol);
        cellM.setFormula('=SUM($fL$balanceRow:$lL$balanceRow)');
        cellM.numberFormat = fmtEur;
        cellM.cellStyle.bold = true;
        cellM.cellStyle.fontColor = fontBalanceTotal;
        cellM.cellStyle.backColor = fillBalanceTotal;
        cellM.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cellM.cellStyle.borders.all.color = '#D9D9D9';
        cellM.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      }

      if (usdAccounts.isNotEmpty) {
        final fL = getColumnLetter(accColMap[usdAccounts.first]!);
        final lL = getColumnLetter(accColMap[usdAccounts.last]!);
        final cellO = mSheet.getRangeByIndex(balanceRow, usdTotalCol);
        cellO.setFormula('=SUM($fL$balanceRow:$lL$balanceRow)');
        cellO.numberFormat = fmtUsd;
        cellO.cellStyle.bold = true;
        cellO.cellStyle.fontColor = fontBalanceTotal;
        cellO.cellStyle.backColor = fillBalanceTotal;
        cellO.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cellO.cellStyle.borders.all.color = '#D9D9D9';
        cellO.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      }

      currentRow += 2;

      // -----------------------------------------------------------------------
      // Dedicated Summary Card: ФІНАНСОВІ ПІДСУМКИ МІСЯЦЯ
      // -----------------------------------------------------------------------
      final cardTitleRow = currentRow;
      mSheet.setRowHeightInPixels(cardTitleRow, 26);
      final cardTitleRange = mSheet.getRangeByName('B$cardTitleRow:F$cardTitleRow');
      cardTitleRange.merge();
      cardTitleRange.setText('ФІНАНСОВІ ПІДСУМКИ МІСЯЦЯ (${month.title.toUpperCase()})');
      cardTitleRange.cellStyle.fontName = 'Arial';
      cardTitleRange.cellStyle.fontSize = 11;
      cardTitleRange.cellStyle.bold = true;
      cardTitleRange.cellStyle.fontColor = '#FFFFFF';
      cardTitleRange.cellStyle.backColor = colEmerald;
      cardTitleRange.cellStyle.hAlign = HAlignType.center;
      cardTitleRange.cellStyle.vAlign = VAlignType.center;
      cardTitleRange.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cardTitleRange.cellStyle.borders.all.color = '#D9D9D9';

      currentRow++;

      final cardHdrRow = currentRow;
      mSheet.setRowHeightInPixels(cardHdrRow, 22);

      void setCardHeader(int col, String text, HAlignType align) {
        final c = mSheet.getRangeByIndex(cardHdrRow, col);
        c.setText(text);
        c.cellStyle.fontName = 'Arial';
        c.cellStyle.fontSize = 10;
        c.cellStyle.bold = true;
        c.cellStyle.fontColor = '#FFFFFF';
        c.cellStyle.backColor = colNavy;
        c.cellStyle.hAlign = align;
        c.cellStyle.vAlign = VAlignType.center;
        c.cellStyle.borders.all.lineStyle = LineStyle.thin;
        c.cellStyle.borders.all.color = '#D9D9D9';
      }

      setCardHeader(2, 'ФІНАНСОВИЙ ПОКАЗНИК', HAlignType.left);
      setCardHeader(3, 'СУМА В ЄВРО (€)', HAlignType.right);
      setCardHeader(4, 'СУМА В ДОЛАРАХ (\$)', HAlignType.right);

      final cardDescHdr = mSheet.getRangeByName('E$cardHdrRow:F$cardHdrRow');
      cardDescHdr.merge();
      cardDescHdr.setText('ОПИС / ПРИМІТКА ДЛЯ ДОДАТКУ');
      cardDescHdr.cellStyle.fontName = 'Arial';
      cardDescHdr.cellStyle.fontSize = 10;
      cardDescHdr.cellStyle.bold = true;
      cardDescHdr.cellStyle.fontColor = '#FFFFFF';
      cardDescHdr.cellStyle.backColor = colNavy;
      cardDescHdr.cellStyle.hAlign = HAlignType.center;
      cardDescHdr.cellStyle.vAlign = VAlignType.center;
      cardDescHdr.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cardDescHdr.cellStyle.borders.all.color = '#D9D9D9';

      currentRow++;

      final cardRows = [
        (
          'Загальний дохід (Прибутки)',
          '=C$incomeRow',
          '=$oLetter$incomeRow',
          'Сума всіх надходжень по всіх рахунках за місяць',
          fillIncomeTotal,
          fontIncomeTotal,
          LineStyle.thin
        ),
        (
          'Загальні витрати',
          '=C$expenseRow',
          '=$oLetter$expenseRow',
          'Сума всіх списань та оплат по всіх рахунках',
          fillExpenseTotal,
          fontExpenseTotal,
          LineStyle.thin
        ),
        (
          'Чистий загальний прибуток (Сальдо)',
          '=C$netRow',
          '=$oLetter$netRow',
          'Чистий фінансовий результат (як на головному екрані додатку)',
          fillNetTotal,
          fontNetTotal,
          LineStyle.thin
        ),
        (
          'Загальний капітал (Залишок коштів)',
          '=C$balanceRow',
          '=$oLetter$balanceRow',
          'Фактичний залишок коштів на кінець звітного місяця',
          fillBalanceTotal,
          fontBalanceTotal,
          LineStyle.double
        ),
      ];

      for (final item in cardRows) {
        mSheet.setRowHeightInPixels(currentRow, 24);

        final cLbl = mSheet.getRangeByIndex(currentRow, 2);
        cLbl.setText(item.$1);
        cLbl.cellStyle.bold = true;
        cLbl.cellStyle.fontColor = item.$6;
        cLbl.cellStyle.backColor = item.$5;
        cLbl.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cLbl.cellStyle.borders.bottom.lineStyle = item.$7;
        cLbl.cellStyle.borders.all.color = '#D9D9D9';

        final cEur = mSheet.getRangeByIndex(currentRow, 3);
        cEur.setFormula(item.$2);
        cEur.numberFormat = fmtEur;
        cEur.cellStyle.bold = true;
        cEur.cellStyle.fontColor = item.$6;
        cEur.cellStyle.backColor = item.$5;
        cEur.cellStyle.hAlign = HAlignType.right;
        cEur.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cEur.cellStyle.borders.bottom.lineStyle = item.$7;
        cEur.cellStyle.borders.all.color = '#D9D9D9';

        final cUsd = mSheet.getRangeByIndex(currentRow, 4);
        cUsd.setFormula(item.$3);
        cUsd.numberFormat = fmtUsd;
        cUsd.cellStyle.bold = true;
        cUsd.cellStyle.fontColor = item.$6;
        cUsd.cellStyle.backColor = item.$5;
        cUsd.cellStyle.hAlign = HAlignType.right;
        cUsd.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cUsd.cellStyle.borders.bottom.lineStyle = item.$7;
        cUsd.cellStyle.borders.all.color = '#D9D9D9';

        final cDesc = mSheet.getRangeByName('E$currentRow:F$currentRow');
        cDesc.merge();
        cDesc.setText(item.$4);
        cDesc.cellStyle.italic = true;
        cDesc.cellStyle.fontSize = 9;
        cDesc.cellStyle.fontColor = '#333333';
        cDesc.cellStyle.backColor = item.$5;
        cDesc.cellStyle.vAlign = VAlignType.center;
        cDesc.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cDesc.cellStyle.borders.bottom.lineStyle = item.$7;
        cDesc.cellStyle.borders.all.color = '#D9D9D9';

        currentRow++;
      }

      // Freeze panes: keep top rows 1 & 2 visible when scrolling
      mSheet.getRangeByName('A3').freezePanes();

      // Save row references for the summary sheet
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

    // Title banner
    final bannerRange = summarySheet.getRangeByName('B2:H2');
    bannerRange.merge();
    bannerRange.setText('ФІНАНСОВИЙ АНАЛІЗ ТА ЗВЕДЕНИЙ БЮДЖЕТ ($periodTitle)');
    bannerRange.cellStyle.fontName = 'Arial';
    bannerRange.cellStyle.fontSize = 12;
    bannerRange.cellStyle.bold = true;
    bannerRange.cellStyle.fontColor = '#FFFFFF';
    bannerRange.cellStyle.backColor = colNavy;
    bannerRange.cellStyle.hAlign = HAlignType.center;
    bannerRange.cellStyle.vAlign = VAlignType.center;
    summarySheet.setRowHeightInPixels(2, 36);

    // KPI Cards in rows 4-6
    final kpiCols = [
      ('B', 'C', 'Загальний дохід (EUR)', colEmerald, fillIncomeTotal, fontIncomeTotal, 'Сумарні надходження'),
      ('D', 'E', 'Загальні витрати (EUR)', colExpenseRed, fillExpenseTotal, fontExpenseTotal, 'Сумарні витрати'),
      ('F', 'G', 'Чистий результат (EUR)', colTransferBlue, fillNetTotal, fontNetTotal, 'Сальдо (Чистий потік)'),
      ('H', 'I', 'Рівень заощаджень', colIndigo, fillKpiBg, '#312E81', '% збережених коштів'),
    ];

    for (final kpi in kpiCols) {
      final rHead = summarySheet.getRangeByName('${kpi.$1}4:${kpi.$2}4');
      rHead.merge();
      rHead.setText(kpi.$3);
      rHead.cellStyle.fontName = 'Arial';
      rHead.cellStyle.fontSize = 10;
      rHead.cellStyle.bold = true;
      rHead.cellStyle.fontColor = '#FFFFFF';
      rHead.cellStyle.backColor = kpi.$4;
      rHead.cellStyle.hAlign = HAlignType.center;
      rHead.cellStyle.vAlign = VAlignType.center;
      rHead.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rHead.cellStyle.borders.all.color = '#D9D9D9';

      final rVal = summarySheet.getRangeByName('${kpi.$1}5:${kpi.$2}5');
      rVal.merge();
      rVal.cellStyle.fontName = 'Arial';
      rVal.cellStyle.fontSize = 13;
      rVal.cellStyle.bold = true;
      rVal.cellStyle.fontColor = kpi.$6;
      rVal.cellStyle.backColor = kpi.$5;
      rVal.cellStyle.hAlign = HAlignType.center;
      rVal.cellStyle.vAlign = VAlignType.center;
      rVal.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rVal.cellStyle.borders.all.color = '#D9D9D9';

      final rSub = summarySheet.getRangeByName('${kpi.$1}6:${kpi.$2}6');
      rSub.merge();
      rSub.setText(kpi.$7);
      rSub.cellStyle.fontName = 'Arial';
      rSub.cellStyle.fontSize = 9;
      rSub.cellStyle.italic = true;
      rSub.cellStyle.fontColor = '#666666';
      rSub.cellStyle.backColor = kpi.$5;
      rSub.cellStyle.hAlign = HAlignType.center;
      rSub.cellStyle.vAlign = VAlignType.center;
      rSub.cellStyle.borders.all.lineStyle = LineStyle.thin;
      rSub.cellStyle.borders.all.color = '#D9D9D9';
    }

    summarySheet.setRowHeightInPixels(4, 20);
    summarySheet.setRowHeightInPixels(5, 26);
    summarySheet.setRowHeightInPixels(6, 18);

    // Table 1: Dynamic across months (Row 8)
    final t1Headers = [
      ('B', 'Період / Місяць', 140),
      ('C', 'Доходи (€)', 110),
      ('D', 'Витрати (€)', 110),
      ('E', 'Чистий результат (€)', 130),
      ('F', 'Накопичувальний баланс (€)', 150),
      ('G', '% Витрат до доходу', 120),
    ];

    for (final h in t1Headers) {
      final cell = summarySheet.getRangeByName('${h.$1}8');
      cell.setText(h.$2);
      cell.cellStyle.fontName = 'Arial';
      cell.cellStyle.fontSize = 10;
      cell.cellStyle.bold = true;
      cell.cellStyle.fontColor = '#FFFFFF';
      cell.cellStyle.backColor = colNavy;
      cell.cellStyle.hAlign = HAlignType.center;
      cell.cellStyle.vAlign = VAlignType.center;
      cell.cellStyle.wrapText = true;
      cell.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cell.cellStyle.borders.all.color = '#D9D9D9';
      summarySheet.setColumnWidthInPixels(getColumnNumber(h.$1), h.$3);
    }
    summarySheet.setRowHeightInPixels(8, 26);

    int sRow = 9;
    final quarterSummaryRows = <int>[];

    for (int i = 0; i < loadedMonths.length; i++) {
      final m = loadedMonths[i];
      final mMeta = monthlySheetMeta[m.monthId]!;
      final mTitle = m.title;

      summarySheet.setRowHeightInPixels(sRow, 20);

      // Period / Month title
      final cB = summarySheet.getRangeByName('B$sRow');
      cB.setText(mTitle);
      cB.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cB.cellStyle.borders.all.color = '#D9D9D9';

      // Income from monthly sheet
      final mEurColLetter = getColumnLetter(mMeta['totalEurCol']!);
      final cC = summarySheet.getRangeByName('C$sRow');
      cC.setFormula("='$mTitle'!$mEurColLetter${mMeta['income']}");
      cC.numberFormat = fmtEur;
      cC.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cC.cellStyle.borders.all.color = '#D9D9D9';

      // Expense from monthly sheet
      final cD = summarySheet.getRangeByName('D$sRow');
      cD.setFormula("='$mTitle'!$mEurColLetter${mMeta['expense']}");
      cD.numberFormat = fmtEur;
      cD.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cD.cellStyle.borders.all.color = '#D9D9D9';

      // Net result
      final cE = summarySheet.getRangeByName('E$sRow');
      cE.setFormula('=C$sRow+D$sRow');
      cE.numberFormat = fmtEur;
      cE.cellStyle.bold = true;
      cE.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cE.cellStyle.borders.all.color = '#D9D9D9';

      // Balance from monthly sheet
      final cF = summarySheet.getRangeByName('F$sRow');
      cF.setFormula("='$mTitle'!$mEurColLetter${mMeta['balance']}");
      cF.numberFormat = fmtEur;
      cF.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cF.cellStyle.borders.all.color = '#D9D9D9';

      // Expense % of income
      final cG = summarySheet.getRangeByName('G$sRow');
      cG.setFormula('=IF(C$sRow>0, ABS(D$sRow)/C$sRow, 0)');
      cG.numberFormat = fmtPercent;
      cG.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cG.cellStyle.borders.all.color = '#D9D9D9';

      sRow++;

      // If at end of quarter (or every 3 months) when reporting 3+ months
      if (loadedMonths.length >= 3 && (i + 1) % 3 == 0) {
        final qNum = (i + 1) ~/ 3;
        final qStart = sRow - 3;
        final qEnd = sRow - 1;

        summarySheet.setRowHeightInPixels(sRow, 22);

        void styleSubtotal(String colLetter, String formula, {String? fmt, bool isBold = true}) {
          final c = summarySheet.getRangeByName('$colLetter$sRow');
          c.setFormula(formula);
          if (fmt != null) c.numberFormat = fmt;
          c.cellStyle.bold = isBold;
          c.cellStyle.backColor = fillSubtotalBg;
          c.cellStyle.borders.all.lineStyle = LineStyle.thin;
          c.cellStyle.borders.all.color = '#D9D9D9';
        }

        final cQ = summarySheet.getRangeByName('B$sRow');
        cQ.setText('Підсумок Q$qNum');
        cQ.cellStyle.bold = true;
        cQ.cellStyle.backColor = fillSubtotalBg;
        cQ.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cQ.cellStyle.borders.all.color = '#D9D9D9';

        styleSubtotal('C', '=SUM(C$qStart:C$qEnd)', fmt: fmtEur);
        styleSubtotal('D', '=SUM(D$qStart:D$qEnd)', fmt: fmtEur);
        styleSubtotal('E', '=SUM(E$qStart:E$qEnd)', fmt: fmtEur);
        styleSubtotal('F', '=F$qEnd', fmt: fmtEur);
        styleSubtotal('G', '=IF(C$sRow>0, ABS(D$sRow)/C$sRow, 0)', fmt: fmtPercent);

        quarterSummaryRows.add(sRow);
        sRow++;
      }
    }

    // Grand total row
    final grandTotalRow = sRow;
    summarySheet.setRowHeightInPixels(grandTotalRow, 24);

    final cTotLabel = summarySheet.getRangeByName('B$grandTotalRow');
    cTotLabel.setText('РАЗОМ ЗА ПЕРІОД');
    cTotLabel.cellStyle.bold = true;
    cTotLabel.cellStyle.backColor = fillTotalBg;
    cTotLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
    cTotLabel.cellStyle.borders.bottom.lineStyle = LineStyle.double;
    cTotLabel.cellStyle.borders.all.color = '#D9D9D9';

    String sumFormula(String colLetter) {
      if (quarterSummaryRows.isNotEmpty && quarterSummaryRows.length * 3 == loadedMonths.length) {
        // Sum the quarters
        final qCells = quarterSummaryRows.map((r) => '$colLetter$r').join(',');
        return '=SUM($qCells)';
      } else {
        // Sum individual rows
        final firstR = 9;
        final lastR = grandTotalRow - 1;
        return '=SUM($colLetter$firstR:$colLetter$lastR)';
      }
    }

    void styleGrandTotal(String colLetter, String formula, {String? fmt}) {
      final c = summarySheet.getRangeByName('$colLetter$grandTotalRow');
      c.setFormula(formula);
      if (fmt != null) c.numberFormat = fmt;
      c.cellStyle.bold = true;
      c.cellStyle.backColor = fillTotalBg;
      c.cellStyle.borders.all.lineStyle = LineStyle.thin;
      c.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      c.cellStyle.borders.all.color = '#D9D9D9';
    }

    styleGrandTotal('C', sumFormula('C'), fmt: fmtEur);
    styleGrandTotal('D', sumFormula('D'), fmt: fmtEur);
    styleGrandTotal('E', sumFormula('E'), fmt: fmtEur);

    final lastMonthRow = grandTotalRow - (quarterSummaryRows.isNotEmpty ? 2 : 1);
    styleGrandTotal('F', '=F$lastMonthRow', fmt: fmtEur);
    styleGrandTotal('G', '=IF(C$grandTotalRow>0, ABS(D$grandTotalRow)/C$grandTotalRow, 0)', fmt: fmtPercent);

    // Update KPI card formula values linking to Grand Total Row
    final kpiIncome = summarySheet.getRangeByName('B5');
    kpiIncome.setFormula('=C$grandTotalRow');
    kpiIncome.numberFormat = fmtEur;

    final kpiExpense = summarySheet.getRangeByName('D5');
    kpiExpense.setFormula('=D$grandTotalRow');
    kpiExpense.numberFormat = fmtEur;

    final kpiNet = summarySheet.getRangeByName('F5');
    kpiNet.setFormula('=E$grandTotalRow');
    kpiNet.numberFormat = fmtEur;

    final kpiSave = summarySheet.getRangeByName('H5');
    kpiSave.setFormula('=IF(C$grandTotalRow>0, E$grandTotalRow/C$grandTotalRow, 0)');
    kpiSave.numberFormat = fmtPercent;

    // -------------------------------------------------------------------------
    // Table 2: Account Balances Dynamic across months
    // -------------------------------------------------------------------------
    sRow += 3;
    final t2TitleRow = sRow;
    final t2Title = summarySheet.getRangeByName('B$t2TitleRow:I$t2TitleRow');
    t2Title.merge();
    t2Title.setText('ДИНАМІКА ТА СТАН ЗАЛИШКІВ НА РАХУНКАХ ЗА ПЕРІОД');
    t2Title.cellStyle.fontName = 'Arial';
    t2Title.cellStyle.fontSize = 11;
    t2Title.cellStyle.bold = true;
    t2Title.cellStyle.fontColor = '#FFFFFF';
    t2Title.cellStyle.backColor = colNavy;
    t2Title.cellStyle.hAlign = HAlignType.center;
    t2Title.cellStyle.vAlign = VAlignType.center;
    summarySheet.setRowHeightInPixels(t2TitleRow, 24);

    sRow++;
    final t2HdrRow = sRow;
    summarySheet.setRowHeightInPixels(t2HdrRow, 22);

    final t2MonthHdr = summarySheet.getRangeByName('B$t2HdrRow');
    t2MonthHdr.setText('Місяць');
    t2MonthHdr.cellStyle.fontName = 'Arial';
    t2MonthHdr.cellStyle.bold = true;
    t2MonthHdr.cellStyle.fontColor = '#FFFFFF';
    t2MonthHdr.cellStyle.backColor = colTransferBlue;
    t2MonthHdr.cellStyle.hAlign = HAlignType.center;
    t2MonthHdr.cellStyle.vAlign = VAlignType.center;
    t2MonthHdr.cellStyle.borders.all.lineStyle = LineStyle.thin;
    t2MonthHdr.cellStyle.borders.all.color = '#D9D9D9';

    int t2Col = 3;
    final t2AccColMap = <String, int>{};

    for (final accName in eurAccounts) {
      t2AccColMap[accName] = t2Col;
      final c = summarySheet.getRangeByIndex(t2HdrRow, t2Col);
      c.setText('$accName (€)');
      c.cellStyle.fontName = 'Arial';
      c.cellStyle.bold = true;
      c.cellStyle.fontColor = '#FFFFFF';
      c.cellStyle.backColor = colTransferBlue;
      c.cellStyle.hAlign = HAlignType.center;
      c.cellStyle.vAlign = VAlignType.center;
      c.cellStyle.borders.all.lineStyle = LineStyle.thin;
      c.cellStyle.borders.all.color = '#D9D9D9';
      summarySheet.setColumnWidthInPixels(t2Col, 120);
      t2Col++;
    }

    final t2TotalEurCol = t2Col;
    final cTotEurHdr = summarySheet.getRangeByIndex(t2HdrRow, t2TotalEurCol);
    cTotEurHdr.setText('Всього EUR (€)');
    cTotEurHdr.cellStyle.fontName = 'Arial';
    cTotEurHdr.cellStyle.bold = true;
    cTotEurHdr.cellStyle.fontColor = '#FFFFFF';
    cTotEurHdr.cellStyle.backColor = colNavy;
    cTotEurHdr.cellStyle.hAlign = HAlignType.center;
    cTotEurHdr.cellStyle.vAlign = VAlignType.center;
    cTotEurHdr.cellStyle.borders.all.lineStyle = LineStyle.thin;
    cTotEurHdr.cellStyle.borders.all.color = '#D9D9D9';
    summarySheet.setColumnWidthInPixels(t2TotalEurCol, 130);
    t2Col++;

    for (final accName in usdAccounts) {
      t2AccColMap[accName] = t2Col;
      final c = summarySheet.getRangeByIndex(t2HdrRow, t2Col);
      c.setText('$accName (\$)');
      c.cellStyle.fontName = 'Arial';
      c.cellStyle.bold = true;
      c.cellStyle.fontColor = '#FFFFFF';
      c.cellStyle.backColor = colTransferBlue;
      c.cellStyle.hAlign = HAlignType.center;
      c.cellStyle.vAlign = VAlignType.center;
      c.cellStyle.borders.all.lineStyle = LineStyle.thin;
      c.cellStyle.borders.all.color = '#D9D9D9';
      summarySheet.setColumnWidthInPixels(t2Col, 120);
      t2Col++;
    }

    int? t2TotalUsdCol;
    if (usdAccounts.isNotEmpty) {
      t2TotalUsdCol = t2Col;
      final cTotUsdHdr = summarySheet.getRangeByIndex(t2HdrRow, t2TotalUsdCol);
      cTotUsdHdr.setText('Всього USD (\$)');
      cTotUsdHdr.cellStyle.fontName = 'Arial';
      cTotUsdHdr.cellStyle.bold = true;
      cTotUsdHdr.cellStyle.fontColor = '#FFFFFF';
      cTotUsdHdr.cellStyle.backColor = colNavy;
      cTotUsdHdr.cellStyle.hAlign = HAlignType.center;
      cTotUsdHdr.cellStyle.vAlign = VAlignType.center;
      cTotUsdHdr.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cTotUsdHdr.cellStyle.borders.all.color = '#D9D9D9';
      summarySheet.setColumnWidthInPixels(t2TotalUsdCol, 130);
      t2Col++;
    }

    sRow++;

    for (final m in loadedMonths) {
      summarySheet.setRowHeightInPixels(sRow, 20);

      final cMonth = summarySheet.getRangeByName('B$sRow');
      cMonth.setText(m.title);
      cMonth.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cMonth.cellStyle.borders.all.color = '#D9D9D9';

      final mMeta = monthlySheetMeta[m.monthId]!;
      final balRow = mMeta['balance']!;

      for (final accName in eurAccounts) {
        final colIdx = t2AccColMap[accName]!;
        // In monthly sheet, columnAccounts index starts at Col 4 (D)
        final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
        final c = summarySheet.getRangeByIndex(sRow, colIdx);
        c.setFormula("='${m.title}'!$mAccColLetter$balRow");
        c.numberFormat = fmtEur;
        c.cellStyle.borders.all.lineStyle = LineStyle.thin;
        c.cellStyle.borders.all.color = '#D9D9D9';
      }

      // Total EUR row formula
      if (eurAccounts.isNotEmpty) {
        final firstEurL = getColumnLetter(t2AccColMap[eurAccounts.first]!);
        final lastEurL = getColumnLetter(t2AccColMap[eurAccounts.last]!);
        final cEurTot = summarySheet.getRangeByIndex(sRow, t2TotalEurCol);
        cEurTot.setFormula('=SUM($firstEurL$sRow:$lastEurL$sRow)');
        cEurTot.numberFormat = fmtEur;
        cEurTot.cellStyle.bold = true;
        cEurTot.cellStyle.backColor = fillKpiBg;
        cEurTot.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cEurTot.cellStyle.borders.all.color = '#D9D9D9';
      }

      for (final accName in usdAccounts) {
        final colIdx = t2AccColMap[accName]!;
        final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
        final c = summarySheet.getRangeByIndex(sRow, colIdx);
        c.setFormula("='${m.title}'!$mAccColLetter$balRow");
        c.numberFormat = fmtUsd;
        c.cellStyle.borders.all.lineStyle = LineStyle.thin;
        c.cellStyle.borders.all.color = '#D9D9D9';
      }

      if (usdAccounts.isNotEmpty && t2TotalUsdCol != null) {
        final firstUsdL = getColumnLetter(t2AccColMap[usdAccounts.first]!);
        final lastUsdL = getColumnLetter(t2AccColMap[usdAccounts.last]!);
        final cUsdTot = summarySheet.getRangeByIndex(sRow, t2TotalUsdCol);
        cUsdTot.setFormula('=SUM($firstUsdL$sRow:$lastUsdL$sRow)');
        cUsdTot.numberFormat = fmtUsd;
        cUsdTot.cellStyle.bold = true;
        cUsdTot.cellStyle.backColor = fillKpiBg;
        cUsdTot.cellStyle.borders.all.lineStyle = LineStyle.thin;
        cUsdTot.cellStyle.borders.all.color = '#D9D9D9';
      }

      sRow++;
    }

    final t2DataEndRow = sRow - 1;

    // Final balance row
    final finalBalRow = sRow;
    summarySheet.setRowHeightInPixels(finalBalRow, 22);

    final cFinLabel = summarySheet.getRangeByName('B$finalBalRow');
    cFinLabel.setText('Кінцевий залишок (${loadedMonths.last.title})');
    cFinLabel.cellStyle.bold = true;
    cFinLabel.cellStyle.backColor = fillSubtotalBg;
    cFinLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
    cFinLabel.cellStyle.borders.all.color = '#D9D9D9';

    for (int col = 3; col < t2Col; col++) {
      final colL = getColumnLetter(col);
      final c = summarySheet.getRangeByIndex(finalBalRow, col);
      c.setFormula('=$colL$t2DataEndRow');
      c.numberFormat = (usdAccounts.isNotEmpty && t2TotalUsdCol != null && col >= t2TotalEurCol + 1) ? fmtUsd : fmtEur;
      c.cellStyle.bold = true;
      c.cellStyle.backColor = fillSubtotalBg;
      c.cellStyle.borders.all.lineStyle = LineStyle.thin;
      c.cellStyle.borders.all.color = '#D9D9D9';
    }

    sRow++;

    // Delta row (Change for period)
    final deltaRow = sRow;
    summarySheet.setRowHeightInPixels(deltaRow, 24);

    final cDeltaLabel = summarySheet.getRangeByName('B$deltaRow');
    cDeltaLabel.setText('Зміна за період (Δ)');
    cDeltaLabel.cellStyle.bold = true;
    cDeltaLabel.cellStyle.backColor = fillTotalBg;
    cDeltaLabel.cellStyle.borders.all.lineStyle = LineStyle.thin;
    cDeltaLabel.cellStyle.borders.bottom.lineStyle = LineStyle.double;
    cDeltaLabel.cellStyle.borders.all.color = '#D9D9D9';

    for (final accName in eurAccounts) {
      final colIdx = t2AccColMap[accName]!;
      final colL = getColumnLetter(colIdx);
      final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
      final c = summarySheet.getRangeByIndex(deltaRow, colIdx);
      c.setFormula('=$colL$finalBalRow-\'${loadedMonths.first.title}\'!${mAccColLetter}2');
      c.numberFormat = fmtEur;
      c.cellStyle.bold = true;
      c.cellStyle.backColor = fillTotalBg;
      c.cellStyle.borders.all.lineStyle = LineStyle.thin;
      c.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      c.cellStyle.borders.all.color = '#D9D9D9';
    }

    if (eurAccounts.isNotEmpty) {
      final firstEurL = getColumnLetter(t2AccColMap[eurAccounts.first]!);
      final lastEurL = getColumnLetter(t2AccColMap[eurAccounts.last]!);
      final cEurDeltaTot = summarySheet.getRangeByIndex(deltaRow, t2TotalEurCol);
      cEurDeltaTot.setFormula('=SUM($firstEurL$deltaRow:$lastEurL$deltaRow)');
      cEurDeltaTot.numberFormat = fmtEur;
      cEurDeltaTot.cellStyle.bold = true;
      cEurDeltaTot.cellStyle.backColor = fillTotalBg;
      cEurDeltaTot.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cEurDeltaTot.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      cEurDeltaTot.cellStyle.borders.all.color = '#D9D9D9';
    }

    for (final accName in usdAccounts) {
      final colIdx = t2AccColMap[accName]!;
      final colL = getColumnLetter(colIdx);
      final mAccColLetter = getColumnLetter(4 + columnAccounts.indexOf(accName));
      final c = summarySheet.getRangeByIndex(deltaRow, colIdx);
      c.setFormula('=$colL$finalBalRow-\'${loadedMonths.first.title}\'!${mAccColLetter}2');
      c.numberFormat = fmtUsd;
      c.cellStyle.bold = true;
      c.cellStyle.backColor = fillTotalBg;
      c.cellStyle.borders.all.lineStyle = LineStyle.thin;
      c.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      c.cellStyle.borders.all.color = '#D9D9D9';
    }

    if (usdAccounts.isNotEmpty && t2TotalUsdCol != null) {
      final firstUsdL = getColumnLetter(t2AccColMap[usdAccounts.first]!);
      final lastUsdL = getColumnLetter(t2AccColMap[usdAccounts.last]!);
      final cUsdDeltaTot = summarySheet.getRangeByIndex(deltaRow, t2TotalUsdCol);
      cUsdDeltaTot.setFormula('=SUM($firstUsdL$deltaRow:$lastUsdL$deltaRow)');
      cUsdDeltaTot.numberFormat = fmtUsd;
      cUsdDeltaTot.cellStyle.bold = true;
      cUsdDeltaTot.cellStyle.backColor = fillTotalBg;
      cUsdDeltaTot.cellStyle.borders.all.lineStyle = LineStyle.thin;
      cUsdDeltaTot.cellStyle.borders.bottom.lineStyle = LineStyle.double;
      cUsdDeltaTot.cellStyle.borders.all.color = '#D9D9D9';
    }

    // Save raw bytes
    final List<int> rawBytes = workbook.saveAsStream();
    workbook.dispose();

    // Standardize formula tags (<f>= to <f>) for 100% OpenXML standard compliance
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
    return Uint8List.fromList(encoded);
  }

  /// Converts column letter (e.g. 'B') to 1-based index (e.g. 2).
  static int getColumnNumber(String columnLetter) {
    int col = 0;
    for (int i = 0; i < columnLetter.length; i++) {
      col = col * 26 + (columnLetter.codeUnitAt(i) - 64);
    }
    return col;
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
