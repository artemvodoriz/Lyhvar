import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/custom_svg_icon.dart';
import 'package:lyhvar/services/budget_repository.dart';
import 'package:lyhvar/services/icon_catalog.dart';

void main() {
  group('CustomSvgIcon Unit Tests', () {
    test('Correctly serializes and deserializes CustomSvgIcon JSON', () {
      const icon = CustomSvgIcon(
        id: 'svg_monobank_123',
        name: 'Monobank',
        category: 'Мої SVG',
        svgString: '<svg viewBox="0 0 24 24"><path d="M12 2L2 22h20L12 2z"/></svg>',
        tags: ['банк', 'mono', 'картка'],
      );

      final json = icon.toJson();
      final restored = CustomSvgIcon.fromJson(json);

      expect(restored.id, equals(icon.id));
      expect(restored.name, equals(icon.name));
      expect(restored.category, equals(icon.category));
      expect(restored.svgString, equals(icon.svgString));
      expect(restored.tags, equals(icon.tags));
    });

    test('sanitizeSvg extracts pure svg tags and strips script elements', () {
      const rawWithJunk = '''
      <?xml version="1.0" encoding="UTF-8"?>
      <!-- Generator: Adobe Illustrator 28.0 -->
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
        <script>alert("hack")</script>
        <circle cx="50" cy="50" r="40" fill="currentColor"/>
      </svg>
      <div>extra trailing junk</div>
      ''';

      final sanitized = CustomSvgIcon.sanitizeSvg(rawWithJunk);
      expect(sanitized, isNotNull);
      expect(sanitized!.startsWith('<svg'), isTrue);
      expect(sanitized.endsWith('</svg>'), isTrue);
      expect(sanitized.contains('<script>'), isFalse);
      expect(sanitized.contains('alert'), isFalse);
      expect(sanitized.contains('circle'), isTrue);
    });

    test('sanitizeSvg synthesizes viewBox when width and height are provided without viewBox', () {
      const rawWithoutViewBox = '<svg width="48px" height="48px" fill="none"><path d="M0 0h48v48H0z"/></svg>';

      final sanitized = CustomSvgIcon.sanitizeSvg(rawWithoutViewBox);
      expect(sanitized, isNotNull);
      expect(sanitized!.contains('viewBox="0 0 48 48"'), isTrue);
    });

    test('sanitizeSvg handles data:image/svg+xml URIs', () {
      const dataUri = 'data:image/svg+xml;utf8,<svg viewBox="0 0 10 10"><rect width="10" height="10"/></svg>';

      final sanitized = CustomSvgIcon.sanitizeSvg(dataUri);
      expect(sanitized, isNotNull);
      expect(sanitized!.startsWith('<svg'), isTrue);
      expect(sanitized.contains('rect'), isTrue);
    });

    test('extractTitle extracts title tag content', () {
      const svgWithTitle = '<svg><title>My Star Icon</title><path d="..."/></svg>';
      final title = CustomSvgIcon.extractTitle(svgWithTitle);
      expect(title, equals('My Star Icon'));
    });

    test('isUrlOrAddress correctly identifies URLs and local file paths', () {
      expect(CustomSvgIcon.isUrlOrAddress('https://example.com/icon.svg'), isTrue);
      expect(CustomSvgIcon.isUrlOrAddress('http://example.com/icon.svg?query=1'), isTrue);
      expect(CustomSvgIcon.isUrlOrAddress('file:///Users/name/icon.svg'), isTrue);
      expect(CustomSvgIcon.isUrlOrAddress('/Users/name/icons/my_icon.svg'), isTrue);
      expect(CustomSvgIcon.isUrlOrAddress('<svg><path d="M0 0"/></svg>'), isFalse);
      expect(CustomSvgIcon.isUrlOrAddress('M12 2L2 7'), isFalse);
    });

    test('extractHrefUrl extracts URLs from image and use tags', () {
      const svgWithImage = '<svg><image href="https://example.com/icon.svg"/></svg>';
      expect(CustomSvgIcon.extractHrefUrl(svgWithImage), equals('https://example.com/icon.svg'));

      const svgWithUse = '<svg><use xlink:href="https://example.com/symbol.svg#icon"/></svg>';
      expect(CustomSvgIcon.extractHrefUrl(svgWithUse), equals('https://example.com/symbol.svg#icon'));
    });

    test('extractNameFromUrlOrPath cleans and formats human-readable name', () {
      expect(CustomSvgIcon.extractNameFromUrlOrPath('https://site.com/icons/wallet-money.svg?token=123'), equals('Wallet money'));
      expect(CustomSvgIcon.extractNameFromUrlOrPath('/local/path/credit_card.svg'), equals('Credit card'));
    });

    test('sanitizeSvg auto-wraps raw path element without svg tags', () {
      const rawPath = '<path d="M12 2L2 7l10 5 10-5-10-5z" fill="currentColor"/>';
      final sanitized = CustomSvgIcon.sanitizeSvg(rawPath);

      expect(sanitized, isNotNull);
      expect(sanitized!.startsWith('<svg'), isTrue);
      expect(sanitized.endsWith('</svg>'), isTrue);
      expect(sanitized.contains('viewBox="0 0 24 24"'), isTrue);
      expect(sanitized.contains('xmlns="http://www.w3.org/2000/svg"'), isTrue);
      expect(sanitized.contains('d="M12 2L2 7l10 5 10-5-10-5z"'), isTrue);
    });

    test('sanitizeSvg auto-wraps raw d="..." attribute string', () {
      const rawD = 'd="M12 2L2 7l10 5 10-5-10-5z"';
      final sanitized = CustomSvgIcon.sanitizeSvg(rawD);

      expect(sanitized, isNotNull);
      expect(sanitized!.startsWith('<svg'), isTrue);
      expect(sanitized.contains('<path d="M12 2L2 7l10 5 10-5-10-5z"'), isTrue);
    });

    test('sanitizeSvg auto-wraps raw path coordinates starting with M', () {
      const rawCoords = 'M12 2L2 7l10 5 10-5-10-5z M2 17l10 5 10-5';
      final sanitized = CustomSvgIcon.sanitizeSvg(rawCoords);

      expect(sanitized, isNotNull);
      expect(sanitized!.startsWith('<svg'), isTrue);
      expect(sanitized.contains('viewBox="0 0 24 24"'), isTrue);
      expect(sanitized.contains(rawCoords), isTrue);
    });

    test('estimateViewBox scales to 512 for FontAwesome large coordinate paths', () {
      const faPath = 'M496 128H16c-8.8 0-16 7.2-16 16v224c0 8.8 7.2 16 16 16h480c8.8 0 16-7.2 16-16V144c0-8.8-7.2-16-16-16z';
      final vb = CustomSvgIcon.estimateViewBox(faPath);
      expect(vb, equals('0 0 512 512'));
    });

    test('applyStyleMode switches between fill and stroke seamlessly', () {
      const filledSvg = '<svg viewBox="0 0 24 24"><path fill="currentColor" d="M0 0"/></svg>';
      final stroked = CustomSvgIcon.applyStyleMode(filledSvg, isStroke: true);
      expect(stroked.contains('fill="none"'), isTrue);
      expect(stroked.contains('stroke="currentColor"'), isTrue);

      final reFilled = CustomSvgIcon.applyStyleMode(stroked, isStroke: false);
      expect(reFilled.contains('fill="currentColor"'), isTrue);
      expect(reFilled.contains('stroke="none"'), isTrue);
    });

    test('generateId creates clean alphanumeric slug with prefix', () {
      final id = CustomSvgIcon.generateId('Мій Банк 24!');
      expect(id.startsWith('svg_мій_банк_24_'), isTrue);
    });
  });

  group('IconCatalog Custom Icons Tests', () {
    setUp(() {
      IconCatalog.registerCustomIcons([]);
    });

    test('Adding and removing custom SVG icons dynamically', () {
      expect(IconCatalog.allCustomIcons, isEmpty);

      const custom = CustomSvgIcon(
        id: 'svg_test_coin',
        name: 'Тестова монета',
        category: 'Мої SVG',
        svgString: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10"/></svg>',
        tags: ['крипта', 'тест'],
      );

      IconCatalog.addCustomIcon(custom);
      expect(IconCatalog.allCustomIcons.length, equals(1));
      expect(IconCatalog.isCustomSvg('svg_test_coin'), isTrue);
      expect(IconCatalog.getCustomSvg('svg_test_coin')?.name, equals('Тестова монета'));

      // Check category search
      final inCategory = IconCatalog.getByCategory(IconCatalog.catCustomSvg);
      expect(inCategory.length, equals(1));
      expect(inCategory.first.id, equals('svg_test_coin'));
      expect(inCategory.first.isSvg, isTrue);

      // Check query search
      final searchRes = IconCatalog.search('крипта');
      expect(searchRes.any((i) => i.id == 'svg_test_coin'), isTrue);

      // Remove
      IconCatalog.removeCustomIcon('svg_test_coin');
      expect(IconCatalog.isCustomSvg('svg_test_coin'), isFalse);
      expect(IconCatalog.allCustomIcons, isEmpty);
    });
  });

  group('BudgetRepository Custom Icons Persistence Tests', () {
    late Directory tempDir;
    late BudgetRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('lyhvar_test_svg_');
      repo = BudgetRepository(budgetDir: tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Saves and loads custom SVG icons from custom_icons.json', () async {
      final initial = await repo.loadCustomIcons();
      expect(initial, isEmpty);

      final testIcons = [
        const CustomSvgIcon(
          id: 'svg_star_1',
          name: 'Зірка',
          category: 'Мої SVG',
          svgString: '<svg viewBox="0 0 24 24"><polygon points="12,2 15,9 22,9 17,14 19,21 12,17 5,21 7,14 2,9 9,9"/></svg>',
          tags: ['star', 'фаворит'],
        ),
      ];

      await repo.saveCustomIcons(testIcons);

      final jsonFile = File('${tempDir.path}/custom_icons.json');
      expect(await jsonFile.exists(), isTrue);

      final loaded = await repo.loadCustomIcons();
      expect(loaded.length, equals(1));
      expect(loaded.first.id, equals('svg_star_1'));
      expect(loaded.first.name, equals('Зірка'));
      expect(loaded.first.tags, contains('фаворит'));
    });

    test('Automatically migrates legacy custom icon categories to "Мої SVG"', () async {
      final jsonFile = File('${tempDir.path}/custom_icons.json');
      await jsonFile.writeAsString('''
[
  {
    "id": "svg_legacy_1",
    "name": "Legacy Icon",
    "category": "Фінанси",
    "svgString": "<svg viewBox=\\"0 0 24 24\\"><circle cx=\\"12\\" cy=\\"12\\" r=\\"10\\"/></svg>",
    "tags": []
  }
]
''');

      final loaded = await repo.loadCustomIcons();
      expect(loaded.length, equals(1));
      expect(loaded.first.category, equals(IconCatalog.catCustomSvg));

      // Verifies that custom_icons.json was updated with 'Мої SVG'
      final rawUpdated = await jsonFile.readAsString();
      expect(rawUpdated.contains(IconCatalog.catCustomSvg), isTrue);
      expect(rawUpdated.contains('Фінанси'), isFalse);
    });
  });
}
