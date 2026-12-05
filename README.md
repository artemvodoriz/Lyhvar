# Лихвар (Lyhvar)

Local-first personal and small-business budget tracker built with Flutter and SQLite (Drift), featuring a retro VFD-inspired interface, multi-currency accounting, and end-to-end encrypted (AES-256-GCM) folder synchronization.

## Key Features
- **Local-First Storage**: All financial data is stored locally in an SQLite database (`Drift`), with full offline support.
- **Multi-Currency & Transfers**: Track debit and credit accounts across multiple currencies with automatic exchange rate conversion and cross-month balance carry-over.
- **Business & Tax Mode**: Track business expenses/income percentages, asset depreciation, and tax allowances.
- **Encrypted Backups & Sync**: Export/restore AES-256-GCM encrypted `.lyhvar` backups and synchronize across devices via a shared local folder (e.g. Syncthing).
- **Export**: Export monthly and yearly reports to `.xlsx` and `.md`.

## Development

```bash
flutter pub get
flutter test
flutter run
```

## License & Distribution

This project's source code is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).  
Third-party asset attributions are listed in [NOTICE](NOTICE).

Official **F-Droid / GitHub** releases are 100% free and open-source under GPL-3.0. Official **App Store (iOS / macOS)** or **Google Play** builds may be distributed by the author under separate commercial terms to support ongoing development.

If you plan to contribute code, please review [CONTRIBUTING.md](CONTRIBUTING.md).
