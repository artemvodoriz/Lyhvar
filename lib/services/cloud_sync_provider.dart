/// Represents metadata for a file stored on the cloud sync provider.
class CloudSyncFile {
  final String id;
  final String name;
  final DateTime modifiedTime;
  final int sizeBytes;

  const CloudSyncFile({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.sizeBytes,
  });

  @override
  String toString() => 'CloudSyncFile(id: $id, name: $name, size: $sizeBytes, modified: $modifiedTime)';
}

/// Abstract contract for cloud storage sync providers (Google Drive, iCloud, local folder, etc.).
abstract class ICloudSyncProvider {
  String get providerId;
  String get displayName;

  Future<bool> isSignedIn();
  Future<String?> getAccountEmail();
  Future<bool> signIn();
  Future<void> signOut();

  /// Lists all sync files in the dedicated cloud storage.
  Future<List<CloudSyncFile>> listSyncFiles();

  /// Uploads or replaces a sync file with the given [content].
  Future<void> uploadSyncFile({
    required String fileName,
    required String content,
  });

  /// Downloads content of a sync file by its [fileIdOrName].
  Future<String> downloadSyncFile(String fileIdOrName);

  /// Deletes a sync file from cloud storage.
  Future<void> deleteSyncFile(String fileIdOrName);
}

