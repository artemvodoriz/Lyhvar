# Changelog

All notable changes to **Lyhvar** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
