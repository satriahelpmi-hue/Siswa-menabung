# Android build and final QA next steps

The source archive is not a ready APK and lacks generated native Android scaffolding. To produce an installable build on a computer with Flutter installed:

1. Install Flutter stable and Android Studio/Android SDK.
2. In the project directory run `flutter create . --platforms=android` (review generated files and do not overwrite app source).
3. Run `flutter pub get`.
4. Run `flutter analyze`; fix every error and review warnings.
5. Run `flutter test` after adding tests for transaction math, validation, cancellation, migration, export, backup/restore.
6. Run `flutter run` on a physical Android phone.
7. Execute `docs/TEST_PLAN.md` and `docs/MILESTONE_6.md` using dummy data only.
8. Build a debug APK using `flutter build apk --debug`; install and test.
9. Only after all checks, build a release APK and keep a separate backup of the database.

Do not record actual student money until the app has been tested with a complete dummy ledger and the backup/restore cycle verified.
