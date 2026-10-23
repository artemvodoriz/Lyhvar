import 'package:flutter/material.dart';
import '../services/budget_repository_interface.dart';
import '../services/mobile_budget_init.dart';

/// Dialog allowing the user to view and change the local data directory
/// containing monthly .md files, categories.json, and accounts.json.
class SettingsDialog extends StatefulWidget {
  final IBudgetRepository repository;

  const SettingsDialog({super.key, required this.repository});

  static Future<bool?> show(BuildContext context, {required IBudgetRepository repository}) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => SettingsDialog(repository: repository),
    );
  }

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  final _pathController = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  String _currentPath = '';
  int _monthsCount = 0;
  bool _hasCategories = false;
  bool _hasAccounts = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentSettings();
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentSettings() async {
    setState(() => _isLoading = true);
    try {
      final current = await widget.repository.getDataDirectory();
      final months = await widget.repository.listAvailableMonths();
      final cats = await widget.repository.loadCategories();
      final accs = await widget.repository.loadAccounts();

      if (mounted) {
        setState(() {
          _currentPath = current;
          _pathController.text = current;
          _monthsCount = months.length;
          _hasCategories = cats.isNotEmpty;
          _hasAccounts = accs.isNotEmpty;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Помилка завантаження налаштувань: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _resetToDefault() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await MobileBudgetInit.resetToDefaultDirectory();
      final defaultDir = await MobileBudgetInit.getDefaultDirectory();
      final res = await widget.repository.setDataDirectory(defaultDir.path);
      if (res['success'] == true) {
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _errorMessage = res['error']?.toString() ?? 'Не вдалося скинути папку';
          _isSaving = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Помилка: $e';
        _isSaving = false;
      });
    }
  }

  Future<void> _saveDirectory() async {
    final newPath = _pathController.text.trim();
    if (newPath.isEmpty) {
      setState(() => _errorMessage = 'Вкажіть шлях до папки');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      // Check and request Android storage permissions if external path
      final hasPermission = await MobileBudgetInit.ensureStoragePermission(newPath);
      if (!hasPermission) {
        setState(() {
          _errorMessage = 'Потрібен дозвіл на доступ до всіх файлів для цієї папки у налаштуваннях Android.';
          _isSaving = false;
        });
        return;
      }

      final res = await widget.repository.setDataDirectory(newPath);
      if (res['success'] == true) {
        await MobileBudgetInit.persistCustomDirectory(newPath);
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _errorMessage = res['error']?.toString() ?? 'Не вдалося перемкнути папку даних';
          _isSaving = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Помилка: $e';
        _isSaving = false;
      });
    }
  }

  Future<void> _pickWithSystemDialog() async {
    final picked = await MobileBudgetInit.pickDirectoryWithNativePicker();
    if (picked != null && picked.isNotEmpty) {
      setState(() {
        _pathController.text = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF334155), width: 1),
      ),
      title: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_special_outlined, color: Color(0xFF6366F1), size: 24),
          SizedBox(width: 10),
          Text('Папка з даними бюджету', style: TextStyle(fontSize: 18, color: Colors.white)),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: _isLoading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Вкажіть локальну папку, де зберігатимуться всі файли для роботи: помісячні звіти (.md), categories.json та accounts.json.',
                      style: TextStyle(fontSize: 13, color: Colors.white70, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF818CF8),
                        side: const BorderSide(color: Color(0xFF6366F1), width: 1.5),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      onPressed: _isSaving ? null : _pickWithSystemDialog,
                      icon: const Icon(Icons.folder_open, size: 20, color: Color(0xFF818CF8)),
                      label: const Text(
                        'Обрати через додаток Файли Android',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _pathController,
                      style: const TextStyle(fontSize: 13, color: Colors.white, fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        labelText: 'Шлях до робочої папки',
                        hintText: '/storage/emulated/0/...',
                        border: const OutlineInputBorder(),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.folder_open, color: Color(0xFF6366F1)),
                              tooltip: 'Обрати папку в системі',
                              onPressed: _isSaving ? null : _pickWithSystemDialog,
                            ),
                            IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              tooltip: 'Очистити',
                              onPressed: () => _pathController.clear(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            _pathController.text = 'budget_data';
                          },
                          icon: const Icon(Icons.restore, size: 16, color: Color(0xFF818CF8)),
                          label: const Text(
                            'За замовчуванням (budget_data)',
                            style: TextStyle(fontSize: 12, color: Color(0xFF818CF8)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF334155)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Поточний стан даних:',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.description_outlined, size: 16, color: Colors.white70),
                              const SizedBox(width: 6),
                              Text(
                                'Знайдено місяців (.md): $_monthsCount',
                                style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                _hasCategories ? Icons.check_circle_outline : Icons.help_outline,
                                size: 16,
                                color: _hasCategories ? const Color(0xFF10B981) : Colors.amber,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _hasCategories
                                    ? 'categories.json знайдено'
                                    : 'categories.json буде створено автоматично',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: _hasCategories ? const Color(0xFF10B981) : Colors.amberAccent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                _hasAccounts ? Icons.check_circle_outline : Icons.help_outline,
                                size: 16,
                                color: _hasAccounts ? const Color(0xFF10B981) : Colors.amber,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _hasAccounts
                                    ? 'accounts.json знайдено'
                                    : 'accounts.json буде створено автоматично',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: _hasAccounts ? const Color(0xFF10B981) : Colors.amberAccent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(fontSize: 12, color: Colors.redAccent),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : _resetToDefault,
          child: const Text('Скинути за замовчуванням', style: TextStyle(color: Colors.amberAccent)),
        ),
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: const Text('Скасувати'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6366F1),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          onPressed: _isSaving ? null : _saveDirectory,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Зберегти та застосувати', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
