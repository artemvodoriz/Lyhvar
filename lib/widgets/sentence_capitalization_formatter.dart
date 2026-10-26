import 'package:flutter/services.dart';

/// TextInputFormatter that automatically capitalizes the first letter of sentences.
///
/// Ensures capital letters on physical keyboards, Web, desktop, and mobile keyboards
/// without interfering with cursor positions or existing punctuation.
class SentenceCapitalizationFormatter extends TextInputFormatter {
  const SentenceCapitalizationFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }

    final text = newValue.text;
    final buffer = StringBuffer();
    bool capitalizeNext = true;

    for (int i = 0; i < text.length; i++) {
      final char = text[i];
      if (capitalizeNext && _isLetter(char)) {
        buffer.write(char.toUpperCase());
        capitalizeNext = false;
      } else {
        buffer.write(char);
        if (char == '.' || char == '!' || char == '?' || char == '\n') {
          capitalizeNext = true;
        } else if (char.trim().isNotEmpty) {
          capitalizeNext = false;
        }
      }
    }

    final newString = buffer.toString();
    if (newString == text) {
      return newValue;
    }

    return newValue.copyWith(
      text: newString,
      selection: newValue.selection,
      composing: newValue.composing,
    );
  }

  static bool _isLetter(String char) {
    return char.toLowerCase() != char.toUpperCase();
  }
}
