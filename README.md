# Tabungan Siswa — Offline Flutter development project

Offline-first student savings ledger with local SQLite.

## Features in source
- Student records (add/edit/archive), saved locally.
- Deposit and withdrawal ledger with device timestamp.
- Prevent withdrawals above current balance.
- Correct transactions by marking void with reason; retain audit log.
- Excel (.xlsx) and Word (.docx) export by inclusive date range.
- Backup and restore SQLite database, integrity check, pre-restore safety copy.
- Cash reconciliation snapshots (app total vs cash counted), never alter ledger.
- Pure rule helpers and unit test suite.

## Build on computer with Flutter stable and Android SDK
```bash
flutter create . --platforms=android --org id.tabungansiswa
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
Or run `scripts/prepare_android_project.sh`.

## GitHub Actions
Upload this project to a GitHub repository, push to `main`, or manually run the workflow `Android debug build`. The workflow will run analyze/tests/build and expose the APK as an Actions artifact if successful.

## Not yet verified
No Flutter or Dart SDK is present in the creation environment. Source is not yet compiled; Android build, plugin compatibility, tests, export opening, backup/restore, and device QA remain unverified. This is a development project, not yet safe for actual student funds.
