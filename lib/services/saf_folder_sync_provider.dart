import 'package:flutter/services.dart';
import 'cloud_sync_provider.dart';
import 'local_folder_sync_provider.dart';

/// Platform channel bridge for Android Storage Access Framework (SAF) tree URIs.
class SafSyncService {
  static const MethodChannel _channel = MethodChannel('com.lyhvar.lyhvar/saf');

  /// Opens Android's native directory picker (`ACTION_OPEN_DOCUMENT_TREE`) and
  /// persists read/write access to the chosen folder. Returns a `content://` URI
  /// or `null` if cancelled.
  static Future<String?> pickTreeUri() async {
    return _channel.invokeMethod<String>('pickTreeUri');
  }

  /// Checks whether the app holds a persisted read/write grant for [treeUri].
  static Future<bool> hasPersistedPermission(String treeUri) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'hasPersistedPermission',
        {'treeUri': treeUri},
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns true when [pathOrUri] is an Android SAF `content://` URI.
  static bool isContentUri(String? pathOrUri) {
    return pathOrUri != null && pathOrUri.startsWith('content://');
  }

  /// Formats a SAF tree URI into a human-readable folder path for UI display.
  static String formatDisplayPath(String uriOrPath) {
    if (!isContentUri(uriOrPath)) return uriOrPath;
    try {
      final decoded = Uri.decodeFull(uriOrPath);
      final treeIdx = decoded.indexOf('/tree/');
      if (treeIdx != -1) {
        final tail = decoded.substring(treeIdx + 6);
        final colonIdx = tail.indexOf(':');
        if (colonIdx != -1 && colonIdx + 1 < tail.length) {
          return tail.substring(colonIdx + 1);
        }
        return tail;
      }
      return decoded;
    } catch (_) {
      return uriOrPath;
    }
  }
}

/// Cloud sync provider that stores encrypted `.enc` files inside an Android
/// Storage Access Framework (`content://`) directory without requiring
/// `MANAGE_EXTERNAL_STORAGE`.
class SafFolderSyncProvider implements ICloudSyncProvider {
  final String treeUri;
  @override
  final String displayName;

  SafFolderSyncProvider({
    required this.treeUri,
    this.displayName = 'Власна папка',
  });

  @override
  String get providerId => 'local_folder';

  @override
  Future<bool> isSignedIn() async {
    return SafSyncService.hasPersistedPermission(treeUri);
  }

  @override
  Future<String?> getAccountEmail() async {
    return SafSyncService.formatDisplayPath(treeUri);
  }

  @override
  Future<bool> signIn() async {
    return SafSyncService.hasPersistedPermission(treeUri);
  }

  @override
  Future<void> signOut() async {
    // Persisted URI grants are managed via system settings or re-picking.
  }

  @override
  Future<List<CloudSyncFile>> listSyncFiles() async {
    final raw = await SafSyncService._channel.invokeMethod<List<dynamic>>(
      'listSyncFiles',
      {'treeUri': treeUri},
    );
    if (raw == null) return [];

    return raw.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      final modifiedMs = (map['modifiedMs'] as num?)?.toInt() ?? 0;
      final sizeBytes = (map['sizeBytes'] as num?)?.toInt() ?? 0;
      return CloudSyncFile(
        id: map['id'] as String,
        name: map['name'] as String,
        modifiedTime: DateTime.fromMillisecondsSinceEpoch(modifiedMs),
        sizeBytes: sizeBytes,
      );
    }).toList();
  }

  @override
  Future<void> uploadSyncFile({
    required String fileName,
    required String content,
  }) async {
    await SafSyncService._channel.invokeMethod<void>(
      'uploadSyncFile',
      {
        'treeUri': treeUri,
        'fileName': fileName,
        'content': content,
      },
    );
  }

  @override
  Future<String> downloadSyncFile(String fileIdOrName) async {
    try {
      final content = await SafSyncService._channel.invokeMethod<String>(
        'downloadSyncFile',
        {
          'treeUri': treeUri,
          'fileIdOrName': fileIdOrName,
        },
      );
      if (content == null) {
        throw FileNotFoundException('Sync file not found: $fileIdOrName');
      }
      return content;
    } on PlatformException catch (e) {
      if (e.code == 'FILE_NOT_FOUND') {
        throw FileNotFoundException('Sync file not found: $fileIdOrName');
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteSyncFile(String fileIdOrName) async {
    await SafSyncService._channel.invokeMethod<void>(
      'deleteSyncFile',
      {
        'treeUri': treeUri,
        'fileIdOrName': fileIdOrName,
      },
    );
  }
}
