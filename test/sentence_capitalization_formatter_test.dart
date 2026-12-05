import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/sentence_capitalization_formatter.dart';

void main() {
  group('SentenceCapitalizationFormatter Tests', () {
    const formatter = SentenceCapitalizationFormatter();

    test('capitalizes single word first letter in Ukrainian and English', () {
      final resUk = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'хліб', selection: TextSelection.collapsed(offset: 4)),
      );
      expect(resUk.text, 'Хліб');
      expect(resUk.selection.baseOffset, 4);

      final resEn = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'groceries', selection: TextSelection.collapsed(offset: 9)),
      );
      expect(resEn.text, 'Groceries');
      expect(resEn.selection.baseOffset, 9);
    });

    test('capitalizes subsequent sentences after punctuation', () {
      final res = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'купив каву. смачно! дуже сподобалось? так'),
      );
      expect(res.text, 'Купив каву. Смачно! Дуже сподобалось? Так');
    });

    test('handles leading whitespace and empty text', () {
      final emptyRes = formatter.formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue.empty,
      );
      expect(emptyRes.text, '');

      final whitespaceRes = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '   хліб'),
      );
      expect(whitespaceRes.text, '   Хліб');
    });

    test('leaves already capitalized text unchanged', () {
      final res = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'Гаманець'),
      );
      expect(res.text, 'Гаманець');
    });
  });
}
