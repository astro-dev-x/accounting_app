# Accounting · المحاسبة

A simple bookkeeping app for small shops: record sales and purchases/expenses,
track your base balance (ghala), and see profit or loss at a glance.
Works offline; all data is stored locally in SQLite.

## Features
- **Dashboard:** current balance, sales, expenses, net profit/loss, a 6-month bar chart, and an expense-by-category donut chart
- **Sales and 10 expense categories:** رواتب عمال، راتب، كهرباء، نت، مصاريف، صدقة، مشتريات، أجار محل، بنزين، أخرى
- **Search** plus filters by date (today / week / month / year / custom) and category
- **Undo** after deleting
- **Arabic and English**, with full right-to-left layout and the Tajawal font
- **Light, dark, or system theme**; choice of currency
- **Sound effects and vibration**, each can be turned off
- **Backup and restore** (JSON) and **export to Excel** (CSV)
- **Adapts to every screen:** bottom bar on phones, side rail on tablets and laptops, and forms open as dialogs on wide screens
- **Keyboard shortcuts:** `Ctrl+N` new transaction, `Ctrl+S` save

## Download
Open the **Releases** page (right side of the repo page) and download one of these:
- **Android phone:** `AccountingApp-Android.apk`. Open it and allow "Install unknown apps" when asked.
- **Windows PC:** `AccountingApp-Windows.zip`. Choose Extract All, then run `accounting_app.exe`.

Your data stays on each device. Use **Settings → Create backup / Restore** to move it between your phone and PC.

## Build it yourself
```bash
flutter pub get
flutter test
flutter run                      # Android / iOS / desktop
flutter build windows --release  # on Windows
flutter build linux --release    # on Linux; see below
```
On Fedora, building for Linux needs:
`sudo dnf install cmake ninja-build clang gtk3-devel gstreamer1-devel gstreamer1-plugins-base-devel`

Each push to `main` runs the tests and builds the Android and Windows apps on GitHub Actions. Pushing a tag such as `v2.1.0` also publishes a Release. Android signing uses the repository secrets `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`; see `tool/setup_github_secrets.sh`.

Sound effects were synthesized for this project. The Tajawal font is licensed under the SIL Open Font License (`assets/fonts/OFL.txt`).
