import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import '../models/account_model.dart';
import '../models/monthly_budget.dart';
import '../services/budget_repository_interface.dart';

part 'excel_export_monthly_sheet.dart';
part 'excel_export_summary_sheet.dart';

// Palette constants matching app theme.
const _colNavy = '#203764';
const _colEmerald = '#10B981';
const _colExpenseRed = '#EF4444';
const _colTransferBlue = '#3B82F6';
const _colIndigo = '#6366F1';

const _fillIncomeTotal = '#D1FAE5';
const _fontIncomeTotal = '#065F46';

const _fillExpenseTotal = '#FEE2E2';
const _fontExpenseTotal = '#991B1B';

const _fillNetTotal = '#DBEAFE';
const _fontNetTotal = '#1E40AF';

const _fillBalanceTotal = '#F1F5F9';
const _fontBalanceTotal = '#0F172A';

const _fillInitialBg = '#FFF2CC';
const _fillTransferRow = '#F0F7FF';
const _fillIncomeRow = '#F2FBF4';
const _fillSubtotalBg = '#EAEFF7';
const _fillTotalBg = '#D9E1F2';
const _fillKpiBg = '#F2F4F8';


ExcelColor _hexColor(String hex) {
  final clean = hex.replaceFirst('#', '').toUpperCase();
  return ExcelColor.fromHexString(clean.length == 6 ? 'FF$clean' : clean);
}

CellIndex _idx(int row1, int col1) =>
    CellIndex.indexByColumnRow(columnIndex: col1 - 1, rowIndex: row1 - 1);

Border _thinBorder([String colorHex = '#D9D9D9']) => Border(
      borderStyle: BorderStyle.Thin,
      borderColorHex: _hexColor(colorHex),
    );

Border _doubleBorder([String colorHex = '#D9D9D9']) => Border(
      borderStyle: BorderStyle.Double,
      borderColorHex: _hexColor(colorHex),
    );

CellStyle _styled({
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

void _setText(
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

void _setNumber(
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

void _setFormula(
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

void _mergeAndStyle(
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

    // Build monthly sheets
    for (final month in loadedMonths) {
      _buildMonthlySheet(
        workbook: workbook,
        month: month,
        columnAccounts: columnAccounts,
        eurAccounts: eurAccounts,
        usdAccounts: usdAccounts,
        fmtEur: fmtEur,
        fmtUsd: fmtUsd,
        monthlySheetMeta: monthlySheetMeta,
      );
    }

    // Build summary sheet: «Загальний аналіз»
    _buildSummarySheet(
      summarySheet: summarySheet,
      loadedMonths: loadedMonths,
      columnAccounts: columnAccounts,
      eurAccounts: eurAccounts,
      usdAccounts: usdAccounts,
      fmtEur: fmtEur,
      fmtUsd: fmtUsd,
      fmtPercent: fmtPercent,
      monthlySheetMeta: monthlySheetMeta,
    );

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
