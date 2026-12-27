import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_wib_formatter.dart';

/// Horizontal ChoiceChip period filter bar supporting Today, Week, Month, Year, and Custom.
class PeriodFilterBar extends StatelessWidget {
  const PeriodFilterBar({
    super.key,
    required this.strings,
    required this.localeCode,
    required this.selectedPeriod,
    required this.customStart,
    required this.customEnd,
    required this.onSelectPeriod,
    required this.onSelectCustomRange,
  });

  final AppStrings strings;
  final String localeCode;
  final FilterPeriod selectedPeriod;
  final DateTime? customStart;
  final DateTime? customEnd;
  final ValueChanged<FilterPeriod> onSelectPeriod;
  final void Function(DateTime start, DateTime end) onSelectCustomRange;

  Key _chipKey(FilterPeriod period) {
    return switch (period) {
      FilterPeriod.today => const Key('period_chip_today'),
      FilterPeriod.week => const Key('period_chip_week'),
      FilterPeriod.month => const Key('period_chip_month'),
      FilterPeriod.year => const Key('period_chip_year'),
      FilterPeriod.custom => const Key('period_chip_custom'),
    };
  }

  Future<void> _pickCustomRange(BuildContext context) async {
    final nowWib = DateWibFormatter.nowWib();
    final todayOnly = DateTime(nowWib.year, nowWib.month, nowWib.day);
    final firstDate = DateTime(2020);
    final lastDate = DateTime(nowWib.year + 1, 12, 31);

    final initialStart = customStart ?? DateTime(nowWib.year, nowWib.month, 1);
    final initialEnd = customEnd ?? todayOnly;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: DateTimeRange(
        start: initialStart.isBefore(firstDate) ? firstDate : initialStart,
        end: initialEnd.isAfter(lastDate) ? lastDate : initialEnd,
      ),
    );

    if (picked != null) {
      onSelectCustomRange(
        DateTime(picked.start.year, picked.start.month, picked.start.day),
        DateTime(picked.end.year, picked.end.month, picked.end.day),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Wrap(
            spacing: 8,
            children: FilterPeriod.values
                .map((period) {
                  final isSelected = selectedPeriod == period;
                  return ChoiceChip(
                    key: _chipKey(period),
                    label: Text(strings.periodLabel(period)),
                    selected: isSelected,
                    selectedColor: AppColors.highlight,
                    side: BorderSide(
                      color: isSelected ? AppColors.primary : AppColors.border,
                    ),
                    labelStyle: textTheme.labelMedium?.copyWith(
                      color: isSelected
                          ? AppColors.primaryPressed
                          : AppColors.textPrimary,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                    onSelected: (_) {
                      if (period == FilterPeriod.custom) {
                        _pickCustomRange(context);
                      } else {
                        onSelectPeriod(period);
                      }
                    },
                  );
                })
                .toList(growable: false),
          ),
        ),
        if (selectedPeriod == FilterPeriod.custom &&
            customStart != null &&
            customEnd != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            '${DateWibFormatter.formatDate(customStart!, localeCode: localeCode)} – ${DateWibFormatter.formatDate(customEnd!, localeCode: localeCode)}',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.primaryPressed,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}
