import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/category_model.dart';
import '../models/custom_svg_icon.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import 'category_refactor_engine.dart';

/// Aggregated monthly income/expense total for a single currency (before FX conversion).
class MonthlyCurrencyTotal {
  final String monthId;
  final String currency;
  final bool isIncome;
  final double total;

  const MonthlyCurrencyTotal({
    required this.monthId,
    required this.currency,
    required this.isIncome,
    required this.total,
  });
}

/// Optional capability interface for repositories that can aggregate annual
/// income/expense totals directly (e.g. via SQL `SUM` / `GROUP BY`).
abstract interface class IAnnualSummaryRepository {
  Future<List<MonthlyCurrencyTotal>> loadYearCurrencyTotals(String year);
}

/// Abstract interface for budget data operations.
abstract class IBudgetRepository {
  Future<List<String>> listAvailableMonths();
  Future<MonthlyBudget?> loadMonth(String monthId);
  Future<MonthlyBudget> createEmptyMonth(String monthId);
  Future<void> saveMonth(MonthlyBudget budget);
  Future<void> addTransaction({required String monthId, required TransactionItem transaction});
  Future<void> updateTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem oldTransaction,
    required TransactionItem newTransaction,
  });
  Future<void> deleteTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem transaction,
  });
  Future<void> addTransfer({required String monthId, required TransferItem transfer});
  Future<void> updateTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem oldTransfer,
    required TransferItem newTransfer,
  });
  Future<void> deleteTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem transfer,
  });
  Future<List<CategoryModel>> loadCategories();
  Future<void> saveCategories(List<CategoryModel> categories);
  Future<void> registerCategory({
    required String category,
    String? subcategory,
    String? icon,
    String? color,
    String? subcategoryIcon,
    String? subcategoryColor,
    bool isIncome = false,
    bool isTransfer = false,
  });
  Future<void> deleteCategory({
    required String category,
    String? subcategory,
    bool deleteFromHistory = false,
    bool? isIncome,
    bool? isTransfer,
  });
  Future<void> reorderCategories(List<CategoryModel> reordered);
  Future<RefactoringResult> refactorCategory({
    required String oldCategory,
    required String newCategory,
    String? oldSubcategory,
    String? newSubcategory,
    bool clearSubcategories = false,
    bool? isIncome,
    bool? isTransfer,
  });
  Future<List<AccountModel>> loadAccounts();
  Future<void> saveAccounts(List<AccountModel> accounts);
  Future<void> addAccount(AccountModel account);
  Future<AccountUsageAudit> auditAccountUsage(String accountName);
  Future<RefactoringResult> deleteAccount(
    String accountName, {
    AccountDeleteMode mode = AccountDeleteMode.cleanOnly,
    String? targetAccount,
  });
  Future<RefactoringResult> refactorAccount({
    required String oldAccount,
    required String newAccount,
    bool updateHistory = true,
  });
  Future<void> updateAccountOpeningBalance({
    required String monthId,
    required String accountName,
    required double openingBalance,
  });
  Future<double> getCreditPaidAmount(String creditAccountName, [String? upToMonthId]);
  Future<Map<String, String>> getCreditFirstPaymentMonths();
  Future<Map<String, String>> getCreditLastPaymentMonths();
  Future<Map<String, String>> getCreditFirstBusinessMonths();
  Future<List<BusinessAsset>> loadAssets();
  Future<void> saveAssets(List<BusinessAsset> assets);
  Future<void> addAsset(BusinessAsset asset);
  Future<void> deleteAsset(String assetId);
  Future<void> syncBusinessReport(String monthId);
  Future<List<CustomSvgIcon>> loadCustomIcons();
  Future<void> saveCustomIcons(List<CustomSvgIcon> icons);
  Future<String?> fetchSvgFromAddress(String address);
  Future<String> getDataDirectory();
  Future<Map<String, dynamic>> setDataDirectory(String path);
  Future<bool> pickDirectoryOnDevice();
  Future<bool> createDefaultDirectory({String? mainCurrency});
  String? get lastSafetyBackupPath => null;
  Future<Map<String, dynamic>> exportSqliteBackup({String? targetDirectoryPath});
  Future<Map<String, dynamic>> exportMarkdownBackup({String? targetDirectoryPath, List<String>? monthIds});
  Future<Map<String, dynamic>> importSqliteBackup({String? sourceFilePath}) async =>
      {'success': false, 'error': 'Not implemented'};
  Future<Map<String, dynamic>> importMarkdownBackup({String? sourceDirectoryPath}) async =>
      {'success': false, 'error': 'Not implemented'};
  Future<Map<String, dynamic>> exportEncryptedBackup({
    required String password,
    String? targetDirectoryPath,
  }) async =>
      {'success': false, 'error': 'Not implemented'};
  Future<Map<String, dynamic>> inspectEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async =>
      {'success': false, 'error': 'Not implemented'};
  Future<Map<String, dynamic>> restoreEncryptedBackup({
    required List<int> bytes,
    required String password,
  }) async =>
      {'success': false, 'error': 'Not implemented'};
  Future<bool> isDatabaseActive() async {
    final months = await listAvailableMonths();
    if (months.isNotEmpty) return true;
    final accounts = await loadAccounts();
    return accounts.isNotEmpty;
  }
  Future<bool> disconnectDatabase() async => false;
  Future<bool> reconnectPreviousDatabase() async => false;
  Future<Map<String, dynamic>?> getPreviousDatabaseInfo() async => null;
  Future<List<Map<String, dynamic>>> listLocalBackups() async => const [];
  Future<Map<String, dynamic>> restoreFromLocalBackup(String backupPath) async =>
      {'success': false, 'error': 'Not implemented'};
  void setSyncDisabledCallback(void Function()? callback) {}
  Future<String?> getDatabaseMainCurrency() async => null;
  Future<void> setDatabaseMainCurrency(String code) async {}
  Future<String> syncMainCurrencyFromDatabase() async => '';
  Future<Map<String, dynamic>> saveExportedFile({
    required List<int> bytes,
    required String fileName,
    String? targetDirectoryPath,
  });
}
