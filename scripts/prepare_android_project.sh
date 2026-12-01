#!/usr/bin/env bash
set -euo pipefail

if ! command -v flutter >/dev/null 2>&1; then
  echo 'Flutter SDK belum terpasang. Instal Flutter stable dan Android SDK dahulu.' >&2
  exit 1
fi
flutter create . --platforms=android --org id.tabungansiswa
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
printf '\nAPK debug dibuat di: build/app/outputs/flutter-apk/app-debug.apk\n'
