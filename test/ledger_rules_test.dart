import 'package:flutter_test/flutter_test.dart';
import 'package:tabungan_siswa/ledger_rules.dart';

void main() {
  group('parseRupiah', () {
    test('parses plain digits', () => expect(LedgerRules.parseRupiah('25000'), 25000));
    test('parses Indonesian formatted input', () => expect(LedgerRules.parseRupiah('Rp 25.000'), 25000));
    test('rejects blank, zero, negative and malformed input', () {
      expect(() => LedgerRules.parseRupiah(''), throwsFormatException);
      expect(() => LedgerRules.parseRupiah('0'), throwsFormatException);
      expect(() => LedgerRules.parseRupiah('-1000'), throwsFormatException);
      expect(() => LedgerRules.parseRupiah('10abc'), throwsFormatException);
    });
    test('allows zero for cash-count input', () => expect(LedgerRules.parseNonnegativeRupiah('Rp 0'), 0));
    test('parses positive cash-count input', () => expect(LedgerRules.parseNonnegativeRupiah('1.250.000'), 1250000));
  });
  group('balance and withdrawal rules', () {
    test('computes net balance', () => expect(LedgerRules.balance(50000, 12000), 38000));
    test('allows exact-balance withdrawal', () => expect(LedgerRules.canWithdraw(10000, 10000), isTrue));
    test('blocks overdraw', () => expect(LedgerRules.canWithdraw(10000, 10001), isFalse));
    test('blocks zero and negative withdrawals', () {
      expect(LedgerRules.canWithdraw(10000, 0), isFalse);
      expect(LedgerRules.canWithdraw(10000, -1), isFalse);
    });
  });
  group('date range', () {
    final start = DateTime(2026, 12, 1);
    final end = DateTime(2026, 12, 5);
    test('includes start and end days at all times', () {
      expect(LedgerRules.isWithinDateRange(DateTime(2026, 12, 1, 0, 0), start, end), isTrue);
      expect(LedgerRules.isWithinDateRange(DateTime(2026, 12, 5, 23, 59, 59), start, end), isTrue);
    });
    test('excludes days outside range', () {
      expect(LedgerRules.isWithinDateRange(DateTime(2026, 11, 30, 23, 59), start, end), isFalse);
      expect(LedgerRules.isWithinDateRange(DateTime(2026, 12, 6), start, end), isFalse);
    });
  });
}
