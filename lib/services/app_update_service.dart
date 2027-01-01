import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'flavor_config.dart';

/// Installed application version metadata.
class AppVersionInfo {
  final String versionName;
  final int versionCode;

  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
  });

  String get displayVersion => versionName.startsWith('v') ? versionName : 'v$versionName';
}

/// Release metadata fetched from GitHub Releases.
class AppUpdateInfo {
  final String tagName;
  final String versionName;
  final int? versionCode;
  final String releaseNotes;
  final String downloadUrl;
  final String assetName;
  final int assetSize;
  final String? sha256Url;
  final String htmlUrl;

  const AppUpdateInfo({
    required this.tagName,
    required this.versionName,
    this.versionCode,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.assetName,
    required this.assetSize,
    this.sha256Url,
    required this.htmlUrl,
  });

  String get displayVersion => versionName.startsWith('v') ? versionName : 'v$versionName';
}

enum UpdateCheckStatus {
  available,
  dismissed,
  upToDate,
  skipped,
  unsupported,
  error,
}

class UpdateCheckResult {
  final UpdateCheckStatus status;
  final AppUpdateInfo? update;
  final AppVersionInfo? installedVersion;
  final String? errorMessage;

  const UpdateCheckResult._({
    required this.status,
    this.update,
    this.installedVersion,
    this.errorMessage,
  });

  const UpdateCheckResult.available(AppUpdateInfo update, AppVersionInfo installed)
      : this._(
          status: UpdateCheckStatus.available,
          update: update,
          installedVersion: installed,
        );

  const UpdateCheckResult.dismissed(AppUpdateInfo update, AppVersionInfo installed)
      : this._(
          status: UpdateCheckStatus.dismissed,
          update: update,
          installedVersion: installed,
        );

  const UpdateCheckResult.upToDate(AppVersionInfo installed)
      : this._(
          status: UpdateCheckStatus.upToDate,
          installedVersion: installed,
        );

  const UpdateCheckResult.skipped() : this._(status: UpdateCheckStatus.skipped);

  const UpdateCheckResult.unsupported() : this._(status: UpdateCheckStatus.unsupported);

  const UpdateCheckResult.error(String message)
      : this._(status: UpdateCheckStatus.error, errorMessage: message);
}

class AppUpdateException implements Exception {
  final String code;
  final String message;

  const AppUpdateException(this.code, this.message);

  @override
  String toString() => message;
}

/// Platform bridge abstraction for the Android native updater MethodChannel.
abstract class AppUpdatePlatformBridge {
  Future<AppVersionInfo> getAppVersion();
  Future<String?> getUpdatesDir();
  Future<bool> canRequestPackageInstalls();
  Future<bool> openUnknownSourcesSettings();
  Future<bool> installApk(String filePath);
}

class _MethodChannelUpdateBridge implements AppUpdatePlatformBridge {
  static const MethodChannel _channel = MethodChannel('com.lyhvar.lyhvar/updater');

  @override
  Future<AppVersionInfo> getAppVersion() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
    final versionName = res?['versionName']?.toString().trim();
    final versionCodeRaw = res?['versionCode'];
    final versionCode = versionCodeRaw is int
        ? versionCodeRaw
        : int.tryParse(versionCodeRaw?.toString() ?? '') ?? 0;
    return AppVersionInfo(
      versionName: (versionName != null && versionName.isNotEmpty)
          ? versionName
          : AppUpdateService.fallbackVersionName,
      versionCode: versionCode > 0 ? versionCode : AppUpdateService.fallbackVersionCode,
    );
  }

  @override
  Future<String?> getUpdatesDir() async {
    return _channel.invokeMethod<String>('getUpdatesDir');
  }

  @override
  Future<bool> canRequestPackageInstalls() async {
    return await _channel.invokeMethod<bool>('canRequestPackageInstalls') ?? false;
  }

  @override
  Future<bool> openUnknownSourcesSettings() async {
    return await _channel.invokeMethod<bool>('openUnknownSourcesSettings') ?? false;
  }

  @override
  Future<bool> installApk(String filePath) async {
    return await _channel.invokeMethod<bool>('installApk', {'path': filePath}) ?? false;
  }
}

/// Checks GitHub Releases for newer APK builds, verifies SHA-256 checksums,
/// and hands downloaded APKs to the Android package installer.
class AppUpdateService {
  static const String githubOwner = 'artemvodoriz';
  static const String githubRepo = 'Lyhvar';
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest';

  static const String prefKeyLastCheckedMs = 'app_update_last_checked_ms';
  static const String prefKeyDismissedTag = 'app_update_dismissed_tag';

  static const Duration checkInterval = Duration(days: 7);
  static const Duration _requestTimeout = Duration(seconds: 15);

  /// Fallback version metadata used outside Android or in widget tests.
  static const String fallbackVersionName = '1.1.0';
  static const int fallbackVersionCode = 2;

  static final AppUpdateService instance = AppUpdateService();

  final http.Client Function() _clientFactory;
  final AppUpdatePlatformBridge _bridge;
  final bool Function() _isSupportedFn;
  final DateTime Function() _nowFn;

  AppVersionInfo? _cachedVersion;

  /// Holds the most recently discovered newer release so the drawer can show a subtle indicator.
  final ValueNotifier<AppUpdateInfo?> availableUpdate = ValueNotifier<AppUpdateInfo?>(null);

  /// Holds the currently known app version label (updated asynchronously from Android).
  final ValueNotifier<AppVersionInfo> currentVersion = ValueNotifier<AppVersionInfo>(
    const AppVersionInfo(
      versionName: fallbackVersionName,
      versionCode: fallbackVersionCode,
    ),
  );

  AppUpdateService({
    http.Client Function()? clientFactory,
    AppUpdatePlatformBridge? bridge,
    bool Function()? isSupported,
    DateTime Function()? now,
  })  : _clientFactory = clientFactory ?? http.Client.new,
        _bridge = bridge ?? _MethodChannelUpdateBridge(),
        _isSupportedFn = isSupported ?? _defaultIsSupported,
        _nowFn = now ?? DateTime.now;

  static bool _defaultIsSupported() =>
      !kIsWeb && Platform.isAndroid && FlavorConfig.supportsInAppUpdates;

  bool get isSupported => _isSupportedFn();

  /// Loads and caches the installed app version from Android PackageManager.
  Future<AppVersionInfo> getInstalledVersion() async {
    if (_cachedVersion != null) return _cachedVersion!;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final version = await _bridge.getAppVersion();
        _cachedVersion = version;
        currentVersion.value = version;
        return version;
      } catch (_) {
        // Fall through to build fallback in environments without the channel.
      }
    }
    const fallback = AppVersionInfo(
      versionName: fallbackVersionName,
      versionCode: fallbackVersionCode,
    );
    _cachedVersion = fallback;
    currentVersion.value = fallback;
    return fallback;
  }

  /// Parses a tag/version string like `v1.2.3+4` into `[1, 2, 3]`.
  static List<int> parseSemver(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx >= 0) cleaned = cleaned.substring(0, plusIdx);
    final dashIdx = cleaned.indexOf('-');
    if (dashIdx >= 0) cleaned = cleaned.substring(0, dashIdx);

    final parts = cleaned.split('.');
    return [
      for (final p in parts) int.tryParse(p.trim()) ?? 0,
    ];
  }

  /// Extracts an explicit `+buildNumber` from an APK asset filename (e.g. `lyhvar-1.2.0+3.apk`).
  static int? parseVersionCodeFromAssetName(String assetName) {
    final match = RegExp(r'\+(\d+)(?:\.[^.]+)?$').firstMatch(assetName);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  /// Strips leading `v` and build/prerelease metadata for clean display.
  static String normalizeVersionName(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx >= 0) cleaned = cleaned.substring(0, plusIdx);
    return cleaned.isEmpty ? raw.trim() : cleaned;
  }

  /// Returns `true` when [candidate] is strictly newer than [installed].
  static bool isNewerRelease(AppVersionInfo installed, AppUpdateInfo candidate) {
    final a = parseSemver(installed.versionName);
    final b = parseSemver(candidate.tagName);
    final maxLen = a.length > b.length ? a.length : b.length;

    for (var i = 0; i < maxLen; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (bv > av) return true;
      if (bv < av) return false;
    }

    if (candidate.versionCode != null && candidate.versionCode! > installed.versionCode) {
      return true;
    }
    return false;
  }

  /// Parses GitHub's `/releases/latest` JSON payload into [AppUpdateInfo].
  /// Returns `null` if the release does not contain an APK asset.
  static AppUpdateInfo? parseReleaseJson(Map<String, dynamic> json) {
    final tagName = json['tag_name']?.toString().trim() ?? '';
    if (tagName.isEmpty) return null;

    final assetsRaw = json['assets'];
    if (assetsRaw is! List) return null;

    final apkAssets = <Map<String, dynamic>>[];
    final shaAssets = <Map<String, dynamic>>[];
    for (final entry in assetsRaw) {
      if (entry is! Map) continue;
      final map = Map<String, dynamic>.from(entry);
      final name = (map['name']?.toString() ?? '').toLowerCase();
      final url = map['browser_download_url']?.toString() ?? '';
      if (url.isEmpty) continue;
      if (name.endsWith('.apk')) {
        apkAssets.add(map);
      } else if (name.endsWith('.sha256')) {
        shaAssets.add(map);
      }
    }

    if (apkAssets.isEmpty) return null;

    // Prefer an explicit github-flavored or lyhvar-named APK when multiple assets exist.
    apkAssets.sort((a, b) {
      int score(Map<String, dynamic> m) {
        final name = (m['name']?.toString() ?? '').toLowerCase();
        if (name.contains('github')) return 0;
        if (name.startsWith('lyhvar-')) return 1;
        return 2;
      }

      return score(a).compareTo(score(b));
    });

    final chosen = apkAssets.first;
    final assetName = chosen['name']?.toString() ?? 'update.apk';
    final downloadUrl = chosen['browser_download_url']?.toString() ?? '';
    final sizeRaw = chosen['size'];
    final assetSize = sizeRaw is int
        ? sizeRaw
        : int.tryParse(sizeRaw?.toString() ?? '') ?? 0;

    String? sha256Url;
    final expectedShaName = '${assetName.toLowerCase()}.sha256';
    for (final sha in shaAssets) {
      final name = (sha['name']?.toString() ?? '').toLowerCase();
      if (name == expectedShaName) {
        sha256Url = sha['browser_download_url']?.toString();
        break;
      }
    }
    if (sha256Url == null && shaAssets.length == 1) {
      sha256Url = shaAssets.first['browser_download_url']?.toString();
    }

    return AppUpdateInfo(
      tagName: tagName,
      versionName: normalizeVersionName(tagName),
      versionCode: parseVersionCodeFromAssetName(assetName),
      releaseNotes: (json['body']?.toString() ?? '').trim(),
      downloadUrl: downloadUrl,
      assetName: assetName,
      assetSize: assetSize,
      sha256Url: sha256Url,
      htmlUrl: json['html_url']?.toString() ??
          'https://github.com/$githubOwner/$githubRepo/releases/tag/$tagName',
    );
  }

  /// Checks GitHub Releases for a newer version.
  ///
  /// When [force] is `false`, respects the 7-day check interval and returns
  /// [UpdateCheckStatus.dismissed] if the user previously declined this exact tag.
  Future<UpdateCheckResult> checkForUpdate({bool force = false}) async {
    if (!isSupported) return const UpdateCheckResult.unsupported();

    final prefs = await SharedPreferences.getInstance();
    final nowMs = _nowFn().millisecondsSinceEpoch;
    final lastCheckedMs = prefs.getInt(prefKeyLastCheckedMs) ?? 0;

    if (!force && lastCheckedMs > 0 && (nowMs - lastCheckedMs) < checkInterval.inMilliseconds) {
      return const UpdateCheckResult.skipped();
    }

    final installed = await getInstalledVersion();
    final client = _clientFactory();
    try {
      final response = await client
          .get(
            Uri.parse(latestReleaseApiUrl),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Lyhvar-App',
            },
          )
          .timeout(_requestTimeout);

      if (response.statusCode == 404) {
        await prefs.setInt(prefKeyLastCheckedMs, nowMs);
        availableUpdate.value = null;
        return UpdateCheckResult.upToDate(installed);
      }

      if (response.statusCode != 200) {
        return UpdateCheckResult.error('HTTP ${response.statusCode}');
      }

      await prefs.setInt(prefKeyLastCheckedMs, nowMs);

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult.error('Invalid release response');
      }

      final release = parseReleaseJson(decoded);
      if (release == null || !isNewerRelease(installed, release)) {
        availableUpdate.value = null;
        return UpdateCheckResult.upToDate(installed);
      }

      availableUpdate.value = release;
      final dismissedTag = prefs.getString(prefKeyDismissedTag);
      if (!force && dismissedTag == release.tagName) {
        return UpdateCheckResult.dismissed(release, installed);
      }

      return UpdateCheckResult.available(release, installed);
    } catch (e) {
      return UpdateCheckResult.error(e.toString());
    } finally {
      client.close();
    }
  }

  /// Remembers that the user declined [tagName] so automatic prompts pause until a newer release.
  Future<void> dismissVersion(String tagName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefKeyDismissedTag, tagName);
  }

  Future<bool> canRequestPackageInstalls() async {
    if (!isSupported) return false;
    try {
      return await _bridge.canRequestPackageInstalls();
    } catch (_) {
      return false;
    }
  }

  Future<void> openUnknownSourcesSettings() async {
    if (!isSupported) return;
    await _bridge.openUnknownSourcesSettings();
  }

  Future<bool> installApk(String filePath) async {
    if (!isSupported) return false;
    return _bridge.installApk(filePath);
  }

  /// Downloads the APK for [info] into the Android updates cache directory,
  /// validates size and SHA-256 checksum (when provided), and returns its path.
  Future<String> downloadApk(
    AppUpdateInfo info, {
    void Function(double progress, int receivedBytes, int totalBytes)? onProgress,
    VoidCallback? onVerifying,
  }) async {
    if (!isSupported) {
      throw const AppUpdateException('unsupported', 'In-app updates are not supported on this build.');
    }

    final updatesDirPath = await _bridge.getUpdatesDir();
    if (updatesDirPath == null || updatesDirPath.isEmpty) {
      throw const AppUpdateException('no_cache_dir', 'Could not resolve updates cache directory.');
    }

    final updatesDir = Directory(updatesDirPath);
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    final safeName = info.assetName
        .split(RegExp(r'[/\\]'))
        .last
        .replaceAll(RegExp(r'[^A-Za-z0-9._+-]'), '_');
    final finalFile = File('${updatesDir.path}/$safeName');
    final partFile = File('${finalFile.path}.part');

    if (await partFile.exists()) {
      await partFile.delete();
    }

    final client = _clientFactory();
    IOSink? sink;
    try {
      final request = http.Request('GET', Uri.parse(info.downloadUrl))
        ..headers['User-Agent'] = 'Lyhvar-App';
      final streamed = await client.send(request).timeout(const Duration(seconds: 30));

      if (streamed.statusCode != 200) {
        throw AppUpdateException('download_http', 'HTTP ${streamed.statusCode}');
      }

      final totalBytes = streamed.contentLength ?? info.assetSize;
      final verifySha = info.sha256Url != null && info.sha256Url!.isNotEmpty;
      final hashSink = verifySha ? Sha256().newHashSink() : null;
      var receivedBytes = 0;

      sink = partFile.openWrite();
      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        hashSink?.add(chunk);
        receivedBytes += chunk.length;
        if (onProgress != null && totalBytes > 0) {
          onProgress((receivedBytes / totalBytes).clamp(0.0, 1.0), receivedBytes, totalBytes);
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;

      if (info.assetSize > 0 && receivedBytes != info.assetSize) {
        throw AppUpdateException(
          'size_mismatch',
          'Downloaded size mismatch ($receivedBytes != ${info.assetSize})',
        );
      }

      if (verifySha && hashSink != null) {
        onVerifying?.call();
        hashSink.close();
        final shaResponse = await client
            .get(Uri.parse(info.sha256Url!), headers: const {'User-Agent': 'Lyhvar-App'})
            .timeout(_requestTimeout);
        if (shaResponse.statusCode != 200) {
          throw AppUpdateException('checksum_fetch', 'HTTP ${shaResponse.statusCode}');
        }
        final expectedHash = extractSha256Hex(shaResponse.body);
        if (expectedHash == null) {
          throw const AppUpdateException('checksum_parse', 'Invalid SHA-256 checksum file.');
        }

        final actualDigest = await hashSink.hash();
        final actualHash = _bytesToHex(actualDigest.bytes);
        if (actualHash != expectedHash) {
          throw const AppUpdateException('checksum_mismatch', 'SHA-256 checksum mismatch.');
        }
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalFile.path);
      return finalFile.path;
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await partFile.exists()) await partFile.delete();
      } catch (_) {}
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Extracts the first 64-character hex SHA-256 digest from a checksum file.
  static String? extractSha256Hex(String content) {
    final match = RegExp(r'\b([a-fA-F0-9]{64})\b').firstMatch(content);
    return match?.group(1)?.toLowerCase();
  }

  static String _bytesToHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Removes stale downloaded APK/partial files from the updates cache.
  Future<void> cleanupOldApks() async {
    if (!isSupported) return;
    try {
      final dirPath = await _bridge.getUpdatesDir();
      if (dirPath == null || dirPath.isEmpty) return;
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;
      await for (final entity in dir.list()) {
        if (entity is File) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Resets the in-memory cached version (useful in unit tests).
  @visibleForTesting
  void resetCache() {
    _cachedVersion = null;
    availableUpdate.value = null;
  }
}
