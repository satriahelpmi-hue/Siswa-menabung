# Milestone 2 — Integrity and Export Implementation Notes

## Data safety requirements
1. Transaction IDs are unique.
2. Database write operations use transactions.
3. Withdrawals must be checked against current ledger balance within the write transaction.
4. Wrong entries are voided, never silently deleted; correction reason is required.
5. A voided transaction is excluded from balances and export totals, but remains visible in audit history.
6. Student records with ledger entries are archived, not deleted.
7. Student name and class snapshots remain in each transaction, so later student edits do not rewrite history.

## Export format
XLSX should contain `Riwayat Transaksi`, `Rekap Siswa`, and `Ringkasan` sheets. DOCX should use a landscape table with columns No, Date-Time, Name, Class, Deposit, Withdrawal and totals. Export creates a copy; it never clears database data.

## Required pre-release checks
- Validate files open in Microsoft Excel and Word/LibreOffice on actual device.
- Compare generated totals with manually calculated ledger.
- Test interruption during writes, low storage, repeated Save taps, restart, backup and restore.
- Do not claim production readiness before these tests.

## Milestone 3 — UI pengelolaan siswa dan koreksi transaksi

- Kelola siswa: tambah/edit nama dan kelas, tampilkan siswa nonaktif, arsipkan tanpa menghapus sejarah.
- Lihat saldo per siswa.
- Detail transaksi dan koreksi melalui pembatalan (void) yang meminta alasan, tidak menghapus catatan transaksi.
- Log perubahan ditampilkan dalam layar tersendiri.
- Ringkasan totals dan transaksi terbaru diperbarui dari database.

Catatan: belum dikompilasi di Flutter SDK pada lingkungan ini. Uji manual dan uji perangkat tetap wajib sebelum dipakai untuk pencatatan uang sebenarnya.
