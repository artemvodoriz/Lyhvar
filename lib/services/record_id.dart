import 'dart:math';

/// Utility for generating short, sortable, collision-safe record identifiers.
/// Format: [prefix]_[timestamp_base36][salt_3_chars]
/// Examples: tx_mgt7k8p9, tr_mgt7k8fa, nm_mgt7k8x2, as_mgt7k8c4
class RecordId {
  static int _counter = 0;
  static final Random _random = Random.secure();
  static const String _chars = '0123456789abcdefghijklmnopqrstuvwxyz';

  /// Generates a unique record identifier with the given type prefix.
  /// Format: [prefix]_[timestamp_base36][sequence_2_chars][salt_2_chars]
  static String generate(String prefix) {
    final timePart = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    _counter = (_counter + 1) % 1296; // 36^2 combinations to guarantee zero collisions per millisecond
    final counterPart = _counter.toRadixString(36).padLeft(2, '0');
    final saltBuffer = StringBuffer();
    for (int i = 0; i < 2; i++) {
      saltBuffer.write(_chars[_random.nextInt(_chars.length)]);
    }
    return '${prefix}_$timePart$counterPart$saltBuffer';
  }

  /// Checks if a string conforms to the Lyhvar record ID format.
  static bool isValid(String id, {String? prefix}) {
    if (id.isEmpty) return false;
    final parts = id.split('_');
    if (parts.length != 2) return false;
    if (prefix != null && parts[0] != prefix) return false;
    return parts[1].length >= 8 && RegExp(r'^[0-9a-z]+$').hasMatch(parts[1]);
  }
}
