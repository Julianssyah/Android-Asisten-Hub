import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../constants/app_constants.dart';

/// Represents a half-open `[startInclusive, endExclusive)` WIB query range.
class WibTimestampRange {
  const WibTimestampRange({
    required this.startInclusiveIso,
    required this.endExclusiveIso,
  });

  final String startInclusiveIso;
  final String endExclusiveIso;
}

/// Centralized `Asia/Jakarta` (WIB, UTC+07:00) date & timestamp utilities.
///
/// Always separates calendar `DATE` values (`YYYY-MM-DD`, never UTC-shifted)
/// from `TIMESTAMPTZ` instants converted into WIB wall-clock time.
abstract final class DateWibFormatter {
  static bool _tzInitialized = false;
  static tz.Location? _jakartaLocation;

  static const Duration _wibOffsetDuration = Duration(
    hours: AppConstants.wibUtcOffsetHours,
  );

  /// Initializes the timezone database explicitly to `Asia/Jakarta`.
  static void ensureInitialized() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    _jakartaLocation = tz.getLocation(AppConstants.wibTimezone);
    tz.setLocalLocation(_jakartaLocation!);
    _tzInitialized = true;
  }

  /// Converts any [DateTime] instant into a wall-clock [DateTime] in WIB.
  ///
  /// When `ensureInitialized()` has run, uses `TZDateTime` in `Asia/Jakarta`.
  /// Otherwise falls back deterministically to `UTC + 07:00`.
  static DateTime toWibWallClock(DateTime instant) {
    final utc = instant.toUtc();
    if (_jakartaLocation != null) {
      final tzDt = tz.TZDateTime.from(utc, _jakartaLocation!);
      return DateTime(
        tzDt.year,
        tzDt.month,
        tzDt.day,
        tzDt.hour,
        tzDt.minute,
        tzDt.second,
        tzDt.millisecond,
        tzDt.microsecond,
      );
    }
    final shifted = utc.add(_wibOffsetDuration);
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
      shifted.millisecond,
      shifted.microsecond,
    );
  }

  /// Current WIB wall-clock date/time.
  static DateTime nowWib({DateTime? clock}) {
    return toWibWallClock(clock ?? DateTime.now().toUtc());
  }

  /// Returns today's calendar date in WIB as `YYYY-MM-DD`.
  static String todayDateString({DateTime? clock}) {
    return formatDateIso(nowWib(clock: clock));
  }

  /// Returns current business period month in WIB as `YYYY-MM`.
  static String currentPeriodMonth({DateTime? clock}) {
    final wib = nowWib(clock: clock);
    return '${wib.year.toString().padLeft(4, '0')}-${wib.month.toString().padLeft(2, '0')}';
  }

  /// Formats a calendar date (`year`, `month`, `day`) as `YYYY-MM-DD`.
  static String formatDateIso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a PostgreSQL `DATE` (`YYYY-MM-DD`) strictly as a local calendar date
  /// without UTC conversion shifting the day.
  static DateTime? parseDateOnly(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final candidate = DateTime(year, month, day);
    if (candidate.year != year ||
        candidate.month != month ||
        candidate.day != day) {
      return null;
    }
    return candidate;
  }

  /// Parses a backend `TIMESTAMPTZ` string and returns a WIB wall-clock [DateTime].
  static DateTime? parseTimestampToWib(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    // Local datetime string without offset is interpreted as WIB (+07:00).
    if (RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d{1,6})?)?$')
        .hasMatch(trimmed)) {
      final normalized = trimmed.length == 16
          ? '$trimmed:00+07:00'
          : '$trimmed+07:00';
      final parsed = DateTime.tryParse(normalized);
      return parsed == null ? null : toWibWallClock(parsed);
    }

    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    return toWibWallClock(parsed);
  }

  /// Formats a WIB wall-clock [DateTime] into ISO-8601 `+07:00` for backend requests.
  static String formatWibWallClockAsIso(DateTime wibWallClock) {
    final y = wibWallClock.year.toString().padLeft(4, '0');
    final m = wibWallClock.month.toString().padLeft(2, '0');
    final d = wibWallClock.day.toString().padLeft(2, '0');
    final hh = wibWallClock.hour.toString().padLeft(2, '0');
    final mm = wibWallClock.minute.toString().padLeft(2, '0');
    final ss = wibWallClock.second.toString().padLeft(2, '0');
    return '$y-$m-${d}T$hh:$mm:$ss${AppConstants.wibOffset}';
  }

  /// Converts a WIB wall-clock [DateTime] into a timezone-aware [tz.TZDateTime]
  /// anchored strictly to `Asia/Jakarta` (`UTC+07:00`).
  static tz.TZDateTime toJakartaTzDateTime(DateTime wibWallClock) {
    ensureInitialized();
    final location = _jakartaLocation!;
    return tz.TZDateTime(
      location,
      wibWallClock.year,
      wibWallClock.month,
      wibWallClock.day,
      wibWallClock.hour,
      wibWallClock.minute,
      wibWallClock.second,
    );
  }

  /// Formats an instant in 24-hour WIB display format, e.g. `24 Des 2026, 18:25`
  /// (`id`) or `24 Dec 2026, 18:25` (`en`).
  static String formatDateTime(DateTime instant, {String localeCode = 'id'}) {
    final wib = toWibWallClock(instant);
    return formatWibDateTime(wib, localeCode: localeCode);
  }

  /// Formats a WIB wall-clock [DateTime] in 24-hour format (`d MMM yyyy, HH:mm`).
  static String formatWibDateTime(
    DateTime wibWallClock, {
    String localeCode = 'id',
  }) {
    final intlLocale = localeCode == 'en' ? 'en_US' : 'id_ID';
    return DateFormat('d MMM yyyy, HH:mm', intlLocale).format(wibWallClock);
  }

  /// Formats a calendar date (`DATE` or WIB wall-clock) as `d MMM yyyy`.
  static String formatDate(DateTime calendarDate, {String localeCode = 'id'}) {
    final intlLocale = localeCode == 'en' ? 'en_US' : 'id_ID';
    return DateFormat('d MMM yyyy', intlLocale).format(calendarDate);
  }

  /// Formats a WIB wall-clock time as `HH:mm`.
  static String formatTime24(DateTime wibWallClock) {
    final hh = wibWallClock.hour.toString().padLeft(2, '0');
    final mm = wibWallClock.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Returns `[startInclusive, endExclusive)` ISO bounds for a single WIB day.
  static WibTimestampRange wibDayRange(String yyyyMmDd) {
    final date = parseDateOnly(yyyyMmDd);
    if (date == null) {
      throw ArgumentError.value(
        yyyyMmDd,
        'yyyyMmDd',
        'Invalid YYYY-MM-DD date',
      );
    }
    return wibCustomDateRange(date, date);
  }

  /// Returns `[startInclusive, endExclusive)` ISO bounds for a `YYYY-MM` WIB month.
  static WibTimestampRange wibMonthRange(String periodMonth) {
    final match = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])$').firstMatch(periodMonth);
    if (match == null) {
      throw ArgumentError.value(
        periodMonth,
        'periodMonth',
        'Invalid YYYY-MM period',
      );
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final start = DateTime(year, month, 1);
    final nextMonthStart = month == 12
        ? DateTime(year + 1, 1, 1)
        : DateTime(year, month + 1, 1);
    return WibTimestampRange(
      startInclusiveIso:
          '${formatDateIso(start)}T00:00:00${AppConstants.wibOffset}',
      endExclusiveIso:
          '${formatDateIso(nextMonthStart)}T00:00:00${AppConstants.wibOffset}',
    );
  }

  /// Converts an inclusive `[startDate, endDateInclusive]` calendar range into
  /// a half-open `[start 00:00 WIB, nextDayAfterEnd 00:00 WIB)` range.
  static WibTimestampRange wibCustomDateRange(
    DateTime startDate,
    DateTime endDateInclusive,
  ) {
    final startOnly = DateTime(startDate.year, startDate.month, startDate.day);
    final endOnly = DateTime(
      endDateInclusive.year,
      endDateInclusive.month,
      endDateInclusive.day,
    );
    if (endOnly.isBefore(startOnly)) {
      throw ArgumentError('endDateInclusive cannot be before startDate');
    }
    final exclusiveEnd = endOnly.add(const Duration(days: 1));
    return WibTimestampRange(
      startInclusiveIso:
          '${formatDateIso(startOnly)}T00:00:00${AppConstants.wibOffset}',
      endExclusiveIso:
          '${formatDateIso(exclusiveEnd)}T00:00:00${AppConstants.wibOffset}',
    );
  }

  /// Returns `YYYY-MM-DDT23:59:59+07:00` for the last day of the month prior
  /// to [periodMonth] (`YYYY-MM`), matching `getLastDayOfPreviousMonthWibTimestamp`.
  static String lastDayOfPreviousMonthWibIso(String periodMonth) {
    final match = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])$').firstMatch(periodMonth);
    if (match == null) {
      throw ArgumentError.value(
        periodMonth,
        'periodMonth',
        'Invalid YYYY-MM period',
      );
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    // Day 0 of current month yields last day of previous month.
    final lastDayPrevMonth = DateTime(year, month, 0);
    return '${formatDateIso(lastDayPrevMonth)}T23:59:59${AppConstants.wibOffset}';
  }
}
