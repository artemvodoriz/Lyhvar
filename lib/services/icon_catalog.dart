import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import '../models/custom_svg_icon.dart';

/// Represents a single icon entry in the catalog with category, name, and search tags.
class IconItem {
  final String id;
  final String name;
  final String category;
  final IconData iconData;
  final List<String> tags;
  final bool isSvg;

  const IconItem({
    required this.id,
    required this.name,
    required this.category,
    required this.iconData,
    this.tags = const [],
    this.isSvg = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'tags': tags,
        'isSvg': isSvg,
      };
}

/// Catalog of pre-loaded vector Tabler Icons categorized similarly to emojis, plus user-imported SVGs.
class IconCatalog {
  static const String catCustomSvg = 'Мої SVG';
  static const String catFinance = 'Фінанси';
  static const String catShopping = 'Шопінг';
  static const String catFood = 'Їжа та напої';
  static const String catTransport = 'Транспорт';
  static const String catHome = 'Дім та побут';
  static const String catHealth = 'Здоров\'я та краса';
  static const String catEntertainment = 'Розваги та медіа';
  static const String catWork = 'Робота та сервіси';
  static const String catFamily = 'Сім\'я та діти';
  static const String catGeneral = 'Різне та символи';

  static const List<String> categories = [
    catFinance,
    catShopping,
    catFood,
    catTransport,
    catHome,
    catHealth,
    catEntertainment,
    catWork,
    catFamily,
    catGeneral,
  ];

  static final Map<String, CustomSvgIcon> _customIcons = {};

  static Map<String, CustomSvgIcon> get customIcons => Map.unmodifiable(_customIcons);
  static List<CustomSvgIcon> get allCustomIcons => _customIcons.values.toList();

  static bool isCustomSvg(String? iconId) {
    if (iconId == null || iconId.isEmpty) return false;
    return _customIcons.containsKey(iconId);
  }

  static CustomSvgIcon? getCustomSvg(String? iconId) {
    if (iconId == null || iconId.isEmpty) return null;
    return _customIcons[iconId];
  }

  static void registerCustomIcons(List<CustomSvgIcon> list) {
    _customIcons.clear();
    for (final icon in list) {
      final normalized = icon.category != catCustomSvg
          ? icon.copyWith(category: catCustomSvg)
          : icon;
      _customIcons[normalized.id] = normalized;
    }
  }

  static void addCustomIcon(CustomSvgIcon icon) {
    final normalized = icon.category != catCustomSvg
        ? icon.copyWith(category: catCustomSvg)
        : icon;
    _customIcons[normalized.id] = normalized;
  }

  static void removeCustomIcon(String id) {
    _customIcons.remove(id);
  }

  static IconItem _customToItem(CustomSvgIcon c) {
    return IconItem(
      id: c.id,
      name: c.name,
      category: catCustomSvg,
      iconData: TablerIcons.file_code,
      tags: c.tags,
      isSvg: true,
    );
  }

  static List<IconItem> get icons {
    final customItems = _customIcons.values.map(_customToItem).toList();
    return [...customItems, ..._builtInIcons];
  }

  static final List<IconItem> _builtInIcons = [
    // --- 💰 ФІНАНСИ ---
    const IconItem(
      id: 'wallet',
      name: 'Гаманець',
      category: catFinance,
      iconData: TablerIcons.wallet,
      tags: ['гроші', 'готівка', 'рахунок', 'кошти', 'pay'],
    ),
    const IconItem(
      id: 'cash',
      name: 'Готівка',
      category: catFinance,
      iconData: TablerIcons.cash,
      tags: ['купюри', 'зарплата', 'гроші', 'зп', 'дохід'],
    ),
    const IconItem(
      id: 'credit_card',
      name: 'Банківська картка',
      category: catFinance,
      iconData: TablerIcons.credit_card,
      tags: ['карта', 'дебет', 'кредит', 'рахунок', 'банк'],
    ),
    const IconItem(
      id: 'building_bank',
      name: 'Банк',
      category: catFinance,
      iconData: TablerIcons.building_bank,
      tags: ['банк', 'депозит', 'відділення', 'рахунок'],
    ),
    const IconItem(
      id: 'pig_money',
      name: 'Скарбничка',
      category: catFinance,
      iconData: TablerIcons.pig_money,
      tags: ['накопичення', 'заощадження', 'сейф', 'скарбничка'],
    ),
    const IconItem(
      id: 'coin',
      name: 'Монета',
      category: catFinance,
      iconData: TablerIcons.coin,
      tags: ['дрібні', 'гроші', 'копійки'],
    ),
    const IconItem(
      id: 'receipt',
      name: 'Чек / Рахунок',
      category: catFinance,
      iconData: TablerIcons.receipt,
      tags: ['квитанція', 'чек', 'податки', 'оплата'],
    ),
    const IconItem(
      id: 'report_money',
      name: 'Звіт про доходи',
      category: catFinance,
      iconData: TablerIcons.report_money,
      tags: ['звіт', 'баланс', 'прибуток', 'аудит'],
    ),
    const IconItem(
      id: 'currency_euro',
      name: 'Євро',
      category: catFinance,
      iconData: TablerIcons.currency_euro,
      tags: ['eur', 'євро', 'валюта'],
    ),
    const IconItem(
      id: 'currency_dollar',
      name: 'Долар',
      category: catFinance,
      iconData: TablerIcons.currency_dollar,
      tags: ['usd', 'долар', 'валюта', 'бакси'],
    ),
    const IconItem(
      id: 'currency_bitcoin',
      name: 'Криптовалюта',
      category: catFinance,
      iconData: TablerIcons.currency_bitcoin,
      tags: ['крипта', 'біткоїн', 'btc'],
    ),
    const IconItem(
      id: 'arrows_left_right',
      name: 'Трансфер',
      category: catFinance,
      iconData: TablerIcons.arrows_left_right,
      tags: ['переказ', 'обмін', 'трансфер', 'перекид'],
    ),
    const IconItem(
      id: 'percentage',
      name: 'Відсотки',
      category: catFinance,
      iconData: TablerIcons.percentage,
      tags: ['знижка', 'комісія', 'кешбек', 'відсоток'],
    ),
    const IconItem(
      id: 'scale',
      name: 'Баланс / Ваги',
      category: catFinance,
      iconData: TablerIcons.scale,
      tags: ['юрист', 'податки', 'суд', 'баланс'],
    ),
    const IconItem(
      id: 'lock',
      name: 'Сейф / Захист',
      category: catFinance,
      iconData: TablerIcons.lock,
      tags: ['безпека', 'сейф', 'захист', 'пароль'],
    ),
    const IconItem(
      id: 'chart_pie',
      name: 'Діаграма',
      category: catFinance,
      iconData: TablerIcons.chart_pie,
      tags: ['інвестиції', 'акції', 'частка'],
    ),
    const IconItem(
      id: 'chart_line',
      name: 'Графік зростання',
      category: catFinance,
      iconData: TablerIcons.chart_line,
      tags: ['інвестиції', 'трейдинг', 'ріст'],
    ),
    const IconItem(
      id: 'coin_euro',
      name: 'Монета євро',
      category: catFinance,
      iconData: TablerIcons.coin_euro,
      tags: ['євро', 'монета', 'гроші'],
    ),
    const IconItem(
      id: 'currency_hryvnia',
      name: 'Гривня',
      category: catFinance,
      iconData: TablerIcons.currency_hryvnia,
      tags: ['гривня', 'uah', 'валюта'],
    ),
    const IconItem(
      id: 'receipt_tax',
      name: 'Податки',
      category: catFinance,
      iconData: TablerIcons.receipt_tax,
      tags: ['податок', 'чек'],
    ),
    const IconItem(
      id: 'arrows_exchange',
      name: 'Обмін',
      category: catFinance,
      iconData: TablerIcons.arrows_exchange,
      tags: ['обмін', 'конвертація'],
    ),
    const IconItem(
      id: 'coin_dollar',
      name: 'Монета долар',
      category: catFinance,
      iconData: TablerIcons.coin,
      tags: ['долар', 'монета'],
    ),
    const IconItem(
      id: 'coin_pound',
      name: 'Монета фунт',
      category: catFinance,
      iconData: TablerIcons.coin_pound,
      tags: ['фунт', 'монета'],
    ),
    const IconItem(
      id: 'coin_yen',
      name: 'Монета єна',
      category: catFinance,
      iconData: TablerIcons.coin_yen,
      tags: ['єна', 'монета'],
    ),
    const IconItem(
      id: 'currency_pound',
      name: 'Фунт',
      category: catFinance,
      iconData: TablerIcons.currency_pound,
      tags: ['фунт', 'валюта'],
    ),
    const IconItem(
      id: 'currency_zloty',
      name: 'Злотий',
      category: catFinance,
      iconData: TablerIcons.currency_zloty,
      tags: ['злотий', 'pln'],
    ),
    const IconItem(
      id: 'currency_ethereum',
      name: 'Ethereum',
      category: catFinance,
      iconData: TablerIcons.currency_ethereum,
      tags: ['крипта', 'eth'],
    ),
    const IconItem(
      id: 'receipt_2',
      name: 'Квитанція',
      category: catFinance,
      iconData: TablerIcons.receipt_2,
      tags: ['чек', 'оплата'],
    ),
    const IconItem(
      id: 'receipt_refund',
      name: 'Повернення коштів',
      category: catFinance,
      iconData: TablerIcons.receipt_refund,
      tags: ['кешбек', 'повернення'],
    ),
    const IconItem(
      id: 'businessplan',
      name: 'Бізнес-план',
      category: catFinance,
      iconData: TablerIcons.businessplan,
      tags: ['бюджет', 'план'],
    ),
    const IconItem(
      id: 'trending_up',
      name: 'Зростання',
      category: catFinance,
      iconData: TablerIcons.trending_up,
      tags: ['дохід', 'прибуток'],
    ),
    const IconItem(
      id: 'trending_down',
      name: 'Спад',
      category: catFinance,
      iconData: TablerIcons.trending_down,
      tags: ['витрати', 'збиток'],
    ),
    const IconItem(
      id: 'premium_rights',
      name: 'Преміум',
      category: catFinance,
      iconData: TablerIcons.premium_rights,
      tags: ['підписка', 'vip'],
    ),

    // --- 🛒 ШОПІНГ ТА ПОКУПКИ ---
    const IconItem(
      id: 'shopping_cart',
      name: 'Кошик покупок',
      category: catShopping,
      iconData: TablerIcons.shopping_cart,
      tags: ['магазин', 'покупки', 'супермаркет'],
    ),
    const IconItem(
      id: 'shopping_bag',
      name: 'Пакет / Шопінг',
      category: catShopping,
      iconData: TablerIcons.shopping_bag,
      tags: ['одяг', 'бутік', 'шопінг', 'речі'],
    ),
    const IconItem(
      id: 'basket',
      name: 'Продуктовий кошик',
      category: catShopping,
      iconData: TablerIcons.basket,
      tags: ['базар', 'продукти', 'магазин'],
    ),
    const IconItem(
      id: 'gift',
      name: 'Подарунок',
      category: catShopping,
      iconData: TablerIcons.gift,
      tags: ['свято', 'др', 'день народження', 'презент'],
    ),
    const IconItem(
      id: 'shirt',
      name: 'Одяг',
      category: catShopping,
      iconData: TablerIcons.shirt,
      tags: ['футболка', 'одяг', 'гардероб'],
    ),
    const IconItem(
      id: 'shoe',
      name: 'Взуття',
      category: catShopping,
      iconData: TablerIcons.shoe,
      tags: ['кросівки', 'туфлі', 'взуття'],
    ),
    const IconItem(
      id: 'tag',
      name: 'Цінник / Знижка',
      category: catShopping,
      iconData: TablerIcons.tag,
      tags: ['акція', 'знижки', 'розпродаж'],
    ),
    const IconItem(
      id: 'package',
      name: 'Посилка',
      category: catShopping,
      iconData: TablerIcons.package,
      tags: ['доставка', 'пошта', 'нова пошта', 'амазон', 'amazon'],
    ),
    const IconItem(
      id: 'device_mobile',
      name: 'Смартфон',
      category: catShopping,
      iconData: TablerIcons.device_mobile,
      tags: ['телефон', 'гаджет', 'apple', 'android'],
    ),
    const IconItem(
      id: 'device_laptop',
      name: 'Ноутбук',
      category: catShopping,
      iconData: TablerIcons.device_laptop,
      tags: ['комп\'ютер', 'макбук', 'техніка'],
    ),
    const IconItem(
      id: 'camera',
      name: 'Камера',
      category: catShopping,
      iconData: TablerIcons.camera,
      tags: ['фото', 'відео', 'техніка'],
    ),
    const IconItem(
      id: 'headphones',
      name: 'Навушники',
      category: catShopping,
      iconData: TablerIcons.headphones,
      tags: ['аудіо', 'музика', 'аксесуар'],
    ),
    const IconItem(
      id: 'device_watch',
      name: 'Годинник',
      category: catShopping,
      iconData: TablerIcons.device_watch,
      tags: ['годинник', 'smartwatch', 'аксесуар'],
    ),
    const IconItem(
      id: 'diamond',
      name: 'Ювелірні вироби',
      category: catShopping,
      iconData: TablerIcons.diamond,
      tags: ['коштовності', 'золото', 'прикраси'],
    ),
    const IconItem(
      id: 'hanger',
      name: 'Гардероб',
      category: catShopping,
      iconData: TablerIcons.hanger,
      tags: ['одяг', 'вішак'],
    ),
    const IconItem(
      id: 'discount',
      name: 'Знижка',
      category: catShopping,
      iconData: TablerIcons.discount,
      tags: ['акція', 'розпродаж'],
    ),
    const IconItem(
      id: 'barcode',
      name: 'Штрихкод',
      category: catShopping,
      iconData: TablerIcons.barcode,
      tags: ['товар', 'чек'],
    ),
    const IconItem(
      id: 'sunglasses',
      name: 'Окуляри',
      category: catShopping,
      iconData: TablerIcons.sunglasses,
      tags: ['аксесуари', 'літо'],
    ),
    const IconItem(
      id: 'shopping_cart_plus',
      name: 'Додати в кошик',
      category: catShopping,
      iconData: TablerIcons.shopping_cart_plus,
      tags: ['покупки'],
    ),
    const IconItem(
      id: 't_shirt',
      name: 'Футболка',
      category: catShopping,
      iconData: TablerIcons.shirt,
      tags: ['одяг'],
    ),
    const IconItem(
      id: 'jacket',
      name: 'Куртка',
      category: catShopping,
      iconData: TablerIcons.jacket,
      tags: ['одяг', 'верхній одяг'],
    ),
    const IconItem(
      id: 'crown',
      name: 'Люкс',
      category: catShopping,
      iconData: TablerIcons.crown,
      tags: ['преміум', 'покупки'],
    ),
    const IconItem(
      id: 'perfume',
      name: 'Парфуми',
      category: catShopping,
      iconData: TablerIcons.perfume,
      tags: ['косметика', 'подарунок'],
    ),
    const IconItem(
      id: 'backpack',
      name: 'Рюкзак',
      category: catShopping,
      iconData: TablerIcons.backpack,
      tags: ['сумка', 'навчання'],
    ),
    const IconItem(
      id: 'handbag',
      name: 'Жіноча сумка',
      category: catShopping,
      iconData: TablerIcons.briefcase,
      tags: ['аксесуари'],
    ),
    const IconItem(
      id: 'box',
      name: 'Коробка',
      category: catShopping,
      iconData: TablerIcons.box,
      tags: ['доставка', 'товар'],
    ),
    const IconItem(
      id: 'truck_delivery',
      name: 'Доставка',
      category: catShopping,
      iconData: TablerIcons.truck_delivery,
      tags: ['курʼєр', 'пошта'],
    ),
    const IconItem(
      id: 'shopping_bag_discount',
      name: 'Розпродаж',
      category: catShopping,
      iconData: TablerIcons.discount_2,
      tags: ['знижка'],
    ),

    // --- 🍔 ЇЖА ТА НАПОЇ ---
    const IconItem(
      id: 'tools_kitchen_2',
      name: 'Ресторан / Їжа',
      category: catFood,
      iconData: TablerIcons.tools_kitchen_2,
      tags: ['кафе', 'обід', 'вечеря', 'заклад'],
    ),
    const IconItem(
      id: 'coffee',
      name: 'Кава',
      category: catFood,
      iconData: TablerIcons.coffee,
      tags: ['кав\'ярня', 'чай', 'еспресо', 'лате'],
    ),
    const IconItem(
      id: 'pizza',
      name: 'Піца / Фастфуд',
      category: catFood,
      iconData: TablerIcons.pizza,
      tags: ['фастфуд', 'доставка', 'піца'],
    ),
    const IconItem(
      id: 'apple',
      name: 'Фрукти',
      category: catFood,
      iconData: TablerIcons.apple,
      tags: ['яблуко', 'здорове харчування', 'фрукти'],
    ),
    const IconItem(
      id: 'carrot',
      name: 'Овочі',
      category: catFood,
      iconData: TablerIcons.carrot,
      tags: ['морква', 'овочі', 'зелень'],
    ),
    const IconItem(
      id: 'bread',
      name: 'Хліб / Випічка',
      category: catFood,
      iconData: TablerIcons.bread,
      tags: ['пекарня', 'булочки', 'хліб'],
    ),
    const IconItem(
      id: 'meat',
      name: 'М\'ясо',
      category: catFood,
      iconData: TablerIcons.meat,
      tags: ['стейк', 'м\'ясо', 'шашлик'],
    ),
    const IconItem(
      id: 'fish',
      name: 'Риба / Морепродукти',
      category: catFood,
      iconData: TablerIcons.fish,
      tags: ['риба', 'суші', 'морепродукти'],
    ),
    const IconItem(
      id: 'cheese',
      name: 'Сир',
      category: catFood,
      iconData: TablerIcons.cheese,
      tags: ['молочне', 'сир'],
    ),
    const IconItem(
      id: 'soup',
      name: 'Суп / Гаряче',
      category: catFood,
      iconData: TablerIcons.soup,
      tags: ['борщ', 'суп', 'обід'],
    ),
    const IconItem(
      id: 'candy',
      name: 'Солодощі',
      category: catFood,
      iconData: TablerIcons.candy,
      tags: ['цукерки', 'десерт', 'солодке'],
    ),
    const IconItem(
      id: 'beer',
      name: 'Пиво / Бар',
      category: catFood,
      iconData: TablerIcons.beer,
      tags: ['бар', 'паб', 'алкоголь', 'пиво'],
    ),
    const IconItem(
      id: 'glass',
      name: 'Келих / Вино',
      category: catFood,
      iconData: TablerIcons.glass,
      tags: ['вино', 'коктейль', 'вечірка'],
    ),
    const IconItem(
      id: 'bottle',
      name: 'Напої / Вода',
      category: catFood,
      iconData: TablerIcons.bottle,
      tags: ['вода', 'сік', 'напої'],
    ),
    const IconItem(
      id: 'cup',
      name: 'Напій',
      category: catFood,
      iconData: TablerIcons.cup,
      tags: ['чай', 'кава'],
    ),
    const IconItem(
      id: 'glass_full',
      name: 'Вино / Бар',
      category: catFood,
      iconData: TablerIcons.glass_full,
      tags: ['ресторан', 'вино'],
    ),
    const IconItem(
      id: 'burger',
      name: 'Бургер',
      category: catFood,
      iconData: TablerIcons.burger,
      tags: ['фастфуд', 'їжа'],
    ),
    const IconItem(
      id: 'chef_hat',
      name: 'Кухня',
      category: catFood,
      iconData: TablerIcons.chef_hat,
      tags: ['їжа', 'готування'],
    ),
    const IconItem(
      id: 'milk',
      name: 'Молочне',
      category: catFood,
      iconData: TablerIcons.milk,
      tags: ['продукти', 'молоко'],
    ),
    const IconItem(
      id: 'ice_cream',
      name: 'Морозиво',
      category: catFood,
      iconData: TablerIcons.ice_cream,
      tags: ['десерт', 'солодке'],
    ),
    const IconItem(
      id: 'egg',
      name: 'Яйця',
      category: catFood,
      iconData: TablerIcons.egg,
      tags: ['продукти', 'сніданок'],
    ),
    const IconItem(
      id: 'sausage',
      name: 'Ковбаса / Мʼясо',
      category: catFood,
      iconData: TablerIcons.meat,
      tags: ['продукти'],
    ),
    const IconItem(
      id: 'salad',
      name: 'Салат',
      category: catFood,
      iconData: TablerIcons.salad,
      tags: ['здорова їжа', 'овочі'],
    ),
    const IconItem(
      id: 'lollipop',
      name: 'Солодощі',
      category: catFood,
      iconData: TablerIcons.lollipop,
      tags: ['цукерки', 'діти'],
    ),
    const IconItem(
      id: 'cookie',
      name: 'Печиво',
      category: catFood,
      iconData: TablerIcons.cookie,
      tags: ['випічка', 'десерт'],
    ),
    const IconItem(
      id: 'lemon',
      name: 'Лимон / Цитрус',
      category: catFood,
      iconData: TablerIcons.lemon,
      tags: ['фрукти'],
    ),
    const IconItem(
      id: 'cherry',
      name: 'Ягоди',
      category: catFood,
      iconData: TablerIcons.cherry,
      tags: ['фрукти'],
    ),
    const IconItem(
      id: 'melon',
      name: 'Баштанні',
      category: catFood,
      iconData: TablerIcons.melon,
      tags: ['фрукти'],
    ),
    const IconItem(
      id: 'mushroom',
      name: 'Гриби',
      category: catFood,
      iconData: TablerIcons.mushroom,
      tags: ['продукти'],
    ),
    const IconItem(
      id: 'pepper',
      name: 'Спеції',
      category: catFood,
      iconData: TablerIcons.pepper,
      tags: ['продукти', 'гостре'],
    ),
    const IconItem(
      id: 'teapot',
      name: 'Чайник',
      category: catFood,
      iconData: TablerIcons.teapot,
      tags: ['чай', 'кафе'],
    ),

    // --- 🚗 ТРАНСПОРТ ТА ПОДОРОЖІ ---
    const IconItem(
      id: 'car',
      name: 'Автомобіль',
      category: catTransport,
      iconData: TablerIcons.car,
      tags: ['машина', 'авто', 'ремонт', 'техогляд'],
    ),
    const IconItem(
      id: 'gas_station',
      name: 'Заправка / Пальне',
      category: catTransport,
      iconData: TablerIcons.gas_station,
      tags: ['бензин', 'дизель', 'азс', 'паливо', 'газ'],
    ),
    const IconItem(
      id: 'parking',
      name: 'Паркування',
      category: catTransport,
      iconData: TablerIcons.parking,
      tags: ['паркінг', 'стоянка', 'авто'],
    ),
    const IconItem(
      id: 'bus',
      name: 'Автобус',
      category: catTransport,
      iconData: TablerIcons.bus,
      tags: ['громадський транспорт', 'проїзд'],
    ),
    const IconItem(
      id: 'train',
      name: 'Поїзд / Метро',
      category: catTransport,
      iconData: TablerIcons.train,
      tags: ['залізниця', 'квитки', 'потяг', 'метро'],
    ),
    const IconItem(
      id: 'plane',
      name: 'Літак / Подорожі',
      category: catTransport,
      iconData: TablerIcons.plane,
      tags: ['авіаквитки', 'відпустка', 'подорож'],
    ),
    const IconItem(
      id: 'bike',
      name: 'Велосипед',
      category: catTransport,
      iconData: TablerIcons.bike,
      tags: ['вело', 'спорт', 'прокат'],
    ),
    const IconItem(
      id: 'scooter',
      name: 'Самокат',
      category: catTransport,
      iconData: TablerIcons.scooter,
      tags: ['електросамокат', 'прокат'],
    ),
    const IconItem(
      id: 'luggage',
      name: 'Валіза',
      category: catTransport,
      iconData: TablerIcons.luggage,
      tags: ['поїздка', 'відрядження', 'відпустка'],
    ),
    const IconItem(
      id: 'map_pin',
      name: 'Локація / Таксі',
      category: catTransport,
      iconData: TablerIcons.map_pin,
      tags: ['таксі', 'маршрут', 'поїздка', 'uber', 'bolt'],
    ),
    const IconItem(
      id: 'motorbike',
      name: 'Мотоцикл',
      category: catTransport,
      iconData: TablerIcons.motorbike,
      tags: ['мото', 'транспорт'],
    ),
    const IconItem(
      id: 'ship',
      name: 'Корабель',
      category: catTransport,
      iconData: TablerIcons.ship,
      tags: ['паром', 'подорож'],
    ),
    const IconItem(
      id: 'ticket',
      name: 'Квиток',
      category: catTransport,
      iconData: TablerIcons.ticket,
      tags: ['квиток', 'проїзд'],
    ),
    const IconItem(
      id: 'car_crash',
      name: 'Автосервіс / ДТП',
      category: catTransport,
      iconData: TablerIcons.car_crash,
      tags: ['ремонт', 'страховка'],
    ),
    const IconItem(
      id: 'car_wash',
      name: 'Автомийка',
      category: catTransport,
      iconData: TablerIcons.wash,
      tags: ['авто', 'догляд'],
    ),
    const IconItem(
      id: 'steering_wheel',
      name: 'Кермо',
      category: catTransport,
      iconData: TablerIcons.steering_wheel,
      tags: ['водіння', 'авто'],
    ),
    const IconItem(
      id: 'engine',
      name: 'Двигун / СТО',
      category: catTransport,
      iconData: TablerIcons.engine,
      tags: ['ремонт', 'авто'],
    ),
    const IconItem(
      id: 'tire',
      name: 'Шини',
      category: catTransport,
      iconData: TablerIcons.wheel,
      tags: ['авто', 'сезон'],
    ),
    const IconItem(
      id: 'helicopter',
      name: 'Гелікоптер',
      category: catTransport,
      iconData: TablerIcons.helicopter,
      tags: ['авіа'],
    ),
    const IconItem(
      id: 'rocket',
      name: 'Швидка доставка',
      category: catTransport,
      iconData: TablerIcons.rocket,
      tags: ['швидко'],
    ),
    const IconItem(
      id: 'moped',
      name: 'Мопед',
      category: catTransport,
      iconData: TablerIcons.moped,
      tags: ['доставка', 'транспорт'],
    ),
    const IconItem(
      id: 'sailboat',
      name: 'Яхта / Човен',
      category: catTransport,
      iconData: TablerIcons.sailboat,
      tags: ['відпочинок', 'море'],
    ),
    const IconItem(
      id: 'road',
      name: 'Дорога / Платні траси',
      category: catTransport,
      iconData: TablerIcons.road,
      tags: ['подорож', 'авто'],
    ),
    const IconItem(
      id: 'traffic_lights',
      name: 'Світлофор / Штрафи',
      category: catTransport,
      iconData: TablerIcons.traffic_lights,
      tags: ['пдр', 'штраф'],
    ),
    const IconItem(
      id: 'compass',
      name: 'Компас',
      category: catTransport,
      iconData: TablerIcons.compass,
      tags: ['подорож'],
    ),
    const IconItem(
      id: 'route',
      name: 'Маршрут',
      category: catTransport,
      iconData: TablerIcons.route,
      tags: ['поїздка'],
    ),
    const IconItem(
      id: 'plane_departure',
      name: 'Виліт',
      category: catTransport,
      iconData: TablerIcons.plane_departure,
      tags: ['авіа', 'квиток'],
    ),

    // --- 🏠 ДІМ ТА ПОБУТ ---
    const IconItem(
      id: 'home',
      name: 'Дім / Квартира',
      category: catHome,
      iconData: TablerIcons.home,
      tags: ['квартплата', 'оренда', 'житло', 'дім'],
    ),
    const IconItem(
      id: 'building',
      name: 'Будинок / Офіс',
      category: catHome,
      iconData: TablerIcons.building,
      tags: ['нерухомість', 'будівля'],
    ),
    const IconItem(
      id: 'bolt',
      name: 'Електрика',
      category: catHome,
      iconData: TablerIcons.bolt,
      tags: ['світло', 'комунальні', 'електроенергія'],
    ),
    const IconItem(
      id: 'flame',
      name: 'Газ / Опалення',
      category: catHome,
      iconData: TablerIcons.flame,
      tags: ['тепло', 'комунальні', 'газ'],
    ),
    const IconItem(
      id: 'droplet',
      name: 'Вода',
      category: catHome,
      iconData: TablerIcons.droplet,
      tags: ['водопостачання', 'комунальні', 'вода'],
    ),
    const IconItem(
      id: 'wifi',
      name: 'Інтернет',
      category: catHome,
      iconData: TablerIcons.wifi,
      tags: ['провайдер', 'роутер', 'зв\'язок'],
    ),
    const IconItem(
      id: 'tool',
      name: 'Ремонт / Інструменти',
      category: catHome,
      iconData: TablerIcons.tool,
      tags: ['майстер', 'ремонт', 'побут'],
    ),
    const IconItem(
      id: 'paint',
      name: 'Фарба / Дизайн',
      category: catHome,
      iconData: TablerIcons.paint,
      tags: ['декор', 'ремонт'],
    ),
    const IconItem(
      id: 'bed',
      name: 'Спальня / Готель',
      category: catHome,
      iconData: TablerIcons.bed,
      tags: ['ліжко', 'меблі', 'готель'],
    ),
    const IconItem(
      id: 'armchair',
      name: 'Меблі',
      category: catHome,
      iconData: TablerIcons.armchair,
      tags: ['інтер\'єр', 'диван', 'крісло'],
    ),
    const IconItem(
      id: 'trash',
      name: 'Вивіз сміття',
      category: catHome,
      iconData: TablerIcons.trash,
      tags: ['комунальні', 'послуги'],
    ),
    const IconItem(
      id: 'key',
      name: 'Ключі',
      category: catHome,
      iconData: TablerIcons.key,
      tags: ['оренда', 'замок', 'ключ'],
    ),
    const IconItem(
      id: 'sofa',
      name: 'Вітальня',
      category: catHome,
      iconData: TablerIcons.sofa,
      tags: ['меблі', 'диван'],
    ),
    const IconItem(
      id: 'lamp',
      name: 'Освітлення',
      category: catHome,
      iconData: TablerIcons.lamp,
      tags: ['світло', 'електрика'],
    ),
    const IconItem(
      id: 'wash_machine',
      name: 'Прання',
      category: catHome,
      iconData: TablerIcons.wash,
      tags: ['побут', 'техніка'],
    ),
    const IconItem(
      id: 'fridge',
      name: 'Холодильник',
      category: catHome,
      iconData: TablerIcons.fridge,
      tags: ['техніка', 'кухня'],
    ),
    const IconItem(
      id: 'hammer',
      name: 'Будівництво',
      category: catHome,
      iconData: TablerIcons.hammer,
      tags: ['ремонт', 'майстер'],
    ),
    const IconItem(
      id: 'plant',
      name: 'Рослини',
      category: catHome,
      iconData: TablerIcons.plant,
      tags: ['дім', 'сад'],
    ),
    const IconItem(
      id: 'bath',
      name: 'Ванна',
      category: catHome,
      iconData: TablerIcons.bath,
      tags: ['сантехніка', 'дім'],
    ),
    const IconItem(
      id: 'toilet_paper',
      name: 'Гігієна',
      category: catHome,
      iconData: TablerIcons.toilet_paper,
      tags: ['побут', 'супермаркет'],
    ),
    const IconItem(
      id: 'vacuum_cleaner',
      name: 'Пилосос',
      category: catHome,
      iconData: TablerIcons.vacuum_cleaner,
      tags: ['прибирання', 'техніка'],
    ),
    const IconItem(
      id: 'ironing',
      name: 'Прасування',
      category: catHome,
      iconData: TablerIcons.ironing,
      tags: ['побут'],
    ),
    const IconItem(
      id: 'air_conditioning',
      name: 'Кондиціонер',
      category: catHome,
      iconData: TablerIcons.air_conditioning,
      tags: ['клімат', 'техніка'],
    ),
    const IconItem(
      id: 'microwave',
      name: 'Мікрохвильовка',
      category: catHome,
      iconData: TablerIcons.microwave,
      tags: ['кухня', 'техніка'],
    ),
    const IconItem(
      id: 'door',
      name: 'Двері / Вхід',
      category: catHome,
      iconData: TablerIcons.door,
      tags: ['ремонт', 'дім'],
    ),
    const IconItem(
      id: 'window',
      name: 'Вікна',
      category: catHome,
      iconData: TablerIcons.window,
      tags: ['ремонт', 'дім'],
    ),
    const IconItem(
      id: 'fence',
      name: 'Паркан / Двір',
      category: catHome,
      iconData: TablerIcons.fence,
      tags: ['ділянка', 'дім'],
    ),
    const IconItem(
      id: 'brush',
      name: 'Пензель',
      category: catHome,
      iconData: TablerIcons.brush,
      tags: ['ремонт'],
    ),
    const IconItem(
      id: 'plug',
      name: 'Розетка / Електро',
      category: catHome,
      iconData: TablerIcons.plug,
      tags: ['електрика', 'комуналка'],
    ),

    // --- 💊 ЗДОРОВ'Я ТА КРАСА ---
    const IconItem(
      id: 'heart',
      name: 'Здоров\'я',
      category: catHealth,
      iconData: TablerIcons.heart,
      tags: ['страхування', 'медицина', 'лікування'],
    ),
    const IconItem(
      id: 'pill',
      name: 'Ліки / Аптека',
      category: catHealth,
      iconData: TablerIcons.pill,
      tags: ['таблетки', 'аптека', 'медикаменти'],
    ),
    const IconItem(
      id: 'stethoscope',
      name: 'Лікар',
      category: catHealth,
      iconData: TablerIcons.stethoscope,
      tags: ['консультація', 'клініка', 'лікарня'],
    ),
    const IconItem(
      id: 'dental',
      name: 'Стоматолог',
      category: catHealth,
      iconData: TablerIcons.dental,
      tags: ['зуби', 'дантист', 'стоматологія'],
    ),
    const IconItem(
      id: 'first_aid_kit',
      name: 'Аптечка',
      category: catHealth,
      iconData: TablerIcons.first_aid_kit,
      tags: ['швидка', 'допомога', 'ліки'],
    ),
    const IconItem(
      id: 'barbell',
      name: 'Спортзал / Фітнес',
      category: catHealth,
      iconData: TablerIcons.barbell,
      tags: ['тренування', 'зал', 'спорт'],
    ),
    const IconItem(
      id: 'run',
      name: 'Спорт / Біг',
      category: catHealth,
      iconData: TablerIcons.run,
      tags: ['активність', 'кросівки', 'пробіжка'],
    ),
    const IconItem(
      id: 'scissors',
      name: 'Перукарня / Догляд',
      category: catHealth,
      iconData: TablerIcons.scissors,
      tags: ['стрижка', 'барбершоп', 'краса'],
    ),
    const IconItem(
      id: 'eyeglass',
      name: 'Оптика / Окуляри',
      category: catHealth,
      iconData: TablerIcons.eyeglass,
      tags: ['зір', 'окуляри', 'лінзи'],
    ),
    const IconItem(
      id: 'bandage',
      name: 'Перев\'язка / Догляд',
      category: catHealth,
      iconData: TablerIcons.bandage,
      tags: ['пластир', 'допомога'],
    ),
    const IconItem(
      id: 'swimming',
      name: 'Басейн',
      category: catHealth,
      iconData: TablerIcons.swimming,
      tags: ['спорт', 'плавання'],
    ),
    const IconItem(
      id: 'massage',
      name: 'Масаж / СПА',
      category: catHealth,
      iconData: TablerIcons.massage,
      tags: ['відпочинок', 'спа'],
    ),
    const IconItem(
      id: 'eye',
      name: 'Офтальмолог',
      category: catHealth,
      iconData: TablerIcons.eye,
      tags: ['зір', 'окуляри'],
    ),
    const IconItem(
      id: 'vaccine',
      name: 'Щеплення / Аналізи',
      category: catHealth,
      iconData: TablerIcons.vaccine,
      tags: ['лікарня', 'аналізи'],
    ),
    const IconItem(
      id: 'thermometer',
      name: 'Температура',
      category: catHealth,
      iconData: TablerIcons.thermometer,
      tags: ['ліки', 'хвороба'],
    ),
    const IconItem(
      id: 'wheelchair',
      name: 'Реабілітація',
      category: catHealth,
      iconData: TablerIcons.wheelchair,
      tags: ['медицина'],
    ),
    const IconItem(
      id: 'brain',
      name: 'Психолог / Неврологія',
      category: catHealth,
      iconData: TablerIcons.brain,
      tags: ['здоровʼя'],
    ),
    const IconItem(
      id: 'lungs',
      name: 'Пульмонолог',
      category: catHealth,
      iconData: TablerIcons.lungs,
      tags: ['здоровʼя'],
    ),
    const IconItem(
      id: 'yoga',
      name: 'Йога',
      category: catHealth,
      iconData: TablerIcons.yoga,
      tags: ['фітнес', 'спорт'],
    ),
    const IconItem(
      id: 'bike_sport',
      name: 'Велоспорт',
      category: catHealth,
      iconData: TablerIcons.bike,
      tags: ['спорт', 'пляж'],
    ),
    const IconItem(
      id: 'trophy',
      name: 'Змагання',
      category: catHealth,
      iconData: TablerIcons.trophy,
      tags: ['спорт', 'нагорода'],
    ),
    const IconItem(
      id: 'medal',
      name: 'Медаль',
      category: catHealth,
      iconData: TablerIcons.medal,
      tags: ['спорт'],
    ),
    const IconItem(
      id: 'lip',
      name: 'Косметологія',
      category: catHealth,
      iconData: TablerIcons.mood_smile,
      tags: ['краса'],
    ),
    const IconItem(
      id: 'razor',
      name: 'Барбершоп / Гоління',
      category: catHealth,
      iconData: TablerIcons.razor,
      tags: ['догляд'],
    ),
    const IconItem(
      id: 'droplets',
      name: 'Догляд за шкірою',
      category: catHealth,
      iconData: TablerIcons.droplets,
      tags: ['косметика'],
    ),
    const IconItem(
      id: 'dna',
      name: 'Генетика / Аналізи',
      category: catHealth,
      iconData: TablerIcons.dna,
      tags: ['клініка'],
    ),

    // --- 🎮 РОЗВАГИ ТА МЕДІА ---
    const IconItem(
      id: 'device_gamepad_2',
      name: 'Ігри / PlayStation',
      category: catEntertainment,
      iconData: TablerIcons.device_gamepad_2,
      tags: ['геймінг', 'steam', 'ігри', 'консоль'],
    ),
    const IconItem(
      id: 'movie',
      name: 'Кіно',
      category: catEntertainment,
      iconData: TablerIcons.movie,
      tags: ['фільми', 'кінотеатр', 'попкорн'],
    ),
    const IconItem(
      id: 'device_tv',
      name: 'Телебачення',
      category: catEntertainment,
      iconData: TablerIcons.device_tv,
      tags: ['тб', 'серіали', 'екран'],
    ),
    const IconItem(
      id: 'music',
      name: 'Музика',
      category: catEntertainment,
      iconData: TablerIcons.music,
      tags: ['концерт', 'пісні', 'аудіо'],
    ),
    const IconItem(
      id: 'brand_youtube',
      name: 'YouTube',
      category: catEntertainment,
      iconData: TablerIcons.brand_youtube,
      tags: ['підписка', 'ютуб', 'відео'],
    ),
    const IconItem(
      id: 'brand_netflix',
      name: 'Netflix',
      category: catEntertainment,
      iconData: TablerIcons.brand_netflix,
      tags: ['підписка', 'серіали', 'фільми'],
    ),
    const IconItem(
      id: 'brand_spotify',
      name: 'Spotify',
      category: catEntertainment,
      iconData: TablerIcons.brand_spotify,
      tags: ['музика', 'підписка'],
    ),
    const IconItem(
      id: 'book',
      name: 'Книги / Освіта',
      category: catEntertainment,
      iconData: TablerIcons.book,
      tags: ['література', 'навчання', 'читання'],
    ),
    const IconItem(
      id: 'palette',
      name: 'Творчість / Хобі',
      category: catEntertainment,
      iconData: TablerIcons.palette,
      tags: ['малювання', 'арт', 'дизайн'],
    ),
    const IconItem(
      id: 'ball_football',
      name: 'М\'яч / Матч',
      category: catEntertainment,
      iconData: TablerIcons.ball_football,
      tags: ['футбол', 'стадіон', 'спорт'],
    ),
    const IconItem(
      id: 'ticket_entertainment',
      name: 'Події',
      category: catEntertainment,
      iconData: TablerIcons.ticket,
      tags: ['театр', 'концерт'],
    ),
    const IconItem(
      id: 'tent',
      name: 'Кемпінг',
      category: catEntertainment,
      iconData: TablerIcons.tent,
      tags: ['відпочинок', 'природа'],
    ),
    const IconItem(
      id: 'beach',
      name: 'Відпустка',
      category: catEntertainment,
      iconData: TablerIcons.beach,
      tags: ['море', 'подорож'],
    ),
    const IconItem(
      id: 'headphones_off',
      name: 'Подкасти',
      category: catEntertainment,
      iconData: TablerIcons.microphone,
      tags: ['аудіо', 'запис'],
    ),
    const IconItem(
      id: 'speakerphone',
      name: 'Колонки / Аудіо',
      category: catEntertainment,
      iconData: TablerIcons.volume,
      tags: ['музика'],
    ),
    const IconItem(
      id: 'guitar_pick',
      name: 'Музичні інструменти',
      category: catEntertainment,
      iconData: TablerIcons.music,
      tags: ['хобі', 'музика'],
    ),
    const IconItem(
      id: 'piano',
      name: 'Піаніно',
      category: catEntertainment,
      iconData: TablerIcons.piano,
      tags: ['музика', 'навчання'],
    ),
    const IconItem(
      id: 'vinyl',
      name: 'Вініл / Альбоми',
      category: catEntertainment,
      iconData: TablerIcons.disc,
      tags: ['музика'],
    ),
    const IconItem(
      id: 'video',
      name: 'Відео',
      category: catEntertainment,
      iconData: TablerIcons.video,
      tags: ['кіно', 'youtube'],
    ),
    const IconItem(
      id: 'dice',
      name: 'Настільні ігри',
      category: catEntertainment,
      iconData: TablerIcons.dice,
      tags: ['ігри', 'розваги'],
    ),
    const IconItem(
      id: 'chess',
      name: 'Шахи',
      category: catEntertainment,
      iconData: TablerIcons.chess,
      tags: ['ігри', 'хобі'],
    ),
    const IconItem(
      id: 'puzzle',
      name: 'Пазли',
      category: catEntertainment,
      iconData: TablerIcons.puzzle,
      tags: ['хобі', 'ігри'],
    ),
    const IconItem(
      id: 'cards',
      name: 'Карти / Ігри',
      category: catEntertainment,
      iconData: TablerIcons.cards,
      tags: ['розваги'],
    ),
    const IconItem(
      id: 'sparkles_fun',
      name: 'Фестиваль',
      category: catEntertainment,
      iconData: TablerIcons.confetti,
      tags: ['події'],
    ),

    // --- 💼 РОБОТА ТА СЕРВІСИ ---
    const IconItem(
      id: 'briefcase',
      name: 'Робота / Бізнес',
      category: catWork,
      iconData: TablerIcons.briefcase,
      tags: ['робота', 'кар\'єра', 'бізнес', 'офіс'],
    ),
    const IconItem(
      id: 'school',
      name: 'Навчання / Курси',
      category: catWork,
      iconData: TablerIcons.school,
      tags: ['університет', 'школа', 'курси'],
    ),
    const IconItem(
      id: 'calculator',
      name: 'Калькулятор / Податки',
      category: catWork,
      iconData: TablerIcons.calculator,
      tags: ['розрахунок', 'бухгалтерія', 'податки'],
    ),
    const IconItem(
      id: 'calendar',
      name: 'Календар',
      category: catWork,
      iconData: TablerIcons.calendar,
      tags: ['плани', 'події', 'дати'],
    ),
    const IconItem(
      id: 'mail',
      name: 'Пошта / Зв\'язок',
      category: catWork,
      iconData: TablerIcons.mail,
      tags: ['емейл', 'листи', 'пошта'],
    ),
    const IconItem(
      id: 'phone',
      name: 'Мобільний зв\'язок',
      category: catWork,
      iconData: TablerIcons.phone,
      tags: ['тариф', 'оператор', 'телефон'],
    ),
    const IconItem(
      id: 'file_text',
      name: 'Документи',
      category: catWork,
      iconData: TablerIcons.file_text,
      tags: ['договори', 'нотаріус', 'папери'],
    ),
    const IconItem(
      id: 'cloud',
      name: 'Хмарні сервіси',
      category: catWork,
      iconData: TablerIcons.cloud,
      tags: ['підписка', 'сервер'],
    ),
    const IconItem(
      id: 'printer',
      name: 'Друк',
      category: catWork,
      iconData: TablerIcons.printer,
      tags: ['офіс', 'документи'],
    ),
    const IconItem(
      id: 'file_invoice',
      name: 'Рахунки / Інвойси',
      category: catWork,
      iconData: TablerIcons.file_invoice,
      tags: ['документи', 'бізнес'],
    ),
    const IconItem(
      id: 'certificate',
      name: 'Сертифікація',
      category: catWork,
      iconData: TablerIcons.certificate,
      tags: ['ліцензія', 'освіта'],
    ),
    const IconItem(
      id: 'code',
      name: 'Розробка / ПЗ',
      category: catWork,
      iconData: TablerIcons.code,
      tags: ['софт', 'підписка'],
    ),
    const IconItem(
      id: 'desktop',
      name: 'Компʼютер',
      category: catWork,
      iconData: TablerIcons.device_desktop,
      tags: ['техніка', 'офіс'],
    ),
    const IconItem(
      id: 'keyboard',
      name: 'Клавіатура',
      category: catWork,
      iconData: TablerIcons.keyboard,
      tags: ['техніка'],
    ),
    const IconItem(
      id: 'mouse',
      name: 'Мишка',
      category: catWork,
      iconData: TablerIcons.mouse,
      tags: ['техніка'],
    ),
    const IconItem(
      id: 'server',
      name: 'Сервер / Хостинг',
      category: catWork,
      iconData: TablerIcons.server,
      tags: ['it', 'підписка'],
    ),
    const IconItem(
      id: 'database',
      name: 'База даних',
      category: catWork,
      iconData: TablerIcons.database,
      tags: ['it', 'сервіс'],
    ),
    const IconItem(
      id: 'terminal_2',
      name: 'Розробка',
      category: catWork,
      iconData: TablerIcons.terminal_2,
      tags: ['it', 'код'],
    ),
    const IconItem(
      id: 'brand_github',
      name: 'GitHub',
      category: catWork,
      iconData: TablerIcons.brand_github,
      tags: ['it', 'підписка'],
    ),
    const IconItem(
      id: 'paperclip',
      name: 'Канцелярія',
      category: catWork,
      iconData: TablerIcons.paperclip,
      tags: ['офіс'],
    ),
    const IconItem(
      id: 'notebook',
      name: 'Блокнот',
      category: catWork,
      iconData: TablerIcons.notebook,
      tags: ['офіс', 'навчання'],
    ),
    const IconItem(
      id: 'pen',
      name: 'Ручка / Підпис',
      category: catWork,
      iconData: TablerIcons.pencil,
      tags: ['офіс'],
    ),
    const IconItem(
      id: 'folder',
      name: 'Папка / Документи',
      category: catWork,
      iconData: TablerIcons.folder,
      tags: ['документи'],
    ),
    const IconItem(
      id: 'archive',
      name: 'Архів',
      category: catWork,
      iconData: TablerIcons.archive,
      tags: ['документи'],
    ),
    const IconItem(
      id: 'presentation',
      name: 'Презентація',
      category: catWork,
      iconData: TablerIcons.presentation,
      tags: ['робота', 'бізнес'],
    ),
    const IconItem(
      id: 'chart_bar',
      name: 'Маркетинг / Аналітика',
      category: catWork,
      iconData: TablerIcons.chart_bar,
      tags: ['бізнес'],
    ),
    const IconItem(
      id: 'headset',
      name: 'Підтримка / Кол-центр',
      category: catWork,
      iconData: TablerIcons.headset,
      tags: ['сервіс'],
    ),

    // --- 👶 СІМ'Я ТА ДІТИ ---
    const IconItem(
      id: 'baby_carriage',
      name: 'Коляска / Діти',
      category: catFamily,
      iconData: TablerIcons.baby_carriage,
      tags: ['дитина', 'малюк', 'садок'],
    ),
    const IconItem(
      id: 'mood_smile',
      name: 'Посмішка / Сім\'я',
      category: catFamily,
      iconData: TablerIcons.mood_smile,
      tags: ['щастя', 'радість', 'рідні'],
    ),
    const IconItem(
      id: 'paw',
      name: 'Тварини / Улюбленці',
      category: catFamily,
      iconData: TablerIcons.paw,
      tags: ['лапка', 'кіт', 'пес', 'корм', 'ветеринар'],
    ),
    const IconItem(
      id: 'cat',
      name: 'Кіт',
      category: catFamily,
      iconData: TablerIcons.cat,
      tags: ['котик', 'зоотовари'],
    ),
    const IconItem(
      id: 'dog',
      name: 'Пес',
      category: catFamily,
      iconData: TablerIcons.dog,
      tags: ['собака', 'зоотовари'],
    ),
    const IconItem(
      id: 'balloon',
      name: 'Свято / Повітряна куля',
      category: catFamily,
      iconData: TablerIcons.balloon,
      tags: ['розваги', 'вечірка', 'аніматор'],
    ),
    const IconItem(
      id: 'cake',
      name: 'Торт / Святкування',
      category: catFamily,
      iconData: TablerIcons.cake,
      tags: ['день народження', 'торт'],
    ),
    const IconItem(
      id: 'users',
      name: 'Сімʼя',
      category: catFamily,
      iconData: TablerIcons.users,
      tags: ['родина', 'дім'],
    ),
    const IconItem(
      id: 'cake_party',
      name: 'Свято',
      category: catFamily,
      iconData: TablerIcons.confetti,
      tags: ['день народження', 'свято'],
    ),
    const IconItem(
      id: 'baby_bottle',
      name: 'Дитяче харчування',
      category: catFamily,
      iconData: TablerIcons.baby_bottle,
      tags: ['дитина'],
    ),
    const IconItem(
      id: 'stroller',
      name: 'Коляска',
      category: catFamily,
      iconData: TablerIcons.baby_carriage,
      tags: ['дитина'],
    ),
    const IconItem(
      id: 'backpack_school',
      name: 'Школа',
      category: catFamily,
      iconData: TablerIcons.backpack,
      tags: ['діти', 'навчання'],
    ),
    const IconItem(
      id: 'rollercoaster',
      name: 'Атракціони',
      category: catFamily,
      iconData: TablerIcons.rollercoaster,
      tags: ['діти', 'розваги'],
    ),
    const IconItem(
      id: 'bone',
      name: 'Корм для собак',
      category: catFamily,
      iconData: TablerIcons.bone,
      tags: ['тварини'],
    ),
    const IconItem(
      id: 'fish_pet',
      name: 'Акваріум',
      category: catFamily,
      iconData: TablerIcons.fish,
      tags: ['тварини'],
    ),
    const IconItem(
      id: 'feather',
      name: 'Птахи',
      category: catFamily,
      iconData: TablerIcons.feather,
      tags: ['тварини'],
    ),
    const IconItem(
      id: 'home_heart',
      name: 'Родинний затишок',
      category: catFamily,
      iconData: TablerIcons.home_heart,
      tags: ['сімʼя'],
    ),
    const IconItem(
      id: 'rings',
      name: 'Весілля / Річниця',
      category: catFamily,
      iconData: TablerIcons.rings,
      tags: ['сімʼя', 'свято'],
    ),
    const IconItem(
      id: 'flower',
      name: 'Квіти',
      category: catFamily,
      iconData: TablerIcons.flower,
      tags: ['подарунок', 'сімʼя'],
    ),
    const IconItem(
      id: 'bouquet',
      name: 'Букет',
      category: catFamily,
      iconData: TablerIcons.plant_2,
      tags: ['подарунок'],
    ),
    const IconItem(
      id: 'gift_card',
      name: 'Подарункова картка',
      category: catFamily,
      iconData: TablerIcons.gift_card,
      tags: ['подарунок'],
    ),

    // --- ⭐ РІЗНЕ ТА СИМВОЛИ ---
    const IconItem(
      id: 'star',
      name: 'Зірка / Вибране',
      category: catGeneral,
      iconData: TablerIcons.star,
      tags: ['важливе', 'улюблене', 'зірка'],
    ),
    const IconItem(
      id: 'sparkles',
      name: 'Магія / Нове',
      category: catGeneral,
      iconData: TablerIcons.sparkles,
      tags: ['іскри', 'бонус'],
    ),
    const IconItem(
      id: 'shield',
      name: 'Щит / Страховка',
      category: catGeneral,
      iconData: TablerIcons.shield,
      tags: ['захист', 'страхування', 'гарантія'],
    ),
    const IconItem(
      id: 'help',
      name: 'Питання / Допомога',
      category: catGeneral,
      iconData: TablerIcons.help,
      tags: ['інше', 'невідоме', 'підтримка'],
    ),
    const IconItem(
      id: 'alert_circle',
      name: 'Увага / Штраф',
      category: catGeneral,
      iconData: TablerIcons.alert_circle,
      tags: ['штрафи', 'попередження', 'важливо'],
    ),
    const IconItem(
      id: 'circle_check',
      name: 'Виконано',
      category: catGeneral,
      iconData: TablerIcons.circle_check,
      tags: ['успіх', 'готово'],
    ),
    const IconItem(
      id: 'bookmark',
      name: 'Закладка',
      category: catGeneral,
      iconData: TablerIcons.bookmark,
      tags: ['збережене'],
    ),
    const IconItem(
      id: 'bell',
      name: 'Нагадування',
      category: catGeneral,
      iconData: TablerIcons.bell,
      tags: ['сповіщення'],
    ),
    const IconItem(
      id: 'clock',
      name: 'Час',
      category: catGeneral,
      iconData: TablerIcons.clock,
      tags: ['година', 'таймер'],
    ),
    const IconItem(
      id: 'shield_check',
      name: 'Страхування',
      category: catGeneral,
      iconData: TablerIcons.shield_check,
      tags: ['захист', 'страховка'],
    ),
    const IconItem(
      id: 'dots',
      name: 'Різне',
      category: catGeneral,
      iconData: TablerIcons.dots,
      tags: ['інше'],
    ),
    const IconItem(
      id: 'world',
      name: 'Подорожі / Світ',
      category: catGeneral,
      iconData: TablerIcons.world,
      tags: ['світ', 'міжнародне'],
    ),
    const IconItem(
      id: 'flag',
      name: 'Ціль',
      category: catGeneral,
      iconData: TablerIcons.flag,
      tags: ['мета', 'план'],
    ),
    const IconItem(
      id: 'alert_triangle',
      name: 'Важливо / Штраф',
      category: catGeneral,
      iconData: TablerIcons.alert_triangle,
      tags: ['увага'],
    ),
    const IconItem(
      id: 'info_circle',
      name: 'Інформація',
      category: catGeneral,
      iconData: TablerIcons.info_circle,
      tags: ['інфо'],
    ),
    const IconItem(
      id: 'check',
      name: 'Виконано',
      category: catGeneral,
      iconData: TablerIcons.check,
      tags: ['ок'],
    ),
    const IconItem(
      id: 'x_mark',
      name: 'Скасовано',
      category: catGeneral,
      iconData: TablerIcons.x,
      tags: ['відміна'],
    ),
    const IconItem(
      id: 'umbrella',
      name: 'Страхування / Захист',
      category: catGeneral,
      iconData: TablerIcons.umbrella,
      tags: ['страховка'],
    ),
    const IconItem(
      id: 'sun',
      name: 'Літо / Відпочинок',
      category: catGeneral,
      iconData: TablerIcons.sun,
      tags: ['погода'],
    ),
    const IconItem(
      id: 'snowflake',
      name: 'Зима',
      category: catGeneral,
      iconData: TablerIcons.snowflake,
      tags: ['погода'],
    ),
    const IconItem(
      id: 'moon',
      name: 'Ніч',
      category: catGeneral,
      iconData: TablerIcons.moon,
      tags: ['час'],
    ),
    const IconItem(
      id: 'map',
      name: 'Карта',
      category: catGeneral,
      iconData: TablerIcons.map,
      tags: ['подорож'],
    ),
    const IconItem(
      id: 'pin',
      name: 'Закріплене',
      category: catGeneral,
      iconData: TablerIcons.pin,
      tags: ['мітка'],
    ),
    const IconItem(
      id: 'link',
      name: 'Посилання',
      category: catGeneral,
      iconData: TablerIcons.link,
      tags: ['веб'],
    ),
    const IconItem(
      id: 'qrcode',
      name: 'QR-оплата',
      category: catGeneral,
      iconData: TablerIcons.qrcode,
      tags: ['оплата'],
    ),
    const IconItem(
      id: 'wand',
      name: 'Автоматизація',
      category: catGeneral,
      iconData: TablerIcons.wand,
      tags: ['магія'],
    ),
    const IconItem(
      id: 'infinity',
      name: 'Постійне',
      category: catGeneral,
      iconData: TablerIcons.infinity,
      tags: ['підписка'],
    ),
  ];

  static final Map<String, IconItem> _builtInIconMap = {
    for (final icon in _builtInIcons) icon.id: icon,
  };

  /// Normalizes legacy hyphenated built-in icon IDs (e.g. 'credit-card') to underscore IDs.
  static String normalizeId(String iconId) => iconId.replaceAll('-', '_');

  /// Returns an [IconData] by string ID with smart fallback.
  static IconData getIcon(String? iconId, {IconData fallback = TablerIcons.category}) {
    if (iconId == null || iconId.isEmpty) return fallback;
    return _builtInIconMap[iconId]?.iconData ??
        _builtInIconMap[normalizeId(iconId)]?.iconData ??
        fallback;
  }

  /// Returns [IconItem] by string ID (supports both built-in and custom SVG icons).
  static IconItem? find(String? iconId) {
    if (iconId == null || iconId.isEmpty) return null;
    if (_customIcons.containsKey(iconId)) {
      return _customToItem(_customIcons[iconId]!);
    }
    return _builtInIconMap[iconId] ?? _builtInIconMap[normalizeId(iconId)];
  }

  /// Returns all icons filtered by category name.
  static List<IconItem> getByCategory(String category) {
    return icons.where((i) => i.category == category).toList();
  }

  /// Searches icons by query (in id, name, or tags).
  static List<IconItem> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return icons;
    return icons.where((i) {
      return i.id.toLowerCase().contains(q) ||
          i.name.toLowerCase().contains(q) ||
          i.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  /// Automatically suggests an icon ID for an account or category name.
  static String suggestIconForName(String name) {
    final n = name.toLowerCase();

    // Accounts
    if (n.contains('гаманець') || n.contains('готівка') || n.contains('cash')) return 'wallet';
    if (n.contains('банк') || n.contains('bank') || n.contains('db ') || n.contains('business')) {
      return 'building_bank';
    }
    if (n.contains('скарбничка') || n.contains('piggy')) return 'pig_money';
    if (n.contains('paypal')) return 'credit_card';
    if (n.contains('usd') || n.contains('долар')) return 'currency_dollar';
    if (n.contains('eur') || n.contains('євро')) return 'currency_euro';
    if (n.contains('карт') || n.contains('card')) return 'credit_card';

    // Categories
    if (n.contains('харч') || n.contains('продукт') || n.contains('кауфланд') || n.contains('kaufland')) {
      return 'shopping_cart';
    }
    if (n.contains('обід') || n.contains('кафе') || n.contains('ресторан')) return 'tools_kitchen_2';
    if (n.contains('кава') || n.contains('coffee')) return 'coffee';
    if (n.contains('квартплат') || n.contains('оренд') || n.contains('дім')) return 'home';
    if (n.contains('комунал') || n.contains('електр')) return 'bolt';
    if (n.contains('опален') || n.contains('газ')) return 'flame';
    if (n.contains('вод')) return 'droplet';
    if (n.contains('інтернет') || n.contains('wifi')) return 'wifi';
    if (n.contains('покупк') || n.contains('амазон') || n.contains('amazon')) return 'shopping_bag';
    if (n.contains('підписк') || n.contains('youtube') || n.contains('netflix')) return 'brand_youtube';
    if (n.contains('зп') || n.contains('зарплат') || n.contains('прибуток')) return 'cash';
    if (n.contains('подарунк')) return 'gift';
    if (n.contains('лікуван') || n.contains('лікар') || n.contains('аптек')) return 'pill';
    if (n.contains('страхуван')) return 'heart';
    if (n.contains('авто') || n.contains('машин')) return 'car';
    if (n.contains('паркуван')) return 'parking';
    if (n.contains('ігр') || n.contains('game')) return 'device_gamepad_2';
    if (n.contains('книг') || n.contains('book')) return 'book';
    if (n.contains('школ') || n.contains('навчан')) return 'school';
    if (n.contains('дитин') || n.contains('малюк')) return 'baby_carriage';

    // Transfer Categories
    if (n.contains('трансфер') || n.contains('переказ') || n.contains('перекид') || n.contains('transfer')) {
      return 'arrows_left_right';
    }
    if (n.contains('валют') || n.contains('обмін') || n.contains('exchange')) return 'currency_dollar';
    if (n.contains('готівк') || n.contains('зняття')) return 'cash';
    if (n.contains('поповнен')) return 'credit_card';

    return 'tag';
  }

  /// Exports current catalog to JSON string for user editing.
  static String exportToJson() {
    return const JsonEncoder.withIndent('  ').convert(
      icons.map((e) => e.toJson()).toList(),
    );
  }

  /// Alias for exportToJson
  static String exportCatalogJson() => exportToJson();
}

