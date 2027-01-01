# Changelog

All notable changes to **Lyhvar** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2027-01-01

### Added
- GitHub Releases in-app updater for the Android `github` flavor (`AppUpdateService`, `AppUpdateDialog`) with weekly background checks, streaming APK download progress, SHA-256 verification, and Android unknown-sources permission guidance.
- Clickable app version footer in the navigation drawer showing a subtle emerald dot indicator when a newer release is available, allowing manual update checks anytime.
- Optional Android release signing support in CI (`signingConfigs.release` activated only when keystore secrets are present).
- Combined `Release (Android + macOS)` GitHub Actions workflow that builds Android and macOS artifacts in parallel and publishes a GitHub Release with changelog notes from `CHANGELOG.md`.

### Changed
- Converted annual chart totals in `ChartsScreen` to SQLite SQL aggregation (`SUM` / `GROUP BY` via `loadYearCurrencyTotals`), loading full month data only for the selected month.
- Decomposed 5 large modules (`account_dialogs.dart`, `excel_export_service.dart`, `charts_screen.dart`, `categories_screen.dart`, `sqlite_budget_repository.dart`) into smaller focused `part` files with no API or behavior changes.
- Removed legacy `BudgetRepository` (Markdown-file repository) and dead helpers in `MobileBudgetInit`, migrating repository tests to in-memory `SqliteBudgetRepository`. Manual Markdown export/import remains intact via `MarkdownExportService` and `MarkdownParser`.
- Synchronized localization dictionary to 625 Ukrainian/English keys across `assets/translations.csv` and built-in Dart fallbacks.

### Fixed
- Fixed a dual-pane navigation bug where tapping two entries sequentially (expense, income, or transfer) caused Back or Save to reopen a blank new-entry form instead of returning to the parent screen (`_captureReturnShellMode()`).
- Cleared the opposite `_editingTx` / `_editingTransfer` state when switching directly between transaction and transfer edit forms.

## [1.1.0] - 2026-12-20

### Added
- Expanded built-in icon catalog from 107 to 273 Tabler Icons across 10 categories (`IconCatalog`).
- Expanded default starter categories and subcategories: `Комунальні платежі` (4 subcategories), `Подорожі` (3 subcategories), `Подарунки`, and 4 subcategories under `Транспорт`.
- Canonical private SQLite storage (`<ApplicationSupportDirectory>/Lyhvar/lyhvar.sqlite`) with non-destructive legacy migration and `PRAGMA integrity_check` verification (`DatabaseSafetyService`).
- Consistent `VACUUM INTO` safety backups and rolling daily auto-backups (last 7 retained in `backups/auto/`) with in-app restore from `SettingsDialog`.
- Non-destructive *Disconnect Database (Welcome Screen)* action and one-tap *Return to Previous Database* card on `WelcomeScreen`.
- Mandatory main currency picker (`showRequiredMainCurrencyDialog`) before creating a new database; both starter accounts are created strictly in the selected currency.
- Database-scoped `main_currency` stored inside `SyncMetadata` and replicated as optional LWW fields in `SyncDelta`, `.lyhvar` backups, and local `.sqlite` backups, with automatic inference for legacy databases.
- Manual export format selector in `ExportScreen` supporting both Excel (`.xlsx`) and Markdown (`.md`).
- Backwards-compatible legacy icon ID normalization (`IconCatalog.normalizeId`) for hyphenated IDs.

### Changed
- Removed automatic startup migration from legacy `custom_budget_data_directory` / `budget_data/` folders so empty databases never silently absorb external Markdown files.
- Hardened `NativeSyncManager` to stop/disable sync cleanly on database reset or disconnect without deleting remote folder files, and to never push an empty database over remote snapshots.
- Unified `DriftMigrationService.isDatabaseEmpty()` and `SqliteBudgetRepository.isDatabaseActive()` to check both `accounts` and `months`.
- Standardized default icon IDs to underscore format (`shopping_cart`, `device_gamepad_2`, `credit_card`).
- Synchronized all 610 localization keys across `assets/translations.csv` (RFC-4180 quoted) and `LocalizationService._seedBuiltInFallbacks()`, adding missing `.tr()` keys and starter category translations.

### Fixed
- Fixed 3 corrupted CSV rows and 14 duplicate keys in `assets/translations.csv`.
- Replaced 5 hardcoded Ukrainian UI strings in `HomeScreen` with localized keys.
- Fixed starter Cash account (`Готівка`) missing `isCash: true`.

## [1.0.0] - 2026-12-05

### Added
- Initial public FOSS release for F-Droid.
- Local-first SQLite storage compiled from source (`third_party/sqlite3`).
- Password-protected `.lyhvar` encrypted backups and E2EE local folder sync.
- Multi-currency tracking, business & tax hub, charts/analytics, and Excel/Markdown export.
