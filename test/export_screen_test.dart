import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/monthly_budget.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/screens/export_screen.dart';
import 'package:lyhvar/services/budget_repository_interface.dart';
import 'package:lyhvar/services/localization_service.dart';

class _FakeExportRepository implements IBudgetRepository {
  @override
  Future<List<String>> listAvailableMonths() async => ['2026-01', '2026-02', '2026-03'];

  @override
  Future<List<AccountModel>> loadAccounts() async => [
        AccountModel(name: 'DB Euro', currency: 'EUR'),
        AccountModel(name: 'Гаманець', currency: 'EUR'),
      ];

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    return MonthlyBudget(
      monthId: monthId,
      title: monthId == '2026-01'
          ? 'Січень 2026'
          : (monthId == '2026-02' ? 'Лютий 2026' : 'Березень 2026'),
      openingBalances: {'DB Euro': 1000.0, 'Гаманець': 200.0},
      transfers: [],
      transactions: [
        TransactionItem(
          date: '$monthId-05',
          category: 'Продукти',
          note: 'Покупки',
          account: 'Гаманець',
          amount: -50.0,
          currency: 'EUR',
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  int saveExportedFileCalls = 0;
  String? lastSavedFileName;
  List<int>? lastSavedBytes;
  int exportMarkdownCalls = 0;
  List<String>? lastMarkdownMonthIds;

  @override
  Future<Map<String, dynamic>> exportMarkdownBackup({
    String? targetDirectoryPath,
    List<String>? monthIds,
  }) async {
    exportMarkdownCalls++;
    lastMarkdownMonthIds = monthIds;
    return {
      'success': true,
      'exportedCount': monthIds?.length ?? 0,
      'directory': targetDirectoryPath ?? '/tmp/md_export',
    };
  }

  @override
  Future<Map<String, dynamic>> saveExportedFile({
    required List<int> bytes,
    required String fileName,
    String? targetDirectoryPath,
  }) async {
    saveExportedFileCalls++;
    lastSavedFileName = fileName;
    lastSavedBytes = bytes;
    return {
      'success': true,
      'path': '/tmp/$fileName',
      'fileName': fileName,
    };
  }
}

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await LocalizationService.instance.init();
    await LocalizationService.instance.setLanguage('uk');
  });

  testWidgets('ExportScreen renders period cards, presets, and action button', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _FakeExportRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: ExportScreen(
          repository: repo,
          currentMonthId: '2026-03',
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify AppBar title
    expect(find.text('Експорт даних'), findsOneWidget);

    // Verify reporting period section
    expect(find.text('ЗВІТНИЙ ПЕРІОД'), findsOneWidget);

    // Verify quick preset chips
    expect(find.text('Поточний місяць'), findsOneWidget);
    expect(find.text('Останні 3 місяці'), findsOneWidget);
    expect(find.text('Цей рік'), findsOneWidget);
    expect(find.text('Весь час'), findsOneWidget);

    // Verify stats preview card
    expect(find.text('ПАРАМЕТРИ ЗВІТУ'), findsOneWidget);
    expect(find.text('місяців'), findsOneWidget);
    expect(find.text('операцій'), findsOneWidget);
    expect(find.text('рахунків'), findsOneWidget);

    // Verify export action button
    expect(find.text('Експортувати в Excel'), findsOneWidget);

    // Tap on preset "Поточний місяць"
    await tester.tap(find.text('Поточний місяць'));
    await tester.pumpAndSettle();

    // Stats should update to 1 month
    expect(find.text('1'), findsWidgets);

    // Tap export button and ensure saveExportedFile is called directly without custom name prompt
    final exportBtn = find.text('Експортувати в Excel');
    await tester.ensureVisible(exportBtn);
    await tester.pumpAndSettle();
    await tester.tap(exportBtn);
    await tester.runAsync(() async {
      await Future.delayed(const Duration(seconds: 1));
    });
    await tester.pump();

    expect(repo.saveExportedFileCalls, 1);
    expect(repo.lastSavedFileName, contains('Експорт_Бюджет_2026_03-2026_03.xlsx'));
    expect(repo.lastSavedBytes, isNotNull);
    expect(repo.lastSavedBytes!.length, greaterThan(0));
  });

  testWidgets('ExportScreen switches to Markdown format and exports selected months', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _FakeExportRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: ExportScreen(
          repository: repo,
          currentMonthId: '2026-03',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ФОРМАТ ЕКСПОРТУ'), findsOneWidget);
    await tester.tap(find.text('Файли Markdown (.md)'));
    await tester.pumpAndSettle();

    final mdBtn = find.text('Експортувати файли Markdown (.md)');
    expect(mdBtn, findsOneWidget);
    await tester.ensureVisible(mdBtn);
    await tester.pumpAndSettle();
    await tester.tap(mdBtn);
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();

    expect(repo.exportMarkdownCalls, 1);
    expect(repo.lastMarkdownMonthIds, equals(['2026-01', '2026-02', '2026-03']));
    expect(find.textContaining('3'), findsWidgets);
  });
}
