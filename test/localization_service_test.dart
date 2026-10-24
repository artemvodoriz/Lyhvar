import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/services/localization_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocalizationService Tests', () {
    test('Translates keys using default Ukrainian language', () {
      final loc = LocalizationService.instance;
      expect(loc.tr('app_name'), 'Лихвар');
      expect(loc.tr('section_main'), 'Головне');
      expect(loc.tr('menu_accounts'), 'Рахунки');
      expect(loc.tr('menu_categories'), 'Категорії');
      expect(loc.tr('menu_charts'), 'Графіки');
      expect(loc.tr('section_settings'), 'Налаштування');
    });

    test('Switches language to English and translates correctly', () async {
      final loc = LocalizationService.instance;
      await loc.setLanguage('en');
      expect(loc.currentLanguage, 'en');

      expect('app_name'.tr(), 'Lyhvar');
      expect('section_main'.tr(), 'Main');
      expect('menu_accounts'.tr(), 'Accounts');
      expect('menu_categories'.tr(), 'Categories');
      expect('menu_charts'.tr(), 'Charts');
      expect('section_settings'.tr(), 'Settings');
      expect('month_1'.tr(), 'January');
      expect('month_short_1'.tr(), 'Jan');
      expect('delete_account_confirm'.tr(), 'Delete account?');
      expect('account_deleted'.tr(params: {'name': 'Cash'}), 'Account «Cash» removed from list.');

      // Switch back to Ukrainian
      await loc.setLanguage('uk');
      expect(loc.currentLanguage, 'uk');
      expect('app_name'.tr(), 'Лихвар');
      expect('month_1'.tr(), 'Січень');
      expect('month_short_1'.tr(), 'Січ');
      expect('delete_account_confirm'.tr(), 'Видалити рахунок?');
      expect('account_deleted'.tr(params: {'name': 'Готівка'}), 'Рахунок «Готівка» видалено зі списку.');
    });

    test('Extensible CSV parsing supports adding any new language dynamically', () async {
      final loc = LocalizationService.instance;

      // Simulate a CSV containing an additional Polish column
      const customCsv = '''key,uk,en,pl
app_name,Лихвар,Lyhvar,Lichwiarz
menu_accounts,Рахунки,Accounts,Konta
''';

      loc.parseCsv(customCsv);
      expect(loc.availableLanguages.contains('pl'), isTrue);

      await loc.setLanguage('pl');
      expect(loc.currentLanguage, 'pl');
      expect('app_name'.tr(), 'Lichwiarz');
      expect('menu_accounts'.tr(), 'Konta');

      // Switch back to Ukrainian
      await loc.setLanguage('uk');
      expect(loc.currentLanguage, 'uk');

      // Verify fallback when key does not exist
      expect(loc.tr('non_existent_key_xyz'), 'non_existent_key_xyz');
    });
  });
}

