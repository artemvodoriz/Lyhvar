import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/models/account_model.dart';
import 'package:lyhvar/models/category_model.dart';
import 'package:lyhvar/services/color_catalog.dart';
import 'package:lyhvar/services/icon_catalog.dart';

void main() {
  group('ColorCatalog Tests', () {
    test('Hex color conversion roundtrip works accurately', () {
      const originalHex = '#6366F1';
      final color = ColorCatalog.fromHex(originalHex);
      expect(color.toARGB32(), equals(const Color(0xFF6366F1).toARGB32()));

      final backToHex = ColorCatalog.toHex(color);
      expect(backToHex.toUpperCase(), equals(originalHex.toUpperCase()));
    });

    test('Falls back to default indigo color on invalid hex', () {
      final color = ColorCatalog.fromHex('invalid');
      expect(color.toARGB32(), equals(const Color(0xFF6366F1).toARGB32()));
    });

    test('Generates 8 harmonious shades and tints for subcategories', () {
      const parent = Color(0xFF22C55E); // Green
      final shades = ColorCatalog.generateSubcategoryShades(parent);

      expect(shades.length, equals(8));
      // First shade should be lightest, last should be deepest
      expect(shades.first.computeLuminance(), greaterThan(shades.last.computeLuminance()));
    });

    test('Base colors palette contains at least 20 curated colors', () {
      expect(ColorCatalog.baseColors.length, greaterThanOrEqualTo(20));
    });

    test('Suggests distinct colors for category and account names', () {
      final foodColor = ColorCatalog.suggestColorForName('Продукти');
      final rentColor = ColorCatalog.suggestColorForName('Квартплата');
      final incomeColor = ColorCatalog.suggestColorForName('Зарплата');
      expect(foodColor, isNot(equals(rentColor)));
      expect(foodColor, isNot(equals(incomeColor)));

      final walletColor = ColorCatalog.suggestColorForAccount('Гаманець');
      final bankColor = ColorCatalog.suggestColorForAccount('DB Euro');
      expect(walletColor, isNot(equals(bankColor)));
    });
  });

  group('IconCatalog Tests', () {
    test('Catalog contains categories structured emoji-style', () {
      expect(IconCatalog.categories.length, equals(10));
      expect(IconCatalog.categories, contains('Фінанси'));
      expect(IconCatalog.categories, contains('Шопінг'));
      expect(IconCatalog.categories, contains('Їжа та напої'));
      expect(IconCatalog.categories, contains('Транспорт'));
      expect(IconCatalog.categories, contains('Дім та побут'));
      expect(IconCatalog.categories, contains('Здоров\'я та краса'));
      expect(IconCatalog.categories, contains('Розваги та медіа'));
      expect(IconCatalog.categories, contains('Робота та сервіси'));
      expect(IconCatalog.categories, contains('Сім\'я та діти'));
      expect(IconCatalog.categories, contains('Різне та символи'));
    });

    test('Each category has icons assigned', () {
      for (final cat in IconCatalog.categories) {
        final list = IconCatalog.getByCategory(cat);
        expect(list.isNotEmpty, isTrue, reason: 'Category $cat should not be empty');
      }
    });

    test('Can find icon by ID or get fallback', () {
      final wallet = IconCatalog.find('wallet');
      expect(wallet, isNotNull);
      expect(wallet!.name, equals('Гаманець'));

      final nonExistent = IconCatalog.find('non-existent-icon-xyz');
      expect(nonExistent, isNull);

      final iconData = IconCatalog.getIcon('wallet');
      expect(iconData, isNotNull);
    });

    test('Normalizes legacy hyphenated icon IDs for backwards compatibility', () {
      expect(IconCatalog.getIcon('shopping-cart'), equals(IconCatalog.getIcon('shopping_cart')));
      expect(IconCatalog.getIcon('device-gamepad-2'), equals(IconCatalog.getIcon('device_gamepad_2')));
      expect(IconCatalog.getIcon('credit-card'), equals(IconCatalog.getIcon('credit_card')));
      expect(IconCatalog.find('credit-card')?.id, equals('credit_card'));
      expect(IconCatalog.find('shopping-cart')?.id, equals('shopping_cart'));
    });

    test('Smart icon suggester suggests appropriate icons for Ukrainian keywords', () {
      expect(IconCatalog.suggestIconForName('Продукти харчування'), equals('shopping_cart'));
      expect(IconCatalog.suggestIconForName('Зарплата за вересень'), equals('cash'));
      expect(IconCatalog.suggestIconForName('Авто та пальне'), equals('car'));
      expect(IconCatalog.suggestIconForName('Аптека та ліки'), equals('pill'));
      expect(IconCatalog.suggestIconForName('Комунальні послуги'), equals('bolt'));
      expect(IconCatalog.suggestIconForName('Кредитна картка'), equals('credit_card'));
    });

    test('Exports editable catalog JSON', () {
      final jsonStr = IconCatalog.exportCatalogJson();
      final decoded = jsonDecode(jsonStr) as List;
      expect(decoded.length, equals(IconCatalog.icons.length));
      final first = decoded.first as Map<String, dynamic>;
      expect(first.containsKey('id'), isTrue);
      expect(first.containsKey('name'), isTrue);
      expect(first.containsKey('category'), isTrue);
      expect(first.containsKey('tags'), isTrue);
    });
  });

  group('Category and Account Models with Icon & Color Tests', () {
    test('CategoryModel deserializes with subcategory models and backwards compatibility', () {
      final json = {
        'name': 'Авто',
        'icon': 'car',
        'color': '#3B82F6',
        'subcategories': [
          {'name': 'Паливо', 'icon': 'gas-station', 'color': '#60A5FA'},
          {'name': 'Мийка', 'icon': null, 'color': null},
        ],
      };

      final cat = CategoryModel.fromJson(json);
      expect(cat.name, equals('Авто'));
      expect(cat.icon, equals('car'));
      expect(cat.color, equals('#3B82F6'));
      expect(cat.subcategories, equals(['Паливо', 'Мийка']));
      expect(cat.subcategoryItems.length, equals(2));
      expect(cat.subcategoryItems.first.icon, equals('gas-station'));
      expect(cat.subcategoryItems.first.color, equals('#60A5FA'));

      // Serializing back
      final serialized = cat.toJson();
      expect(serialized['name'], equals('Авто'));
      expect(serialized['icon'], equals('car'));
      expect(serialized['color'], equals('#3B82F6'));
    });

    test('CategoryModel handles legacy subcategories format (list of strings)', () {
      final legacyJson = {
        'name': 'Продукти',
        'subcategories': ['Сільпо', 'АТБ'],
      };

      final cat = CategoryModel.fromJson(legacyJson);
      expect(cat.name, equals('Продукти'));
      expect(cat.subcategories, equals(['Сільпо', 'АТБ']));
      expect(cat.subcategoryItems.first.name, equals('Сільпо'));
      expect(cat.subcategoryItems.first.icon, isNull);
    });

    test('CategoryModel deserializes and serializes isIncome classification', () {
      final incomeJson = {
        'name': 'Patreon',
        'icon': 'heart',
        'color': '#34D399',
        'isIncome': true,
      };
      final incomeCat = CategoryModel.fromJson(incomeJson);
      expect(incomeCat.isIncome, isTrue);
      expect(incomeCat.toJson()['isIncome'], isTrue);

      final legacyIncome = CategoryModel.fromJson({'name': 'Прибуток'});
      expect(legacyIncome.isIncome, isTrue);

      final expenseCat = CategoryModel.fromJson({'name': 'Покупки'});
      expect(expenseCat.isIncome, isFalse);
      expect(expenseCat.toJson()['isIncome'], isFalse);
    });

    test('AccountModel deserializes and serializes icon and color', () {
      final account = AccountModel(
        name: 'Monobank',
        currency: 'UAH',
        icon: 'credit-card',
        color: '#10B981',
      );

      final json = account.toJson();
      expect(json['name'], equals('Monobank'));
      expect(json['icon'], equals('credit-card'));
      expect(json['color'], equals('#10B981'));

      final reconstructed = AccountModel.fromJson(json);
      expect(reconstructed.name, equals('Monobank'));
      expect(reconstructed.icon, equals('credit-card'));
      expect(reconstructed.color, equals('#10B981'));
    });
  });
}
