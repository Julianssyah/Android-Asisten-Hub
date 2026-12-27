import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/schedule_model.dart';

/// Displays today's schedules in WIB sorted by `is_all_day DESC, start_at ASC`.
class TodaySchedulesCard extends StatelessWidget {
  const TodaySchedulesCard({
    super.key,
    required this.strings,
    required this.schedules,
  });

  final AppStrings strings;
  final List<ScheduleModel> schedules;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.calendarClock,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.todaySchedulesTitle,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (schedules.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  strings.todaySchedulesEmpty,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              )
            else
              ...schedules.map((item) {
                final timeLabel = item.isAllDay
                    ? strings.allDayLabel
                    : item.endAtWib != null
                    ? '${DateWibFormatter.formatTime24(item.startAtWib)} - ${DateWibFormatter.formatTime24(item.endAtWib!)}'
                    : DateWibFormatter.formatTime24(item.startAtWib);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.highlight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.highlightBorder,
                            ),
                          ),
                          child: Text(
                            timeLabel,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.primaryPressed,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                item.title,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  decoration: item.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: item.isCompleted
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Wrap(
                                spacing: 8,
                                children: <Widget>[
                                  Text(
                                    strings.scheduleCategoryDisplayLabel(
                                      item.category,
                                    ),
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  if (item.isCompleted)
                                    Text(
                                      strings.completedBadge,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.income,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
