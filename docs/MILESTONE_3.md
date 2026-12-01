# Milestone 3 — Student management and transaction correction

- Student CRUD: add and edit name/class; inactive students remain in history.
- Transaction correction: void with a reason and audit log; records are retained.
- Student balance display, transaction details, audit history.

## Milestone 4 — Export reports
- Excel: transaction list for selected date range and full-history student balances.
- Word: summary for selected range, transaction listing, and student balance overview.
- Export uses generated local files and Android share sheet. It does not mutate or clear the ledger.

## Limitations
The code has not been built or run with Flutter in this environment. Word document is assembled as a minimal OOXML document; compatibility and formatting must be tested in Microsoft Word/LibreOffice/WPS. Excel formatting is basic and should be tested in Excel/WPS. This is not production-ready for real funds until tested and backed up.
