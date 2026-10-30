import 'dart:convert';
import 'dart:io';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/business_asset.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/models/transaction_item.dart';
import 'package:lyhvar/models/transfer_item.dart';
import 'package:lyhvar/services/budget_repository.dart';

void main() async {
  var budgetDir = await BudgetRepository.resolveInitialBudgetDir();
  if (!await budgetDir.exists()) {
    await budgetDir.create(recursive: true);
  }

  var repository = BudgetRepository(budgetDir: budgetDir);
  final server = await HttpServer.bind(InternetAddress.anyIPv4, 8080);

  print('=== Лихвар Сервер запущено на http://0.0.0.0:8080 ===');
  print('Доступно локально: http://localhost:8080');
  print('Робоча папка: ${budgetDir.absolute.path}');

  await for (final request in server) {
    // Enable CORS for web requests
    request.response.headers.add('Access-Control-Allow-Origin', '*');
    request.response.headers.add('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    request.response.headers.add('Access-Control-Allow-Headers', 'Origin, Content-Type, Accept');
    request.response.headers.add('Cache-Control', 'no-cache, no-store, must-revalidate');

    if (request.method == 'OPTIONS') {
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
      continue;
    }

    final path = request.uri.path;

    try {
      if (path == '/api/months') {
        final months = await repository.listAvailableMonths();
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(months));
      } else if (path == '/api/month') {
        final monthId = request.uri.queryParameters['id'] ?? '';
        final file = File('${budgetDir.path}/$monthId.md');
        if (await file.exists()) {
          final content = await file.readAsString();
          request.response.headers.contentType = ContentType.text;
          request.response.write(content);
        } else {
          request.response.statusCode = HttpStatus.notFound;
          request.response.write('Month not found');
        }
      } else if (path == '/api/save-month' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final monthId = data['monthId'] as String;
        final content = data['content'] as String;
        final file = File('${budgetDir.path}/$monthId.md');
        await file.writeAsString(content);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/update-opening-balance' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.updateAccountOpeningBalance(
          monthId: data['monthId'] as String,
          accountName: data['accountName'] as String,
          openingBalance: (data['openingBalance'] as num).toDouble(),
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/transaction' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final monthId = data['monthId'] as String;
        final tx = TransactionItem(
          date: data['date'] as String,
          category: data['category'] as String,
          subcategory: data['subcategory'] as String? ?? '',
          note: data['note'] as String? ?? '',
          account: data['account'] as String,
          amount: (data['amount'] as num).toDouble(),
          currency: data['currency'] as String? ?? 'EUR',
          businessPercent: (data['businessPercent'] as num?)?.toInt(),
          taxRole: data['taxRole'] as String?,
        );

        await repository.addTransaction(monthId: monthId, transaction: tx);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/update-transaction' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final monthId = data['monthId'] as String;
        final txIndex = data['transactionIndex'] as int;
        final oldTx = TransactionItem.fromJson(data['oldTransaction'] as Map<String, dynamic>);
        final newTx = TransactionItem.fromJson(data['newTransaction'] as Map<String, dynamic>);

        await repository.updateTransaction(
          monthId: monthId,
          transactionIndex: txIndex,
          oldTransaction: oldTx,
          newTransaction: newTx,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/delete-transaction' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final monthId = data['monthId'] as String;
        final txIndex = data['transactionIndex'] as int;
        final tx = TransactionItem.fromJson(data['transaction'] as Map<String, dynamic>);

        await repository.deleteTransaction(
          monthId: monthId,
          transactionIndex: txIndex,
          transaction: tx,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/transfer' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final monthId = data['monthId'] as String;
        final tr = TransferItem.fromJson(data['transfer'] as Map<String, dynamic>);

        await repository.addTransfer(monthId: monthId, transfer: tr);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/update-transfer' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final monthId = data['monthId'] as String;
        final trIndex = data['transferIndex'] as int;
        final oldTr = TransferItem.fromJson(data['oldTransfer'] as Map<String, dynamic>);
        final newTr = TransferItem.fromJson(data['newTransfer'] as Map<String, dynamic>);

        await repository.updateTransfer(
          monthId: monthId,
          transferIndex: trIndex,
          oldTransfer: oldTr,
          newTransfer: newTr,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/delete-transfer' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final monthId = data['monthId'] as String;
        final trIndex = data['transferIndex'] as int;
        final tr = TransferItem.fromJson(data['transfer'] as Map<String, dynamic>);

        await repository.deleteTransfer(
          monthId: monthId,
          transferIndex: trIndex,
          transfer: tr,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/categories' && request.method == 'GET') {
        final cats = await repository.loadCategories();
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(cats.map((c) => c.toJson()).toList()));
      } else if (path == '/api/categories' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final list = jsonDecode(body) as List;
        final cats = list.map((e) => CategoryModel.fromJson(e as Map<String, dynamic>)).toList();
        await repository.saveCategories(cats);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/category' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.registerCategory(
          category: data['category'] as String,
          subcategory: data['subcategory'] as String?,
          icon: data['icon'] as String?,
          color: data['color'] as String?,
          subcategoryIcon: data['subcategoryIcon'] as String?,
          subcategoryColor: data['subcategoryColor'] as String?,
          isIncome: data['isIncome'] as bool? ?? false,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/delete-category' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.deleteCategory(
          category: data['category'] as String,
          subcategory: data['subcategory'] as String?,
          deleteFromHistory: data['deleteFromHistory'] as bool? ?? false,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/reorder-categories' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final list = jsonDecode(body) as List;
        final reordered = list.map((e) => CategoryModel.fromJson(e as Map<String, dynamic>)).toList();
        await repository.reorderCategories(reordered);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/refactor-category' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final res = await repository.refactorCategory(
          oldCategory: data['oldCategory'] as String,
          newCategory: data['newCategory'] as String,
          oldSubcategory: data['oldSubcategory'] as String?,
          newSubcategory: data['newSubcategory'] as String?,
          clearSubcategories: data['clearSubcategories'] as bool? ?? false,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'oldName': res.oldName,
          'newName': res.newName,
          'totalFilesUpdated': res.totalFilesUpdated,
          'totalRecordsUpdated': res.totalRecordsUpdated,
          'updatedFileNames': res.updatedFileNames,
        }));
      } else if (path == '/api/accounts' && request.method == 'GET') {
        final accounts = await repository.loadAccounts();
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(accounts.map((a) => a.toJson()).toList()));
      } else if (path == '/api/accounts' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final list = jsonDecode(body) as List;
        final accounts = list.map((e) => AccountModel.fromJson(e as Map<String, dynamic>)).toList();
        await repository.saveAccounts(accounts);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/account' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.addAccount(AccountModel.fromJson(data));
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/delete-account' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.deleteAccount(data['name'] as String);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/credit-paid' && request.method == 'GET') {
        final name = request.uri.queryParameters['name'] ?? '';
        final paid = await repository.getCreditPaidAmount(name);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'paid': paid}));
      } else if (path == '/api/assets' && request.method == 'GET') {
        final assets = await repository.loadAssets();
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(assets.map((a) => a.toJson()).toList()));
      } else if (path == '/api/assets' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final list = jsonDecode(body) as List;
        final assets = list.map((e) => BusinessAsset.fromJson(e as Map<String, dynamic>)).toList();
        await repository.saveAssets(assets);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/asset' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.addAsset(BusinessAsset.fromJson(data));
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/delete-asset' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.deleteAsset(data['id'] as String);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/sync-business-report' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        await repository.syncBusinessReport(data['monthId'] as String);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/refactor-account' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final res = await repository.refactorAccount(
          oldAccount: data['oldAccount'] as String,
          newAccount: data['newAccount'] as String,
          updateHistory: data['updateHistory'] as bool? ?? true,
        );
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'oldName': res.oldName,
          'newName': res.newName,
          'totalFilesUpdated': res.totalFilesUpdated,
          'totalRecordsUpdated': res.totalRecordsUpdated,
          'updatedFileNames': res.updatedFileNames,
        }));
      } else if (path == '/api/settings' && request.method == 'GET') {
        final months = await repository.listAvailableMonths();
        final hasCategories = await File('${budgetDir.path}/categories.json').exists();
        final hasAccounts = await File('${budgetDir.path}/accounts.json').exists();
        final hasCustomIcons = await File('${budgetDir.path}/custom_icons.json').exists();

        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'success': true,
          'dataDirectory': budgetDir.absolute.path,
          'monthsCount': months.length,
          'hasCategories': hasCategories,
          'hasAccounts': hasAccounts,
          'hasCustomIcons': hasCustomIcons,
        }));
      } else if (path == '/api/custom-icons' && request.method == 'GET') {
        final icons = await repository.loadCustomIcons();
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(icons.map((i) => i.toJson()).toList()));
      } else if (path == '/api/custom-icons' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final list = jsonDecode(body) as List;
        final icons = list.map((e) => CustomSvgIcon.fromJson(e as Map<String, dynamic>)).toList();
        await repository.saveCustomIcons(icons);
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'success': true}));
      } else if (path == '/api/fetch-svg' && request.method == 'GET') {
        final target = request.uri.queryParameters['url'] ?? '';
        final svg = await repository.fetchSvgFromAddress(target);
        if (svg != null && svg.isNotEmpty) {
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'success': true, 'svg': svg}));
        } else {
          request.response.statusCode = HttpStatus.badRequest;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({
            'success': false,
            'error': 'Не вдалося завантажити SVG за вказаною адресою',
          }));
        }
      } else if (path == '/api/pick-folder' && request.method == 'POST') {
        final picked = await _pickHostDirectory();
        if (picked != null && picked.isNotEmpty) {
          final dir = Directory(picked);
          await BudgetRepository.initializeCleanDirectory(dir);
          final res = await repository.setDataDirectory(picked);
          if (res['success'] == true) {
            budgetDir = Directory(res['dataDirectory'] as String);
            repository = BudgetRepository(budgetDir: budgetDir);
            print('=== Папку даних змінено на: ${budgetDir.absolute.path} ===');
          }
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode(res));
        } else {
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'success': false, 'cancelled': true}));
        }
      } else if (path == '/api/create-default-folder' && request.method == 'POST') {
        final defaultDir = Directory('budget_data');
        await BudgetRepository.initializeCleanDirectory(defaultDir);
        final res = await repository.setDataDirectory(defaultDir.path);
        if (res['success'] == true) {
          budgetDir = defaultDir;
          repository = BudgetRepository(budgetDir: budgetDir);
          print('=== Створено дефолтну папку даних: ${budgetDir.absolute.path} ===');
        }
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(res));
      } else if (path == '/api/settings' && request.method == 'POST') {
        final body = await utf8.decodeStream(request);
        final data = jsonDecode(body) as Map<String, dynamic>;
        final newPath = data['dataDirectory'] as String? ?? '';
        final res = await repository.setDataDirectory(newPath);
        if (res['success'] == true) {
          budgetDir = Directory(res['dataDirectory'] as String);
          repository = BudgetRepository(budgetDir: budgetDir);
          print('=== Папку даних змінено на: ${budgetDir.absolute.path} ===');
        }
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(res));
      } else {
        // Serve static web build
        var filePath = path == '/' ? '/index.html' : path;
        var file = File('build/web$filePath');
        if (!await file.exists()) {
          file = File('build/web/index.html');
        }

        if (await file.exists()) {
          if (file.path.endsWith('.html')) {
            request.response.headers.contentType = ContentType.html;
          } else if (file.path.endsWith('.js')) {
            request.response.headers.contentType = ContentType('application', 'javascript');
          } else if (file.path.endsWith('.css')) {
            request.response.headers.contentType = ContentType('text', 'css');
          } else if (file.path.endsWith('.json')) {
            request.response.headers.contentType = ContentType.json;
          } else if (file.path.endsWith('.png')) {
            request.response.headers.contentType = ContentType('image', 'png');
          } else if (file.path.endsWith('.wasm')) {
            request.response.headers.contentType = ContentType('application', 'wasm');
          }
          await file.openRead().pipe(request.response);
          continue;
        } else {
          request.response.statusCode = HttpStatus.notFound;
          request.response.write('Not found');
        }
      }
    } catch (e) {
      request.response.statusCode = HttpStatus.internalServerError;
      request.response.write(e.toString());
    }

    await request.response.close();
  }
}

Future<String?> _pickHostDirectory() async {
  if (Platform.isMacOS) {
    try {
      final res = await Process.run('osascript', [
        '-e',
        'try',
        '-e',
        'POSIX path of (choose folder with prompt "Оберіть папку для даних бюджету")',
        '-e',
        'on error',
        '-e',
        'return "CANCELLED"',
        '-e',
        'end try',
      ]);
      final out = res.stdout.toString().trim();
      if (out.isNotEmpty && out != 'CANCELLED') {
        return out;
      }
    } catch (_) {}
  } else if (Platform.isLinux) {
    try {
      final res = await Process.run('zenity', ['--file-selection', '--directory']);
      final out = res.stdout.toString().trim();
      if (out.isNotEmpty) return out;
    } catch (_) {}
  } else if (Platform.isWindows) {
    try {
      final script =
          '[System.Reflection.Assembly]::LoadWithPartialName("System.windows.forms") | Out-Null; \$dialog = New-Object System.Windows.Forms.FolderBrowserDialog; if(\$dialog.ShowDialog() -eq "OK"){ Write-Host \$dialog.SelectedPath }';
      final res = await Process.run('powershell', ['-Command', script]);
      final out = res.stdout.toString().trim();
      if (out.isNotEmpty) return out;
    } catch (_) {}
  }
  return null;
}
