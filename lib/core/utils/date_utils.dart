/// Safe calendar date arithmetic handling month-end dates and leap years.
abstract final class DaretDateUtils {
  /// Adds [months] to [date], clamping to the last valid day of the target month
  /// (e.g., Jan 31 + 1 month -> Feb 28 or Feb 29 on leap years).
  static DateTime addMonthsSafe(DateTime date, int months) {
    final totalMonths = (date.year * 12 + (date.month - 1)) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final maxDay = daysInMonth(targetYear, targetMonth);
    final targetDay = date.day > maxDay ? maxDay : date.day;
    return DateTime(targetYear, targetMonth, targetDay);
  }

  static int daysInMonth(int year, int month) {
    if (month == 2) {
      final isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
      return isLeap ? 29 : 28;
    }
    const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return days[month - 1];
  }

  /// Computes the scheduled cycle date for [cycleIndex] (0-based).
  static DateTime computeCycleDate({
    required DateTime startDate,
    required int cycleIndex,
    required String frequency, // weekly, biweekly, monthly, custom
    int? customIntervalDays,
  }) {
    switch (frequency) {
      case 'weekly':
        return startDate.add(Duration(days: 7 * cycleIndex));
      case 'biweekly':
        return startDate.add(Duration(days: 14 * cycleIndex));
      case 'custom':
        final step = (customIntervalDays != null && customIntervalDays > 0)
            ? customIntervalDays
            : 30;
        return startDate.add(Duration(days: step * cycleIndex));
      case 'monthly':
      default:
        return addMonthsSafe(startDate, cycleIndex);
    }
  }
}
