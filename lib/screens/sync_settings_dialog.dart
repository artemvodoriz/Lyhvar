import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/cloud_sync_provider.dart';
import '../services/encryption_service.dart';
import '../services/flavor_config.dart';
import '../services/google_drive_sync_provider.dart';
import '../services/local_folder_sync_provider.dart';
import '../services/localization_service.dart';
import '../services/mobile_budget_init.dart';
import '../services/saf_folder_sync_provider.dart';
import '../services/sqlite_budget_repository.dart';
import '../services/sync_coordinator.dart';
import '../services/sync_merge_engine.dart';

/// Modal dialog for configuring End-to-End Encrypted (E2EE) cloud synchronization.
class SyncSettingsDialog extends StatefulWidget {
  final SqliteBudgetRepository repository;
  final VoidCallback? onSyncCompleted;
  final bool autoCloseOnSuccess;

  const SyncSettingsDialog({
    super.key,
    required this.repository,
    this.onSyncCompleted,
    this.autoCloseOnSuccess = false,
  });

  static Future<bool?> show(
    BuildContext context, {
    required SqliteBudgetRepository repository,
    VoidCallback? onSyncCompleted,
    bool autoCloseOnSuccess = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => SyncSettingsDialog(
        repository: repository,
        onSyncCompleted: onSyncCompleted,
        autoCloseOnSuccess: autoCloseOnSuccess,
      ),
    );
  }

  @override
  State<SyncSettingsDialog> createState() => _SyncSettingsDialogState();
}

class _SyncSettingsDialogState extends State<SyncSettingsDialog> {
  late final SyncMergeEngine _mergeEngine;
  late final EncryptionService _encryptionService;
  late SyncCoordinator _coordinator;

  String _selectedProvider = 'none'; // 'none', 'google_drive', 'local_folder', 'icloud'
  String? _localFolderPath;
  String? _googleEmail;
  bool _isGoogleSignedIn = false;

  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isInitializing = true;
  bool _syncCompletedSuccessfully = false;

  void _onPasswordChanged() {
    if ((_syncCompletedSuccessfully || _coordinator.state.errorMessage != null) && mounted) {
      setState(() => _syncCompletedSuccessfully = false);
      _coordinator.resetState();
    }
  }

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_onPasswordChanged);
    _mergeEngine = SyncMergeEngine(db: widget.repository.db);
    _encryptionService = EncryptionService();
    _coordinator = SyncCoordinator(
      mergeEngine: _mergeEngine,
      encryptionService: _encryptionService,
    );
    _coordinator.addListener(_onCoordinatorUpdate);
    _loadSettings();
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _coordinator.removeListener(_onCoordinatorUpdate);
    _passwordController.dispose();
    super.dispose();
  }

  void _onCoordinatorUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final savedProvider = prefs.getString('sync_provider') ?? 'none';
    // Google Drive and iCloud sync are temporarily hidden from the UI.
    _selectedProvider = (savedProvider == 'local_folder') ? 'local_folder' : 'none';
    _localFolderPath = prefs.getString('sync_local_dir');
    if (_localFolderPath == null && widget.repository.customDataDir != null) {
      final defaultSqliteSync = Directory('${widget.repository.customDataDir!.path}/sync sqlite db');
      if (defaultSqliteSync.existsSync()) {
        _localFolderPath = defaultSqliteSync.path;
      }
    }
    _passwordController.text = prefs.getString('sync_password') ?? '';

    await _initProvider();

    if (mounted) {
      setState(() {
        _isInitializing = false;
      });
    }
  }

  Future<void> _initProvider() async {
    if (_selectedProvider == 'none') {
      _coordinator.updateProvider(null);
      _isGoogleSignedIn = false;
      return;
    }
    if (_selectedProvider == 'google_drive' && !FlavorConfig.isFdroid) {
      final googleProvider = GoogleDriveSyncProvider();
      _isGoogleSignedIn = await googleProvider.isSignedIn();
      _googleEmail = await googleProvider.getAccountEmail();
      _coordinator.updateProvider(googleProvider);
    } else if (_selectedProvider == 'icloud') {
      final home = Platform.environment['HOME'] ?? '';
      final icloudDir = Directory('$home/Library/Mobile Documents/com~apple~CloudDocs/LyhvarSync');
      if (!await icloudDir.exists()) {
        try {
          await icloudDir.create(recursive: true);
        } catch (_) {}
      }
      _coordinator.updateProvider(LocalFolderSyncProvider(
        syncDir: icloudDir,
        displayName: 'iCloud Drive',
      ));
      _isGoogleSignedIn = true;
    } else if (_selectedProvider == 'local_folder') {
      if (_localFolderPath != null && _localFolderPath!.isNotEmpty) {
        if (SafSyncService.isContentUri(_localFolderPath)) {
          _coordinator.updateProvider(SafFolderSyncProvider(
            treeUri: _localFolderPath!,
            displayName: 'sync_custom_folder'.tr(),
          ));
        } else {
          final dir = Directory(_localFolderPath!);
          _coordinator.updateProvider(LocalFolderSyncProvider(
            syncDir: dir,
            displayName: 'sync_custom_folder'.tr(),
            onEnsurePermission: MobileBudgetInit.ensureStoragePermission,
          ));
        }
        _isGoogleSignedIn = true;
      } else {
        _coordinator.updateProvider(null);
        _isGoogleSignedIn = false;
      }
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sync_provider', _selectedProvider);
    final pwd = _passwordController.text.trim();
    if (pwd.isNotEmpty) {
      await prefs.setString('sync_password', pwd);
    }
    if (_localFolderPath != null) {
      await prefs.setString('sync_local_dir', _localFolderPath!);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (FlavorConfig.isFdroid) return;
    final google = GoogleDriveSyncProvider();
    final ok = await google.signIn();
    if (ok) {
      _isGoogleSignedIn = true;
      _googleEmail = await google.getAccountEmail();
      _coordinator.updateProvider(google);
      await _saveSettings();
      if (mounted) setState(() {});
    }
  }

  Future<void> _handleGoogleSignOut() async {
    if (FlavorConfig.isFdroid) return;
    final google = GoogleDriveSyncProvider();
    await google.signOut();
    _isGoogleSignedIn = false;
    _googleEmail = null;
    _coordinator.updateProvider(google);
    if (mounted) setState(() {});
  }

  Future<bool> _ensureAndroidStoragePermission(String path) async {
    if (!Platform.isAndroid) return true;
    if (SafSyncService.isContentUri(path)) {
      final hasSafPerm = await SafSyncService.hasPersistedPermission(path);
      if (hasSafPerm) return true;
      if (mounted) {
        _coordinator.setError('sync_folder_perm_lost'.tr());
      }
      return false;
    }
    return MobileBudgetInit.ensureStoragePermission(path);
  }

  Future<void> _handlePickLocalFolder() async {
    final selected = Platform.isAndroid
        ? await SafSyncService.pickTreeUri()
        : await FilePicker.getDirectoryPath(
            dialogTitle: 'sync_pick_folder'.tr(),
          );
    if (selected != null) {
      final changedFolder = selected != _localFolderPath;
      setState(() {
        _localFolderPath = selected;
        _syncCompletedSuccessfully = false;
      });
      if (changedFolder) {
        await _mergeEngine.setLastSyncTimestamp(0);
      }
      _coordinator.resetState();
      final ICloudSyncProvider provider = SafSyncService.isContentUri(selected)
          ? SafFolderSyncProvider(treeUri: selected)
          : LocalFolderSyncProvider(
              syncDir: Directory(selected),
              onEnsurePermission: MobileBudgetInit.ensureStoragePermission,
            );
      _coordinator.updateProvider(provider);
      await _saveSettings();
    }
  }

  Future<void> _handlePerformSync() async {
    if (_selectedProvider == 'none') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('sync_pick_provider_err'.tr()),
          backgroundColor: Colors.amber,
        ),
      );
      return;
    }

    final password = _passwordController.text.trim();
    if (password.isEmpty) {
      _coordinator.setError('sync_enter_pwd_err'.tr());
      return;
    }

    if (_selectedProvider == 'local_folder') {
      if (_localFolderPath == null || _localFolderPath!.isEmpty) {
        _coordinator.setError('sync_pick_folder'.tr());
        return;
      }
      final ok = await _ensureAndroidStoragePermission(_localFolderPath!);
      if (!ok) return;
    }

    // Check if remote storage has data when performing first sync
    final lastSyncTime = await _mergeEngine.getLastSyncTimestamp();
    if (lastSyncTime == 0) {
      final hasRemote = await _coordinator.hasRemoteData();
      if (!hasRemote) {
        if (!mounted) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text('sync_empty_storage_title'.tr(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            content: Text(
              'sync_empty_storage_desc'.tr(),
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('sync_change_folder_btn'.tr(), style: const TextStyle(color: Colors.white60)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7)),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('sync_create_new_btn'.tr(), style: const TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
        if (confirmed != true) return;

        // Ensure starter database exists if current database is empty
        final accounts = await widget.repository.loadAccounts();
        if (accounts.isEmpty) {
          await widget.repository.createDefaultDirectory();
        }
      }
    }

    await _saveSettings();
    final result = await _coordinator.performSync(password: password);

    if (result.status == SyncStateStatus.success) {
      await widget.repository.syncMainCurrencyFromDatabase();
      if (mounted) {
        setState(() {
          _syncCompletedSuccessfully = true;
        });
      }
      widget.onSyncCompleted?.call();
      if (widget.autoCloseOnSuccess && mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  Widget _buildStatusBox(SyncState state, bool isSyncing) {
    final Widget iconWidget;
    final Widget textWidget;
    final Color bgColor;
    final Color borderColor;

    if (isSyncing) {
      bgColor = const Color(0xFF0284C7).withValues(alpha: 0.12);
      borderColor = const Color(0xFF0284C7).withValues(alpha: 0.35);
      iconWidget = const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(
          color: Color(0xFF38BDF8),
          strokeWidth: 2,
        ),
      );
      textWidget = Text(
        'sync_in_progress'.tr(),
        style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11, height: 1.3),
      );
    } else if (state.errorMessage != null) {
      bgColor = Colors.redAccent.withValues(alpha: 0.12);
      borderColor = Colors.redAccent.withValues(alpha: 0.35);
      iconWidget = const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18);
      textWidget = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            state.errorMessage!,
            style: const TextStyle(color: Colors.redAccent, fontSize: 11, height: 1.3),
          ),
          if (Platform.isAndroid &&
              (state.errorMessage!.contains('налаштуваннях Android') ||
                  state.errorMessage!.contains('Android settings'))) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFF38BDF8)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              icon: const Icon(Icons.settings_outlined, size: 13, color: Color(0xFF38BDF8)),
              label: Text(
                'sync_open_perm_settings'.tr(),
                style: const TextStyle(fontSize: 10, color: Color(0xFF38BDF8)),
              ),
              onPressed: () => openAppSettings(),
            ),
          ],
        ],
      );
    } else if (_syncCompletedSuccessfully) {
      bgColor = const Color(0xFF10B981).withValues(alpha: 0.12);
      borderColor = const Color(0xFF10B981).withValues(alpha: 0.35);
      iconWidget = const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF34D399), size: 18);
      textWidget = Text(
        'sync_success_msg'.tr(params: {
          'applied': '${state.changesApplied}',
          'uploaded': '${state.changesUploaded}',
        }),
        style: const TextStyle(color: Color(0xFF34D399), fontSize: 11, height: 1.3),
      );
    } else {
      bgColor = const Color(0xFF0F172A);
      borderColor = Colors.white12;
      iconWidget = const Icon(Icons.shield_outlined, color: Color(0xFF38BDF8), size: 18);
      textWidget = Text(
        'sync_e2ee_note'.tr(),
        style: const TextStyle(color: Colors.white54, fontSize: 11, height: 1.3),
      );
    }

    final hasAndroidButton = Platform.isAndroid &&
        state.errorMessage != null &&
        (state.errorMessage!.contains('налаштуваннях Android') ||
            state.errorMessage!.contains('Android settings'));

    return Container(
      height: hasAndroidButton ? null : 78,
      constraints: hasAndroidButton ? const BoxConstraints(minHeight: 78) : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: Center(child: iconWidget),
          ),
          const SizedBox(width: 12),
          Expanded(child: textWidget),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _coordinator.state;
    final isSyncing = state.status == SyncStateStatus.syncing;

    return AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      title: Center(
        child: Text(
          'sync_title'.tr(),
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
        width: 420,
        child: _isInitializing
            ? const SizedBox(
                height: 160,
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF38BDF8)),
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Dropdown for sync provider
                    DropdownButtonFormField<String>(
                      initialValue: _selectedProvider,
                      dropdownColor: const Color(0xFF1E293B),
                      isExpanded: true,
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
                      decoration: InputDecoration(
                        labelText: 'sync_title'.tr(),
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
                        disabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'none',
                          child: Text('sync_disabled'.tr(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                        ),
                        DropdownMenuItem(
                          value: 'local_folder',
                          child: Text('sync_custom_folder'.tr(), style: const TextStyle(color: Colors.white, fontSize: 13)),
                        ),
                      ],
                      onChanged: isSyncing
                          ? null
                          : (val) async {
                              if (val != null) {
                                final changedProvider = val != _selectedProvider;
                                setState(() {
                                  _selectedProvider = val;
                                  _syncCompletedSuccessfully = false;
                                });
                                if (changedProvider) {
                                  await _mergeEngine.setLastSyncTimestamp(0);
                                }
                                _coordinator.resetState();
                                await _initProvider();
                                await _saveSettings();
                              }
                            },
                    ),

                    // 2. Provider details
                    if (_selectedProvider == 'none') ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.cloud_off_rounded, color: Colors.white38, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'sync_disabled_hint'.tr(),
                                style: const TextStyle(color: Colors.white54, fontSize: 11, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (_selectedProvider == 'local_folder') ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.folder_outlined, color: Color(0xFF38BDF8), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'sync_folder_label'.tr(),
                                    style: const TextStyle(color: Colors.white54, fontSize: 10),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _localFolderPath != null && _localFolderPath!.isNotEmpty
                                        ? SafSyncService.formatDisplayPath(_localFolderPath!)
                                        : 'sync_default_folder'.tr(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Color(0xFF475569)),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.folder_open_rounded, size: 14),
                              label: Text(
                                _localFolderPath != null && _localFolderPath!.isNotEmpty ? 'sync_change_btn'.tr() : 'sync_choose_btn'.tr(),
                                style: const TextStyle(fontSize: 11),
                              ),
                              onPressed: isSyncing ? null : _handlePickLocalFolder,
                            ),
                          ],
                        ),
                      ),
                    ] else if (_selectedProvider == 'google_drive' && !FlavorConfig.isFdroid) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isGoogleSignedIn)
                              Row(
                                children: [
                                  const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 16),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _googleEmail ?? 'sync_gdrive_connected'.tr(),
                                      style: const TextStyle(color: Color(0xFF34D399), fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: isSyncing ? null : _handleGoogleSignOut,
                                    child: Text('sync_sign_out'.tr(), style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                                  ),
                                ],
                              )
                            else
                              Center(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2563EB),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  icon: const Icon(Icons.login_rounded, size: 16),
                                  label: Text('sync_sign_in_google'.tr(), style: const TextStyle(fontSize: 12)),
                                  onPressed: isSyncing ? null : _handleGoogleSignIn,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ] else if (_selectedProvider == 'icloud') ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.apple_rounded, color: Colors.white70, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'sync_icloud_note'.tr(),
                                style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 3. Password Input
                    const SizedBox(height: 14),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      enabled: !isSyncing,
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      onChanged: (_) => _saveSettings(),
                      decoration: InputDecoration(
                        labelText: 'sync_master_pwd_label'.tr(),
                        labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                        hintText: 'sync_master_pwd_hint'.tr(),
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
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
                        disabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.white12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: Colors.white54,
                            size: 18,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                    ),

                    // 4. Status & Security Info Box
                    const SizedBox(height: 12),
                    _buildStatusBox(state, isSyncing),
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
            fixedSize: const Size(120, 42),
          ),
          onPressed: isSyncing ? null : () => Navigator.pop(context, true),
          child: Text('close'.tr(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(width: 12),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0284C7),
            disabledBackgroundColor: const Color(0xFF334155).withValues(alpha: 0.5),
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white38,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            fixedSize: const Size(165, 42),
          ),
          onPressed: (!isSyncing && !_syncCompletedSuccessfully) ? _handlePerformSync : null,
          child: isSyncing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  'sync_now_btn'.tr(),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  softWrap: false,
                ),
        ),
      ],
    );
  }
}
