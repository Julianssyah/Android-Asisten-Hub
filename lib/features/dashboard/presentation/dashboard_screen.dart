import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_wib_formatter.dart';
import '../../../data/models/subscription_model.dart';
import '../../../data/models/todo_model.dart';
import '../../finance/presentation/sheets/transaction_form_sheet.dart';
import '../providers/dashboard_provider.dart';
import 'sheets/monthly_audit_sheet.dart';
import 'sheets/pay_subscription_sheet.dart';
import 'widgets/bill_alerts_banner.dart';
import 'widgets/finance_summary_card.dart';
import 'widgets/monthly_audit_banner.dart';
import 'widgets/today_schedules_card.dart';
import 'widgets/todo_overview_card.dart';
import 'widgets/upcoming_bills_card.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _isDismissingAudit = false;
  final Set<String> _busyTodoIds = <String>{};

  Future<void> _handleDismissAudit(String periodMonth) async {
    if (_isDismissingAudit) return;
    final strings = ref.read(appStringsProvider);
    setState(() => _isDismissingAudit = true);

    try {
      await ref
          .read(dashboardOverviewProvider.notifier)
          .dismissMonthlyAudit(periodMonth);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.auditDismissedSuccess)));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.friendlyApiError(err))));
      }
    } finally {
      if (mounted) {
        setState(() => _isDismissingAudit = false);
      }
    }
  }

  Future<void> _handleOpenAuditSheet(String periodMonth) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final saved = await showMonthlyAuditSheet(
      context,
      periodMonth: periodMonth,
    );
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.auditCompletedSuccess)));
    }
  }

  Future<void> _handleQuickAddTransaction() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final saved = await showTransactionFormSheet(context);
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.txSavedSuccess)));
    }
  }

  Future<void> _handlePayBill(SubscriptionModel bill) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final paid = await showPaySubscriptionSheet(context, subscription: bill);
    if (paid && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.payBillSuccess)));
    }
  }

  Future<void> _handleToggleTodo(TodoModel todo) async {
    if (_busyTodoIds.contains(todo.id)) return;
    final strings = ref.read(appStringsProvider);
    setState(() => _busyTodoIds.add(todo.id));

    try {
      await ref
          .read(dashboardOverviewProvider.notifier)
          .toggleTodoDone(todoId: todo.id, isDone: !todo.isDone);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.friendlyApiError(err))));
      }
    } finally {
      if (mounted) {
        setState(() => _busyTodoIds.remove(todo.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final compactAmounts = ref.watch(compactCurrencyProvider);
    final overviewAsync = ref.watch(dashboardOverviewProvider);

    return overviewAsync.when(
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
                      strings.dashboardLoadErrorTitle,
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
                      key: const Key('dashboard_retry_button'),
                      onPressed: () => ref
                          .read(dashboardOverviewProvider.notifier)
                          .refresh(),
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
      data: (overview) {
        final todayCalendar = DateWibFormatter.parseDateOnly(overview.today);
        final todayLabel = todayCalendar != null
            ? DateWibFormatter.formatDate(
                todayCalendar,
                localeCode: strings.language.code,
              )
            : overview.today;

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(dashboardOverviewProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      strings.tabDashboard,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.highlight,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.highlightBorder),
                    ),
                    child: Text(
                      '$todayLabel (WIB)',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.primaryPressed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (overview.finance.needsAudit) ...<Widget>[
                MonthlyAuditBanner(
                  strings: strings,
                  periodMonth: overview.periodMonth,
                  isDismissing: _isDismissingAudit,
                  onCheckNow: () => _handleOpenAuditSheet(overview.periodMonth),
                  onDismiss: () => _handleDismissAudit(overview.periodMonth),
                ),
                const SizedBox(height: 12),
              ],
              if (overview.alertBills.isNotEmpty) ...<Widget>[
                BillAlertsBanner(
                  strings: strings,
                  alertBills: overview.alertBills,
                  onPayBill: _handlePayBill,
                  compactAmounts: compactAmounts,
                ),
                const SizedBox(height: 12),
              ],
              FinanceSummaryCard(
                strings: strings,
                finance: overview.finance,
                onQuickAddTransaction: _handleQuickAddTransaction,
                compactAmounts: compactAmounts,
              ),
              const SizedBox(height: 12),
              TodaySchedulesCard(
                strings: strings,
                schedules: overview.todaySchedules,
              ),
              const SizedBox(height: 12),
              TodoOverviewCard(
                strings: strings,
                todayTodos: overview.todayTodos,
                tomorrowTodos: overview.tomorrowTodos,
                busyTodoIds: _busyTodoIds,
                onToggleTodo: _handleToggleTodo,
              ),
              const SizedBox(height: 12),
              UpcomingBillsCard(
                strings: strings,
                localeCode: strings.language.code,
                upcomingBills: overview.upcomingBills,
                onPayBill: _handlePayBill,
                compactAmounts: compactAmounts,
              ),
            ],
          ),
        );
      },
    );
  }
}
