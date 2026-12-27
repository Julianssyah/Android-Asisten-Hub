import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/loan_model.dart';
import '../providers/finance_providers.dart';
import '../providers/loans_providers.dart';
import 'sheets/loan_detail_sheet.dart';
import 'sheets/loan_form_sheet.dart';
import 'sheets/loan_repay_sheet.dart';

class LoansScreen extends ConsumerStatefulWidget {
  const LoansScreen({super.key});

  @override
  ConsumerState<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends ConsumerState<LoansScreen> {
  LoanDirection? _directionFilter;

  Future<void> _handleRefresh() async {
    ref.invalidate(accountsSnapshotProvider);
    ref.invalidate(loansOverviewProvider);
    try {
      await ref.read(loansOverviewProvider.future);
    } catch (_) {
      // AsyncValue error renders retry card.
    }
  }

  Future<void> _handleAddLoan() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final created = await showLoanFormSheet(context);
    if (created && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.loanCreatedSuccess)));
    }
  }

  Future<void> _handleRepayLoan(FinanceLoanModel loan) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final repaid = await showLoanRepaySheet(context, loan: loan);
    if (repaid && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.loanRepaidSuccess)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final compactAmounts = ref.watch(compactCurrencyProvider);
    final loansAsync = ref.watch(loansOverviewProvider);
    final accountsSnapshot = ref.watch(accountsSnapshotProvider).value;

    final accountsById = <String, AccountBalanceModel>{
      if (accountsSnapshot != null)
        for (final acc in accountsSnapshot.accounts) acc.id: acc,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.loansTitle),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              key: const Key('loans_add_button'),
              onPressed: _handleAddLoan,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(strings.addLoanButton),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: loansAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          LucideIcons.circleAlert,
                          size: 32,
                          color: AppColors.expense,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          strings.loansLoadErrorTitle,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          strings.friendlyApiError(err),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          key: const Key('loans_retry_button'),
                          onPressed: _handleRefresh,
                          icon: const Icon(LucideIcons.refreshCw, size: 16),
                          label: Text(strings.retryButton),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          data: (snapshot) {
            final filteredItems = _directionFilter == null
                ? snapshot.items
                : snapshot.items
                      .where((item) => item.direction == _directionFilter)
                      .toList(growable: false);

            return RefreshIndicator(
              onRefresh: _handleRefresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: <Widget>[
                  _LoansSummaryCard(
                    strings: strings,
                    receivable: snapshot.receivableSummary,
                    payable: snapshot.payableSummary,
                    compactAmounts: compactAmounts,
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<LoanDirection?>(
                      showSelectedIcon: false,
                      segments: <ButtonSegment<LoanDirection?>>[
                        ButtonSegment<LoanDirection?>(
                          value: null,
                          label: Text(strings.allLoansTabLabel),
                        ),
                        ButtonSegment<LoanDirection?>(
                          value: LoanDirection.receivable,
                          label: Text(strings.receivablesTabLabel),
                        ),
                        ButtonSegment<LoanDirection?>(
                          value: LoanDirection.payable,
                          label: Text(strings.payablesTabLabel),
                        ),
                      ],
                      selected: <LoanDirection?>{_directionFilter},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          setState(() => _directionFilter = selection.first);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (filteredItems.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.handCoins,
                              size: 28,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              strings.loansEmptyTitle,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...filteredItems.map(
                      (loan) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _LoanCard(
                          loan: loan,
                          strings: strings,
                          compactAmounts: compactAmounts,
                          onTap: () => showLoanDetailSheet(
                            context,
                            loan: loan,
                            accountsById: accountsById,
                          ),
                          onRepay: () => _handleRepayLoan(loan),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LoansSummaryCard extends StatelessWidget {
  const _LoansSummaryCard({
    required this.strings,
    required this.receivable,
    required this.payable,
    required this.compactAmounts,
  });

  final AppStrings strings;
  final LoansSummary receivable;
  final LoansSummary payable;
  final bool compactAmounts;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final localeCode = strings.language.code;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _SummaryMiniTile(
                icon: LucideIcons.arrowDownLeft,
                title: strings.receivablesTabLabel,
                amount: CurrencyFormatter.formatDisplay(
                  receivable.totalRemaining,
                  compact: compactAmounts,
                  localeCode: localeCode,
                ),
                subtitle:
                    '${receivable.activeCount} / ${receivable.activeCount + receivable.settledCount}',
                accent: AppColors.income,
                bg: AppColors.incomeSurface,
                textTheme: textTheme,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SummaryMiniTile(
                icon: LucideIcons.arrowUpRight,
                title: strings.payablesTabLabel,
                amount: CurrencyFormatter.formatDisplay(
                  payable.totalRemaining,
                  compact: compactAmounts,
                  localeCode: localeCode,
                ),
                subtitle:
                    '${payable.activeCount} / ${payable.activeCount + payable.settledCount}',
                accent: AppColors.expense,
                bg: AppColors.expenseSurface,
                textTheme: textTheme,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMiniTile extends StatelessWidget {
  const _SummaryMiniTile({
    required this.icon,
    required this.title,
    required this.amount,
    required this.subtitle,
    required this.accent,
    required this.bg,
    required this.textTheme,
  });

  final IconData icon;
  final String title;
  final String amount;
  final String subtitle;
  final Color accent;
  final Color bg;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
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
                  color: bg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 13, color: accent),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                subtitle,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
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
                fontWeight: FontWeight.w800,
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

class _LoanCard extends StatelessWidget {
  const _LoanCard({
    required this.loan,
    required this.strings,
    required this.compactAmounts,
    required this.onTap,
    required this.onRepay,
  });

  final FinanceLoanModel loan;
  final AppStrings strings;
  final bool compactAmounts;
  final VoidCallback onTap;
  final VoidCallback onRepay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final localeCode = strings.language.code;
    final isReceivable = loan.direction == LoanDirection.receivable;
    final accent = isReceivable ? AppColors.income : AppColors.expense;
    final accentBg = isReceivable
        ? AppColors.incomeSurface
        : AppColors.expenseSurface;
    final statusColor = loan.isSettled ? AppColors.income : AppColors.warning;
    final statusBg = loan.isSettled
        ? AppColors.incomeSurface
        : AppColors.warningSurface;

    return Card(
      key: Key('loan_card_${loan.id}'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accentBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            strings.loanDirectionLabel(loan.direction),
                            style: textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            strings.loanStatusLabel(loan.status),
                            style: textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (loan.dueDateCalendar != null) ...<Widget>[
                    const SizedBox(width: 8),
                    Text(
                      DateWibFormatter.formatDate(
                        loan.dueDateCalendar!,
                        localeCode: localeCode,
                      ),
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          loan.borrowerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${strings.totalPrincipalLabel}: ${CurrencyFormatter.formatDisplay(loan.principalAmount, compact: compactAmounts, localeCode: localeCode)}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          strings.remainingBalanceLabel,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            CurrencyFormatter.formatDisplay(
                              loan.remainingAmount,
                              compact: compactAmounts,
                              localeCode: localeCode,
                            ),
                            maxLines: 1,
                            softWrap: false,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: loan.isSettled
                                  ? AppColors.income
                                  : AppColors.textPrimary,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!loan.isSettled) ...<Widget>[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    key: Key('loan_repay_button_${loan.id}'),
                    onPressed: onRepay,
                    icon: const Icon(LucideIcons.banknote, size: 16),
                    label: Text(strings.repayButton),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
