import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/excel_export_service.dart';

class _FakeExportRepository implements IBudgetRepository {
  @override
  Future<List<AccountModel>> loadAccounts() async => [
        const AccountModel(name: 'DB Euro', currency: 'EUR'),
        const AccountModel(name: 'Гаманець', currency: 'EUR'),
      ];

  @override
  Future<List<String>> listAvailableMonths() async => [
        '2026-01',
        '2026-02',
        '2026-03',
      ];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: monthId,
      title: 'Місяць $monthId',
      exchangeRateUsdEur: 0.89,
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 50.0},
      transfers: [
        TransferItem(
          date: '$monthId-01',
          description: 'Трансфер',
          fromAccount: 'Гаманець',
          toAccount: 'DB Euro',
          amount: 20.0,
          currency: 'EUR',
        ),
      ],
      transactions: [
        TransactionItem(
          date: '$monthId-02',
          category: 'Харчові та побутові продукти',
          subcategory: '',
          note: 'Продукти',
          account: 'DB Euro',
          amount: -50.0,
          currency: 'EUR',
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('ExcelExportService exports months correctly', () async {
    final repo = _FakeExportRepository();
    final exportService = ExcelExportService(repository: repo);

    final months = [
      '2026-01',
      '2026-02',
      '2026-03',
    ];

    final accounts = await repo.loadAccounts();
    final bytes = await exportService.generateExcelReport(
      monthIds: months,
      allAccounts: accounts,
    );

    expect(bytes.isNotEmpty, true);
    expect(bytes.length > 2000, true);

    final decoded = Excel.decodeBytes(bytes);
    expect(decoded.sheets.keys, contains('Загальний аналіз'));
    expect(decoded.sheets.keys, containsAll(['Місяць 2026-01', 'Місяць 2026-02', 'Місяць 2026-03']));

    final summarySheet = decoded.sheets['Загальний аналіз']!;
    expect(
      summarySheet.cell(CellIndex.indexByString('B2')).value.toString(),
      contains('ФІНАНСОВИЙ АНАЛІЗ'),
    );

    final archive = ZipDecoder().decodeBytes(bytes);
    for (final file in archive) {
      if (file.isFile && file.name.startsWith('xl/worksheets/')) {
        final xml = utf8.decode(file.content as List<int>);
        expect(xml.contains('<f>='), false, reason: 'Formula tag in ${file.name} must not start with =');
      }
    }
  });
}


