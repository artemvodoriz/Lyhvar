import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lyhvar/services/app_update_service.dart';
import 'package:lyhvar/widgets/app_update_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBridge implements AppUpdatePlatformBridge {
  final AppVersionInfo version = const AppVersionInfo(versionName: '1.1.0', versionCode: 2);
  final String? updatesDir;
  bool canInstall;
  int openSettingsCalls = 0;
  String? lastInstalledPath;

  _FakeBridge({
    this.updatesDir,
    this.canInstall = true,
  });

  @override
  Future<AppVersionInfo> getAppVersion() async => version;

  @override
  Future<String?> getUpdatesDir() async => updatesDir;

  @override
  Future<bool> canRequestPackageInstalls() async => canInstall;

  @override
  Future<bool> openUnknownSourcesSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Future<bool> installApk(String filePath) async {
    lastInstalledPath = filePath;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppUpdateService version parsing & comparison', () {
    test('parses semver and build code from asset filename', () {
      expect(AppUpdateService.parseSemver('v1.2.3'), [1, 2, 3]);
      expect(AppUpdateService.parseSemver('1.4.0+5'), [1, 4, 0]);
      expect(AppUpdateService.parseSemver('v2.0.1-beta+9'), [2, 0, 1]);
      expect(AppUpdateService.parseVersionCodeFromAssetName('lyhvar-github-1.2.0+3.apk'), 3);
      expect(AppUpdateService.parseVersionCodeFromAssetName('app-github-release.apk'), isNull);
    });

    test('detects newer semver and same-semver higher versionCode', () {
      const installed = AppVersionInfo(versionName: '1.1.0', versionCode: 2);

      final newerPatch = AppUpdateInfo(
        tagName: 'v1.1.1',
        versionName: '1.1.1',
        releaseNotes: 'Fixes',
        downloadUrl: 'https://example.com/a.apk',
        assetName: 'lyhvar-github-1.1.1+3.apk',
        assetSize: 100,
        htmlUrl: 'https://example.com',
      );
      expect(AppUpdateService.isNewerRelease(installed, newerPatch), isTrue);

      const sameVersionHigherBuild = AppUpdateInfo(
        tagName: 'v1.1.0',
        versionName: '1.1.0',
        versionCode: 3,
        releaseNotes: 'Rebuild',
        downloadUrl: 'https://example.com/a.apk',
        assetName: 'lyhvar-github-1.1.0+3.apk',
        assetSize: 100,
        htmlUrl: 'https://example.com',
      );
      expect(AppUpdateService.isNewerRelease(installed, sameVersionHigherBuild), isTrue);

      const sameVersionSameBuild = AppUpdateInfo(
        tagName: 'v1.1.0',
        versionName: '1.1.0',
        versionCode: 2,
        releaseNotes: 'Same',
        downloadUrl: 'https://example.com/a.apk',
        assetName: 'lyhvar-github-1.1.0+2.apk',
        assetSize: 100,
        htmlUrl: 'https://example.com',
      );
      expect(AppUpdateService.isNewerRelease(installed, sameVersionSameBuild), isFalse);

      const older = AppUpdateInfo(
        tagName: 'v1.0.9',
        versionName: '1.0.9',
        versionCode: 10,
        releaseNotes: 'Old',
        downloadUrl: 'https://example.com/a.apk',
        assetName: 'lyhvar-github-1.0.9+10.apk',
        assetSize: 100,
        htmlUrl: 'https://example.com',
      );
      expect(AppUpdateService.isNewerRelease(installed, older), isFalse);
    });

    test('parseReleaseJson picks github APK and matching sha256 asset', () {
      final json = {
        'tag_name': 'v1.2.0',
        'body': '- Added updates',
        'html_url': 'https://github.com/artemvodoriz/Lyhvar/releases/tag/v1.2.0',
        'assets': [
          {
            'name': 'other.apk',
            'size': 50,
            'browser_download_url': 'https://example.com/other.apk',
          },
          {
            'name': 'lyhvar-github-1.2.0+3.apk',
            'size': 1234,
            'browser_download_url': 'https://example.com/lyhvar-github-1.2.0+3.apk',
          },
          {
            'name': 'lyhvar-github-1.2.0+3.apk.sha256',
            'size': 90,
            'browser_download_url': 'https://example.com/lyhvar-github-1.2.0+3.apk.sha256',
          },
        ],
      };

      final info = AppUpdateService.parseReleaseJson(json);
      expect(info, isNotNull);
      expect(info!.tagName, 'v1.2.0');
      expect(info.versionName, '1.2.0');
      expect(info.versionCode, 3);
      expect(info.assetName, 'lyhvar-github-1.2.0+3.apk');
      expect(info.sha256Url, 'https://example.com/lyhvar-github-1.2.0+3.apk.sha256');
    });
  });

  group('AppUpdateService weekly cadence & dismiss behavior', () {
    Map<String, dynamic> releasePayload(String tag, {String apkName = 'lyhvar-github-1.2.0+3.apk'}) => {
          'tag_name': tag,
          'body': 'Release notes for $tag',
          'html_url': 'https://github.com/artemvodoriz/Lyhvar/releases/tag/$tag',
          'assets': [
            {
              'name': apkName,
              'size': 10,
              'browser_download_url': 'https://example.com/$apkName',
            },
          ],
        };

    test('checks once per week and respects force=true', () async {
      var calls = 0;
      var now = DateTime.utc(2027, 1, 1, 10);

      final service = AppUpdateService(
        isSupported: () => true,
        now: () => now,
        bridge: _FakeBridge(),
        clientFactory: () => MockClient((req) async {
          calls++;
          return http.Response(jsonEncode(releasePayload('v1.2.0')), 200);
        }),
      );

      final first = await service.checkForUpdate();
      expect(first.status, UpdateCheckStatus.available);
      expect(calls, 1);

      // Two days later: skipped
      now = now.add(const Duration(days: 2));
      final second = await service.checkForUpdate();
      expect(second.status, UpdateCheckStatus.skipped);
      expect(calls, 1);

      // Manual force check bypasses 7-day interval
      final forced = await service.checkForUpdate(force: true);
      expect(forced.status, UpdateCheckStatus.available);
      expect(calls, 2);

      // Eight days later: checks again automatically
      now = now.add(const Duration(days: 8));
      final third = await service.checkForUpdate();
      expect(third.status, UpdateCheckStatus.available);
      expect(calls, 3);
    });

    test('dismissed version is suppressed automatically until next version', () async {
      var remoteTag = 'v1.2.0';
      var now = DateTime.utc(2027, 1, 1, 10);

      final service = AppUpdateService(
        isSupported: () => true,
        now: () => now,
        bridge: _FakeBridge(),
        clientFactory: () => MockClient((req) async {
          return http.Response(jsonEncode(releasePayload(remoteTag)), 200);
        }),
      );

      await service.dismissVersion('v1.2.0');

      final autoSame = await service.checkForUpdate();
      expect(autoSame.status, UpdateCheckStatus.dismissed);

      // Manual check still surfaces the dismissed update
      final manualSame = await service.checkForUpdate(force: true);
      expect(manualSame.status, UpdateCheckStatus.available);

      // Next version prompts automatically again after interval
      remoteTag = 'v1.3.0';
      now = now.add(const Duration(days: 8));
      final autoNext = await service.checkForUpdate();
      expect(autoNext.status, UpdateCheckStatus.available);
      expect(autoNext.update?.tagName, 'v1.3.0');
    });
  });

  group('AppUpdateService download & SHA-256 verification', () {
    test('downloads APK and validates matching SHA-256 checksum', () async {
      final tmpDir = await Directory.systemTemp.createTemp('lyhvar_update_test_');
      addTearDown(() async {
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      });

      final apkBytes = utf8.encode('fake-apk-payload-bytes');
      final digest = await Sha256().hash(apkBytes);
      final shaHex = digest.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

      final service = AppUpdateService(
        isSupported: () => true,
        bridge: _FakeBridge(updatesDir: tmpDir.path),
        clientFactory: () => MockClient((req) async {
          if (req.url.path.endsWith('.sha256')) {
            return http.Response('$shaHex  lyhvar-github-1.2.0+3.apk\n', 200);
          }
          return http.Response.bytes(apkBytes, 200);
        }),
      );

      final info = AppUpdateInfo(
        tagName: 'v1.2.0',
        versionName: '1.2.0',
        versionCode: 3,
        releaseNotes: 'Test',
        downloadUrl: 'https://example.com/lyhvar-github-1.2.0+3.apk',
        assetName: 'lyhvar-github-1.2.0+3.apk',
        assetSize: apkBytes.length,
        sha256Url: 'https://example.com/lyhvar-github-1.2.0+3.apk.sha256',
        htmlUrl: 'https://example.com',
      );

      final savedPath = await service.downloadApk(info);
      expect(File(savedPath).existsSync(), isTrue);
      expect(await File(savedPath).readAsBytes(), apkBytes);
    });

    test('deletes temp file and throws on SHA-256 mismatch', () async {
      final tmpDir = await Directory.systemTemp.createTemp('lyhvar_update_bad_sha_');
      addTearDown(() async {
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      });

      final apkBytes = utf8.encode('tampered-apk-payload');
      final wrongSha = '0' * 64;

      final service = AppUpdateService(
        isSupported: () => true,
        bridge: _FakeBridge(updatesDir: tmpDir.path),
        clientFactory: () => MockClient((req) async {
          if (req.url.path.endsWith('.sha256')) {
            return http.Response('$wrongSha  lyhvar-github-1.2.0+3.apk\n', 200);
          }
          return http.Response.bytes(apkBytes, 200);
        }),
      );

      final info = AppUpdateInfo(
        tagName: 'v1.2.0',
        versionName: '1.2.0',
        versionCode: 3,
        releaseNotes: 'Test',
        downloadUrl: 'https://example.com/lyhvar-github-1.2.0+3.apk',
        assetName: 'lyhvar-github-1.2.0+3.apk',
        assetSize: apkBytes.length,
        sha256Url: 'https://example.com/lyhvar-github-1.2.0+3.apk.sha256',
        htmlUrl: 'https://example.com',
      );

      await expectLater(
        service.downloadApk(info),
        throwsA(isA<AppUpdateException>().having((e) => e.code, 'code', 'checksum_mismatch')),
      );
      expect(tmpDir.listSync(), isEmpty);
    });
  });

  group('AppUpdateDialog widget', () {
    testWidgets('shows version info and persists dismiss when tapping Later', (tester) async {
      final service = AppUpdateService(isSupported: () => true, bridge: _FakeBridge());
      const update = AppUpdateInfo(
        tagName: 'v1.2.0',
        versionName: '1.2.0',
        versionCode: 3,
        releaseNotes: 'New updater feature',
        downloadUrl: 'https://example.com/lyhvar-github-1.2.0+3.apk',
        assetName: 'lyhvar-github-1.2.0+3.apk',
        assetSize: 1024 * 1024 * 12,
        htmlUrl: 'https://example.com',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AppUpdateDialog.show(
                  context,
                  update: update,
                  installedVersion: const AppVersionInfo(versionName: '1.1.0', versionCode: 2),
                  service: service,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('v1.1.0'), findsOneWidget);
      expect(find.text('v1.2.0'), findsOneWidget);
      expect(find.text('New updater feature'), findsOneWidget);

      await tester.tap(find.text('Не зараз'));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppUpdateService.prefKeyDismissedTag), 'v1.2.0');
    });

    testWidgets('prompts for unknown-sources settings when install permission is missing', (tester) async {
      final bridge = _FakeBridge(canInstall: false);
      final service = AppUpdateService(isSupported: () => true, bridge: bridge);
      const update = AppUpdateInfo(
        tagName: 'v1.2.0',
        versionName: '1.2.0',
        versionCode: 3,
        releaseNotes: 'Needs permission',
        downloadUrl: 'https://example.com/lyhvar-github-1.2.0+3.apk',
        assetName: 'lyhvar-github-1.2.0+3.apk',
        assetSize: 1024 * 1024,
        htmlUrl: 'https://example.com',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AppUpdateDialog.show(
                  context,
                  update: update,
                  installedVersion: const AppVersionInfo(versionName: '1.1.0', versionCode: 2),
                  service: service,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Оновити'));
      await tester.pumpAndSettle();

      expect(find.text('Налаштування'), findsOneWidget);
      await tester.tap(find.text('Налаштування'));
      await tester.pumpAndSettle();

      expect(bridge.openSettingsCalls, 1);
    });
  });
}
