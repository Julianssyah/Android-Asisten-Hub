import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/subscription_model.dart';

/// Displays up to 3 nearest active recurring bills (`upcoming_bills`) with `Bayar` CTA.
class UpcomingBillsCard extends StatelessWidget {
  const UpcomingBillsCard({
    super.key,
    required this.strings,
    required this.localeCode,
    required this.upcomingBills,
    required this.onPayBill,
    this.compactAmounts = false,
  });

  final AppStrings strings;
  final String localeCode;
  final List<SubscriptionModel> upcomingBills;
  final ValueChanged<SubscriptionModel> onPayBill;
  final bool compactAmounts;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final billsToShow = upcomingBills.take(3).toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.receiptText,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.upcomingBillsTitle,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (billsToShow.isEmpty)
              Text(
                strings.upcomingBillsEmpty,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
            else
              ...billsToShow.map((bill) {
                final dueCalendar = bill.nextDueCalendar;
                final dueDateText = dueCalendar != null
                    ? DateWibFormatter.formatDate(
                        dueCalendar,
                        localeCode: localeCode,
                      )
                    : bill.nextDueDate;

                final Color statusColor;
                final Color statusBg;
                final IconData statusIcon;
                if (bill.isOverdue) {
                  statusColor = AppColors.expense;
                  statusBg = AppColors.expenseSurface;
                  statusIcon = LucideIcons.circleAlert;
                } else if (bill.isDueSoon) {
                  statusColor = AppColors.warning;
                  statusBg = AppColors.warningSurface;
                  statusIcon = LucideIcons.clock;
                } else {
                  statusColor = AppColors.primaryPressed;
                  statusBg = AppColors.highlight;
                  statusIcon = LucideIcons.calendarCheck;
                }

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
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                bill.name,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${CurrencyFormatter.formatDisplay(bill.amount, compact: compactAmounts, localeCode: localeCode)} • ${strings.billingCycleLabel(bill.billingCycle)} • $dueDateText',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      statusIcon,
                                      size: 12,
                                      color: statusColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      strings.billDueBadge(bill.daysUntilDue),
                                      style: textTheme.labelSmall?.copyWith(
                                        color: statusColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          key: Key('pay_bill_button_${bill.id}'),
                          onPressed: () => onPayBill(bill),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: Text(strings.payButton),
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
