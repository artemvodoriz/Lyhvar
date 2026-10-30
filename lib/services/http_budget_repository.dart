import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/account_model.dart';
import '../models/business_asset.dart';
import '../models/category_model.dart';
import '../models/custom_svg_icon.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_item.dart';
import '../models/transfer_item.dart';
import 'budget_repository_interface.dart';
import 'category_refactor_engine.dart';
import 'markdown_parser.dart';

/// Repository for Web clients that communicates with the local Lyhvar server via HTTP.
class HttpBudgetRepository implements IBudgetRepository {
  final String baseUrl;

  HttpBudgetRepository({this.baseUrl = ''});

  String _url(String endpoint) {
    if (baseUrl.isEmpty) {
      return Uri.base.resolve(endpoint).toString();
    }
    return Uri.parse(baseUrl).resolve(endpoint).toString();
  }

  @override
  Future<List<String>> listAvailableMonths() async {
    final res = await http.get(Uri.parse(_url('/api/months')));
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List;
      return list.map((e) => e.toString()).toList();
    }
    return [];
  }

  @override
  Future<MonthlyBudget?> loadMonth(String monthId) async {
    final res = await http.get(Uri.parse(_url('/api/month?id=$monthId')));
    if (res.statusCode == 200) {
      return MarkdownParser.parseContent(monthId: monthId, content: res.body);
    }
    return null;
  }

  @override
  Future<void> saveMonth(MonthlyBudget budget) async {
    final markdown = MarkdownParser.serialize(budget);
    await http.post(
      Uri.parse(_url('/api/save-month')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': budget.monthId,
        'content': markdown,
      }),
    );
  }

  @override
  Future<void> addTransaction({
    required String monthId,
    required TransactionItem transaction,
  }) async {
    await http.post(
      Uri.parse(_url('/api/transaction')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': monthId,
        'date': transaction.date,
        'category': transaction.category,
        'subcategory': transaction.subcategory,
        'note': transaction.note,
        'account': transaction.account,
        'amount': transaction.amount,
        'currency': transaction.currency,
        if (transaction.businessPercent != null) 'businessPercent': transaction.businessPercent,
        if (transaction.taxRole != null && transaction.taxRole!.isNotEmpty) 'taxRole': transaction.taxRole,
      }),
    );
  }

  @override
  Future<void> updateTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem oldTransaction,
    required TransactionItem newTransaction,
  }) async {
    await http.post(
      Uri.parse(_url('/api/update-transaction')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': monthId,
        'transactionIndex': transactionIndex,
        'oldTransaction': oldTransaction.toJson(),
        'newTransaction': newTransaction.toJson(),
      }),
    );
  }

  @override
  Future<void> deleteTransaction({
    required String monthId,
    required int transactionIndex,
    required TransactionItem transaction,
  }) async {
    await http.post(
      Uri.parse(_url('/api/delete-transaction')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': monthId,
        'transactionIndex': transactionIndex,
        'transaction': transaction.toJson(),
      }),
    );
  }

  @override
  Future<void> addTransfer({
    required String monthId,
    required TransferItem transfer,
  }) async {
    await http.post(
      Uri.parse(_url('/api/transfer')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': monthId,
        'transfer': transfer.toJson(),
      }),
    );
  }

  @override
  Future<void> updateTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem oldTransfer,
    required TransferItem newTransfer,
  }) async {
    await http.post(
      Uri.parse(_url('/api/update-transfer')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': monthId,
        'transferIndex': transferIndex,
        'oldTransfer': oldTransfer.toJson(),
        'newTransfer': newTransfer.toJson(),
      }),
    );
  }

  @override
  Future<void> deleteTransfer({
    required String monthId,
    required int transferIndex,
    required TransferItem transfer,
  }) async {
    await http.post(
      Uri.parse(_url('/api/delete-transfer')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': monthId,
        'transferIndex': transferIndex,
        'transfer': transfer.toJson(),
      }),
    );
  }

  @override
  Future<List<CategoryModel>> loadCategories() async {
    final res = await http.get(Uri.parse(_url('/api/categories')));
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List;
      return list.map((e) => CategoryModel.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  @override
  Future<void> saveCategories(List<CategoryModel> categories) async {
    await http.post(
      Uri.parse(_url('/api/categories')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(categories.map((c) => c.toJson()).toList()),
    );
  }

  @override
  Future<void> registerCategory({
    required String category,
    String? subcategory,
    String? icon,
    String? color,
    String? subcategoryIcon,
    String? subcategoryColor,
    bool isIncome = false,
  }) async {
    await http.post(
      Uri.parse(_url('/api/category')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'category': category,
        'subcategory': subcategory,
        'icon': icon,
        'color': color,
        'subcategoryIcon': subcategoryIcon,
        'subcategoryColor': subcategoryColor,
        'isIncome': isIncome,
      }),
    );
  }

  @override
  Future<void> deleteCategory({
    required String category,
    String? subcategory,
    bool deleteFromHistory = false,
  }) async {
    await http.post(
      Uri.parse(_url('/api/delete-category')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'category': category,
        'subcategory': subcategory,
        'deleteFromHistory': deleteFromHistory,
      }),
    );
  }

  @override
  Future<void> reorderCategories(List<CategoryModel> reordered) async {
    await http.post(
      Uri.parse(_url('/api/reorder-categories')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(reordered.map((c) => c.toJson()).toList()),
    );
  }

  @override
  Future<RefactoringResult> refactorCategory({
    required String oldCategory,
    required String newCategory,
    String? oldSubcategory,
    String? newSubcategory,
    bool clearSubcategories = false,
  }) async {
    final res = await http.post(
      Uri.parse(_url('/api/refactor-category')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'oldCategory': oldCategory,
        'newCategory': newCategory,
        'oldSubcategory': oldSubcategory,
        'newSubcategory': newSubcategory,
        'clearSubcategories': clearSubcategories,
      }),
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return RefactoringResult(
        oldName: data['oldName'] as String,
        newName: data['newName'] as String,
        totalFilesUpdated: data['totalFilesUpdated'] as int,
        totalRecordsUpdated: data['totalRecordsUpdated'] as int,
        updatedFileNames: (data['updatedFileNames'] as List).map((e) => e.toString()).toList(),
      );
    }

    return RefactoringResult(
      oldName: oldCategory,
      newName: newCategory,
      totalFilesUpdated: 0,
      totalRecordsUpdated: 0,
      updatedFileNames: [],
    );
  }

  @override
  Future<List<AccountModel>> loadAccounts() async {
    final res = await http.get(Uri.parse(_url('/api/accounts')));
    if (res.statusCode == 200) {
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
      return list.map((e) => AccountModel.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  @override
  Future<void> saveAccounts(List<AccountModel> accounts) async {
    await http.post(
      Uri.parse(_url('/api/accounts')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(accounts.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<void> addAccount(AccountModel account) async {
    await http.post(
      Uri.parse(_url('/api/account')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(account.toJson()),
    );
  }

  @override
  Future<void> deleteAccount(String accountName) async {
    await http.post(
      Uri.parse(_url('/api/delete-account')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': accountName}),
    );
  }

  @override
  Future<RefactoringResult> refactorAccount({
    required String oldAccount,
    required String newAccount,
    bool updateHistory = true,
  }) async {
    final res = await http.post(
      Uri.parse(_url('/api/refactor-account')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'oldAccount': oldAccount,
        'newAccount': newAccount,
        'updateHistory': updateHistory,
      }),
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return RefactoringResult(
        oldName: data['oldName'] as String,
        newName: data['newName'] as String,
        totalFilesUpdated: data['totalFilesUpdated'] as int,
        totalRecordsUpdated: data['totalRecordsUpdated'] as int,
        updatedFileNames: (data['updatedFileNames'] as List).map((e) => e.toString()).toList(),
      );
    }

    return RefactoringResult(
      oldName: oldAccount,
      newName: newAccount,
      totalFilesUpdated: 0,
      totalRecordsUpdated: 0,
      updatedFileNames: [],
    );
  }

  @override
  Future<void> updateAccountOpeningBalance({
    required String monthId,
    required String accountName,
    required double openingBalance,
  }) async {
    await http.post(
      Uri.parse(_url('/api/update-opening-balance')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'monthId': monthId,
        'accountName': accountName,
        'openingBalance': openingBalance,
      }),
    );
  }

  @override
  Future<double> getCreditPaidAmount(String creditAccountName) async {
    final res = await http.get(Uri.parse(_url('/api/credit-paid?name=${Uri.encodeComponent(creditAccountName)}')));
    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return (data['paid'] as num?)?.toDouble() ?? 0.0;
    }
    return 0.0;
  }

  @override
  Future<List<BusinessAsset>> loadAssets() async {
    final res = await http.get(Uri.parse(_url('/api/assets')));
    if (res.statusCode == 200) {
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
      return list.map((e) => BusinessAsset.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  @override
  Future<void> saveAssets(List<BusinessAsset> assets) async {
    await http.post(
      Uri.parse(_url('/api/assets')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(assets.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<void> addAsset(BusinessAsset asset) async {
    await http.post(
      Uri.parse(_url('/api/asset')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(asset.toJson()),
    );
  }

  @override
  Future<void> deleteAsset(String assetId) async {
    await http.post(
      Uri.parse(_url('/api/delete-asset')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id': assetId}),
    );
  }

  @override
  Future<void> syncBusinessReport(String monthId) async {
    await http.post(
      Uri.parse(_url('/api/sync-business-report')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'monthId': monthId}),
    );
  }

  @override
  Future<List<CustomSvgIcon>> loadCustomIcons() async {
    final res = await http.get(Uri.parse(_url('/api/custom-icons')));
    if (res.statusCode == 200) {
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
      return list.map((e) => CustomSvgIcon.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  @override
  Future<void> saveCustomIcons(List<CustomSvgIcon> icons) async {
    await http.post(
      Uri.parse(_url('/api/custom-icons')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(icons.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<String?> fetchSvgFromAddress(String address) async {
    final trimmed = address.trim();
    if (trimmed.isEmpty) return null;

    try {
      final uri = Uri.parse(_url('/api/fetch-svg')).replace(
        queryParameters: {'url': trimmed},
      );
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        if (data['success'] == true && data['svg'] != null) {
          return data['svg'] as String;
        }
      }
    } catch (_) {}

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      try {
        final res = await http.get(Uri.parse(trimmed));
        if (res.statusCode == 200) {
          return res.body;
        }
      } catch (_) {}
    }

    return null;
  }

  @override
  Future<String> getDataDirectory() async {
    final res = await http.get(Uri.parse(_url('/api/settings')));
    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return data['dataDirectory'] as String? ?? '';
    }
    return '';
  }

  @override
  Future<Map<String, dynamic>> setDataDirectory(String path) async {
    final res = await http.post(
      Uri.parse(_url('/api/settings')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'dataDirectory': path}),
    );
    if (res.statusCode == 200) {
      return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    }
    return {
      'success': false,
      'error': 'Помилка сервера: ${res.statusCode}',
    };
  }

  @override
  Future<bool> pickDirectoryOnDevice() async {
    try {
      final res = await http.post(
        Uri.parse(_url('/api/pick-folder')),
        headers: {'Content-Type': 'application/json'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        return data['success'] == true;
      }
    } catch (_) {}
    return false;
  }

  @override
  Future<bool> createDefaultDirectory() async {
    try {
      final res = await http.post(
        Uri.parse(_url('/api/create-default-folder')),
        headers: {'Content-Type': 'application/json'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        return data['success'] == true;
      }
    } catch (_) {}
    return false;
  }
}
