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
}

