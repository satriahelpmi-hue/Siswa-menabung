# Milestone 6 — Backup and cash reconciliation

Implemented in source:
- SQLite WAL checkpoint before backup copy.
- Timestamped SQLite backup files in app documents folder.
- Android share sheet for backup files.
- Restore file selection for `.sqlite3` or `.db` files.
- SQLite header, integrity check, and required-table validation before restore.
- Current database copied to temporary safety file before replacement; rollback copy attempted if restore initialization fails.
- Schema migration to version 3 adds cash reconciliation history.
- Reconciliation stores app ledger balance, counted physical cash, difference, note, timestamp and audit event. It does not modify the ledger.

## Verification limitation
Flutter/Dart SDK is not installed in the authoring environment, so these changes have not been compiled, run on Android, or tested with real device file picker/share behavior. Restore is a high-risk feature; test it with dummy records and confirm the current database remains recoverable before relying on it.

## Manual test checklist
1. Add dummy student and 2 transactions; note calculated balance.
2. Create backup and save it outside the device/app folder.
3. Add another dummy transaction after backup.
4. Restore backup; confirm the later transaction is gone and backup-era data is restored.
5. Try selecting a random non-SQLite file; restore should reject it.
6. Try a valid but unrelated SQLite file; required tables should be rejected.
7. Compare physical cash with app balance and save reconciliation; check it appears in history and audit logs.
8. Enter physical cash lower/higher than app balance; confirm signed difference is displayed correctly.
9. Repeat on device restart and, if possible, after app update.
