import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/budget_repository_interface.dart';
import '../services/database_safety_service.dart';
import '../services/localization_service.dart';
import '../widgets/home_preference_dialogs.dart';
import '../widgets/lyhvar_logo.dart';
import '../widgets/metal_background.dart';
import 'sync_dialog_launcher.dart';

/// Onboarding welcome screen shown on fresh app launch or clean unconfigured state.
class WelcomeScreen extends StatefulWidget {
  final IBudgetRepository repository;
  final VoidCallback onCompleted;

  const WelcomeScreen({
    super.key,
    required this.repository,
    required this.onCompleted,
  });

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _previousDbInfo;

  @override
  void initState() {
    super.initState();
    _loadPreviousDbInfo();
  }

  Future<void> _loadPreviousDbInfo() async {
    try {
      final info = await widget.repository.getPreviousDatabaseInfo();
      if (mounted && info != null) {
        setState(() => _previousDbInfo = info);
      }
    } catch (_) {}
  }

  String _formatPrevDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d.$m.${dt.year}';
  }

  Future<void> _handleReconnectPrevious() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final ok = await widget.repository.reconnectPreviousDatabase();
      if (!mounted) return;
      if (ok) {
        await _markOnboardingCompleted();
        if (mounted) setState(() => _isLoading = false);
        widget.onCompleted();
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'reconnect_db_error'.tr();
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

  Future<void> _markOnboardingCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(DatabaseSafetyService.prefKeyOnboardingCompleted, true);
      await prefs.setBool(DatabaseSafetyService.prefKeyDisconnected, false);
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
                hint ?? 'enter_password_decrypt'.tr(),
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

  Future<void> _handleCreateNew() async {
    final chosenCurrency = await showRequiredMainCurrencyDialog(
      context,
      confirmText: 'create_new_action'.tr(),
    );
    if (chosenCurrency == null || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await widget.repository.createDefaultDirectory(
        mainCurrency: chosenCurrency,
      );
      if (!mounted) return;
      if (success) {
        await _markOnboardingCompleted();
        if (mounted) setState(() => _isLoading = false);
        widget.onCompleted();
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'init_db_error'.tr();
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

  Future<void> _handleRestoreFromFile() async {
    setState(() => _errorMessage = null);

    final result = await FilePicker.pickFiles(
      dialogTitle: 'pick_backup_title'.tr(),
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
              'confirm_restore_title'.tr(),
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
                color: const Color(0xFF10B981).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
              ),
              child: Text(
                'welcome_restore_notice'.tr(),
                style: const TextStyle(color: Color(0xFF34D399), fontSize: 11.5, height: 1.3),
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
    });

    try {
      final restoreRes = await widget.repository.restoreEncryptedBackup(
        bytes: bytes,
        password: password,
      );
      if (!mounted) return;
      if (restoreRes['success'] == true) {
        await _markOnboardingCompleted();
        widget.onCompleted();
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

  Future<void> _handleConnectSync() async {
    await showCloudSyncDialog(
      context,
      repository: widget.repository,
      autoCloseOnSuccess: true,
    );

    final active = await widget.repository.isDatabaseActive();
    if (active && mounted) {
      await _markOnboardingCompleted();
      widget.onCompleted();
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
    return MetalBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Brand Logo & Name
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: const Color(0xFF090D16),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.55), width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF10B981).withValues(alpha: 0.24),
                            blurRadius: 18,
                            spreadRadius: 1.5,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: LyhvarLogo(size: 40),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'welcome_title'.tr(),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3.5,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'welcome_tagline'.tr(),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF38BDF8),
                      letterSpacing: 0.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'welcome_choose_start'.tr(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),

                  if (_previousDbInfo != null) ...[
                    _buildOptionCard(
                      icon: Icons.history_rounded,
                      accentColor: const Color(0xFFF59E0B),
                      title: 'welcome_reconnect_prev'.tr(),
                      description: 'welcome_reconnect_prev_desc'.tr(params: {
                        'accounts': '${_previousDbInfo!['accountsCount'] ?? 0}',
                        'months': '${_previousDbInfo!['monthsCount'] ?? 0}',
                        'date': _formatPrevDate(_previousDbInfo!['modifiedAt'] as String?),
                      }),
                      onTap: _isLoading ? null : _handleReconnectPrevious,
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Option 1: Create New Budget
                  _buildOptionCard(
                    icon: Icons.add_circle_outline_rounded,
                    accentColor: const Color(0xFF10B981),
                    title: 'welcome_new_budget'.tr(),
                    description: 'welcome_new_budget_desc'.tr(),
                    onTap: _isLoading ? null : _handleCreateNew,
                  ),
                  const SizedBox(height: 14),

                  // Option 2: Restore from .lyhvar
                  _buildOptionCard(
                    icon: Icons.file_open_outlined,
                    accentColor: const Color(0xFFA855F7),
                    title: 'welcome_restore_file'.tr(),
                    description: 'welcome_restore_file_desc'.tr(),
                    onTap: _isLoading ? null : _handleRestoreFromFile,
                  ),
                  const SizedBox(height: 14),

                  // Option 3: Connect Cloud Sync
                  _buildOptionCard(
                    icon: Icons.cloud_sync_outlined,
                    accentColor: const Color(0xFF38BDF8),
                    title: 'welcome_connect_sync'.tr(),
                    description: 'welcome_connect_sync_desc'.tr(),
                    onTap: _isLoading ? null : _handleConnectSync,
                  ),

                  // Loading / Error
                  if (_isLoading) ...[
                    const SizedBox(height: 24),
                    const Center(child: CircularProgressIndicator(color: Color(0xFF38BDF8))),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(fontSize: 12.5, color: Colors.redAccent),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],

                  const SizedBox(height: 36),

                  // Footer security badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_rounded, color: Colors.white38, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'welcome_security_note'.tr(),
                            style: const TextStyle(color: Colors.white38, fontSize: 10.5, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildOptionCard({
    required IconData icon,
    required Color accentColor,
    required String title,
    required String description,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xCC1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accentColor.withValues(alpha: 0.45), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.12),
                blurRadius: 14,
                spreadRadius: 0.4,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                ),
                child: Icon(icon, color: accentColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white60,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: accentColor.withValues(alpha: 0.7), size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
