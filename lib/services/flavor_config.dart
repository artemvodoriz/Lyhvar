import 'package:flutter/services.dart';

/// Runtime build-flavor helper backed by Flutter's `--flavor` (`appFlavor`).
class FlavorConfig {
  FlavorConfig._();

  /// Returns `true` when built with `--flavor github` (direct GitHub release APK).
  static bool get isGithub => appFlavor == 'github';

  /// Returns `true` when built with `--flavor fdroid` (100% FOSS build).
  static bool get isFdroid => appFlavor == 'fdroid';

  /// Returns `true` when built with `--flavor play` (Google Play build).
  static bool get isPlay => appFlavor == 'play';

  /// Returns `true` when in-app GitHub APK self-updates are permitted for this build.
  static bool get supportsInAppUpdates => isGithub;
}
