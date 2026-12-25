import 'package:intl/intl.dart';

/// Formats integer minor currency units (e.g. centimes: 100000 = 1,000.00 MAD)
/// to avoid floating-point precision errors in all financial calculations.
abstract final class CurrencyFormatter {
  static const int minorUnitsPerMajor = 100;

  static int toMinor(double majorAmount) =>
      (majorAmount * minorUnitsPerMajor).round();

  static int parseMajorToMinor(String input) {
    final cleaned = input.trim().replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
    if (cleaned.isEmpty) return 0;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return 0;
    return (parsed * minorUnitsPerMajor).round();
  }

  static String formatMinor(
    int amountMinor, {
    String currencyCode = 'MAD',
    String locale = 'ar_MA',
    bool showDecimalsIfWhole = false,
  }) {
    final isNegative = amountMinor < 0;
    final absMinor = amountMinor.abs();
    final majorValue = absMinor / minorUnitsPerMajor;
    final hasFraction = absMinor % minorUnitsPerMajor != 0;

    final numberFormat = NumberFormat.decimalPatternDigits(
      locale: locale == 'ar' ? 'ar_MA' : locale,
      decimalDigits: (hasFraction || showDecimalsIfWhole) ? 2 : 0,
    );

    final formattedNumber = numberFormat.format(majorValue);
    final symbol = _currencyLabel(currencyCode, locale);
    final sign = isNegative ? '-' : '';
    return '$sign$formattedNumber $symbol';
  }

  static String _currencyLabel(String code, String locale) {
    if (code == 'MAD') {
      return locale.startsWith('ar') ? 'د.م.' : 'MAD';
    }
    return code;
  }
}
