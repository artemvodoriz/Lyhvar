# Lyhvar — Implemented Features & Capabilities

Complete inventory of user-facing features and technical capabilities currently implemented in **Lyhvar**.

---

## 1. Core Financial Tracking (`lib/screens/home_screen.dart`)
- **Persistent VFD Dashboard**:
  - 14-segment Vacuum Fluorescent Display (`VfdDisplay` / `RollingVfdDisplay`) with analog odometer roll transitions, phosphor glow, subtle cathode flicker, and synchronized bezel reflections (`VfdInnerFramePainter`).
  - Tap on VFD in Home mode toggles between **Monthly Net Result** (income − expense) and **Total Multi-Currency Balance** converted to the main currency.
  - Subline displays monthly income/expense totals, account-specific summaries, or projected post-transaction balance during input.
- **Month Navigation & Auto-Creation**:
  - Navigate between months (`YYYY-MM`); automatically initializes the current calendar month on launch and supports creating arbitrary historical or future months (`ConfirmMonthCreateDialog`).
- **Home Accounts Grid**:
  - Displays up to 3 accounts initially with an expand/collapse toggle (`_isAccountsExpanded`).
  - Tap any account card to open its full transaction/transfer history (including all-time history for credit accounts).
  - Long-press drag-and-drop reordering with full-size feedback and gap-aware neighbor shifting/highlighting.
- **Feed & Filtering**:
  - 4 folder tabs (`All`, `Expenses`, `Income`, `Transfers`) with independent scroll positions (`PageStorageKey` + `FadingEdgesWrapper`).
  - Tap an active filter tab to open the full-screen transaction feed (`AppShellMode.fullTransactions`) in single-pane mode.
- **Adaptive Dual-Pane Mode (macOS & Wide/Foldable Screens)**:
  - Automatically activates at `width >= 860dp` (default `920 x 860` resizable macOS window, `minSize 450 x 700`, and foldable hinge-aware via `DisplayFeature` bounds).
  - On macOS, the Control pane (Date Bar, VFD, Accounts / Input, Actions) sits on the left and the Live Feed / Preview sits on the right; on iOS & Android dual-screen/foldable devices, the Live Feed / Preview sits on the left and Control sits on the right.

## 2. Transaction & Transfer Entry (`TransactionInputPanel`, `TransferInputPanel`)
- **Expenses & Income**:
  - Custom numpad input with VFD phosphor-decay blinking: **euro digits blink** on new entry, pressing `.` switches to **cents blinking**, deleting all cents automatically returns to **euro blinking** without needing to delete `.`; **editing** an existing record starts with **cents blinking** (reverse-order editing).
  - Account selector, category/subcategory selector (with inline creation), business allocation toggle (`CustomBusinessSwitch`) & percentage (`ChoiceChip`), tax-deduction flag, date picker, and quick comment bar (`QuickCommentBar`, 50-char note dialog, sentence capitalization).
- **Transfers (`TransferVfdDisplay`)**:
  - Dual-row VFD (`-` source / `+` destination adjacent to the amount) with tap-to-switch active row, same-currency mirroring, cross-currency independent amounts, transfer category (`isTransfer`), and support for external/no-account (`-`) transfers.

## 3. Accounts Management (`lib/screens/accounts_screen.dart`)
- **4 Account Categories**: Bank/Card, Cash (`isCash`), Payment Systems (`isPaymentSystem`), and Credit Accounts (`isCredit` with total credit amount, monthly payment, start date, remaining debt calculation, and auto-payoff tracking).
- **Account Lifecycle**: Create, edit (name, currency, icon, color, business flag), reorder via drag-and-drop, archive/unarchive, and delete protection (prevents accidental deletion of accounts with history).

## 4. Categories & Subcategories (`lib/screens/categories_screen.dart`)
- **3 Category Types**: Expenses, Income, and Transfers (`FolderTabsBar` + `TabBarView`).
- **Expanded Built-in Icon Catalog (`IconCatalog`)**: 273 built-in vector Tabler Icons across 10 localized categories (plus custom user-imported SVGs).
- **Default Starter Categories**: Clean databases ship with 7 expense categories (including `Комунальні платежі`, `Транспорт`, and `Подорожі` with pre-configured subcategories), 2 income categories (`Зарплата`, `Подарунки`), and 4 transfer categories in `SqliteBudgetRepository`.
- **2-Column Subcategory Cards**: Each category card shows subcategories in a 2-column grid with edit-on-tap, delete button (`Icons.delete_outline`), and gap-aware drag-and-drop reordering (`Icons.drag_indicator`).
- **Category Refactoring (`CategoryRefactorEngine`)**: Renaming or reorganizing categories/subcategories propagates cleanly across historical records.

## 5. Business & Tax Hub (`lib/widgets/business_hub_view.dart`, `BusinessReportService`)
- **Toggleable Module (`BusinessFeatureService`)**: Enabled by default; can be enabled/disabled in Settings (hides business hub, business account toggles, and transaction business/tax fields when disabled).
- **4 Tabs**:
  1. **Business Transactions**: Business-allocated income & expenses (respecting `businessPercent`).
  2. **Tax Allowances (`TaxAllowanceItem`)**: Daily/unit-based tax deductions (e.g. home office / per-diem) with dedicated VFD input view (`AddTaxAllowanceView`).
  3. **Business Assets & AfA (`BusinessAsset`)**: Depreciation tracking over configurable months & business percentage (`AddBusinessAssetView`), showing active/future/written-off status.
  4. **Annual Summary**: Yearly tax-deductible and business profit overview.

## 6. Analytics & Charts (`lib/screens/charts_screen.dart`)
- **Annual Multi-Line Trend Chart (`_AnnualTrendPainter`)**: 12-month Income, Expense, and Net trend lines converted to main currency with interactive month selection.
- **Monthly Expense Breakdown (`_MonthlyExpensePiePainter`)**: Donut/pie chart + sorted category list; tapping a category opens a bottom sheet with its transactions.

## 7. Multi-Currency & Localization
- **Multi-Theme / Backdrop Presets (`ThemeService`, `MetalBackground`)**: Live-switchable visual themes in Settings (`wallpaper1.webp`, `wallpaper2.webp`) persisted across launches and structured for future color token overrides.
- **Currency Rates (`CurrencyRateService`)**: Supports multiple currencies (`CurrencyCatalog`), selectable main currency, and automatic/manual exchange rate fetching with local caching.
- **Bilingual UI (`LocalizationService`, `assets/translations.csv`)**: Ukrainian (`uk`) and English (`en`) switching at runtime with 625 synchronized keys across both `assets/translations.csv` and built-in Dart fallbacks (including all default starter categories/subcategories and in-app update prompts).

## 8. Persistence, Export, Backup, Sync & Updates
- **GitHub In-App Updates (`AppUpdateService`, `AppUpdateDialog`, `github` flavor)**: Automatic weekly check against GitHub Releases (`/releases/latest`) for the `github` Android flavor only, respecting dismissed versions until a newer release while letting users manually reopen/check updates anytime by tapping the app version in the drawer footer. Streams APK downloads into `cacheDir/updates/` with progress, verifies SHA-256 checksums via `cryptography`, guides users through Android 8+ unknown-sources permission if needed, and launches the system package installer via `FileProvider`.
- **SQLite / Drift Storage (`AppDatabase`, `SqliteBudgetRepository`)**: Local relational database with soft-deletes (`isDeleted`), `updatedAt` timestamps, and graceful exit cleanup (`AppLifecycleListener.onExitRequested`).
- **Excel & Markdown Export (`ExportScreen`, `ExcelExportService`, `MarkdownExportService`)**: Explicit format selector in `ExportScreen` to manually export selected periods to `.xlsx` or human-readable Markdown (`.md` + companion `business/` reports and JSON metadata).
- **Encrypted Backups (`EncryptedBackupService`, `EncryptionService`)**: Password-protected `.lyhvar` encrypted backups with inspection and restore (including `.lyhvar` safety backup).
- **Local Safety & Rolling Auto-Backups (`DatabaseSafetyService`)**: Consistent `VACUUM INTO` daily auto-backups (7-file rotation in `Application Support/Lyhvar/backups/auto/`) with integrity verification and one-tap restore from `SettingsDialog`, protecting offline/non-sync users as well as sync users.
- **E2EE Local Folder Sync (`SyncCoordinator`, `SyncMergeEngine`, `NativeSyncManager`, `LocalFolderSyncProvider`, `SafFolderSyncProvider`)**: Incremental delta-based LWW synchronization via a user-selected local/network folder (e.g. Syncthing/NAS), using Android Storage Access Framework (`content://`) on Android without `MANAGE_EXTERNAL_STORAGE`. *(Google Drive and iCloud UI/runtime options are currently hidden while keeping provider code intact.)*
- **Onboarding & Safe Disconnect (`WelcomeScreen`, `SettingsDialog`)**: New database creation (with mandatory main currency selection creating both starter accounts in that currency), encrypted backup restore, sync setup, non-destructive database disconnect to return to the Welcome screen for clean-start testing, and one-tap reconnect to the previous database.
