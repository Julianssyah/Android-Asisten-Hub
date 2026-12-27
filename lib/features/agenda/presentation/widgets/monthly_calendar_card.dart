import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/schedule_model.dart';

/// Monthly WIB calendar grid highlighting WIB Today, Selected Day, and
/// dates that contain one or more schedules (including multi-day overlaps).
class MonthlyCalendarCard extends StatelessWidget {
  const MonthlyCalendarCard({
    super.key,
    required this.strings,
    required this.focusedMonth,
    required this.selectedDate,
    required this.schedules,
    required this.onSelectDate,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onJumpToToday,
  });

  final AppStrings strings;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<ScheduleModel> schedules;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onJumpToToday;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final localeTag = strings.isIndonesian ? 'id_ID' : 'en_US';
    final monthTitle = DateFormat('MMMM yyyy', localeTag).format(focusedMonth);

    final wibNow = DateWibFormatter.nowWib();
    final todayOnly = DateTime(wibNow.year, wibNow.month, wibNow.day);

    final firstOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final leadingEmptyCells = firstOfMonth.weekday - DateTime.monday;
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    final totalCells = ((leadingEmptyCells + daysInMonth + 6) ~/ 7) * 7;

    final weekdays = strings.isIndonesian
        ? const <String>['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']
        : const <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                IconButton(
                  key: const Key('agenda_prev_month_button'),
                  onPressed: onPreviousMonth,
                  icon: const Icon(LucideIcons.chevronLeft, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
                Expanded(
                  child: Text(
                    monthTitle,
                    key: const Key('agenda_month_title'),
                    textAlign: TextAlign.center,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('agenda_next_month_button'),
                  onPressed: onNextMonth,
                  icon: const Icon(LucideIcons.chevronRight, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
                TextButton(
                  key: const Key('agenda_today_button'),
                  onPressed: onJumpToToday,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(strings.todayButton),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: weekdays
                  .map(
                    (wd) => Expanded(
                      child: Center(
                        child: Text(
                          wd,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
            const SizedBox(height: 6),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: totalCells,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                final dayNumber = index - leadingEmptyCells + 1;
                if (dayNumber < 1 || dayNumber > daysInMonth) {
                  return const SizedBox.shrink();
                }

                final cellDate = DateTime(
                  focusedMonth.year,
                  focusedMonth.month,
                  dayNumber,
                );
                final isSelected =
                    cellDate.year == selectedDate.year &&
                    cellDate.month == selectedDate.month &&
                    cellDate.day == selectedDate.day;
                final isToday =
                    cellDate.year == todayOnly.year &&
                    cellDate.month == todayOnly.month &&
                    cellDate.day == todayOnly.day;

                final hasEvents = schedules.any(
                  (s) => s.occursOnWibDate(cellDate),
                );

                return InkWell(
                  key: Key(
                    'calendar_day_${DateWibFormatter.formatDateIso(cellDate)}',
                  ),
                  onTap: () => onSelectDate(cellDate),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : isToday
                          ? AppColors.highlight
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: isToday && !isSelected
                          ? Border.all(color: AppColors.primary, width: 1.2)
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          dayNumber.toString(),
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: (isSelected || isToday)
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : isToday
                                ? AppColors.primaryPressed
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasEvents
                                ? (isSelected
                                      ? Colors.white
                                      : AppColors.primary)
                                : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
