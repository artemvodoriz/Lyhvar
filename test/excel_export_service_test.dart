import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/services/budget_repository.dart';
import 'package:lyhvar/services/excel_export_service.dart';

void main() {
  test('ExcelExportService exports 2026-01 to 2026-09 correctly', () async {
    final repo = BudgetRepository(budgetDir: Directory('budget_data'));
    final exportService = ExcelExportService(repository: repo);

    final months = [
      '2026-01',
      '2026-02',
      '2026-03',
      '2026-04',
      '2026-05',
      '2026-06',
      '2026-07',
      '2026-08',
      '2026-09',
    ];

    final accounts = await repo.loadAccounts();
    final bytes = await exportService.generateExcelReport(
      monthIds: months,
      allAccounts: accounts,
    );

    expect(bytes.isNotEmpty, true);
    expect(bytes.length > 5000, true);

    // Write to scratch directory to inspect
    final outFile = File('/Users/artemvodoriz/.gemini/antigravity/brain/97937e2d-766c-4543-b1fe-fe8d844387f8/scratch/generated_export.xlsx');
    await outFile.writeAsBytes(bytes);
    print('Generated test export file: ${outFile.path}, size: ${bytes.length} bytes');
  });
}

