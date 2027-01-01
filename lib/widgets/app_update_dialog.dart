import 'package:flutter/material.dart';
import '../services/app_update_service.dart';
import '../services/localization_service.dart';
import 'app_dialog.dart';

enum _UpdateDialogStep {
  available,
  permissionNeeded,
  downloading,
  verifying,
  installerOpened,
  error,
}

/// Modal dialog that presents a newer GitHub release, guides the user through
/// Android unknown-sources permission if needed, downloads the APK with progress,
/// verifies its checksum, and launches the system package installer.
class AppUpdateDialog extends StatefulWidget {
  final AppUpdateInfo update;
  final AppVersionInfo installedVersion;
  final AppUpdateService? service;

  const AppUpdateDialog({
    super.key,
    required this.update,
    required this.installedVersion,
    this.service,
  });

  static Future<void> show(
    BuildContext context, {
    required AppUpdateInfo update,
    required AppVersionInfo installedVersion,
    AppUpdateService? service,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AppUpdateDialog(
        update: update,
        installedVersion: installedVersion,
        service: service,
      ),
    );
  }

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> with WidgetsBindingObserver {
  late final AppUpdateService _service;

  _UpdateDialogStep _step = _UpdateDialogStep.available;
  double _progress = 0.0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedApkPath;
  String? _errorMessage;
  bool _awaitingInstallPermission = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? AppUpdateService.instance;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingInstallPermission) {
      _awaitingInstallPermission = false;
      _checkPermissionAndStart();
    }
  }

  Future<void> _handleUpdatePressed() async {
    await _checkPermissionAndStart();
  }

  Future<void> _checkPermissionAndStart() async {
    final canInstall = await _service.canRequestPackageInstalls();
    if (!mounted) return;
    if (!canInstall) {
      setState(() {
        _step = _UpdateDialogStep.permissionNeeded;
      });
      return;
    }
    await _downloadAndInstall();
  }

  Future<void> _openPermissionSettings() async {
    _awaitingInstallPermission = true;
    await _service.openUnknownSourcesSettings();
  }

  Future<void> _downloadAndInstall() async {
    setState(() {
      _step = _UpdateDialogStep.downloading;
      _progress = 0.0;
      _receivedBytes = 0;
      _totalBytes = widget.update.assetSize;
      _errorMessage = null;
    });

    try {
      final path = await _service.downloadApk(
        widget.update,
        onProgress: (progress, received, total) {
          if (!mounted) return;
          setState(() {
            _progress = progress;
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
        onVerifying: () {
          if (!mounted) return;
          setState(() => _step = _UpdateDialogStep.verifying);
        },
      );
      if (!mounted) return;
      _downloadedApkPath = path;

      final launched = await _service.installApk(path);
      if (!mounted) return;
      if (launched) {
        setState(() => _step = _UpdateDialogStep.installerOpened);
      } else {
        setState(() {
          _step = _UpdateDialogStep.error;
          _errorMessage = 'update_install_failed'.tr();
        });
      }
    } on AppUpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _step = _UpdateDialogStep.error;
        _errorMessage = e.code == 'checksum_mismatch'
            ? 'update_checksum_failed'.tr()
            : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _step = _UpdateDialogStep.error;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _relaunchInstaller() async {
    final path = _downloadedApkPath;
    if (path == null) {
      await _downloadAndInstall();
      return;
    }
    try {
      final ok = await _service.installApk(path);
      if (!ok && mounted) {
        setState(() {
          _step = _UpdateDialogStep.error;
          _errorMessage = 'update_install_failed'.tr();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _step = _UpdateDialogStep.error;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleDismiss() async {
    await _service.dismissVersion(widget.update.tagName);
    if (mounted) Navigator.of(context).pop();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  Widget _buildVersionBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppDialog.inputBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.installedVersion.displayVersion,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.arrow_forward_rounded, color: AppDialog.saveColor, size: 16),
          ),
          Text(
            widget.update.displayVersion,
            style: const TextStyle(
              color: AppDialog.saveColor,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (_step) {
      case _UpdateDialogStep.available:
        final notes = widget.update.releaseNotes;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildVersionBadge(),
            if (widget.update.assetSize > 0) ...[
              const SizedBox(height: 8),
              Text(
                _formatBytes(widget.update.assetSize),
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'update_changelog_label'.tr(),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180, minWidth: 260),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppDialog.inputBackgroundColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      notes,
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );

      case _UpdateDialogStep.permissionNeeded:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.security_rounded, color: AppDialog.warningColor, size: 36),
            const SizedBox(height: 10),
            Text(
              'update_permission_desc'.tr(),
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ],
        );

      case _UpdateDialogStep.downloading:
        final percent = (_progress * 100).round().clamp(0, 100);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildVersionBadge(),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _totalBytes > 0 ? _progress : null,
                backgroundColor: AppDialog.inputBackgroundColor,
                valueColor: const AlwaysStoppedAnimation<Color>(AppDialog.saveColor),
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _totalBytes > 0
                  ? '${'update_downloading'.tr()} $percent% (${_formatBytes(_receivedBytes)} / ${_formatBytes(_totalBytes)})'
                  : 'update_downloading'.tr(),
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              textAlign: TextAlign.center,
            ),
          ],
        );

      case _UpdateDialogStep.verifying:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(AppDialog.saveColor),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'update_verifying'.tr(),
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        );

      case _UpdateDialogStep.installerOpened:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.system_update_rounded, color: AppDialog.saveColor, size: 36),
            const SizedBox(height: 10),
            Text(
              'update_installer_opened'.tr(),
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ],
        );

      case _UpdateDialogStep.error:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: AppDialog.dangerColor, size: 36),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? 'update_check_failed'.tr(),
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ],
        );
    }
  }

  List<Widget> _buildActions() {
    switch (_step) {
      case _UpdateDialogStep.available:
        return [
          AppDialog.cancelButton(
            text: 'update_later'.tr(),
            onPressed: _handleDismiss,
          ),
          AppDialog.primaryButton(
            text: 'update_now'.tr(),
            backgroundColor: AppDialog.saveColor,
            onPressed: _handleUpdatePressed,
          ),
        ];

      case _UpdateDialogStep.permissionNeeded:
        return [
          AppDialog.cancelButton(
            text: 'cancel'.tr(),
            onPressed: () => Navigator.of(context).pop(),
          ),
          AppDialog.primaryButton(
            text: 'update_open_settings'.tr(),
            backgroundColor: AppDialog.warningColor,
            onPressed: _openPermissionSettings,
          ),
        ];

      case _UpdateDialogStep.downloading:
      case _UpdateDialogStep.verifying:
        return const [];

      case _UpdateDialogStep.installerOpened:
        return [
          AppDialog.cancelButton(
            text: 'close'.tr(),
            onPressed: () => Navigator.of(context).pop(),
          ),
          AppDialog.primaryButton(
            text: 'update_retry'.tr(),
            backgroundColor: AppDialog.saveColor,
            onPressed: _relaunchInstaller,
          ),
        ];

      case _UpdateDialogStep.error:
        return [
          AppDialog.cancelButton(
            text: 'close'.tr(),
            onPressed: () => Navigator.of(context).pop(),
          ),
          AppDialog.primaryButton(
            text: 'update_retry'.tr(),
            backgroundColor: AppDialog.saveColor,
            onPressed: _handleUpdatePressed,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = _buildActions();
    final isBusy =
        _step == _UpdateDialogStep.downloading || _step == _UpdateDialogStep.verifying;

    return PopScope(
      canPop: !isBusy,
      child: AlertDialog(
        backgroundColor: AppDialog.backgroundColor,
        shape: AppDialog.shape,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        actionsAlignment: MainAxisAlignment.center,
        title: Text(
          'update_available_title'.tr(),
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: _buildContent(),
        ),
        actions: actions.isEmpty ? null : actions,
      ),
    );
  }
}
