import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/ledger_page_model.dart';

/// Displays the all-time real balance and period-filtered income/expense/adjustment metrics.
class FinanceOverviewCard extends StatelessWidget {
  const FinanceOverviewCard({
    super.key,
    required this.strings,
    required this.realBalance,
    required this.summary,
    required this.periodLabel,
    this.compactAmounts = false,
    this.onToggleCompact,
  });

  final AppStrings strings;
  final int realBalance;
  final PeriodSummary summary;
  final String periodLabel;
  final bool compactAmounts;
  final VoidCallback? onToggleCompact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final localeCode = strings.language.code;

    final incomeBox = _PeriodMetricBox(
      valueKey: const Key('finance_period_income'),
      icon: LucideIcons.arrowDownLeft,
      label: strings.periodIncomeLabel,
      value: CurrencyFormatter.formatDisplay(
        summary.income,
        compact: compactAmounts,
        localeCode: localeCode,
      ),
      accent: AppColors.income,
      background: AppColors.incomeSurface,
    );

    final expenseBox = _PeriodMetricBox(
      valueKey: const Key('finance_period_expense'),
      icon: LucideIcons.arrowUpRight,
      label: strings.periodExpenseLabel,
      value: CurrencyFormatter.formatDisplay(
        summary.expense,
        compact: compactAmounts,
        localeCode: localeCode,
      ),
      accent: AppColors.expense,
      background: AppColors.expenseSurface,
    );

    Widget buildAdjustmentBox({required bool horizontal}) {
      return _PeriodMetricBox(
        valueKey: const Key('finance_period_adjustment'),
        icon: LucideIcons.slidersHorizontal,
        label: strings.periodAdjustmentLabel,
        value: CurrencyFormatter.formatSignedDisplay(
          summary.adjustment,
          compact: compactAmounts,
          localeCode: localeCode,
        ),
        accent: AppColors.warning,
        background: AppColors.warningSurface,
        horizontal: horizontal,
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    strings.remainingMoneyLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (onToggleCompact != null) ...<Widget>[
                  Tooltip(
                    message: strings.compactToggleTooltip,
                    child: InkWell(
                      key: const Key('compact_currency_toggle'),
                      onTap: onToggleCompact,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: compactAmounts
                              ? AppColors.primary
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: compactAmounts
                                ? AppColors.primary
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          strings.compactToggleChip(compactAmounts),
                          style: textTheme.labelSmall?.copyWith(
                            color: compactAmounts
                                ? Colors.white
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  flex: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.highlight,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.highlightBorder),
                    ),
                    child: Text(
                      periodLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.primaryPressed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                CurrencyFormatter.formatDisplay(
                  realBalance,
                  compact: compactAmounts,
                  localeCode: localeCode,
                ),
                key: const Key('finance_real_balance'),
                maxLines: 1,
                softWrap: false,
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 520) {
                  return Row(
                    children: <Widget>[
                      Expanded(child: incomeBox),
                      const SizedBox(width: 8),
                      Expanded(child: expenseBox),
                      const SizedBox(width: 8),
                      Expanded(child: buildAdjustmentBox(horizontal: false)),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(child: incomeBox),
                        const SizedBox(width: 8),
                        Expanded(child: expenseBox),
                      ],
                    ),
                    const SizedBox(height: 8),
                    buildAdjustmentBox(horizontal: true),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodMetricBox extends StatelessWidget {
  const _PeriodMetricBox({
    required this.valueKey,
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.background,
    this.horizontal = false,
  });

  final Key valueKey;
  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final Color background;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final badge = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, size: 13, color: accent),
    );

    final valueText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: horizontal ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        value,
        key: valueKey,
        maxLines: 1,
        softWrap: false,
        style: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: accent,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: horizontal
          ? Row(
              children: <Widget>[
                badge,
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(flex: 2, child: valueText),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                badge,
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                valueText,
              ],
            ),
    );
  }
}
