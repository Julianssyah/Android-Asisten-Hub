import '../constants/app_constants.dart';
import 'date_wib_formatter.dart';

/// Resolves a [FilterPeriod] into a half-open `[startInclusive, endExclusive)`
/// ISO-8601 WIB (`+07:00`) query range.
///
/// Uses calendar `DateTime(y, m, d ± n)` arithmetic to avoid DST/24h pitfalls.
WibTimestampRange resolvePeriodRange(
  FilterPeriod period, {
  DateTime? customStart,
  DateTime? customEndInclusive,
  DateTime? clock,
}) {
  final now = DateWibFormatter.nowWib(clock: clock);
  final today = DateTime(now.year, now.month, now.day);

  switch (period) {
    case FilterPeriod.today:
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      return WibTimestampRange(
        startInclusiveIso:
            '${DateWibFormatter.formatDateIso(today)}T00:00:00${AppConstants.wibOffset}',
        endExclusiveIso:
            '${DateWibFormatter.formatDateIso(tomorrow)}T00:00:00${AppConstants.wibOffset}',
      );
    case FilterPeriod.week:
      final daysSinceMonday = today.weekday - DateTime.monday;
      final monday = DateTime(
        today.year,
        today.month,
        today.day - daysSinceMonday,
      );
      final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
      return WibTimestampRange(
        startInclusiveIso:
            '${DateWibFormatter.formatDateIso(monday)}T00:00:00${AppConstants.wibOffset}',
        endExclusiveIso:
            '${DateWibFormatter.formatDateIso(nextMonday)}T00:00:00${AppConstants.wibOffset}',
      );
    case FilterPeriod.month:
      final monthStr =
          '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}';
      return DateWibFormatter.wibMonthRange(monthStr);
    case FilterPeriod.year:
      final startYear = DateTime(today.year, 1, 1);
      final nextYear = DateTime(today.year + 1, 1, 1);
      return WibTimestampRange(
        startInclusiveIso:
            '${DateWibFormatter.formatDateIso(startYear)}T00:00:00${AppConstants.wibOffset}',
        endExclusiveIso:
            '${DateWibFormatter.formatDateIso(nextYear)}T00:00:00${AppConstants.wibOffset}',
      );
    case FilterPeriod.custom:
      if (customStart != null && customEndInclusive != null) {
        return DateWibFormatter.wibCustomDateRange(
          customStart,
          customEndInclusive,
        );
      }
      final monthStr =
          '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}';
      return DateWibFormatter.wibMonthRange(monthStr);
  }
}
