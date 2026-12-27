import 'package:asisten_pribadi/core/utils/date_wib_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  group('DateWibFormatter', () {
    test('converts UTC timestamp to Asia/Jakarta (WIB, UTC+07:00) cleanly', () {
      final utc = DateTime.utc(2026, 12, 24, 17, 30, 0); // 00:30 WIB next day!
      final wib = DateWibFormatter.toWibWallClock(utc);
      expect(wib.year, 2026);
      expect(wib.month, 12);
      expect(wib.day, 25);
      expect(wib.hour, 0);
      expect(wib.minute, 30);
      expect(DateWibFormatter.todayDateString(clock: utc), '2026-12-25');
      expect(DateWibFormatter.currentPeriodMonth(clock: utc), '2026-12');
    });

    test('parses DATE-only YYYY-MM-DD without UTC day shift', () {
      final parsed = DateWibFormatter.parseDateOnly('2026-02-28');
      expect(parsed, isNotNull);
      expect(parsed!.year, 2026);
      expect(parsed.month, 2);
      expect(parsed.day, 28);
      expect(DateWibFormatter.parseDateOnly('2026-02-30'), isNull);
    });

    test('builds half-open [startInclusive, endExclusive) ranges in WIB', () {
      final dayRange = DateWibFormatter.wibDayRange('2026-12-31');
      expect(dayRange.startInclusiveIso, '2026-12-31T00:00:00+07:00');
      expect(dayRange.endExclusiveIso, '2027-01-01T00:00:00+07:00');

      final monthRange = DateWibFormatter.wibMonthRange('2026-12');
      expect(monthRange.startInclusiveIso, '2026-12-01T00:00:00+07:00');
      expect(monthRange.endExclusiveIso, '2027-01-01T00:00:00+07:00');
    });

    test('computes last day of previous month at 23:59:59+07:00', () {
      expect(
        DateWibFormatter.lastDayOfPreviousMonthWibIso('2026-03'),
        '2026-02-28T23:59:59+07:00',
      );
      expect(
        DateWibFormatter.lastDayOfPreviousMonthWibIso('2024-03'),
        '2024-02-29T23:59:59+07:00',
      );
      expect(
        DateWibFormatter.lastDayOfPreviousMonthWibIso('2026-01'),
        '2025-12-31T23:59:59+07:00',
      );
    });

    test('formats 24-hour date-time strings in id and en locales', () {
      final wib = DateTime(2026, 12, 24, 18, 25);
      expect(
        DateWibFormatter.formatWibDateTime(wib, localeCode: 'id'),
        '24 Des 2026, 18:25',
      );
      expect(
        DateWibFormatter.formatWibDateTime(wib, localeCode: 'en'),
        '24 Dec 2026, 18:25',
      );
      expect(DateWibFormatter.formatTime24(wib), '18:25');
    });
  });
}
