# План підготовки до публікації (F-Droid → Google Play)

> **Статус:** Заплановано  
> **Пріоритет:** 1) F-Droid (FOSS-збірка) → 2) Google Play (Play-збірка)

---

## Етап 1. Базова гігієна репозиторію та спільні виправлення

Потрібно виконати перед публікацією в будь-який із магазинів.

- [x] **Додати open-source ліцензію (`LICENSE`)**
  - [x] Обрати FOSS-ліцензію (`GPL-3.0`) і створити файл `LICENSE` у корені проєкту.
  - [x] Перевірити ліцензії вбудованих асетів (зокрема шрифту `DSEG14` у `assets/fonts/` та текстур у `assets/textures/`) і за потреби задокументувати їх у `NOTICE` або `LICENSE`.
- [x] **Очистити репозиторій від локальних/службових файлів**
  - [x] Прибрати `config.json` з відстеження git (`git rm --cached config.json`) та додати його в `.gitignore`.
  - [x] Видалити з робочої директорії зайві файли (`server.log`, `ЗАГАЛЬНИЙ БЮТЖЕТ 2025-2026.xlsx`).
  - [x] Оновити шаблонний опис у `pubspec.yaml` (`description`) та `README.md`.
- [x] **Оновити мережеві налаштування (`android/app/src/main/AndroidManifest.xml`)**
  - [x] Видалити `android:usesCleartextTraffic="true"` (запити курсів валют у `lib/services/currency_rate_service.dart` та Google Drive вже працюють по HTTPS).
- [x] **Відмовитися від `MANAGE_EXTERNAL_STORAGE`**
  - [x] Видалити `<uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" />` та `android:requestLegacyExternalStorage="true"` з `android/app/src/main/AndroidManifest.xml`.
  - [x] Оновити `lib/services/mobile_budget_init.dart`: прибрати запити `Permission.manageExternalStorage` і перевести роботу з бекапами/папками на Storage Access Framework (`file_picker` / `content://`) або внутрішню директорію додатку (`getApplicationDocumentsDirectory()`).

---

## Етап 2. Підготовка та реліз у F-Droid (Пріоритет №1)

Усі залежності та код у `fdroid`-збірці мають бути на 100% відкритими (FOSS), без пропрієтарних бібліотек Google і комерційних SDK.

- [x] **Замінити пропрієтарний `syncfusion_flutter_xlsio`**
  - [x] Видалити `syncfusion_flutter_xlsio` з `pubspec.yaml`.
  - [x] Переписати `lib/services/excel_export_service.dart` на відкритий пакет (`excel: ^4.0.6`).
  - [x] Перевірити роботу експорту в `lib/screens/export_screen.dart` та додати/оновити тести (`test/excel_export_service_test.dart`).
- [x] **Відокремити Google Play Services через `productFlavors` (`fdroid` / `play`)**
  - [x] Налаштувати `flavorDimensions` та два `productFlavors` (`fdroid`, `play`) у `android/app/build.gradle.kts`.
  - [x] Ізолювати `google_sign_in` і `googleapis` (`lib/services/flavor_config.dart`, `scripts/prepare_fdroid.sh`), щоб у `fdroid`-збірці не підтягувалися `com.google.android.gms` та інші пропрієтарні бібліотеки Google.
  - [x] У `lib/screens/sync_settings_dialog.dart` приховувати опцію Google Drive для `fdroid`-збірки, залишаючи локальну/папкову синхронізацію (`LocalFolderSyncProvider`).
- [ ] **Забезпечити чисту та відтворювану збірку**
  - [x] Вирівняти Gradle (`9.3.1` у `android/gradle/wrapper/gradle-wrapper.properties`) під діапазон Flutter і прибрати `--android-skip-build-dependency-validation` у `.github/workflows/build_apk.yml` (перевірити збірку `flutter build apk --release --flavor fdroid` на CI з Android SDK).
  - [x] Видалити застарілий `sqlite3_flutter_libs: ^0.6.0+eol` із `pubspec.yaml` (перевірити на CI/F-Droid, чи потрібно для `sqlite3` перемикати `hooks.user_defines.sqlite3.source: source` із `sqlite3.c` для офлайн-збірки без завантаження prebuilt-бінарників із GitHub).
  - [x] Зафіксовано версію `version: 1.1.0+2` у `pubspec.yaml` (попередній тег `v1.0.0` / `1.0.0+1`).
- [x] **Створити метадані Fastlane**
  - [x] Підготовлено структуру `fastlane/metadata/android/uk/` та `fastlane/metadata/android/en-US/`:
    - [x] `title.txt`
    - [x] `short_description.txt` (до 80 символів)
    - [x] `full_description.txt` (з описом мережевих запитів курсів валют)
    - [x] `changelogs/1.txt`
    - [x] `images/icon.png` (512×512)
  - [x] Додано скріншоти в `en-US/images/phoneScreenshots/` (`01_home.png` – `08_categories.png`).
- [ ] **Реліз і подача заявки в F-Droid**
  - [x] Створено git-тег релізу `v1.0.0`.
  - [x] Подано Merge Request до `fdroid/fdroiddata` на GitLab (`fdroid/fdroiddata!60733`) — закрито за правилом Inclusion Policy (потрібно ≥ 3 місяці історії підтримки репозиторію).
  - [ ] Повторно подати заявку до `fdroid/fdroiddata` після 3 місяців активної підтримки публічного репозиторію (з оновленою версією та тегом).

---

## Етап 2.5. Покращення коду, оптимізація та стабільність збірки

- [x] **Довести `flutter analyze` до 0 попереджень та додати перевірку в CI**
  - [x] Прибрати невикористані імпорти, методи та змінні в `lib/screens/home_screen.dart` і тестах.
  - [x] Замінити застарілі API (`onPopInvoked` → `onPopInvokedWithResult`, `onReorder` → `onReorderItem`, `DropdownButtonFormField.value` → `initialValue`) та `unnecessary_underscores` (`__` → `_`).
  - [x] Додати крок `flutter analyze` у `.github/workflows/build_apk.yml`.
- [x] **Декомпозиція `lib/screens/home_screen.dart`**
  - [x] Винесено модальні пікери (`lib/widgets/home_pickers.dart`), діалоги налаштувань (`lib/widgets/home_preference_dialogs.dart`), сітку рахунків із drag-and-drop (`lib/widgets/home_accounts_grid.dart`), стрічку/фільтри (`lib/widgets/home_feed_section.dart`), VFD-підрядки (`lib/widgets/home_vfd_sublines.dart`) та логіку вводу/CRUD (`lib/services/home_numpad_logic.dart`, `lib/screens/home_entry_handlers.dart`) — файл скорочено з 6 603 до 3 107 рядків.
- [x] **Офлайн-компіляція `sqlite3` із вихідного коду**
  - [x] Додано вихідний код SQLite 3.50.2 (`third_party/sqlite3/sqlite3.c`, `third_party/sqlite3/sqlite3.h`, Public Domain) і налаштовано `hooks.user_defines.sqlite3` (`source: source`) у `pubspec.yaml`, прибрано retry-цикл завантаження prebuilt-бінарників із GitHub у `.github/workflows/build_apk.yml`.
- [x] **Оптимізація macOS-збірки**
  - [x] Увімкнено `flutter config --enable-macos-arm64-only` на локальній машині (Apple Silicon) та перевірено `flutter build macos --release` — розмір `lyhvar.app` зменшено з `61M` (`x86_64 arm64`) до `33M` (`arm64` only).
- [ ] **Архітектура та подальша декомпозиція**
  - Зменшити кількість `setState` у `lib/screens/home_screen.dart` (3 107 рядків, 66 викликів), винісши стани фільтрів стрічки, пошуку та вкладок у окремі `ValueNotifier`-и або контролер.
  - Розбити `lib/widgets/account_dialogs.dart` (2 441 рядок) на окремі модулі (створення/редагування рахунку, архів, довідка типів).
  - Розділити `lib/services/sqlite_budget_repository.dart` (2 269 рядків) та `lib/services/budget_repository.dart` (1 452 рядки) на менші DAO/сервіси (CRUD, carry-over балансів, delta-синхронізація).
  - Декомпозувати `lib/services/excel_export_service.dart` (1 701 рядок), `lib/screens/charts_screen.dart` (1 508 рядків) та `lib/screens/categories_screen.dart` (1 451 рядок) на менші builder-и й віджети.
- [x] **Продуктивність даних та UI**
  - Переведено річну агрегацію для графіків у `lib/screens/charts_screen.dart` на SQL-агрегацію (`SUM` / `GROUP BY` у `SqliteBudgetRepository.loadYearCurrencyTotals`); повний `loadMonth()` використовується лише для поточного вибраного місяця.

---

## Етап 3. Підготовка та реліз у Google Play (Пріоритет №2)

- [ ] **Налаштувати Release-підпис та формат `.aab`**
  - [x] Додати `android/key.properties`, `*.jks`, `*.keystore` у `.gitignore` та налаштувати опціональний `signingConfigs.release` у `android/app/build.gradle.kts` (і розпакування із GitHub Secrets у `.github/workflows/build_apk.yml`).
  - [x] Згенерувати release/upload keystore локально поза репозиторієм і додати 4 секрети в GitHub Actions (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`).
  - Перевірити збірку `flutter build appbundle --release --flavor play` та локально протестувати APK із `.aab` через `bundletool`.
- [ ] **Пройти верифікацію Google OAuth**
  - У Google Cloud Console налаштувати OAuth Consent Screen для `driveAppdataScope` (`lib/services/google_drive_sync_provider.dart`).
  - Додати SHA-1 відбитки ключів (upload key + Google Play App Signing key).
  - Подати додаток на верифікацію OAuth у Google.
- [ ] **Політика конфіденційності та Data Safety**
  - Опублікувати сторінку Privacy Policy (наприклад, через GitHub Pages) з описом локального зберігання даних, опціонального Google Drive (AppData) та запитів курсів валют.
  - Заповнити анкету Data Safety у Google Play Console.
- [ ] **Адаптивність, графіка та тестування в Play Console**
  - Перевірити зауваження щодо `android:screenOrientation="portrait"` у `android/app/src/main/AndroidManifest.xml` на планшетах та великих екранах.
  - Підготувати графічні матеріали: іконка 512×512, feature graphic 1024×500, скріншоти.
  - Пройти закрите тестування (якщо акаунт новий особистий — 12 тестувальників протягом 14 днів) і відправити реліз на модерацію.

---

## Етап 4. Підготовка та реліз в Apple App Store (iOS / iPhone Duo / macOS)

- [x] **Адаптивний двопанельний макет (macOS + складні / двоекранні пристрої)**
  - [x] Реалізовано двопанельний `HomeScreen` (`width >= 860dp`) з підтримкою вертикального шарніра через `MediaQuery.displayFeaturesOf(context)` (`lib/screens/home_screen.dart`).
  - [x] Налаштовано фіксоване вікно macOS під пропорції iPhone Duo (`880×860`, дві симетричні половинки по `439×860` без розтягування) у `macos/Runner/MainFlutterWindow.swift`.
  - [x] Адаптовано під двопанельний режим усі вторинні екрани (`AccountsScreen`, `CategoriesScreen`, `ChartsScreen`, `ExportScreen`); залишилося підготувати скріншоти для iPhone Duo / iPad / macOS.
  - [x] **Прибрано тестовий перемикач режимів**: видалено `_debugDualPaneOverride` та кнопку `toggle_layout_mode_button` (`_buildLayoutToggleAction`) з `lib/screens/home_screen.dart` (режим визначається автоматично за шириною екрана).
- [ ] **Експортне шифрування (`ITSAppUsesNonExemptEncryption`)**
  - Додати `ITSAppUsesNonExemptEncryption` (`false` або відповідь щодо звільнення для стандартного AES-256-GCM у локальному E2EE-бекапі/синхронізації, або підготувати річний звіт Apple Export Compliance) у `ios/Runner/Info.plist` та `macos/Runner/Info.plist`, щоб уникнути блокування білдів у App Store Connect / TestFlight.
- [ ] **Доступ до iCloud Drive / «Файлів» (синхронізація Mac ↔ iPhone без сторонніх сервісів)**
  - Налаштувати `UIFileSharingEnabled` (`true`), `LSSupportsOpeningDocumentsInPlace` (`true`) та `NSUbiquitousContainers` у `ios/Runner/Info.plist` (і відповідний iCloud capability / `Entitlements` для iOS та macOS).
  - Перевірити iCloud Drive папку синхронізації (`LocalFolderSyncProvider` / `ICloudSyncProvider`) між macOS і iOS.
- [ ] **Темний екран запуску та мультисценність**
  - Перефарбувати `ios/Runner/Base.lproj/LaunchScreen.storyboard` у темний базовий колір `#171A24`, щоб при запуску на iPhone / iPhone Duo не блимав білий екран.
  - Додати `UIApplicationSupportsMultipleScenes` (`true`) у `ios/Runner/Info.plist` для коректної роботи багатовіконності, Stage Manager та двоекранних сценаріїв на iOS/iPadOS.
