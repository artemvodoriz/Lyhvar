/// Pure, stateless numpad input state transitions for VFD amount entry.
class HomeNumpadLogic {
  HomeNumpadLogic._();

  /// Applies a numpad [key] press (`'0'`–`'9'` or `'.'`) to [currentStr] and [isCentsMode].
  /// Returns `null` if the key press is ignored (e.g. max length or duplicate decimal point).
  static ({String amount, bool isCentsMode})? applyNumpadPress(
    String currentStr,
    bool isCentsMode,
    String key,
  ) {
    final isInitialZero = currentStr == '0.00' || currentStr == '0' || currentStr.isEmpty;

    if (key == '.') {
      if (isCentsMode) return null;
      if (isInitialZero) {
        return (amount: '0.', isCentsMode: true);
      }
      if (currentStr.contains('.')) {
        return (amount: currentStr, isCentsMode: true);
      }
      return (amount: '$currentStr.', isCentsMode: true);
    }

    if (isCentsMode) {
      if (!currentStr.contains('.')) {
        final base = isInitialZero ? '0.' : '$currentStr.';
        return (amount: '$base$key', isCentsMode: true);
      }
      final parts = currentStr.split('.');
      if (parts.length > 1 && parts[1].length >= 2) return null;
      return (amount: '$currentStr$key', isCentsMode: true);
    }

    if (isInitialZero) {
      if (key == '0') {
        return (amount: '0.00', isCentsMode: false);
      }
      return (amount: key, isCentsMode: false);
    }

    if (currentStr.contains('.')) {
      final dotIdx = currentStr.indexOf('.');
      final intPart = currentStr.substring(0, dotIdx);
      final decPart = currentStr.substring(dotIdx + 1);
      if (intPart.length >= 10) return null;
      final nextInt = intPart == '0' ? key : '$intPart$key';
      return (amount: '$nextInt.$decPart', isCentsMode: false);
    }

    if (currentStr.length >= 10) return null;
    return (amount: '$currentStr$key', isCentsMode: false);
  }

  /// Applies a backspace deletion to [currentStr] and [isCentsMode].
  /// Returns `null` when already at the default `'0.00'` state.
  static ({String amount, bool isCentsMode})? applyNumpadDelete(
    String currentStr,
    bool isCentsMode,
  ) {
    if (currentStr.isEmpty || currentStr == '0.00') {
      if (isCentsMode) {
        return (amount: '0.00', isCentsMode: false);
      }
      return null;
    }

    if (isCentsMode) {
      if (currentStr.endsWith('.')) {
        final stripped = currentStr.substring(0, currentStr.length - 1);
        return (
          amount: (stripped.isEmpty || stripped == '0') ? '0.00' : stripped,
          isCentsMode: false,
        );
      }
      if (currentStr.contains('.')) {
        final sub = currentStr.substring(0, currentStr.length - 1);
        if (sub.endsWith('.')) {
          final stripped = sub.substring(0, sub.length - 1);
          return (
            amount: (stripped.isEmpty || stripped == '0') ? '0.00' : stripped,
            isCentsMode: false,
          );
        }
        return (amount: sub, isCentsMode: true);
      }
      return (amount: currentStr, isCentsMode: false);
    }

    if (currentStr.length <= 1) {
      return (amount: '0.00', isCentsMode: false);
    }
    var sub = currentStr.substring(0, currentStr.length - 1);
    if (sub.endsWith('.')) {
      sub = sub.substring(0, sub.length - 1);
    }
    return (
      amount: (sub.isEmpty || sub == '0') ? '0.00' : sub,
      isCentsMode: false,
    );
  }
}
