import 'dart:io';
import 'cloud_sync_provider.dart';

/// Cloud sync provider that stores encrypted files in a local directory (e.g. iCloud Drive, Syncthing, NAS, or tests).
class LocalFolderSyncProvider implements ICloudSyncProvider {
  final Directory syncDir;
  final String _displayName;
  final Future<bool> Function(String path)? onEnsurePermission;

  LocalFolderSyncProvider({
    required this.syncDir,
    String displayName = 'Локальна папка / iCloud Drive',
    this.onEnsurePermission,
  }) : _displayName = displayName;

  @override
  String get providerId => 'local_folder';

  @override
  String get displayName => _displayName;

  @override
  Future<bool> isSignedIn() async {
    return true;
  }

  @override
  Future<String?> getAccountEmail() async {
    return syncDir.path;
  }

  @override
  Future<bool> signIn() async {
    if (onEnsurePermission != null) {
      await onEnsurePermission!(syncDir.path);
    }
    if (!await syncDir.exists()) {
      await syncDir.create(recursive: true);
    }
    return true;
  }

  @override
  Future<void> signOut() async {
    // No-op for local folder
  }

  @override
  Future<List<CloudSyncFile>> listSyncFiles() async {
    if (!await syncDir.exists()) return [];

    final list = <CloudSyncFile>[];
    await for (final entity in syncDir.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.enc')) {
        final stat = await entity.stat();
        final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
        list.add(CloudSyncFile(
          id: entity.path,
          name: name,
          modifiedTime: stat.modified,
          sizeBytes: stat.size,
        ));
      }
    }
    return list;
  }

  @override
  Future<void> uploadSyncFile({
    required String fileName,
    required String content,
  }) async {
    if (!await syncDir.exists()) {
      await syncDir.create(recursive: true);
    }
    final file = File('${syncDir.path}/$fileName');
    await file.writeAsString(content, flush: true);
  }

  @override
  Future<String> downloadSyncFile(String fileIdOrName) async {
    File file;
    if (fileIdOrName.contains(Platform.pathSeparator)) {
      file = File(fileIdOrName);
    } else {
      file = File('${syncDir.path}/$fileIdOrName');
    }

    if (!await file.exists()) {
      throw FileNotFoundException('Sync file not found: $fileIdOrName');
    }
    return file.readAsString();
  }

  @override
  Future<void> deleteSyncFile(String fileIdOrName) async {
    File file;
    if (fileIdOrName.contains(Platform.pathSeparator)) {
      file = File(fileIdOrName);
    } else {
      file = File('${syncDir.path}/$fileIdOrName');
    }

    if (await file.exists()) {
      await file.delete();
    }
  }
}

class FileNotFoundException implements Exception {
  final String message;
  const FileNotFoundException(this.message);

  @override
  String toString() => 'FileNotFoundException: $message';
}

