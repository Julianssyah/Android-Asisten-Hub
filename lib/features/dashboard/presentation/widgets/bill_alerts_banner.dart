import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/subscription_model.dart';

/// Displays bills approaching or past their due date (`alert_bills`).
class BillAlertsBanner extends StatelessWidget {
  const BillAlertsBanner({
    super.key,
    required this.strings,
    required this.alertBills,
    required this.onPayBill,
    this.compactAmounts = false,
  });

  final AppStrings strings;
  final List<SubscriptionModel> alertBills;
  final ValueChanged<SubscriptionModel> onPayBill;
  final bool compactAmounts;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasOverdue = alertBills.any((bill) => bill.isOverdue);
    final accent = hasOverdue ? AppColors.expense : AppColors.warning;
    final bg = hasOverdue ? AppColors.expenseSurface : AppColors.warningSurface;

    return Container(
      key: const Key('bill_alerts_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                hasOverdue ? LucideIcons.circleAlert : LucideIcons.bellRing,
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.billAlertTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...alertBills.map((bill) {
            final itemAccent = bill.isOverdue
                ? AppColors.expense
                : AppColors.warning;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            bill.name,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                CurrencyFormatter.formatDisplay(
                                  bill.amount,
                                  compact: compactAmounts,
                                  localeCode: strings.language.code,
                                ),
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                strings.billDueBadge(bill.daysUntilDue),
                                style: textTheme.labelSmall?.copyWith(
                                  color: itemAccent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => onPayBill(bill),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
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
    );
  }
}
