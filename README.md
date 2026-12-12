# Лихвар (Lyhvar)

Local-first personal and small-business budget tracker for **Android** and **macOS**, built with Flutter and SQLite (Drift), featuring a retro VFD-inspired interface, multi-currency accounting, and AES-256-GCM encrypted folder-based delta sync.

## Key Features
- **Local-First Storage**: All financial data is stored locally in an SQLite database (`Drift`), with full offline support.
- **Multi-Currency & Transfers**: Track debit and credit accounts across multiple currencies with automatic exchange rate conversion and cross-month balance carry-over.
- **Business & Tax Mode**: Track business expenses/income percentages, asset depreciation, and tax allowances.
- **Encrypted Delta Sync & Backups**: Changes are saved as sequential, AES-256-GCM encrypted snapshot files and automatically merged across devices via any user-provided folder sync tool (e.g., Syncthing, iCloud Drive). Also supports full encrypted `.lyhvar` backups.
- **Export**: Export monthly and yearly reports to `.xlsx` and `.md`.

<p align="center">
  <img width="24%" alt="Screenshot_20261205-122715_Лихвар" src="https://github.com/user-attachments/assets/c1969a48-c51d-4755-ab7a-d4221d35b6e9" />
  <img width="24%" alt="Screenshot_20261205-122743_Лихвар" src="https://github.com/user-attachments/assets/cace98c9-4b9c-41c1-93b7-4a44b9b03636" />
  <img width="24%" alt="Screenshot_20261205-122828_Лихвар" src="https://github.com/user-attachments/assets/7edcd0fa-dbbf-4998-a0f8-b10b54d5e17a" />
  <img width="24%" alt="Screenshot_20261205-122931_Лихвар" src="https://github.com/user-attachments/assets/4c22434b-fd2c-4d1b-a6ed-c0578e07edb5" />
</p>

## Development

```bash
flutter pub get
flutter test
flutter run
```

## License & Distribution

This project's source code is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).  
Third-party asset attributions are listed in [NOTICE](NOTICE).

Official **F-Droid / GitHub** releases are 100% free and open-source under GPL-3.0.

If you plan to contribute code, please review [CONTRIBUTING.md](CONTRIBUTING.md).

## Support

If you find this project useful, you can support its development on Ko-fi:

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/artemvodoriz)
