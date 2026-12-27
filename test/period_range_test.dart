import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/utils/date_wib_formatter.dart';
import 'package:asisten_pribadi/core/utils/period_range.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    DateWibFormatter.ensureInitialized();
  });

  group('resolvePeriodRange (WIB)', () {
    test('today resolves [today 00:00 WIB, tomorrow 00:00 WIB)', () {
      // 2026-12-24 17:30 UTC == 2026-12-25 00:30 WIB
      final clock = DateTime.utc(2026, 12, 24, 17, 30);
      final range = resolvePeriodRange(FilterPeriod.today, clock: clock);
      expect(range.startInclusiveIso, '2026-12-25T00:00:00+07:00');
      expect(range.endExclusiveIso, '2026-12-26T00:00:00+07:00');
    });

    test('week starts on Monday and crosses month/year boundaries cleanly', () {
      // 2026-12-31 10:00 UTC == 2026-12-31 17:00 WIB (Thursday)
      final clock = DateTime.utc(2026, 12, 31, 10, 0);
      final range = resolvePeriodRange(FilterPeriod.week, clock: clock);
      expect(range.startInclusiveIso, '2026-12-28T00:00:00+07:00');
      expect(range.endExclusiveIso, '2027-01-04T00:00:00+07:00');
    });

    test('month resolves current WIB calendar month', () {
      final clock = DateTime.utc(2026, 12, 15, 5, 0);
      final range = resolvePeriodRange(FilterPeriod.month, clock: clock);
      expect(range.startInclusiveIso, '2026-12-01T00:00:00+07:00');
      expect(range.endExclusiveIso, '2027-01-01T00:00:00+07:00');
    });

    test('year resolves current WIB calendar year', () {
      final clock = DateTime.utc(2026, 6, 1, 5, 0);
      final range = resolvePeriodRange(FilterPeriod.year, clock: clock);
      expect(range.startInclusiveIso, '2026-01-01T00:00:00+07:00');
      expect(range.endExclusiveIso, '2027-01-01T00:00:00+07:00');
    });

    test('custom converts inclusive end date to next day exclusive', () {
      final range = resolvePeriodRange(
        FilterPeriod.custom,
        customStart: DateTime(2026, 11, 28),
        customEndInclusive: DateTime(2026, 11, 30),
      );
      expect(range.startInclusiveIso, '2026-11-28T00:00:00+07:00');
      expect(range.endExclusiveIso, '2026-12-01T00:00:00+07:00');
    });

    test('custom with null dates falls back to current WIB month', () {
      final clock = DateTime.utc(2026, 12, 10, 5, 0);
      final range = resolvePeriodRange(FilterPeriod.custom, clock: clock);
      expect(range.startInclusiveIso, '2026-12-01T00:00:00+07:00');
      expect(range.endExclusiveIso, '2027-01-01T00:00:00+07:00');
    });
  });
}
