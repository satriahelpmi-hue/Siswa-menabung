# Milestone 7 — APK build preparation and automated rules tests

## What was added
- `lib/ledger_rules.dart`: pure validation, balance, withdrawal, and inclusive calendar date-range helpers.
- Database withdrawal guard uses `LedgerRules.canWithdraw` and total balance calculation uses `LedgerRules.balance`.
- Export date filter uses the tested inclusive date-range helper.
- Transaction input uses validated Rupiah parsing; cash-count entry accepts zero but rejects negative/malformed values.
- `test/ledger_rules_test.dart`: Flutter unit tests for Indonesian formatted money, invalid input, balance math, withdrawal limits, and date-boundary behavior.
- GitHub Actions workflow `.github/workflows/android-build.yml`: on manual trigger or push to `main`, generates Android scaffolding, installs packages, analyzes, runs tests, builds a debug APK, and uploads it as an artifact.
- `scripts/prepare_android_project.sh`: local one-command build preparation on a machine with Flutter and Android SDK.

## Build commands on a computer with Flutter
Run in the project directory:

```bash
flutter create . --platforms=android --org id.tabungansiswa
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The debug APK path, if the build succeeds, is `build/app/outputs/flutter-apk/app-debug.apk`.

## Current environment limitation
Flutter and Dart SDK are not installed in the current environment, so tests, static analysis, and Android build were **not executed** here. The tests are authored but not yet verified by a Flutter runner. This is not a compiled APK.

## Before using real student funds
1. Install debug APK on a spare/test phone.
2. Use fake names and amounts only.
3. Confirm persistence after force-close and reboot.
4. Run export tests and open the generated XLSX and DOCX in WPS/Office.
5. Create a backup, restore it on a test instance, and verify counts and balances.
6. Confirm no duplicate entry on rapid double-tap.
7. Test withdrawals, void/correction, archived students, and reconciliation.
8. Compare balances with an independent manual calculation.
9. Keep an external backup and don't use the test database for real funds.
