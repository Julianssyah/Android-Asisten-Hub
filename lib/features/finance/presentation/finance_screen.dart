import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/dashboard_overview_model.dart';
import '../../../../data/models/monthly_audit_model.dart';
import '../../../../data/models/transaction_model.dart';
import '../../dashboard/presentation/sheets/monthly_audit_sheet.dart';
import '../providers/finance_providers.dart';
import '../providers/receipt_scan_providers.dart';
import 'sheets/account_actions_sheet.dart';
import 'sheets/account_form_sheet.dart';
import 'sheets/pdf_export_preview_sheet.dart';
import 'sheets/receipt_scan_sheet.dart';
import 'sheets/transaction_detail_sheet.dart';
import 'sheets/transaction_form_sheet.dart';
import 'widgets/accounts_strip.dart';
import 'widgets/finance_overview_card.dart';
import 'widgets/ledger_tile.dart';
import 'widgets/period_filter_bar.dart';

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(aiRateLimitProvider.notifier).syncWithServer();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(financeLedgerProvider.notifier).loadMore();
    }
  }

  Future<void> _handleRefresh() async {
    ref.invalidate(accountsSnapshotProvider);
    ref.invalidate(financeMonthlyAuditProvider);
    ref.read(aiRateLimitProvider.notifier).syncWithServer();
    try {
      await ref.read(financeLedgerProvider.notifier).refresh();
    } catch (_) {
      // AsyncValue error state renders the retry card safely.
    }
  }

  Future<void> _handleScanReceipt() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final saved = await showReceiptScanFlow(context);
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.receiptSavedSuccess)));
    }
  }

  Future<void> _handleOpenPdfExport() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await showPdfExportPreviewSheet(context);
  }

  Future<void> _handleOpenMonthlyAudit(MonthlyAuditModel? audit) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final periodMonth = (audit != null && audit.periodMonth.isNotEmpty)
        ? audit.periodMonth
        : DateWibFormatter.todayDateString().substring(0, 7);
    final saved = await showMonthlyAuditSheet(
      context,
      periodMonth: periodMonth,
    );
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.auditCompletedSuccess)));
    }
  }

  Future<void> _handleAddTransaction() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final saved = await showTransactionFormSheet(context);
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.txSavedSuccess)));
    }
  }

  Future<void> _handleAddAccount() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final saved = await showAccountFormSheet(context);
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.accountCreatedSuccess)));
    }
  }

  List<_LedgerListEntry> _buildLedgerEntries(List<TransactionModel> items) {
    final entries = <_LedgerListEntry>[];
    String? lastDateKey;
    for (final tx in items) {
      final dateKey = DateWibFormatter.formatDateIso(tx.transactionDateWib);
      if (dateKey != lastDateKey) {
        entries.add(_LedgerDateEntry(tx.transactionDateWib));
        lastDateKey = dateKey;
      }
      entries.add(_LedgerTxEntry(tx));
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final compactAmounts = ref.watch(compactCurrencyProvider);
    final filter = ref.watch(financeFilterProvider);
    final ledgerAsync = ref.watch(financeLedgerProvider);
    final accountsSnapshot = ref.watch(accountsSnapshotProvider).value;

    final accountsById = <String, AccountBalanceModel>{
      if (accountsSnapshot != null)
        for (final acc in accountsSnapshot.accounts) acc.id: acc,
    };

    return ledgerAsync.when(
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
                      strings.financeLoadErrorTitle,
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
                      key: const Key('finance_retry_button'),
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
      data: (ledger) {
        final ledgerEntries = _buildLedgerEntries(ledger.items);
        // 5 header slots + ledgerEntries + 1 footer slot.
        const headerCount = 5;
        final totalItemCount = headerCount + ledgerEntries.length + 1;

        return RefreshIndicator(
          onRefresh: _handleRefresh,
          child: ListView.builder(
            key: const Key('finance_ledger_listview'),
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: totalItemCount,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          strings.tabFinance,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        key: const Key('finance_add_tx_button'),
                        onPressed: _handleAddTransaction,
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: Text(strings.quickAddTransactionCta),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                      ),
                    ],
                  ),
                );
              }

              if (index == 1) {
                final auditModel = ref.watch(financeMonthlyAuditProvider).value;
                final aiLock = ref.watch(aiRateLimitProvider);
                final nowUtc = DateTime.now().toUtc();
                final isScanLocked = aiLock.isActiveAt(nowUtc);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      FinanceOverviewCard(
                        strings: strings,
                        realBalance: ledger.realBalance,
                        summary: ledger.summary,
                        periodLabel: strings.periodLabel(filter.period),
                        compactAmounts: compactAmounts,
                        onToggleCompact: () =>
                            ref.read(compactCurrencyProvider.notifier).toggle(),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            ActionChip(
                              key: const Key('finance_scan_receipt_button'),
                              avatar: Icon(
                                isScanLocked
                                    ? LucideIcons.lock
                                    : LucideIcons.scanLine,
                                size: 16,
                                color: isScanLocked
                                    ? AppColors.warning
                                    : AppColors.primaryPressed,
                              ),
                              label: Text(
                                isScanLocked
                                    ? '${strings.scanLockedChipPrefix} ${aiLock.formattedCountdownAt(nowUtc)}'
                                    : strings.scanReceiptCta,
                              ),
                              backgroundColor: isScanLocked
                                  ? AppColors.warningSurface
                                  : AppColors.highlight,
                              side: BorderSide(
                                color: isScanLocked
                                    ? AppColors.warning.withValues(alpha: 0.4)
                                    : AppColors.highlightBorder,
                              ),
                              onPressed: isScanLocked
                                  ? null
                                  : _handleScanReceipt,
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              key: const Key('finance_open_loans_button'),
                              avatar: const Icon(
                                LucideIcons.handCoins,
                                size: 16,
                                color: AppColors.primaryPressed,
                              ),
                              label: Text(strings.loansMenuLabel),
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(color: AppColors.border),
                              onPressed: () => context.push(AppRoutes.loans),
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              key: const Key(
                                'finance_open_subscriptions_button',
                              ),
                              avatar: const Icon(
                                LucideIcons.receiptText,
                                size: 16,
                                color: AppColors.primaryPressed,
                              ),
                              label: Text(strings.subscriptionsMenuLabel),
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(color: AppColors.border),
                              onPressed: () =>
                                  context.push(AppRoutes.subscriptions),
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              key: const Key('finance_open_audit_button'),
                              avatar: Icon(
                                LucideIcons.clipboardCheck,
                                size: 16,
                                color:
                                    auditModel?.status ==
                                        MonthlyAuditStatus.completed
                                    ? AppColors.income
                                    : AppColors.warning,
                              ),
                              label: Text(
                                auditModel != null
                                    ? '${strings.monthlyAuditMenuLabel} • ${strings.auditStatusBadge(auditModel.status)}'
                                    : strings.monthlyAuditMenuLabel,
                              ),
                              backgroundColor:
                                  auditModel?.status ==
                                      MonthlyAuditStatus.completed
                                  ? AppColors.incomeSurface
                                  : AppColors.warningSurface,
                              side: BorderSide(
                                color:
                                    (auditModel?.status ==
                                                MonthlyAuditStatus.completed
                                            ? AppColors.income
                                            : AppColors.warning)
                                        .withValues(alpha: 0.35),
                              ),
                              onPressed: () =>
                                  _handleOpenMonthlyAudit(auditModel),
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              key: const Key('finance_export_pdf_button'),
                              avatar: const Icon(
                                LucideIcons.fileDown,
                                size: 16,
                                color: AppColors.primaryPressed,
                              ),
                              label: Text(strings.exportPdfCta),
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(color: AppColors.border),
                              onPressed: _handleOpenPdfExport,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              if (index == 2) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PeriodFilterBar(
                    strings: strings,
                    localeCode: strings.language.code,
                    selectedPeriod: filter.period,
                    customStart: filter.customStart,
                    customEnd: filter.customEnd,
                    onSelectPeriod: (period) => ref
                        .read(financeFilterProvider.notifier)
                        .setPeriod(period),
                    onSelectCustomRange: (start, end) => ref
                        .read(financeFilterProvider.notifier)
                        .setCustomRange(start, end),
                  ),
                );
              }

              if (index == 3) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: AccountsStrip(
                    strings: strings,
                    selectedAccountId: filter.accountId,
                    compactAmounts: compactAmounts,
                    onTapAccount: (account) {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      showAccountActionsSheet(context, account: account);
                    },
                    onTapAddAccount: _handleAddAccount,
                  ),
                );
              }

              if (index == 4) {
                final filteredAccountName = filter.accountId != null
                    ? (accountsById[filter.accountId!]?.name ??
                          filter.accountId!)
                    : null;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              strings.ledgerSectionTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PopupMenuButton<TransactionType?>(
                            key: const Key('ledger_type_filter_button'),
                            onSelected: (selected) => ref
                                .read(financeFilterProvider.notifier)
                                .setType(selected),
                            itemBuilder: (context) =>
                                <PopupMenuEntry<TransactionType?>>[
                                  PopupMenuItem<TransactionType?>(
                                    value: null,
                                    child: Text(strings.allTypesLabel),
                                  ),
                                  ...TransactionType.values.map(
                                    (type) => PopupMenuItem<TransactionType?>(
                                      value: type,
                                      child: Text(
                                        strings.transactionTypeLabel(type),
                                      ),
                                    ),
                                  ),
                                ],
                            child: Chip(
                              avatar: const Icon(
                                LucideIcons.filter,
                                size: 14,
                                color: AppColors.primaryPressed,
                              ),
                              label: Text(
                                filter.type != null
                                    ? strings.transactionTypeLabel(filter.type!)
                                    : strings.allTypesLabel,
                              ),
                              backgroundColor: filter.type != null
                                  ? AppColors.highlight
                                  : AppColors.surface,
                            ),
                          ),
                        ],
                      ),
                      if (filteredAccountName != null) ...<Widget>[
                        const SizedBox(height: 6),
                        InputChip(
                          key: const Key('ledger_account_filter_chip'),
                          label: Text(
                            strings.filteredByAccountLabel(filteredAccountName),
                          ),
                          backgroundColor: AppColors.highlight,
                          side: const BorderSide(
                            color: AppColors.highlightBorder,
                          ),
                          onDeleted: () => ref
                              .read(financeFilterProvider.notifier)
                              .setAccount(null),
                        ),
                      ],
                    ],
                  ),
                );
              }

              final entryIndex = index - headerCount;
              if (entryIndex < ledgerEntries.length) {
                final entry = ledgerEntries[entryIndex];
                if (entry is _LedgerDateEntry) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 6),
                    child: Text(
                      DateWibFormatter.formatDate(
                        entry.dateWib,
                        localeCode: strings.language.code,
                      ),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }
                final tx = (entry as _LedgerTxEntry).transaction;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LedgerTile(
                    transaction: tx,
                    accountsById: accountsById,
                    accountFilterId: filter.accountId,
                    strings: strings,
                    compactAmounts: compactAmounts,
                    onTap: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      showTransactionDetailSheet(
                        context,
                        transaction: tx,
                        accountsById: accountsById,
                        accountFilterId: filter.accountId,
                      );
                    },
                  ),
                );
              }

              // Footer slot
              if (ledger.items.isEmpty) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: <Widget>[
                        const Icon(
                          LucideIcons.inbox,
                          size: 28,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          strings.ledgerEmptyTitle,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (ledger.isLoadingMore) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              if (ledger.loadMoreError != null) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: <Widget>[
                      Text(
                        strings.friendlyApiError(ledger.loadMoreError!),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.expense),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () =>
                            ref.read(financeLedgerProvider.notifier).loadMore(),
                        child: Text(strings.retryButton),
                      ),
                    ],
                  ),
                );
              }

              if (ledger.hasMore) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: OutlinedButton(
                    key: const Key('ledger_load_more_button'),
                    onPressed: () =>
                        ref.read(financeLedgerProvider.notifier).loadMore(),
                    child: Text(strings.loadMoreButton),
                  ),
                );
              }

              return const SizedBox.shrink();
            },
          ),
        );
      },
    );
  }
}

sealed class _LedgerListEntry {
  const _LedgerListEntry();
}

class _LedgerDateEntry extends _LedgerListEntry {
  const _LedgerDateEntry(this.dateWib);
  final DateTime dateWib;
}

class _LedgerTxEntry extends _LedgerListEntry {
  const _LedgerTxEntry(this.transaction);
  final TransactionModel transaction;
}
