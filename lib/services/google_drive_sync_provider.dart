import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'cloud_sync_provider.dart';

class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _client.send(request);
  }
}

/// Cloud sync provider that stores encrypted sync deltas in Google Drive's hidden AppData folder.
class GoogleDriveSyncProvider implements ICloudSyncProvider {
  final GoogleSignIn _googleSignIn;
  drive.DriveApi? _driveApi;
  GoogleSignInAccount? _currentUser;

  GoogleDriveSyncProvider({
    GoogleSignIn? googleSignIn,
    String? clientId,
  }) : _googleSignIn = googleSignIn ??
            GoogleSignIn(
              clientId: clientId,
              scopes: [
                drive.DriveApi.driveAppdataScope,
              ],
            );

  @override
  String get providerId => 'google_drive';

  @override
  String get displayName => 'Google Drive (AppData)';

  Future<drive.DriveApi?> _getDriveApi() async {
    if (_driveApi != null) return _driveApi;

    _currentUser ??= _googleSignIn.currentUser;
    if (_currentUser == null) return null;

    final headers = await _currentUser!.authHeaders;
    _driveApi = drive.DriveApi(_GoogleAuthClient(headers));
    return _driveApi;
  }

  @override
  Future<bool> isSignedIn() async {
    final account = _currentUser ?? _googleSignIn.currentUser;
    return account != null;
  }

  @override
  Future<String?> getAccountEmail() async {
    final account = _currentUser ?? _googleSignIn.currentUser;
    return account?.email;
  }

  @override
  Future<bool> signIn() async {
    try {
      _currentUser = await _googleSignIn.signIn();
      if (_currentUser != null) {
        final headers = await _currentUser!.authHeaders;
        _driveApi = drive.DriveApi(_GoogleAuthClient(headers));
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
    _driveApi = null;
  }

  @override
  Future<List<CloudSyncFile>> listSyncFiles() async {
    final api = await _getDriveApi();
    if (api == null) throw StateError('Not signed in to Google Drive');

    final response = await api.files.list(
      spaces: 'appDataFolder',
      $fields: 'files(id, name, modifiedTime, size)',
      pageSize: 100,
    );

    final result = <CloudSyncFile>[];
    for (final file in response.files ?? <drive.File>[]) {
      if (file.name != null && file.name!.endsWith('.enc')) {
        result.add(CloudSyncFile(
          id: file.id ?? file.name!,
          name: file.name!,
          modifiedTime: file.modifiedTime ?? DateTime.now(),
          sizeBytes: int.tryParse(file.size ?? '0') ?? 0,
        ));
      }
    }
    return result;
  }

  @override
  Future<void> uploadSyncFile({
    required String fileName,
    required String content,
  }) async {
    final api = await _getDriveApi();
    if (api == null) throw StateError('Not signed in to Google Drive');

    final driveFile = drive.File()
      ..name = fileName
      ..parents = ['appDataFolder'];

    final bytes = utf8.encode(content);
    final media = drive.Media(
      Stream.value(bytes),
      bytes.length,
    );

    // If file with same name already exists (e.g. snapshot.enc), update it in place
    final existingList = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName' and trashed = false",
      $fields: 'files(id)',
    );
    if (existingList.files != null && existingList.files!.isNotEmpty) {
      final fileId = existingList.files!.first.id!;
      await api.files.update(drive.File(), fileId, uploadMedia: media);
      return;
    }

    await api.files.create(driveFile, uploadMedia: media);
  }

  @override
  Future<String> downloadSyncFile(String fileIdOrName) async {
    final api = await _getDriveApi();
    if (api == null) throw StateError('Not signed in to Google Drive');

    // If given a file name rather than fileId, look up its id
    var fileId = fileIdOrName;
    if (fileIdOrName.endsWith('.enc')) {
      final list = await api.files.list(
        spaces: 'appDataFolder',
        q: "name = '$fileIdOrName' and trashed = false",
        $fields: 'files(id, name, modifiedTime)',
        orderBy: 'modifiedTime desc',
      );
      if (list.files != null && list.files!.isNotEmpty) {
        fileId = list.files!.first.id!;
      }
    }

    final media = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final bytes = await media.stream.fold<List<int>>([], (prev, element) => prev..addAll(element));
    return utf8.decode(bytes);
  }

  @override
  Future<void> deleteSyncFile(String fileIdOrName) async {
    final api = await _getDriveApi();
    if (api == null) return;

    var fileId = fileIdOrName;
    if (fileIdOrName.endsWith('.enc')) {
      final list = await api.files.list(
        spaces: 'appDataFolder',
        q: "name = '$fileIdOrName' and trashed = false",
        $fields: 'files(id, name)',
      );
      if (list.files != null) {
        for (final file in list.files!) {
          await api.files.delete(file.id!);
        }
      }
      return;
    }

    await api.files.delete(fileId);
  }
}

