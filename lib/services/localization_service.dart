import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service managing application localization loaded from an extensible CSV file.
/// Adding a new language is as simple as adding a column header (e.g. ',pl') in assets/translations.csv.
class LocalizationService extends ChangeNotifier {
  static final LocalizationService instance = LocalizationService._internal();
  factory LocalizationService() => instance;
  LocalizationService._internal() {
    _seedBuiltInFallbacks();
  }

  static const String _prefKey = 'selected_language';
  static const String _defaultLanguage = 'uk';

  String _currentLanguage = _defaultLanguage;
  List<String> _availableLanguages = [_defaultLanguage, 'en'];
  final Map<String, Map<String, String>> _translations = {};
  bool _isLoaded = false;

  String get currentLanguage => _currentLanguage;
  List<String> get availableLanguages => List.unmodifiable(_availableLanguages);
  bool get isLoaded => _isLoaded;

  /// Returns user-friendly display name of a language code.
  String getLanguageDisplayName(String code) {
    final name = _translations[code]?['language_name'];
    if (name != null && name.isNotEmpty) {
      return name;
    }
    switch (code) {
      case 'uk':
        return 'Українська';
      case 'en':
        return 'English';
      default:
        return code.toUpperCase();
    }
  }

  /// Initializes the service: loads preferences and parses assets/translations.csv.
  Future<void> init() async {
    // 1. Load saved language preference
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLang = prefs.getString(_prefKey);
      if (savedLang != null && savedLang.isNotEmpty) {
        _currentLanguage = savedLang;
      }
    } catch (_) {}

    // 2. Parse CSV from assets
    try {
      final csvString = await rootBundle.loadString('assets/translations.csv');
      _parseCsv(csvString);
      if (!_availableLanguages.contains(_currentLanguage)) {
        _currentLanguage = _availableLanguages.isNotEmpty ? _availableLanguages.first : _defaultLanguage;
      }
      _isLoaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('LocalizationService: Notice: reading assets/translations.csv: $e (using fallbacks)');
    }
  }

  /// Parses the CSV string where the first row contains language codes: key,uk,en,...
  void parseCsv(String csvString) => _parseCsv(csvString);

  void _parseCsv(String csvString) {
    final lines = const LineSplitter().convert(csvString);
    if (lines.isEmpty) return;

    final headerTokens = _parseCsvRow(lines.first);
    if (headerTokens.length < 2) return;

    final langCodes = <String>[];
    for (int i = 1; i < headerTokens.length; i++) {
      final code = headerTokens[i].trim();
      if (code.isNotEmpty) {
        langCodes.add(code);
        _translations.putIfAbsent(code, () => {});
      }
    }
    if (langCodes.isNotEmpty) {
      _availableLanguages = langCodes;
    }

    for (int lineIdx = 1; lineIdx < lines.length; lineIdx++) {
      final line = lines[lineIdx].trim();
      if (line.isEmpty) continue;
      final tokens = _parseCsvRow(line);
      if (tokens.isEmpty) continue;
      final key = tokens.first.trim();
      if (key.isEmpty) continue;

      for (int i = 1; i < tokens.length && i <= langCodes.length; i++) {
        final lang = langCodes[i - 1];
        _translations[lang]![key] = tokens[i].trim().replaceAll(r'\n', '\n');
      }
    }
  }

  /// Parses a CSV row with support for double-quoted fields.
  List<String> _parseCsvRow(String line) {
    final tokens = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        tokens.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    tokens.add(buffer.toString());
    return tokens;
  }

  /// Switches active language and notifies listeners.
  Future<void> setLanguage(String code) async {
    if (_currentLanguage == code) return;
    _currentLanguage = code;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, code);
    } catch (_) {}
    notifyListeners();
  }

  /// Translates key for current language with fallback to Ukrainian, English, or key.
  String tr(String key, {Map<String, String>? params}) {
    String value = _translations[_currentLanguage]?[key] ??
        _translations[_defaultLanguage]?[key] ??
        _translations['en']?[key] ??
        key;

    if (params != null) {
      params.forEach((paramKey, paramVal) {
        value = value.replaceAll('{$paramKey}', paramVal);
      });
    }
    return value;
  }

  /// Default seed fallbacks ensuring safe instant rendering before async I/O.
  void _seedBuiltInFallbacks() {
    _translations['uk'] = {
      'app_name': 'Лихвар',
      'app_subtitle': 'Особистий бюджет',
      'section_main': 'Головне',
      'menu_accounts': 'Рахунки',
      'menu_categories': 'Категорії',
      'menu_charts': 'Графіки',
      'section_settings': 'Налаштування',
      'menu_select_folder': 'Обрати папку даних',
      'menu_refresh_data': 'Оновити дані',
      'menu_select_language': 'Обрати мову',
      'language_name': 'Українська',
      'data_refreshed': 'Дані оновлено з файлів',
      'select_language_title': 'Обрати мову',
      'cancel': 'Скасувати',
      'save': 'Зберегти',
      'close': 'Закрити',
      'delete': 'Видалити',
      'edit': 'Редагувати',
      'add': 'Додати',
      'create': 'Створити',
      'reset': 'Скинути',
      'search': 'Пошук',
      'back': 'Назад',
      'all': 'Всі',
      'today': 'Сьогодні',
      'yesterday': 'Вчора',
      'month_1': 'Січень',
      'month_2': 'Лютий',
      'month_3': 'Березень',
      'month_4': 'Квітень',
      'month_5': 'Травень',
      'month_6': 'Червень',
      'month_7': 'Липень',
      'month_8': 'Серпень',
      'month_9': 'Вересень',
      'month_10': 'Жовтень',
      'month_11': 'Листопад',
      'month_12': 'Грудень',
      'month_gen_1': 'січня',
      'month_gen_2': 'лютого',
      'month_gen_3': 'березня',
      'month_gen_4': 'квітня',
      'month_gen_5': 'травня',
      'month_gen_6': 'червня',
      'month_gen_7': 'липня',
      'month_gen_8': 'серпня',
      'month_gen_9': 'вересня',
      'month_gen_10': 'жовтня',
      'month_gen_11': 'листопада',
      'month_gen_12': 'грудня',
      'month_short_1': 'Січ',
      'month_short_2': 'Лют',
      'month_short_3': 'Бер',
      'month_short_4': 'Кві',
      'month_short_5': 'Тра',
      'month_short_6': 'Чер',
      'month_short_7': 'Лип',
      'month_short_8': 'Сер',
      'month_short_9': 'Вер',
      'month_short_10': 'Жов',
      'month_short_11': 'Лис',
      'month_short_12': 'Гру',
      'net_profit': 'Чистий прибуток',
      'total_balance': 'Загальний баланс',
      'balance': 'Баланс',
      'expenses': 'Витрати',
      'income': 'Прибутки',
      'incomes': 'Прибутки',
      'expense': 'Витрата',
      'income_single': 'Прибуток',
      'transfers': 'Трансфери',
      'all_operations': 'Всі операції',
      'new_expense': 'Нова витрата',
      'new_income': 'Новий прибуток',
      'edit_expense': 'Редагувати витрату',
      'edit_income': 'Редагувати прибуток',
      'edit_transfer': 'Редагувати трансфер',
      'transfer_step1_title': 'Трансфер (Крок 1: Звідки)',
      'transfer_step2_title': 'Трансфер (Крок 2: Куди)',
      'save_changes': 'Зберегти зміни',
      'record_expense': 'Записати витрату',
      'record_income': 'Записати прибуток',
      'record_transfer': 'Записати трансфер',
      'transfer_step1_next': 'Далі - Обрати рахунок отримувач',
      'add_expense_tooltip': 'Додати витрату',
      'add_income_tooltip': 'Додати прибуток',
      'add_transfer_tooltip': 'Додати трансфер',
      'delete_tx_confirm': 'Видалити запис?',
      'delete_transfer_confirm': 'Видалити трансфер?',
      'select_account': 'Оберіть рахунок',
      'select_category': 'Оберіть категорію',
      'select_subcat': 'Оберіть підкатегорію',
      'select_transfer_type': 'Оберіть тип переказу',
      'from_label': 'Звідки:',
      'to_label': 'Куди:',
      'transfer_type_label': 'Тип переказу:',
      'without_account': '(без рахунку)',
      'note': 'Нотатка',
      'add_note': 'Додати нотатку',
      'same_account_error': 'Рахунки «Звідки» та «Куди» не можуть бути однаковими',
      'add_account': 'Додати рахунок',
      'new_account': 'Новий рахунок',
      'edit_account': 'Редагувати рахунок',
      'delete_account_confirm': 'Видалити рахунок?',
      'account_name': 'Назва рахунку',
      'account_currency': 'Валюта рахунку',
      'initial_balance': 'Початковий баланс',
      'no_accounts_found': 'Рахунків не знайдено',
      'account_created': 'Рахунок успішно створено',
      'account_saved': 'Рахунок успішно збережено',
      'account_exists': 'Рахунок з такою назвою вже існує',
      'enter_name': 'Введіть назву',
      'create_expense_category': 'Створити витрату',
      'create_income_category': 'Створити прибуток',
      'new_expense_category': 'Нова категорія витрат',
      'new_income_category': 'Нова категорія прибутку',
      'add_category': 'Додати категорію',
      'edit_category': 'Редагувати категорію',
      'delete_category_confirm': 'Видалити категорію?',
      'category_name': 'Назва категорії',
      'category_prefix': 'Категорія',
      'add_subcategory': 'Додати підкатегорію',
      'edit_subcategory': 'Редагувати підкатегорію',
      'subcategory_name': 'Назва підкатегорії',
      'subcategory_prefix': 'Підкатегорія',
      'no_categories_found': 'Категорій не знайдено',
      'choose_icon': 'Обрати іконку',
      'accounts_management': 'Керування рахунками',
      'categories_management': 'Категорії',
      'charts_and_analytics': 'Графіки та аналітика',
      'annual_dynamics': 'Динаміка за рік',
      'expense_structure': 'Структура витрат',
      'no_expenses_month': 'У цьому місяці немає витрат',
      'total_expenses': 'Всього витрат',
      'select_year': 'Оберіть рік',
      'select_month': 'Оберіть місяць',
      'previous_year': 'Попередній рік',
      'next_year': 'Наступний рік',
      'previous_month': 'Попередній місяць',
      'next_month': 'Наступний місяць',
      'settings_title': 'Налаштування',
      'data_folder_title': 'Папка даних',
      'folder_path_label': 'Шлях до робочої папки',
      'reset_to_default': 'Скинути за замовчуванням',
      'save_and_apply': 'Зберегти та застосувати',
      'no_transactions': 'Немає записів',
      'menu_tooltip': 'Меню',
      'transfer_type_funds': 'Трансфер коштів',
      'transfer_type_exchange': 'Обмін валют',
      'transfer_type_topup': 'Поповнення рахунку',
      'transfer_type_withdrawal': 'Отримання готівки',
      'search_hint_home': 'Пошук транзакцій, категорій чи нотаток...',
      'choose_date': 'Оберіть дату',
      'no_transactions_filter': 'Немає операцій за вибраним фільтром',
      'select_expense_category': 'Оберіть категорію витрат',
      'select_income_category': 'Оберіть категорію прибутку',
      'without_subcat': '(Без підкат.)',
      'add_category_tile': 'Додати категорію',
      'add_subcategory_tile': 'Додати підкатегорію',
      'new_subcategory': 'Нова підкатегорія',
      'comment': 'Коментар',
      'comment_transfer': 'Коментар до трансферу',
      'enter_comment': 'Введіть коментар...',
      'done': 'Готово',
      'select_account_from': 'Оберіть рахунок (Звідки)',
      'select_account_to': 'Оберіть рахунок (Куди)',
      'without_account_card': 'Без рахунку (-)',
      'without_account_desc': 'Кошти списуються без зарахування на інший рахунок',
      'account_not_selected': 'Рахунок не обрано',
      'without_crediting': 'Без зарахування (-)',
      'previous_day': 'Попередній день',
      'next_day': 'Наступний день',
      'delete_record_tooltip': 'Видалити запис',
      'delete_transfer_tooltip': 'Видалити трансфер',
      'transfer_step1_edit': 'Редагувати трансфер (Крок 1)',
      'transfer_step2_edit': 'Редагувати трансфер (Крок 2)',
      'folder_storage_settings': 'Надати дозвіл на файли (Settings)',
      'folder_pick_android': 'Обрати наявну папку через Android Files',
      'folder_create_new': 'Створити нову чисту папку для даних',
      'folder_manual_settings': 'Папка вручну та налаштування',
      'new_database': 'Нова база даних',
      'new_database_prompt': 'Оберіть, де створити нову чисту папку з даними:',
      'in_app_storage': "У внутрішній пам'яті додатку",
      'pick_folder_system': 'Обрати папку в системі',
      'access_error': 'Помилка доступу до записів',
      'select_or_create_folder': 'Оберіть або створіть папку для даних',
      'app_clean_intro': 'Додаток чистий і не містить ваших особистих даних. Оберіть наявну папку з вашими .md файлами або створіть нову порожню базу:',
      'need_permission_settings': 'Потрібен дозвіл на доступ до всіх файлів для цієї папки у налаштуваннях Android.',
      'enter_valid_number': 'Введіть коректне число',
      'update_account_name_in_history': 'Оновити назву рахунку також у всіх записах файлів (.md)',
      'update_account_history_desc': 'Оновлює баланси, трансфери та транзакції по всій історії.',
      'auto_saved_hint': 'Зміни автоматично збережуться в accounts.json та .md файлах.',
      'account_deleted': 'Рахунок «{name}» видалено зі списку.',
      'updating_history': 'Оновлюю історію...',
      'subcategory_updated': 'Підкатегорію успішно оновлено.',
      'add_subcategory_to': 'Додати підкатегорію до «{category}»',
      'subcategory_exists': 'Така підкатегорія вже існує',
      'subcategory_added': 'Підкатегорію «{sub}» додано до «{cat}».',
      'category_deleted': 'Категорію «{name}» видалено зі списку.',
      'delete_subcategory_confirm': 'Видалити підкатегорію?',
      'subcat_deleted_list': 'Підкатегорію «{sub}» видалено зі списку.',
      'no_income_categories_found': 'Категорій прибутків не знайдено',
      'no_expense_categories_found': 'Категорій витрат не знайдено',
      'edit_category_tooltip': 'Редагувати категорію (назву, іконку, колір)',
      'delete_category_tooltip': 'Видалити категорію зі списку',
      'tap_to_edit_subcat': 'Натисніть, щоб змінити назву чи іконку',
      'data_folder_desc': 'Вкажіть локальну папку, де зберігатимуться всі файли для роботи: помісячні звіти (.md), categories.json та accounts.json.',
      'pick_via_android_files': 'Обрати через додаток Файли Android',
      'pick_system_folder_tooltip': 'Обрати папку в системі',
      'clear_tooltip': 'Очистити',
      'default_folder_label': 'За замовчуванням (budget_data)',
      'current_data_status': 'Поточний стан даних:',
      'categories_file_found': 'categories.json знайдено',
      'categories_file_auto': 'categories.json буде створено автоматично',
      'accounts_file_found': 'accounts.json знайдено',
      'accounts_file_auto': 'accounts.json буде створено автоматично',
      'specify_folder_path': 'Вкажіть шлях до папки',
      'folder_reset_failed': 'Не вдалося скинути папку',
      'folder_switch_failed': 'Не вдалося перемкнути папку даних',
      'optional': "необов'язково",
      'current_account_label': 'Поточний рахунок',
      'current_category_label': 'Поточна категорія',
      'new_account_name': 'Нова назва рахунку',
      'reset': 'Скинути',
      'choose_icon': 'Обрати іконку',
      'add': 'Додати',
      'select': 'Обрати',
      'delete_account': 'Видалити рахунок',
      'delete_category': 'Видалити категорію',
      'delete_subcategory': 'Видалити підкатегорію',
      'error_prefix': 'Помилка: ',
      'error_loading_settings': 'Помилка завантаження налаштувань',
      'error_creating_account': 'Помилка створення рахунку',
      'error_saving_account': 'Помилка збереження рахунку',
      'error_saving_category': 'Помилка збереження',
      'error_updating_subcategory': 'Помилка оновлення',
      'category_updated': 'Категорію успішно оновлено.',
      'clear_all_subcats_old_records': 'Очистити всі підкатегорії у старих записах',
      'current_subcategories': 'Поточні підкатегорії: {subs}',
      'category_rename_info': 'Зміна назви автоматично оновиться в categories.json та у всіх файлах (.md).',
      'updating_files_history': 'Оновлюю історію файлів...',
      'subcategory_rename_info': 'Зміна назви автоматично оновиться у всіх .md файлах та списку категорій.',
      'charts_analytics': 'Графіки та аналітика',
      'previous_year': 'Попередній рік',
      'next_year': 'Наступний рік',
      'select_year': 'Оберіть рік',
      'year_dynamics': 'Динаміка за рік',
      'net_profit': 'Чистий прибуток',
      'expense_structure': 'Структура витрат',
      'no_expenses_this_month': 'У цьому місяці немає витрат',
      'total_expenses': 'Всього витрат',
      'previous_month': 'Попередній місяць',
      'next_month': 'Наступний місяць',
      'data_folder_title': 'Папка даних',
      'working_folder_path': 'Шлях до робочої папки',
      'months_found_count': 'Знайдено місяців (.md): {count}',
      'reset_to_default': 'Скинути за замовчуванням',
      'save_and_apply': 'Зберегти та застосувати',
      'initial_balance_on': 'Початковий баланс на {month}',
      'initial_balance_optional': "Початковий баланс (необов'язково)",
      'account_updated_records': 'Рахунок оновлено: змінено {records} записів у {files} файлах.',
      'account_balance_updated': 'Баланс рахунку оновлено в файлі {file}.md',
      'select_icon': 'Оберіть іконку',
      'no_svg_icons_yet': 'Ще немає доданих SVG іконок',
      'nothing_found': 'Нічого не знайдено',
      'add_svg_icon': 'Додати свою іконку',
      'svg_url_or_code': 'Адреса (URL) або код SVG:',
      'paste': 'Вставити',
      'svg_input_hint': 'URL або код SVG',
      'save_icon': 'Зберегти іконку',
      'delete_svg_icon_confirm': 'Видалити SVG іконку?',
      'svg_icon_added': 'SVG іконку "{name}" успішно додано!',
      'cat_all': 'Всі',
      'cat_custom_svg': 'Мої SVG',
      'cat_finance': 'Фінанси',
      'cat_shopping': 'Шопінг',
      'cat_food': 'Їжа та напої',
      'cat_transport': 'Транспорт',
      'cat_home': 'Дім та побут',
      'cat_health': "Здоров'я та краса",
      'cat_entertainment': 'Розваги та медіа',
      'cat_work': 'Робота та сервіси',
      'cat_family': "Сім'я та діти",
      'cat_general': 'Різне та символи',
      'Всі': 'Всі',
      'Мої SVG': 'Мої SVG',
      'Фінанси': 'Фінанси',
      'Шопінг': 'Шопінг',
      'Їжа та напої': 'Їжа та напої',
      'Транспорт': 'Транспорт',
      'Дім та побут': 'Дім та побут',
      "Здоров'я та краса": "Здоров'я та краса",
      'Розваги та медіа': 'Розваги та медіа',
      'Робота та сервіси': 'Робота та сервіси',
      "Сім'я та діти": "Сім'я та діти",
      'Різне та символи': 'Різне та символи',
      'category': 'Категорія',
      'create_default_folder': 'Створити дефолтну папку',
      'pick_folder_on_device': 'Обрати папку на пристрої',
      'select_or_create_folder_desc': 'Оберіть папку на пристрої або створіть чисту за замовчуванням.',
      'category_transactions': 'Операції категорії',
      'records_count': '{count} записів',
      'credit_installment': 'Кредит',
      'standard_account': 'Звичайний',
      'account_type': 'Тип рахунку',
      'account_subtype': 'Вид рахунку',
      'account_type_card': 'Банк',
      'account_type_bank': 'Банк',
      'account_type_cash': 'Готівка',
      'account_type_payment_system': 'Платіжна система',
      'total_credit_amount': 'Повна сума кредиту',
      'monthly_payment_hint': 'Бажаний щомісячний платіж',
      'initial_paid_amount': "Вже сплачено раніше (необов'язково)",
      'remaining_short': 'Залишок',
      'remaining_debt': 'Залишок боргу',
      'payment_for_account': 'Виплата за {name}',
      'source_account': 'Списати з рахунку',
      'credit_badge': 'Кредит',
      'credit_paid_congrats': '🎉 Кредит за «{name}» повністю виплачено!',
      'archive_credit_account': 'Архівувати цей кредит',
      'archived_badge': 'Архів',
      'credit_auto_category_hint': 'Категорія підставляється автоматично для виплат за кредитом',
      'account_types_info_title': 'Типи рахунків',
      'account_types_standard_group': 'Звичайні рахунки',
      'account_types_standard_subtitle': 'власні кошти',
      'account_types_credit_group': 'Кредитні рахунки',
      'account_types_credit_subtitle': "фінансові зобов'язання",
      'account_type_bank_desc': 'Картки, розрахункові та ощадні рахунки у банках.',
      'account_type_cash_desc': 'Паперові гроші та монети (у гаманці, сейфі тощо).',
      'account_type_payment_system_desc': 'Гаманці в онлайн-сервісах (PayPal, Payoneer, Klarna, Revolut, Wise тощо).',
      'account_types_standard_note': 'Кошти на звичайних рахунках формують ваш поточний загальний капітал.',
      'account_type_credit_desc': 'Кредити, розстрочки або позики з визначеною сумою боргу та щомісячним платежем.',
      'account_types_credit_note': 'Переказ на кредитний рахунок вважається погашенням боргу та зменшує залишок заборгованості.',
      'got_it': 'Зрозуміло',
      'archive_account': 'Архівувати',
      'archive_account_confirm': 'Архівувати рахунок?',
      'account_archived': 'Рахунок «{name}» архівовано',
      'unarchive_account': 'Розархівувати',
      'unarchive_account_confirm': 'Розархівувати рахунок?',
      'account_unarchived': 'Рахунок «{name}» розархівовано',
      'archived_accounts': 'Архівні рахунки',
      'no_archived_accounts': 'Немає архівних рахунків',
    };
    _translations['en'] = {
      'app_name': 'Lyhvar',
      'app_subtitle': 'Personal Budget',
      'section_main': 'Main',
      'menu_accounts': 'Accounts',
      'menu_categories': 'Categories',
      'menu_charts': 'Charts',
      'section_settings': 'Settings',
      'menu_select_folder': 'Select Data Folder',
      'menu_refresh_data': 'Refresh Data',
      'menu_select_language': 'Select Language',
      'language_name': 'English',
      'data_refreshed': 'Data refreshed from files',
      'select_language_title': 'Select Language',
      'cancel': 'Cancel',
      'save': 'Save',
      'close': 'Close',
      'delete': 'Delete',
      'edit': 'Edit',
      'add': 'Add',
      'create': 'Create',
      'reset': 'Reset',
      'search': 'Search',
      'back': 'Back',
      'all': 'All',
      'today': 'Today',
      'yesterday': 'Yesterday',
      'month_1': 'January',
      'month_2': 'February',
      'month_3': 'March',
      'month_4': 'April',
      'month_5': 'May',
      'month_6': 'June',
      'month_7': 'July',
      'month_8': 'August',
      'month_9': 'September',
      'month_10': 'October',
      'month_11': 'November',
      'month_12': 'December',
      'month_gen_1': 'January',
      'month_gen_2': 'February',
      'month_gen_3': 'March',
      'month_gen_4': 'April',
      'month_gen_5': 'May',
      'month_gen_6': 'June',
      'month_gen_7': 'July',
      'month_gen_8': 'August',
      'month_gen_9': 'September',
      'month_gen_10': 'October',
      'month_gen_11': 'November',
      'month_gen_12': 'December',
      'month_short_1': 'Jan',
      'month_short_2': 'Feb',
      'month_short_3': 'Mar',
      'month_short_4': 'Apr',
      'month_short_5': 'May',
      'month_short_6': 'Jun',
      'month_short_7': 'Jul',
      'month_short_8': 'Aug',
      'month_short_9': 'Sep',
      'month_short_10': 'Oct',
      'month_short_11': 'Nov',
      'month_short_12': 'Dec',
      'net_profit': 'Net Profit',
      'total_balance': 'Total Balance',
      'balance': 'Balance',
      'expenses': 'Expenses',
      'income': 'Income',
      'incomes': 'Income',
      'expense': 'Expense',
      'income_single': 'Income',
      'transfers': 'Transfers',
      'all_operations': 'All Operations',
      'new_expense': 'New Expense',
      'new_income': 'New Income',
      'edit_expense': 'Edit Expense',
      'edit_income': 'Edit Income',
      'edit_transfer': 'Edit Transfer',
      'transfer_step1_title': 'Transfer (Step 1: From)',
      'transfer_step2_title': 'Transfer (Step 2: To)',
      'save_changes': 'Save Changes',
      'record_expense': 'Record Expense',
      'record_income': 'Record Income',
      'record_transfer': 'Record Transfer',
      'transfer_step1_next': 'Next - Choose Destination Account',
      'add_expense_tooltip': 'Add Expense',
      'add_income_tooltip': 'Add Income',
      'add_transfer_tooltip': 'Add Transfer',
      'delete_tx_confirm': 'Delete record?',
      'delete_transfer_confirm': 'Delete transfer?',
      'select_account': 'Select account',
      'select_category': 'Select category',
      'select_subcat': 'Select subcategory',
      'select_transfer_type': 'Select transfer type',
      'from_label': 'From:',
      'to_label': 'To:',
      'transfer_type_label': 'Transfer type:',
      'without_account': '(no account)',
      'note': 'Note',
      'add_note': 'Add note',
      'same_account_error': 'Source and Destination accounts cannot be the same',
      'add_account': 'Add Account',
      'new_account': 'New Account',
      'edit_account': 'Edit Account',
      'delete_account_confirm': 'Delete account?',
      'account_name': 'Account Name',
      'account_currency': 'Account Currency',
      'initial_balance': 'Opening Balance',
      'no_accounts_found': 'No accounts found',
      'account_created': 'Account successfully created',
      'account_saved': 'Account successfully saved',
      'account_exists': 'An account with this name already exists',
      'enter_name': 'Enter name',
      'create_expense_category': 'Create Expense',
      'create_income_category': 'Create Income',
      'new_expense_category': 'New Expense Category',
      'new_income_category': 'New Income Category',
      'add_category': 'Add Category',
      'edit_category': 'Edit Category',
      'delete_category_confirm': 'Delete category?',
      'category_name': 'Category Name',
      'category_prefix': 'Category',
      'add_subcategory': 'Add Subcategory',
      'edit_subcategory': 'Edit Subcategory',
      'subcategory_name': 'Subcategory Name',
      'subcategory_prefix': 'Subcategory',
      'no_categories_found': 'No categories found',
      'choose_icon': 'Choose icon',
      'accounts_management': 'Accounts Management',
      'categories_management': 'Categories',
      'charts_and_analytics': 'Charts & Analytics',
      'annual_dynamics': 'Annual Trend',
      'expense_structure': 'Expense Breakdown',
      'no_expenses_month': 'No expenses this month',
      'total_expenses': 'Total Expenses',
      'select_year': 'Select Year',
      'select_month': 'Select Month',
      'previous_year': 'Previous Year',
      'next_year': 'Next Year',
      'previous_month': 'Previous Month',
      'next_month': 'Next Month',
      'settings_title': 'Settings',
      'data_folder_title': 'Data Folder',
      'folder_path_label': 'Working folder path',
      'reset_to_default': 'Reset to default',
      'save_and_apply': 'Save & Apply',
      'no_transactions': 'No transactions',
      'menu_tooltip': 'Menu',
      'transfer_type_funds': 'Fund Transfer',
      'transfer_type_exchange': 'Currency Exchange',
      'transfer_type_topup': 'Account Top-up',
      'transfer_type_withdrawal': 'Cash Withdrawal',
      'search_hint_home': 'Search transactions, categories or notes...',
      'choose_date': 'Choose date',
      'no_transactions_filter': 'No operations for selected filter',
      'select_expense_category': 'Select expense category',
      'select_income_category': 'Select income category',
      'without_subcat': '(No subcat.)',
      'add_category_tile': 'Add category',
      'add_subcategory_tile': 'Add subcategory',
      'new_subcategory': 'New Subcategory',
      'comment': 'Comment',
      'comment_transfer': 'Transfer comment',
      'enter_comment': 'Enter comment...',
      'done': 'Done',
      'select_account_from': 'Select account (From)',
      'select_account_to': 'Select account (To)',
      'without_account_card': 'Without account (-)',
      'without_account_desc': 'Funds are deducted without crediting another account',
      'account_not_selected': 'Account not selected',
      'without_crediting': 'Without crediting (-)',
      'previous_day': 'Previous Day',
      'next_day': 'Next Day',
      'delete_record_tooltip': 'Delete record',
      'delete_transfer_tooltip': 'Delete transfer',
      'transfer_step1_edit': 'Edit transfer (Step 1)',
      'transfer_step2_edit': 'Edit transfer (Step 2)',
      'folder_storage_settings': 'Grant files permission (Settings)',
      'folder_pick_android': 'Pick existing folder via Android Files',
      'folder_create_new': 'Create new clean data folder',
      'folder_manual_settings': 'Manual folder & settings',
      'new_database': 'New Database',
      'new_database_prompt': 'Choose where to create a new clean data folder:',
      'in_app_storage': 'In app internal storage',
      'pick_folder_system': 'Pick folder in system',
      'access_error': 'Record access error',
      'select_or_create_folder': 'Select or create data folder',
      'app_clean_intro': 'The app is clean and does not contain personal data. Choose an existing folder with your .md files or create a new empty database:',
      'need_permission_settings': 'All files access permission for this folder is required in Android settings.',
      'enter_valid_number': 'Enter a valid number',
      'update_account_name_in_history': 'Update account name in all file records (.md)',
      'update_account_history_desc': 'Updates balances, transfers, and transactions across entire history.',
      'auto_saved_hint': 'Changes will automatically save in accounts.json and .md files.',
      'account_deleted': 'Account «{name}» removed from list.',
      'updating_history': 'Updating history...',
      'subcategory_updated': 'Subcategory successfully updated.',
      'add_subcategory_to': 'Add subcategory to «{category}»',
      'subcategory_exists': 'This subcategory already exists',
      'subcategory_added': 'Subcategory «{sub}» added to «{cat}».',
      'category_deleted': 'Category «{name}» removed from list.',
      'delete_subcategory_confirm': 'Delete subcategory?',
      'subcat_deleted_list': 'Subcategory «{sub}» removed from list.',
      'no_income_categories_found': 'No income categories found',
      'no_expense_categories_found': 'No expense categories found',
      'edit_category_tooltip': 'Edit category (name, icon, color)',
      'delete_category_tooltip': 'Delete category from list',
      'tap_to_edit_subcat': 'Tap to edit name or icon',
      'data_folder_desc': 'Specify a local folder where all working files are stored: monthly reports (.md), categories.json, and accounts.json.',
      'pick_via_android_files': 'Choose via Android Files app',
      'pick_system_folder_tooltip': 'Choose folder in system',
      'clear_tooltip': 'Clear',
      'default_folder_label': 'Default (budget_data)',
      'current_data_status': 'Current data status:',
      'categories_file_found': 'categories.json found',
      'categories_file_auto': 'categories.json will be created automatically',
      'accounts_file_found': 'accounts.json found',
      'accounts_file_auto': 'accounts.json will be created automatically',
      'specify_folder_path': 'Specify folder path',
      'folder_reset_failed': 'Failed to reset folder',
      'folder_switch_failed': 'Failed to switch data folder',
      'optional': 'optional',
      'current_account_label': 'Current account',
      'current_category_label': 'Current category',
      'new_account_name': 'New Account Name',
      'reset': 'Reset',
      'choose_icon': 'Choose icon',
      'add': 'Add',
      'select': 'Select',
      'delete_account': 'Delete account',
      'delete_category': 'Delete category',
      'delete_subcategory': 'Delete subcategory',
      'error_prefix': 'Error: ',
      'error_loading_settings': 'Error loading settings',
      'error_creating_account': 'Error creating account',
      'error_saving_account': 'Error saving account',
      'error_saving_category': 'Error saving',
      'error_updating_subcategory': 'Error updating',
      'category_updated': 'Category successfully updated.',
      'clear_all_subcats_old_records': 'Clear all subcategories in existing records',
      'current_subcategories': 'Current subcategories: {subs}',
      'category_rename_info': 'Name changes will automatically update in categories.json and all (.md) files.',
      'updating_files_history': 'Updating file history...',
      'subcategory_rename_info': 'Name change will automatically update across all .md files and categories list.',
      'charts_analytics': 'Charts & Analytics',
      'previous_year': 'Previous year',
      'next_year': 'Next year',
      'select_year': 'Select year',
      'year_dynamics': 'Annual Dynamics',
      'net_profit': 'Net profit',
      'expense_structure': 'Expense Breakdown',
      'no_expenses_this_month': 'No expenses in this month',
      'total_expenses': 'Total expenses',
      'previous_month': 'Previous month',
      'next_month': 'Next month',
      'data_folder_title': 'Data Folder',
      'working_folder_path': 'Working folder path',
      'months_found_count': 'Months found (.md): {count}',
      'reset_to_default': 'Reset to default',
      'save_and_apply': 'Save and apply',
      'initial_balance_on': 'Opening balance for {month}',
      'initial_balance_optional': 'Opening balance (optional)',
      'account_updated_records': 'Account updated: changed {records} records in {files} files.',
      'account_balance_updated': 'Account balance updated in file {file}.md',
      'select_icon': 'Select Icon',
      'no_svg_icons_yet': 'No SVG icons added yet',
      'nothing_found': 'Nothing found',
      'add_svg_icon': 'Add Custom Icon',
      'svg_url_or_code': 'Address (URL) or SVG code:',
      'paste': 'Paste',
      'svg_input_hint': 'URL or SVG code',
      'save_icon': 'Save Icon',
      'delete_svg_icon_confirm': 'Delete SVG icon?',
      'svg_icon_added': 'SVG icon "{name}" successfully added!',
      'cat_all': 'All',
      'cat_custom_svg': 'My SVGs',
      'cat_finance': 'Finance',
      'cat_shopping': 'Shopping',
      'cat_food': 'Food & Drinks',
      'cat_transport': 'Transport',
      'cat_home': 'Home & Living',
      'cat_health': 'Health & Beauty',
      'cat_entertainment': 'Entertainment & Media',
      'cat_work': 'Work & Services',
      'cat_family': 'Family & Kids',
      'cat_general': 'Misc & Symbols',
      'Всі': 'All',
      'Мої SVG': 'My SVGs',
      'Фінанси': 'Finance',
      'Шопінг': 'Shopping',
      'Їжа та напої': 'Food & Drinks',
      'Транспорт': 'Transport',
      'Дім та побут': 'Home & Living',
      "Здоров'я та краса": 'Health & Beauty',
      'Розваги та медіа': 'Entertainment & Media',
      'Робота та сервіси': 'Work & Services',
      "Сім'я та діти": 'Family & Kids',
      'Різне та символи': 'Misc & Symbols',
      'category': 'Category',
      'create_default_folder': 'Create default folder',
      'pick_folder_on_device': 'Pick folder on device',
      'select_or_create_folder_desc': 'Select a folder on your device or create a default clean folder.',
      'category_transactions': 'Category transactions',
      'records_count': '{count} records',
      'credit_installment': 'Credit',
      'standard_account': 'Standard',
      'account_type': 'Account Type',
      'account_subtype': 'Account Type',
      'account_type_card': 'Bank',
      'account_type_bank': 'Bank',
      'account_type_cash': 'Cash',
      'account_type_payment_system': 'Payment System',
      'total_credit_amount': 'Total credit amount',
      'monthly_payment_hint': 'Preferred monthly payment',
      'initial_paid_amount': 'Already paid previously (optional)',
      'remaining_short': 'Remaining',
      'remaining_debt': 'Remaining debt',
      'payment_for_account': 'Payment for {name}',
      'source_account': 'Deduct from account',
      'credit_badge': 'Credit',
      'credit_paid_congrats': '🎉 Installment for "{name}" is fully paid off!',
      'archive_credit_account': 'Archive this credit',
      'archived_badge': 'Archived',
      'credit_auto_category_hint': 'Category is set automatically for credit payments',
      'account_types_info_title': 'Account Types',
      'account_types_standard_group': 'Standard Accounts',
      'account_types_standard_subtitle': 'own funds',
      'account_types_credit_group': 'Credit Accounts',
      'account_types_credit_subtitle': 'financial obligations',
      'account_type_bank_desc': 'Cards, checking, and savings accounts in banks.',
      'account_type_cash_desc': 'Paper currency and coins (in wallet, safe, etc.).',
      'account_type_payment_system_desc': 'Wallets in online services (PayPal, Payoneer, Klarna, Revolut, Wise, etc.).',
      'account_types_standard_note': 'Funds in standard accounts make up your current total capital.',
      'account_type_credit_desc': 'Credits, installments, or loans with a set debt amount and monthly payment.',
      'account_types_credit_note': 'Transfers to a credit account act as debt repayment and reduce your remaining debt.',
      'got_it': 'Got it',
      'archive_account': 'Archive',
      'archive_account_confirm': 'Archive account?',
      'account_archived': 'Account "{name}" archived',
      'unarchive_account': 'Unarchive',
      'unarchive_account_confirm': 'Unarchive account?',
      'account_unarchived': 'Account "{name}" unarchived',
      'archived_accounts': 'Archived Accounts',
      'no_archived_accounts': 'No archived accounts',
    };
  }
}

/// Helper extension on String to allow `'menu_accounts'.tr()`
extension LocalizationStringExtension on String {
  String tr({Map<String, String>? params}) =>
      LocalizationService.instance.tr(this, params: params);
}
