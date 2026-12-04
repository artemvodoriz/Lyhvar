import 'package:flutter/services.dart';

/// Runtime build-flavor helper backed by Flutter's `--flavor` (`appFlavor`).
class FlavorConfig {
  FlavorConfig._();

  /// Returns `true` when built with `--flavor fdroid` (100% FOSS build).
  static bool get isFdroid => appFlavor == 'fdroid';

  /// Returns `true` when built with `--flavor play` (Google Play build).
  static bool get isPlay => appFlavor == 'play';
}
