import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/services/local_folder_sync_provider.dart';
import 'package:lyhvar/services/saf_folder_sync_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.lyhvar.lyhvar/saf');
  const sampleTreeUri =
      'content://com.android.externalstorage.documents/tree/primary%3ASyncthing%2FLyhvar';

  group('SafSyncService & SafFolderSyncProvider Tests', () {
    late Map<String, String> mockFiles;
    late bool hasPermission;

    setUp(() {
      mockFiles = {};
      hasPermission = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
        switch (call.method) {
          case 'pickTreeUri':
            return sampleTreeUri;
          case 'hasPersistedPermission':
            return hasPermission && args['treeUri'] == sampleTreeUri;
          case 'listSyncFiles':
            return mockFiles.entries
                .map((e) => {
                      'id': '$sampleTreeUri/document/${e.key}',
                      'name': e.key,
                      'modifiedMs': 1700000000000,
                      'sizeBytes': e.value.length,
                    })
                .toList();
          case 'uploadSyncFile':
            mockFiles[args['fileName'] as String] = args['content'] as String;
            return null;
          case 'downloadSyncFile':
            final key = (args['fileIdOrName'] as String).split('/').last;
            if (!mockFiles.containsKey(key)) {
              throw PlatformException(
                code: 'FILE_NOT_FOUND',
                message: 'Sync file not found: $key',
              );
            }
            return mockFiles[key];
          case 'deleteSyncFile':
            final key = (args['fileIdOrName'] as String).split('/').last;
            mockFiles.remove(key);
            return null;
          default:
            return null;
        }
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('formatDisplayPath extracts readable folder path from SAF tree URI', () {
      expect(
        SafSyncService.formatDisplayPath(sampleTreeUri),
        'Syncthing/Lyhvar',
      );
      expect(
        SafSyncService.formatDisplayPath('/Users/test/Sync'),
        '/Users/test/Sync',
      );
      expect(SafSyncService.isContentUri(sampleTreeUri), isTrue);
      expect(SafSyncService.isContentUri('/Users/test/Sync'), isFalse);
    });

    test('SafFolderSyncProvider supports upload, list, download, and delete', () async {
      final provider = SafFolderSyncProvider(treeUri: sampleTreeUri);

      expect(await provider.isSignedIn(), isTrue);
      expect(await provider.getAccountEmail(), 'Syncthing/Lyhvar');

      await provider.uploadSyncFile(
        fileName: 'snapshot.enc',
        content: '{"encrypted":true}',
      );

      final files = await provider.listSyncFiles();
      expect(files.length, 1);
      expect(files.first.name, 'snapshot.enc');

      final content = await provider.downloadSyncFile('snapshot.enc');
      expect(content, '{"encrypted":true}');

      await provider.deleteSyncFile('snapshot.enc');
      expect(await provider.listSyncFiles(), isEmpty);

      expect(
        () => provider.downloadSyncFile('missing.enc'),
        throwsA(isA<FileNotFoundException>()),
      );
    });
  });
}
