import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/dashboard_overview_model.dart';

/// Displays total real balance across all accounts, current month income &
/// expense, and the `+ Catat Transaksi` quick action button.
class FinanceSummaryCard extends StatelessWidget {
  const FinanceSummaryCard({
    super.key,
    required this.strings,
    required this.finance,
    required this.onQuickAddTransaction,
    this.compactAmounts = false,
  });

  final AppStrings strings;
  final DashboardFinanceSummary finance;
  final VoidCallback onQuickAddTransaction;
  final bool compactAmounts;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final localeCode = strings.language.code;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.highlight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.highlightBorder),
                  ),
                  child: const Icon(
                    LucideIcons.wallet,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.remainingMoneyLabel,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.formatDisplay(
                    finance.realBalance,
                    compact: compactAmounts,
                    localeCode: localeCode,
                  ),
                  key: const Key('dashboard_real_balance'),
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
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: _MetricBox(
                    icon: LucideIcons.arrowDownLeft,
                    label: strings.monthIncomeLabel,
                    amount: CurrencyFormatter.formatDisplay(
                      finance.monthIncome,
                      compact: compactAmounts,
                      localeCode: localeCode,
                    ),
                    accent: AppColors.income,
                    background: AppColors.incomeSurface,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricBox(
                    icon: LucideIcons.arrowUpRight,
                    label: strings.monthExpenseLabel,
                    amount: CurrencyFormatter.formatDisplay(
                      finance.monthExpense,
                      compact: compactAmounts,
                      localeCode: localeCode,
                    ),
                    accent: AppColors.expense,
                    background: AppColors.expenseSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('dashboard_quick_tx_button'),
              onPressed: onQuickAddTransaction,
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(strings.quickAddTransactionCta),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.icon,
    required this.label,
    required this.amount,
    required this.accent,
    required this.background,
  });

  final IconData icon;
  final String label;
  final String amount;
  final Color accent;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 14, color: accent),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              maxLines: 1,
              softWrap: false,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: accent,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
