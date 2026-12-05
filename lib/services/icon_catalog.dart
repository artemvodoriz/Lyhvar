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
  ];

  static final Map<String, IconItem> _builtInIconMap = {
    for (final icon in _builtInIcons) icon.id: icon,
  };

  /// Returns an [IconData] by string ID with smart fallback.
  static IconData getIcon(String? iconId, {IconData fallback = TablerIcons.category}) {
    if (iconId == null || iconId.isEmpty) return fallback;
    return _builtInIconMap[iconId]?.iconData ?? fallback;
  }

  /// Returns [IconItem] by string ID (supports both built-in and custom SVG icons).
  static IconItem? find(String? iconId) {
    if (iconId == null || iconId.isEmpty) return null;
    if (_customIcons.containsKey(iconId)) {
      return _customToItem(_customIcons[iconId]!);
    }
    return _builtInIconMap[iconId];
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

