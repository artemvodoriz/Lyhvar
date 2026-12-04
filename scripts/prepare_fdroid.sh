#!/usr/bin/env bash
set -euo pipefail

# Strips proprietary Google Play Services dependencies (google_sign_in, googleapis)
# for 100% FOSS F-Droid builds. Intended for F-Droid prebuild or local FOSS verification.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

# 1. Remove google_sign_in and googleapis from pubspec.yaml
sed -i.bak -E '/^[[:space:]]*(googleapis|google_sign_in):/d' pubspec.yaml
rm -f pubspec.yaml.bak

# 2. Replace GoogleDriveSyncProvider with a pure-Dart FOSS stub
cat <<'EOF' > lib/services/google_drive_sync_provider.dart
import 'cloud_sync_provider.dart';

/// FOSS stub for F-Droid builds without Google Play Services.
class GoogleDriveSyncProvider implements ICloudSyncProvider {
  GoogleDriveSyncProvider({Object? googleSignIn, String? clientId});

  @override
  String get providerId => 'google_drive';

  @override
  String get displayName => 'Google Drive (Unavailable in F-Droid)';

  @override
  Future<bool> isSignedIn() async => false;

  @override
  Future<String?> getAccountEmail() async => null;

  @override
  Future<bool> signIn() async => false;

  @override
  Future<void> signOut() async {}

  @override
  Future<List<CloudSyncFile>> listSyncFiles() async => const [];

  @override
  Future<void> uploadSyncFile({
    required String fileName,
    required String content,
  }) async {}

  @override
  Future<String> downloadSyncFile(String fileIdOrName) async => '';

  @override
  Future<void> deleteSyncFile(String fileIdOrName) async {}
}
EOF

echo "Prepared repository for FOSS F-Droid build."
