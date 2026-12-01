# Test plan (before real-money use)

## Basic
- [ ] Add student; verify name and class persist after force-close/reopen.
- [ ] Add duplicate name in another class; ensure records remain distinct.
- [ ] Deposit positive amount; verify transaction and balance.
- [ ] Withdraw below balance; verify transaction and balance.
- [ ] Withdraw equal to balance; balance becomes zero.
- [ ] Withdraw greater than balance; transaction is rejected.
- [ ] Reject zero, blank, negative, and non-numeric amount.

## Durability
- [ ] Force-close app after save; reopen and verify.
- [ ] Restart Android device and verify.
- [ ] Test interrupted transaction / app process termination.
- [ ] Check app behavior with low storage.

## Integrity
- [ ] Rapidly tap Save; ensure one transaction only (not hardened in starter).
- [ ] Change student class; confirm historical class snapshots remain unchanged (edit feature not implemented).
- [ ] Validate totals against manual calculator.

## Export / backup (future milestone)
- [ ] XLSX opens in Excel/Sheets and retains date-time and numeric formats.
- [ ] DOCX opens in Word and tables print legibly.
- [ ] Backup integrity check.
- [ ] Restore to clean install; compare student and transaction counts.
- [ ] Restore must create a pre-restore backup first.
