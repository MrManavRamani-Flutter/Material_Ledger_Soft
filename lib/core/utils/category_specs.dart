import '../constants/app_strings.dart';

/// Category-specific specification rules for Sequence, Beads, and Thread.
abstract final class CategorySpecs {
  /// Sequence and Beads use MM (size); Thread does not.
  static bool usesMm(String category) => category != AppStrings.catThread;

  /// Only Sequence uses Mtr (length per unit); Beads and Thread do not.
  static bool usesMtr(String category) => category == AppStrings.catSequence;

  /// Sensible default unit for a given material category.
  static String defaultUnit(String category) {
    switch (category) {
      case AppStrings.catThread:
        return 'piece';
      case AppStrings.catBeads:
        return 'pcs';
      case AppStrings.catSequence:
      default:
        return 'firka';
    }
  }

  /// Calculates line item amount:
  /// - For Sequence with Mtr > 0: `mtr * rate * qty` (rate is per-meter rate)
  /// - Otherwise (Thread, Beads, or Mtr <= 0): `qty * rate`
  static double calculateAmount({
    required String category,
    required double mtr,
    required double qty,
    required double rate,
  }) {
    if (usesMtr(category) && mtr > 0) {
      return mtr * rate * qty;
    }
    return qty * rate;
  }

  /// Formats a rate preserving up to 6 decimal places (at least 2 decimals),
  /// e.g. 0.21667 -> "0.21667", 0.36 -> "0.36", 100 -> "100.00".
  static String formatRate(double rate) {
    final s = rate.toStringAsFixed(6).replaceFirst(RegExp(r'0+$'), '');
    if (s.endsWith('.')) return '${s}00';
    final dot = s.indexOf('.');
    if (dot == -1) return '$s.00';
    final decimals = s.length - dot - 1;
    return decimals == 1 ? '${s}0' : s;
  }
}

