import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the activation status of the Business & Tax module.
/// Enabled by default; when disabled, business-specific UI elements (hub, switches, inputs) are hidden.
class BusinessFeatureService {
  static const String _prefKey = 'business_feature_enabled';
  static final ValueNotifier<bool> isEnabled = ValueNotifier<bool>(true);

  /// Initializes the service from persistent storage.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_prefKey)) {
        isEnabled.value = prefs.getBool(_prefKey) ?? true;
      } else {
        isEnabled.value = true;
      }
    } catch (_) {
      isEnabled.value = true;
    }
  }

  /// Sets and persists whether the Business & Tax module is active.
  static Future<void> setEnabled(bool enabled) async {
    isEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } catch (_) {}
  }
}

