import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/budget_repository_interface.dart';
import '../services/database_safety_service.dart';
import '../services/localization_service.dart';
import '../widgets/app_dialog.dart';
import '../widgets/home_preference_dialogs.dart';
import 'sync_dialog_launcher.dart';

/// Streamlined dialog for managing encrypted backups (.lyhvar), local auto-backups,
/// cloud synchronization, safe disconnect, and database reset.
class SettingsDialog extends StatefulWidget {
  final IBudgetRepository repository;
  final VoidCallback? onDisconnected;

  const SettingsDialog({
    super.key,
    required this.repository,
    this.onDisconnected,
  });

  static Future<bool?> show(
    BuildContext context, {
    required IBudgetRepository repository,
    VoidCallback? onDisconnected,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => SettingsDialog(
        repository: repository,
        onDisconnected: onDisconnected,
      ),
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
  List<Map<String, dynamic>> _localBackups = [];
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
      List<Map<String, dynamic>> backups = [];
      try {
        backups = await widget.repository.listLocalBackups();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _isDatabaseActive = active || accounts.isNotEmpty || months.isNotEmpty;
          _accountsCount = accounts.length;
          _monthsCount = months.length;
          _localBackups = backups;
        });
      }
    } catch (_) {}
  }

  String _formatBackupDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.${dt.year} $h:$min';
  }

  Future<void> _handleRestoreLocalBackupsDialog() async {
    if (_localBackups.isEmpty) return;

    final selectedPath = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        title: Text(
          'local_backups_title'.tr(),
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300, maxWidth: 400),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'local_backups_desc'.tr(),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 12),
                for (final b in _localBackups) ...[
                  InkWell(
                    onTap: () => Navigator.pop(ctx, b['path'] as String?),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.history_rounded, color: Color(0xFF38BDF8), size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _formatBackupDate(b['modifiedAt'] as String?),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'db_stats_summary'.tr(params: {
                                    'accounts': '${b['accountsCount'] ?? 0}',
                                    'months': '${b['monthsCount'] ?? 0}',
                                  }),
                                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.restore_rounded, color: Color(0xFF10B981), size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          AppDialog.cancelButton(onPressed: () => Navigator.pop(ctx, null)),
        ],
      ),
    );

    if (selectedPath == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        title: Text(
          'confirm_restore_local_title'.tr(),
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'confirm_restore_local_desc'.tr(),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          AppDialog.cancelButton(onPressed: () => Navigator.pop(ctx, false)),
          AppDialog.primaryButton(
            text: 'restore_action'.tr(),
            backgroundColor: AppDialog.businessColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final res = await widget.repository.restoreFromLocalBackup(selectedPath);
      if (!mounted) return;
      if (res['success'] == true) {
        _didChangeData = true;
        await _checkDatabaseStatus();
        setState(() {
          _isLoading = false;
          _successMessage = 'local_backup_restored'.tr();
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = res['error']?.toString() ?? 'restore_error'.tr();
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

  Future<void> _handleDisconnectDatabase() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        title: Text(
          'disconnect_db_title'.tr(),
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'disconnect_db_desc'.tr(),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          AppDialog.cancelButton(onPressed: () => Navigator.pop(ctx, false)),
          AppDialog.primaryButton(
            text: 'disconnect_db_action'.tr(),
            backgroundColor: AppDialog.businessColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final success = await widget.repository.disconnectDatabase();
      if (!mounted) return;
      if (success) {
        Navigator.pop(context, true);
        widget.onDisconnected?.call();
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'disconnect_db_error'.tr();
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
                hint ?? 'enter_password_encrypt'.tr(),
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                obscureText: obscure,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'encryption_password_label'.tr(),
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
              child: Text('cancel'.tr(), style: const TextStyle(color: Colors.white60)),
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
      title: 'create_backup_title'.tr(),
      confirmBtnText: 'export_action'.tr(),
      hint: 'create_backup_desc'.tr(),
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
          _successMessage = 'backup_created_success'.tr(params: {'file': '$fileName'});
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = res['error']?.toString() ?? 'backup_export_error'.tr();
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
      dialogTitle: 'pick_backup_short_title'.tr(),
      type: FileType.custom,
      allowedExtensions: ['lyhvar'],
    );

    if (result.isEmpty) return;
    final file = result.first;
    final bytes = await file.readAsBytes();

    if (bytes.isEmpty) {
      setState(() => _errorMessage = 'read_backup_error'.tr());
      return;
    }

    if (!mounted) return;
    final password = await _promptPasswordDialog(
      title: 'decrypt_backup_title'.tr(),
      confirmBtnText: 'verify_backup_action'.tr(),
      hint: 'decrypt_backup_desc'.tr(),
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
        _errorMessage = inspectRes['error']?.toString() ?? 'invalid_password_or_corrupt'.tr();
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
        : 'no_periods'.tr();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.shield_outlined, color: Color(0xFF10B981), size: 22),
            const SizedBox(width: 8),
            Text(
              'restore_from_backup_title'.tr(),
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'backup_decrypted_summary'.tr(),
              style: const TextStyle(color: Colors.white70, fontSize: 13),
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
                  _buildSummaryRow('accounts_count_label'.tr(), '$accountsCount'),
                  _buildSummaryRow('months_count_label'.tr(), '$monthsCount ($periodStr)'),
                  _buildSummaryRow(
                    'operations_count_label'.tr(),
                    'operations_count_value'.tr(params: {
                      'total': '${txCount + trCount}',
                      'tx': '$txCount',
                      'tr': '$trCount',
                    }),
                  ),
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
              child: Text(
                'settings_restore_warning'.tr(),
                style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 11.5, height: 1.3),
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.tr(), style: const TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('restore_db_action'.tr(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = restoreRes['error']?.toString() ?? 'restore_error'.tr();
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
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        title: Text(
          'create_new_db_title'.tr(),
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'create_new_db_desc_stats'.tr(params: {
            'accounts': '$_accountsCount',
            'months': '$_monthsCount',
          }),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          AppDialog.cancelButton(onPressed: () => Navigator.pop(ctx, false)),
          AppDialog.primaryButton(
            text: 'create_new_action'.tr(),
            backgroundColor: AppDialog.dangerColor,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final chosenCurrency = await showRequiredMainCurrencyDialog(
      context,
      confirmText: 'create_new_action'.tr(),
    );
    if (chosenCurrency == null || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final success = await widget.repository.createDefaultDirectory(
        mainCurrency: chosenCurrency,
      );
      if (!mounted) return;
      if (success) {
        _didChangeData = true;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, true);
          await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
        } catch (_) {}
        await _checkDatabaseStatus();
        final backupPath = widget.repository.lastSafetyBackupPath;
        setState(() {
          _isLoading = false;
          _isDatabaseActive = true;
          _successMessage = backupPath != null && backupPath.isNotEmpty
              ? 'new_db_created_with_backup'.tr(params: {'path': backupPath})
              : 'new_db_created_short'.tr();
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'new_db_create_error'.tr();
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
    final synced = await showCloudSyncDialog(
      context,
      repository: widget.repository,
      autoCloseOnSuccess: true,
      onSyncCompleted: () {
        _didChangeData = true;
        _checkDatabaseStatus();
      },
    );
    if ((synced == true || _didChangeData) && mounted) {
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
          title: Center(
            child: Text(
              'db_section_title'.tr(),
              style: const TextStyle(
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
                                _isDatabaseActive ? 'db_active'.tr() : 'db_missing'.tr(),
                                style: TextStyle(
                                  color: _isDatabaseActive ? const Color(0xFF34D399) : const Color(0xFFFBBF24),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_isDatabaseActive) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'db_stats_summary'.tr(params: {
                                    'accounts': '$_accountsCount',
                                    'months': '$_monthsCount',
                                  }),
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
                    title: 'backup_section_header'.tr(),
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
                          actionText: 'create_backup_btn'.tr(),
                          targetText: 'backup_file_sub'.tr(),
                          onTap: _isLoading ? null : _handleExportEncryptedBackup,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildActionBtn(
                          icon: Icons.restore_page_outlined,
                          accentColor: const Color(0xFFA855F7),
                          actionText: 'restore_backup_btn'.tr(),
                          targetText: 'backup_file_sub'.tr(),
                          onTap: _isLoading ? null : _handleRestoreEncryptedBackup,
                        ),
                      ),
                    ],
                  ),
                  if (_localBackups.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: _isLoading ? null : _handleRestoreLocalBackupsDialog,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.history_rounded, color: Color(0xFF10B981), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'local_backups_btn'.tr(params: {'count': '${_localBackups.length}'}),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    _formatBackupDate(_localBackups.first['modifiedAt'] as String?),
                                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),

                  // 3. Cloud Sync Section
                  _buildSectionHeader(
                    title: 'cloud_sync_header'.tr(),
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
                      child: Row(
                        children: [
                          const Icon(Icons.sync_rounded, color: Color(0xFF38BDF8), size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'sync_settings_btn'.tr(),
                                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'sync_local_folder_sub'.tr(),
                                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 20),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 4. Reset & Disconnect Actions
                  _buildSectionHeader(
                    title: 'reset_section_header'.tr(),
                    icon: Icons.refresh_rounded,
                    color: const Color(0xFFF43F5E),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF38BDF8),
                      side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(
                      'disconnect_db_btn'.tr(),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                    onPressed: _isLoading ? null : _handleDisconnectDatabase,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFF43F5E),
                      side: BorderSide(color: const Color(0xFFF43F5E).withValues(alpha: 0.4)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: Text('reset_create_new_db'.tr(), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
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
              child: Text('close'.tr(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
