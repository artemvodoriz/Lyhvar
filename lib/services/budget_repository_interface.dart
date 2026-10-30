import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/category_model.dart';
import '../models/custom_svg_icon.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import 'category_refactor_engine.dart';

/// Abstract interface for budget data operations.
abstract class IBudgetRepository {
  Future<List<String>> listAvailableMonths();
  Future<MonthlyBudget?> loadMonth(String monthId);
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
  });
  Future<void> deleteCategory({
    required String category,
    String? subcategory,
    bool deleteFromHistory = false,
  });
  Future<void> reorderCategories(List<CategoryModel> reordered);
  Future<RefactoringResult> refactorCategory({
    required String oldCategory,
    required String newCategory,
    String? oldSubcategory,
    String? newSubcategory,
    bool clearSubcategories = false,
  });
  Future<List<AccountModel>> loadAccounts();
  Future<void> saveAccounts(List<AccountModel> accounts);
  Future<void> addAccount(AccountModel account);
  Future<void> deleteAccount(String accountName);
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
  Future<double> getCreditPaidAmount(String creditAccountName);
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
  Future<bool> createDefaultDirectory();
}
