import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/budget_repository_interface.dart';
import '../services/localization_service.dart';
import 'sync_dialog_launcher.dart';

/// Streamlined dialog for managing encrypted backups (.lyhvar), cloud synchronization, and database reset.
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
  bool _isLoading = false;
  bool _isDatabaseActive = false;
  int _accountsCount = 0;
  int _monthsCount = 0;
  bool _didChangeData = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _checkDatabaseStatus();
  }

  Future<void> _checkDatabaseStatus() async {
    try {
      final active = await widget.repository.isDatabaseActive();
      final accounts = await widget.repository.loadAccounts();
      final months = await widget.repository.listAvailableMonths();
      if (mounted) {
        setState(() {
          _isDatabaseActive = active || accounts.isNotEmpty || months.isNotEmpty;
          _accountsCount = accounts.length;
          _monthsCount = months.length;
        });
      }
    } catch (_) {}
  }

  Future<String?> _promptPasswordDialog({
    required String title,
    required String confirmBtnText,
    String? hint,
  }) async {
    final controller = TextEditingController();
    bool obscure = true;

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                hint ?? 'Введіть пароль для наскрізного шифрування файлу.',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                obscureText: obscure,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Пароль шифрування',
                  labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                  filled: true,
                  fillColor: const Color(0xFF0F172A),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure ? Icons.visibility_off : Icons.visibility,
                      color: Colors.white54,
                      size: 18,
                    ),
                    onPressed: () => setModalState(() => obscure = !obscure),
                  ),
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Скасувати', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final pwd = controller.text.trim();
                if (pwd.isNotEmpty) {
                  Navigator.pop(ctx, pwd);
                }
              },
              child: Text(confirmBtnText, style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleExportEncryptedBackup() async {
    final password = await _promptPasswordDialog(
      title: 'Створити резервну копію',
      confirmBtnText: 'Експортувати',
      hint: 'Файл .lyhvar буде зашифровано наскрізним алгоритмом AES-256-GCM. Запамʼятайте цей пароль для відновлення.',
    );

    if (password == null || password.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final res = await widget.repository.exportEncryptedBackup(password: password);
      if (!mounted) return;
      if (res['success'] == true) {
        final fileName = res['fileName'] ?? 'lyhvar_backup.lyhvar';
        setState(() {
          _isLoading = false;
          _successMessage = 'Зашифровану резервну копію успішно створено:\n$fileName';
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = res['error']?.toString() ?? 'Помилка експорту копії';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleRestoreEncryptedBackup() async {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
    });

    final result = await FilePicker.pickFiles(
      dialogTitle: 'Оберіть зашифровану копію (*.lyhvar)',
      type: FileType.custom,
      allowedExtensions: ['lyhvar'],
    );

    if (result.isEmpty) return;
    final file = result.first;
    final bytes = await file.readAsBytes();

    if (bytes == null || bytes.isEmpty) {
      setState(() => _errorMessage = 'Не вдалося прочитати обраний файл копії');
      return;
    }

    if (!mounted) return;
    final password = await _promptPasswordDialog(
      title: 'Розшифрування копії',
      confirmBtnText: 'Перевірити копію',
      hint: 'Введіть пароль, яким було зашифровано цей файл резервної копії.',
    );

    if (password == null || password.isEmpty) return;

    setState(() => _isLoading = true);
    final inspectRes = await widget.repository.inspectEncryptedBackup(
      bytes: bytes,
      password: password,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (inspectRes['success'] != true) {
      setState(() {
        _errorMessage = inspectRes['error']?.toString() ?? 'Невірний пароль або пошкоджений файл резервної копії';
      });
      return;
    }

    final summary = inspectRes['summary'] as Map<String, dynamic>? ?? {};
    final accountsCount = summary['accountsCount'] ?? 0;
    final monthsCount = summary['monthsCount'] ?? 0;
    final txCount = summary['transactionsCount'] ?? 0;
    final trCount = summary['transfersCount'] ?? 0;
    final earliest = summary['earliestMonth'] as String?;
    final latest = summary['latestMonth'] as String?;
    final periodStr = earliest != null && latest != null
        ? (earliest == latest ? earliest : '$earliest – $latest')
        : 'немає періодів';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: Color(0xFF10B981), size: 22),
            SizedBox(width: 8),
            Text(
              'Відновлення з копії',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Файл успішно розшифровано. Зміст резервної копії:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                children: [
                  _buildSummaryRow('Рахунків:', '$accountsCount'),
                  _buildSummaryRow('Місяців обліку:', '$monthsCount ($periodStr)'),
                  _buildSummaryRow('Операцій:', '${txCount + trCount} (транзакцій: $txCount, переказів: $trCount)'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
              ),
              child: const Text(
                'Увага: Усі поточні дані в додатку буде замінено записами з резервної копії. Попередній стан бази буде збережено в резервний архів безпеки.',
                style: TextStyle(color: Color(0xFFFCA5A5), fontSize: 11.5, height: 1.3),
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Скасувати', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Відновити базу', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final restoreRes = await widget.repository.restoreEncryptedBackup(
        bytes: bytes,
        password: password,
      );
      if (!mounted) return;
      if (restoreRes['success'] == true) {
        _didChangeData = true;
        await _checkDatabaseStatus();
        setState(() {
          _isLoading = false;
          _successMessage = 'Базу даних успішно відновлено з резервної копії:\n${file.name}';
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = restoreRes['error']?.toString() ?? 'Помилка відновлення копії';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleResetDatabase() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Створити нову базу?', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: const Text(
          'Поточна база даних буде збережена в архівну резервну копію. Додаток створить чисту базу даних для нового обліку.\n\nПродовжити?',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Скасувати', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Створити нову', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final success = await widget.repository.createDefaultDirectory();
      if (!mounted) return;
      if (success) {
        _didChangeData = true;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('lyhvar_onboarding_completed', true);
        } catch (_) {}
        await _checkDatabaseStatus();
        final backupPath = widget.repository.lastSafetyBackupPath;
        setState(() {
          _isLoading = false;
          _isDatabaseActive = true;
          _successMessage = backupPath != null && backupPath.isNotEmpty
              ? 'Створено нову чисту базу даних!\n\nАрхівну копію попередньої бази збережено:\n$backupPath'
              : 'Створено нову чисту базу даних!';
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Не вдалося створити нову базу';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleOpenCloudSync() async {
    final wasEmptyDb = !_isDatabaseActive;
    final synced = await showCloudSyncDialog(
      context,
      repository: widget.repository,
      autoCloseOnSuccess: wasEmptyDb,
      onSyncCompleted: () {
        _didChangeData = true;
        _checkDatabaseStatus();
      },
    );
    if (wasEmptyDb && synced == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService.instance,
      builder: (context, _) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          title: const Center(
            child: Text(
              'База даних',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Status Indicator Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: _isDatabaseActive
                          ? const Color(0xFF10B981).withValues(alpha: 0.12)
                          : const Color(0xFFF59E0B).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _isDatabaseActive
                            ? const Color(0xFF10B981).withValues(alpha: 0.35)
                            : const Color(0xFFF59E0B).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isDatabaseActive ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                          color: _isDatabaseActive ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isDatabaseActive ? 'База даних активна' : 'База даних відсутня',
                                style: TextStyle(
                                  color: _isDatabaseActive ? const Color(0xFF34D399) : const Color(0xFFFBBF24),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_isDatabaseActive) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Рахунків: $_accountsCount | Періодів: $_monthsCount',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 2. Encrypted Backup Section
                  _buildSectionHeader(
                    title: 'РЕЗЕРВНА КОПІЯ (AES-256-GCM)',
                    icon: Icons.shield_rounded,
                    color: const Color(0xFF38BDF8),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildActionBtn(
                          icon: Icons.lock_outline_rounded,
                          accentColor: const Color(0xFF10B981),
                          actionText: 'Створити копію',
                          targetText: 'файл .lyhvar',
                          onTap: _isLoading ? null : _handleExportEncryptedBackup,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildActionBtn(
                          icon: Icons.restore_page_outlined,
                          accentColor: const Color(0xFFA855F7),
                          actionText: 'Відновити з копії',
                          targetText: 'файл .lyhvar',
                          onTap: _isLoading ? null : _handleRestoreEncryptedBackup,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 3. Cloud Sync Section
                  _buildSectionHeader(
                    title: 'ХМАРНА СИНХРОНІЗАЦІЯ',
                    icon: Icons.cloud_sync_rounded,
                    color: const Color(0xFF38BDF8),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: _isLoading ? null : _handleOpenCloudSync,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.sync_rounded, color: Color(0xFF38BDF8), size: 22),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Налаштування синхронізації',
                                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Синхронізація через локальну папку (E2EE)',
                                  style: TextStyle(color: Colors.white54, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 20),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 4. Reset Action
                  _buildSectionHeader(
                    title: 'СКИДАННЯ',
                    icon: Icons.refresh_rounded,
                    color: const Color(0xFFF43F5E),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFF43F5E),
                      side: BorderSide(color: const Color(0xFFF43F5E).withValues(alpha: 0.4)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: const Text('Очистити та створити нову базу', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                    onPressed: _isLoading ? null : _handleResetDatabase,
                  ),

                  // 5. Messages & Spinner
                  if (_isLoading) ...[
                    const SizedBox(height: 16),
                    const Center(child: CircularProgressIndicator(color: Color(0xFF38BDF8))),
                  ],
                  if (_successMessage != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        _successMessage!,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF34D399), height: 1.3),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(fontSize: 12, color: Colors.redAccent),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(120, 42),
              ),
              onPressed: _isLoading ? null : () => Navigator.pop(context, _didChangeData),
              child: const Text('Закрити', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.1,
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: Colors.white12)),
      ],
    );
  }

  Widget _buildActionBtn({
    required IconData icon,
    required Color accentColor,
    required String actionText,
    required String targetText,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 82,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accentColor.withValues(alpha: 0.35), width: 1.2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: accentColor, size: 22),
            const SizedBox(height: 6),
            Text(
              actionText,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1.15,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              targetText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.75),
                height: 1.15,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
