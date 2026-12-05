import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/budget_repository_interface.dart';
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

  Future<void> _markOnboardingCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('lyhvar_onboarding_completed', true);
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
                hint ?? 'Введіть пароль для розшифрування резервної копії.',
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

  Future<void> _handleCreateNew() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await widget.repository.createDefaultDirectory();
      if (!mounted) return;
      if (success) {
        await _markOnboardingCompleted();
        if (mounted) setState(() => _isLoading = false);
        widget.onCompleted();
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Не вдалося створити початкову базу даних.';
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
      dialogTitle: 'Оберіть зашифровану резервну копію (*.lyhvar)',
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
              'Підтвердження відновлення',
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
                color: const Color(0xFF10B981).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
              ),
              child: const Text(
                'База даних додатка буде чисто завантажена з цієї резервної копії.',
                style: TextStyle(color: Color(0xFF34D399), fontSize: 11.5, height: 1.3),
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
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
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
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            blurRadius: 18,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Text(
                          '𝝺',
                          style: TextStyle(
                            fontSize: 36,
                            color: Color(0xFF34D399),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'ЛИХВАР',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3.5,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Локальний безпечний облік фінансів',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF38BDF8),
                      letterSpacing: 0.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Оберіть, як ви бажаєте розпочати роботу з додатком:',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),

                  // Option 1: Create New Budget
                  _buildOptionCard(
                    icon: Icons.add_circle_outline_rounded,
                    accentColor: const Color(0xFF10B981),
                    title: 'Створити новий бюджет',
                    description: 'Чистий старт. Нова локальна база даних на цьому пристрої.',
                    onTap: _isLoading ? null : _handleCreateNew,
                  ),
                  const SizedBox(height: 14),

                  // Option 2: Restore from .lyhvar
                  _buildOptionCard(
                    icon: Icons.file_open_outlined,
                    accentColor: const Color(0xFFA855F7),
                    title: 'Відновити з файлу (.lyhvar)',
                    description: 'Завантажити зашифровану копію з паролем. Повне відновлення бази.',
                    onTap: _isLoading ? null : _handleRestoreFromFile,
                  ),
                  const SizedBox(height: 14),

                  // Option 3: Connect Cloud Sync
                  _buildOptionCard(
                    icon: Icons.cloud_sync_outlined,
                    accentColor: const Color(0xFF38BDF8),
                    title: 'Підключити синхронізацію',
                    description: 'Синхронізація через локальну папку із наскрізним шифруванням.',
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
                    child: const Row(
                      children: [
                        Icon(Icons.lock_rounded, color: Colors.white38, size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Усі дані шифруються виключно на ваших пристроях (AES-256-GCM). Нульовий доступ сторонніх осіб.',
                            style: TextStyle(color: Colors.white38, fontSize: 10.5, height: 1.3),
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
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accentColor.withValues(alpha: 0.35), width: 1.2),
            boxShadow: [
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
