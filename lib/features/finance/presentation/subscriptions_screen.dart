import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/subscription_model.dart';
import '../../dashboard/presentation/sheets/pay_subscription_sheet.dart';
import '../providers/finance_providers.dart';
import '../providers/subscriptions_providers.dart';
import 'sheets/subscription_form_sheet.dart';

class SubscriptionsScreen extends ConsumerStatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  ConsumerState<SubscriptionsScreen> createState() =>
      _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends ConsumerState<SubscriptionsScreen> {
  final Set<String> _busyIds = <String>{};

  Future<void> _handleRefresh() async {
    ref.invalidate(accountsSnapshotProvider);
    ref.invalidate(subscriptionsOverviewProvider);
    try {
      await ref.read(subscriptionsOverviewProvider.future);
    } catch (_) {
      // AsyncValue renders retry UI.
    }
  }

  Future<void> _handleAddSubscription() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final created = await showSubscriptionFormSheet(context);
    if (created && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.subscriptionCreatedSuccess)),
      );
    }
  }

  Future<void> _handleEditSubscription(SubscriptionModel sub) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final updated = await showSubscriptionFormSheet(context, editing: sub);
    if (updated && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.subscriptionUpdatedSuccess)),
      );
    }
  }

  Future<void> _handlePayBill(SubscriptionModel sub) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final paid = await showPaySubscriptionSheet(context, subscription: sub);
    if (paid && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.payBillSuccess)));
    }
  }

  Future<void> _handleToggleActive(
    SubscriptionModel sub,
    bool nextActive,
  ) async {
    if (_busyIds.contains(sub.id)) return;
    final strings = ref.read(appStringsProvider);
    setState(() => _busyIds.add(sub.id));

    try {
      await ref
          .read(subscriptionsActionsProvider)
          .updateSubscription(id: sub.id, isActive: nextActive);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.expense,
            content: Text(strings.friendlyApiError(err)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyIds.remove(sub.id));
      }
    }
  }

  Future<void> _handleDelete(SubscriptionModel sub) async {
    if (_busyIds.contains(sub.id)) return;
    final strings = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteSubscriptionConfirmTitle),
        content: Text(strings.deleteSubscriptionConfirmBody(sub.name)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('sub_delete_confirm_button'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteButton),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _busyIds.add(sub.id));

    try {
      await ref.read(subscriptionsActionsProvider).deleteSubscription(sub.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.subscriptionDeletedSuccess)),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.expense,
            content: Text(strings.friendlyApiError(err)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyIds.remove(sub.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final compactAmounts = ref.watch(compactCurrencyProvider);
    final subsAsync = ref.watch(subscriptionsOverviewProvider);
    final textTheme = Theme.of(context).textTheme;
    final localeCode = strings.language.code;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.subscriptionsTitle),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              key: const Key('subscriptions_add_button'),
              onPressed: _handleAddSubscription,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(strings.addSubscriptionButton),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: subsAsync.when(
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
                          strings.subscriptionsLoadErrorTitle,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          strings.friendlyApiError(err),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          key: const Key('subscriptions_retry_button'),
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
            final subsById = <String, SubscriptionModel>{
              for (final s in snapshot.items) s.id: s,
            };

            return RefreshIndicator(
              onRefresh: _handleRefresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: <Widget>[
                  if (snapshot.items.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.receiptText,
                              size: 28,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              strings.subscriptionsEmptyTitle,
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...snapshot.items.map(
                      (sub) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SubscriptionCard(
                          subscription: sub,
                          strings: strings,
                          localeCode: localeCode,
                          compactAmounts: compactAmounts,
                          isBusy: _busyIds.contains(sub.id),
                          onPay: () => _handlePayBill(sub),
                          onEdit: () => _handleEditSubscription(sub),
                          onDelete: () => _handleDelete(sub),
                          onToggleActive: (val) =>
                              _handleToggleActive(sub, val),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    strings.recentPaymentsTitle,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (snapshot.recentPayments.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          strings.recentPaymentsEmpty,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Column(
                        children: <Widget>[
                          for (
                            var i = 0;
                            i < snapshot.recentPayments.length;
                            i++
                          ) ...<Widget>[
                            if (i > 0) const Divider(height: 1),
                            Builder(
                              builder: (context) {
                                final payment = snapshot.recentPayments[i];
                                final subName =
                                    subsById[payment.subscriptionId]?.name ??
                                    strings.subscriptionsMenuLabel;
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    LucideIcons.circleCheck,
                                    size: 18,
                                    color: AppColors.income,
                                  ),
                                  title: Text(
                                    subName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    DateWibFormatter.formatWibDateTime(
                                      payment.paidAtWib,
                                      localeCode: localeCode,
                                    ),
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  trailing: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 128,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        CurrencyFormatter.formatDisplay(
                                          payment.paidAmount,
                                          compact: compactAmounts,
                                          localeCode: localeCode,
                                        ),
                                        maxLines: 1,
                                        softWrap: false,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.expense,
                                          fontFeatures: const <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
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

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({
    required this.subscription,
    required this.strings,
    required this.localeCode,
    required this.compactAmounts,
    required this.isBusy,
    required this.onPay,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleActive,
  });

  final SubscriptionModel subscription;
  final AppStrings strings;
  final String localeCode;
  final bool compactAmounts;
  final bool isBusy;
  final VoidCallback onPay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggleActive;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final sub = subscription;
    final dueCalendar = sub.nextDueCalendar;
    final dueText = dueCalendar != null
        ? DateWibFormatter.formatDate(dueCalendar, localeCode: localeCode)
        : sub.nextDueDate;

    final Color statusColor;
    final Color statusBg;
    final String statusLabel;
    if (!sub.isActive) {
      statusColor = AppColors.textSecondary;
      statusBg = AppColors.background;
      statusLabel = strings.subscriptionStatusInactive;
    } else if (sub.isOverdue) {
      statusColor = AppColors.expense;
      statusBg = AppColors.expenseSurface;
      statusLabel = strings.billDueBadge(sub.daysUntilDue);
    } else if (sub.isDueSoon) {
      statusColor = AppColors.warning;
      statusBg = AppColors.warningSurface;
      statusLabel = strings.billDueBadge(sub.daysUntilDue);
    } else {
      statusColor = AppColors.primaryPressed;
      statusBg = AppColors.highlight;
      statusLabel =
          '${strings.subscriptionStatusScheduled} • ${strings.billDueBadge(sub.daysUntilDue)}';
    }

    return Card(
      key: Key('subscription_card_${sub.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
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
                              statusLabel,
                              style: textTheme.labelSmall?.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            strings.categoryDisplayLabel(sub.category),
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        sub.name,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: sub.isActive
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${CurrencyFormatter.formatDisplay(sub.amount, compact: compactAmounts, localeCode: localeCode)} • ${strings.billingCycleLabel(sub.billingCycle)} • $dueText',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  key: Key('sub_active_switch_${sub.id}'),
                  value: sub.isActive,
                  onChanged: isBusy ? null : onToggleActive,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                OutlinedButton.icon(
                  key: Key('sub_edit_button_${sub.id}'),
                  onPressed: isBusy ? null : onEdit,
                  icon: const Icon(LucideIcons.pencil, size: 14),
                  label: Text(strings.editButton),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
                OutlinedButton.icon(
                  key: Key('sub_delete_button_${sub.id}'),
                  onPressed: isBusy ? null : onDelete,
                  icon: const Icon(LucideIcons.trash2, size: 14),
                  label: Text(strings.deleteButton),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.expense,
                    side: BorderSide(
                      color: AppColors.expense.withValues(alpha: 0.35),
                    ),
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
                if (sub.isActive)
                  FilledButton.icon(
                    key: Key('sub_pay_button_${sub.id}'),
                    onPressed: isBusy ? null : onPay,
                    icon: const Icon(LucideIcons.creditCard, size: 14),
                    label: Text(strings.payButton),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
