/// Pure rules for the savings ledger. Kept separate so they can be tested
/// without an Android device or SQLite plugin.
class LedgerRules {
  /// Accepts digits with common Indonesian formatting and returns whole rupiah.
  /// Rejects empty input, negative values, and values that overflow int parsing.
  static int parseRupiah(String input) {
    final raw = input.trim();
    if (raw.isEmpty) throw const FormatException('Nominal wajib diisi.');
    if (raw.contains('-') || !RegExp(r'^[0-9.,\sRp]+$', caseSensitive: false).hasMatch(raw)) {
      throw const FormatException('Format nominal tidak valid.');
    }
    final normalized = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final value = int.tryParse(normalized);
    if (value == null || value <= 0) {
      throw const FormatException('Nominal harus lebih besar dari nol.');
    }
    return value;
  }

  static int parseNonnegativeRupiah(String input) {
    final raw = input.trim();
    if (raw.isEmpty) throw const FormatException('Nominal wajib diisi.');
    if (raw.contains('-') || !RegExp(r'^[0-9.,\sRp]+$', caseSensitive: false).hasMatch(raw)) {
      throw const FormatException('Format nominal tidak valid.');
    }
    final normalized = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final value = int.tryParse(normalized);
    if (value == null) throw const FormatException('Nominal tidak valid.');
    return value;
  }

  static int balance(int deposits, int withdrawals) {
    if (deposits < 0 || withdrawals < 0) {
      throw ArgumentError('Total transaksi tidak boleh negatif.');
    }
    return deposits - withdrawals;
  }

  static bool canWithdraw(int currentBalance, int amount) =>
      currentBalance >= 0 && amount > 0 && amount <= currentBalance;

  /// Inclusive date filtering by calendar day, independent of time of day.
  static bool isWithinDateRange(DateTime timestamp, DateTime start, DateTime end) {
    final from = DateTime(start.year, start.month, start.day);
    final untilExclusive = DateTime(end.year, end.month, end.day).add(const Duration(days: 1));
    return !timestamp.isBefore(from) && timestamp.isBefore(untilExclusive);
  }
}
