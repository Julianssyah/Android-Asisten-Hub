import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/routing/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/transaction_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';
import 'transaction_form_sheet.dart';

Future<void> showTransactionDetailSheet(
  BuildContext context, {
  required TransactionModel transaction,
  required Map<String, AccountBalanceModel> accountsById,
  required String? accountFilterId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (sheetContext) => TransactionDetailSheet(
      transaction: transaction,
      accountsById: accountsById,
      accountFilterId: accountFilterId,
      parentContext: context,
    ),
  );
}

class TransactionDetailSheet extends ConsumerStatefulWidget {
  const TransactionDetailSheet({
    super.key,
    required this.transaction,
    required this.accountsById,
    required this.accountFilterId,
    required this.parentContext,
  });

  final TransactionModel transaction;
  final Map<String, AccountBalanceModel> accountsById;
  final String? accountFilterId;
  final BuildContext parentContext;

  @override
  ConsumerState<TransactionDetailSheet> createState() =>
      _TransactionDetailSheetState();
}

class _TransactionDetailSheetState
    extends ConsumerState<TransactionDetailSheet> {
  bool _isDeleting = false;

  Future<void> _handleEdit() async {
    final strings = ref.read(appStringsProvider);
    final parentCtx = widget.parentContext;
    Navigator.of(context).pop();
    if (!parentCtx.mounted) return;
    ScaffoldMessenger.of(parentCtx).hideCurrentSnackBar();
    final updated = await showTransactionFormSheet(
      parentCtx,
      editing: widget.transaction,
    );
    if (updated && parentCtx.mounted) {
      ScaffoldMessenger.of(parentCtx)
          .showSnackBar(SnackBar(content: Text(strings.txUpdatedSuccess)));
    }
  }

  Future<void> _handleDelete() async {
    if (_isDeleting) return;
    final strings = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteTxConfirmTitle),
        content: Text(strings.deleteTxConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('tx_delete_confirm_button'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteButton),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isDeleting = true);

    try {
      await ref
          .read(financeActionsProvider)
          .deleteTransaction(widget.transaction.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(strings.txDeletedSuccess)));
      }
    } catch (err) {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AppColors.expense,
              content: Text(strings.friendlyApiError(err)),
            ),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final tx = widget.transaction;
    final textTheme = Theme.of(context).textTheme;

    final sourceName = widget.accountsById[tx.accountId]?.name ?? tx.accountId;
    final targetName = tx.toAccountId != null
        ? (widget.accountsById[tx.toAccountId!]?.name ?? tx.toAccountId!)
        : null;
    final cleanNote = tx.cleanUserNote;
    final structuredItems = tx.effectiveItems;
    final effectiveExtraFee = tx.effectiveExtraFee;
    final effectiveDiscount = tx.effectiveDiscountAmount;
    final hasBreakdown = tx.hasStructuredBreakdown;

    final formattedAmount =
        tx.type == TransactionType.internalTransfer &&
            widget.accountFilterId == null
        ? '⇄ ${CurrencyFormatter.format(tx.amount)}'
        : CurrencyFormatter.formatSigned(
            tx.signedDeltaFor(widget.accountFilterId),
          );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SheetHeader(
            title: strings.txDetailTitle,
            subtitle: strings.transactionTypeLabel(tx.type),
            onClose: () => Navigator.of(context).pop(),
            closeTooltip: strings.closeButton,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    tx.title,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formattedAmount,
                      maxLines: 1,
                      softWrap: false,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _DetailRow(
                    label: strings.txCategoryLabel,
                    value: strings.categoryDisplayLabel(tx.category),
                  ),
                  _DetailRow(
                    label: tx.type == TransactionType.internalTransfer
                        ? strings.txSourceAccountLabel
                        : strings.txAccountLabel,
                    value: sourceName,
                  ),
                  if (targetName != null)
                    _DetailRow(
                      label: strings.txTargetAccountLabel,
                      value: targetName,
                    ),
                  _DetailRow(
                    label: strings.txDateTimeLabel,
                    value: DateWibFormatter.formatWibDateTime(
                      tx.transactionDateWib,
                      localeCode: strings.language.code,
                    ),
                  ),
                  _DetailRow(
                    label: strings.txSourceMethodLabel,
                    value: strings.sourceMethodLabel(tx.sourceMethod),
                  ),
                  if (tx.realBalanceSnapshot != null)
                    _DetailRow(
                      label: strings.realBalanceSnapshotLabel,
                      value: CurrencyFormatter.format(tx.realBalanceSnapshot!),
                    ),
                  if (cleanNote != null && cleanNote.isNotEmpty)
                    _DetailRow(
                      label: strings.noteOptionalLabel,
                      value: cleanNote,
                    ),
                ],
              ),
            ),
          ),
          if (hasBreakdown) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              key: const Key('tx_detail_breakdown_card'),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      strings.txItemsLabel,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...structuredItems.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${item.name} ×${item.qty}',
                                style: textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  CurrencyFormatter.format(item.lineTotal),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (structuredItems.isNotEmpty) const Divider(height: 16),
                    if (structuredItems.isNotEmpty)
                      _DetailRow(
                        label: strings.txItemsSubtotalLabel,
                        value: CurrencyFormatter.format(
                          tx.effectiveItemsSubtotal,
                        ),
                      ),
                    if (effectiveExtraFee > 0)
                      _DetailRow(
                        label: strings.txExtraFeeLabel,
                        value: '+${CurrencyFormatter.format(effectiveExtraFee)}',
                      ),
                    if (effectiveDiscount > 0)
                      _DetailRow(
                        label: strings.txDiscountAmountLabel,
                        value: '-${CurrencyFormatter.format(effectiveDiscount)}',
                      ),
                    _DetailRow(
                      label: strings.txFinalTotalLabel,
                      value: CurrencyFormatter.format(tx.amount),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!tx.isDeletableHere)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.highlight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.highlightBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.info,
                        size: 16,
                        color: AppColors.primaryPressed,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.loanManagedHint,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.primaryPressed,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      key: const Key('tx_detail_open_loans_button'),
                      onPressed: () {
                        final parentCtx = widget.parentContext;
                        Navigator.of(context).pop();
                        if (parentCtx.mounted) {
                          parentCtx.push(AppRoutes.loans);
                        }
                      },
                      icon: const Icon(LucideIcons.handCoins, size: 15),
                      label: Text(strings.openLoansMenuCta),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        backgroundColor: AppColors.surface,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: <Widget>[
                if (tx.isEditable) ...<Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('tx_detail_edit_button'),
                      onPressed: _isDeleting ? null : _handleEdit,
                      icon: const Icon(LucideIcons.pencil, size: 16),
                      label: Text(strings.editButton),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('tx_detail_delete_button'),
                    onPressed: _isDeleting ? null : _handleDelete,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.expense,
                      side: BorderSide(
                        color: AppColors.expense.withValues(alpha: 0.4),
                      ),
                    ),
                    icon: _isDeleting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.trash2, size: 16),
                    label: Text(strings.deleteButton),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
