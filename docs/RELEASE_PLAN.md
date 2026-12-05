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

- [ ] **Замінити пропрієтарний `syncfusion_flutter_xlsio`**
  - Видалити `syncfusion_flutter_xlsio` з `pubspec.yaml`.
  - Переписати `lib/services/excel_export_service.dart` на відкритий пакет (наприклад, `excel`).
  - Перевірити роботу експорту в `lib/screens/export_screen.dart` та додати/оновити тести.
- [ ] **Відокремити Google Play Services через `productFlavors` (`fdroid` / `play`)**
  - Налаштувати `flavorDimensions` та два `productFlavors` (`fdroid`, `play`) у `android/app/build.gradle.kts`.
  - Ізолювати `google_sign_in` і `googleapis` (`lib/services/google_drive_sync_provider.dart`), щоб у `fdroid`-збірці не підтягувалися `com.google.android.gms` та інші пропрієтарні бібліотеки Google.
  - У `lib/screens/sync_settings_dialog.dart` приховувати опцію Google Drive для `fdroid`-збірки, залишаючи локальну/папкову синхронізацію (`LocalFolderSyncProvider`).
- [ ] **Забезпечити чисту та відтворювану збірку**
  - Перевірити збірку `flutter build apk --release --flavor fdroid` без прапора `--android-skip-build-dependency-validation` (усунути причину його використання в `.github/workflows/build_apk.yml`).
  - Перевірити сумісність нативних бібліотек (`sqlite3_flutter_libs`) із вимогами F-Droid.
  - Зафіксувати актуальну версію у `pubspec.yaml` (`version: 1.0.0+1` або наступну релізну).
- [ ] **Створити метадані Fastlane**
  - Підготувати структуру `fastlane/metadata/android/uk/` та `fastlane/metadata/android/en-US/`:
    - `title.txt`
    - `short_description.txt` (до 80 символів)
    - `full_description.txt` (з описом мережевих запитів курсів валют)
    - `changelogs/<versionCode>.txt`
    - `images/icon.png` (512×512)
    - `images/phoneScreenshots/`
- [ ] **Реліз і подача заявки в F-Droid**
  - Створити git-тег релізу (наприклад, `v1.0.0`).
  - *(Опціонально)* Перевірити збірку через IzzyOnDroid для швидкого фітбеку.
  - Подати Merge Request до `fdroid/fdroiddata` на GitLab із конфігурацією збірки для `fdroid` flavor.

---

## Етап 3. Підготовка та реліз у Google Play (Пріоритет №2)

- [ ] **Налаштувати Release-підпис та формат `.aab`**
  - Згенерувати release/upload keystore (зберігати локально поза репозиторієм).
  - Додати `android/key.properties` у `.gitignore` та налаштувати `signingConfigs.release` у `android/app/build.gradle.kts`.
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
