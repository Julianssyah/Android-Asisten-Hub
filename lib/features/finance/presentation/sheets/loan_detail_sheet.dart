import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/loan_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/loans_providers.dart';
import 'loan_form_sheet.dart';
import 'loan_repay_sheet.dart';

Future<void> showLoanDetailSheet(
  BuildContext context, {
  required FinanceLoanModel loan,
  required Map<String, AccountBalanceModel> accountsById,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => LoanDetailSheet(
      loan: loan,
      accountsById: accountsById,
      parentContext: context,
    ),
  );
}

class LoanDetailSheet extends ConsumerStatefulWidget {
  const LoanDetailSheet({
    super.key,
    required this.loan,
    required this.accountsById,
    required this.parentContext,
  });

  final FinanceLoanModel loan;
  final Map<String, AccountBalanceModel> accountsById;
  final BuildContext parentContext;

  @override
  ConsumerState<LoanDetailSheet> createState() => _LoanDetailSheetState();
}

class _LoanDetailSheetState extends ConsumerState<LoanDetailSheet> {
  bool _isDeleting = false;

  Future<void> _handleRepay() async {
    final strings = ref.read(appStringsProvider);
    final parentCtx = widget.parentContext;
    Navigator.of(context).pop();
    if (!parentCtx.mounted) return;
    ScaffoldMessenger.of(parentCtx).hideCurrentSnackBar();
    final repaid = await showLoanRepaySheet(parentCtx, loan: widget.loan);
    if (repaid && parentCtx.mounted) {
      ScaffoldMessenger.of(parentCtx)
          .showSnackBar(SnackBar(content: Text(strings.loanRepaidSuccess)));
    }
  }

  Future<void> _handleEdit() async {
    final strings = ref.read(appStringsProvider);
    final parentCtx = widget.parentContext;
    Navigator.of(context).pop();
    if (!parentCtx.mounted) return;
    ScaffoldMessenger.of(parentCtx).hideCurrentSnackBar();
    final updated = await showLoanFormSheet(parentCtx, editing: widget.loan);
    if (updated && parentCtx.mounted) {
      ScaffoldMessenger.of(parentCtx)
          .showSnackBar(SnackBar(content: Text(strings.loanUpdatedSuccess)));
    }
  }

  Future<void> _handleDelete() async {
    if (_isDeleting) return;
    final strings = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteLoanConfirmTitle),
        content: Text(strings.deleteLoanConfirmBody(widget.loan.borrowerName)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('loan_delete_confirm_button'),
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
      await ref.read(loansActionsProvider).deleteLoan(widget.loan.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(strings.loanDeletedSuccess)));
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
    final loan = widget.loan;
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SheetHeader(
            title: strings.loanDetailTitle,
            subtitle:
                '${strings.loanDirectionLabel(loan.direction)} • ${strings.loanStatusLabel(loan.status)}',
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
                    loan.borrowerName,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.remainingBalanceLabel,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      CurrencyFormatter.format(loan.remainingAmount),
                      maxLines: 1,
                      softWrap: false,
                      style: textTheme.headlineSmall?.copyWith(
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
                  const SizedBox(height: 14),
                  _LoanInfoRow(
                    label: strings.totalPrincipalLabel,
                    value: CurrencyFormatter.format(loan.principalAmount),
                  ),
                  _LoanInfoRow(
                    label: strings.totalPaidLabel,
                    value: CurrencyFormatter.format(loan.paidAmount),
                  ),
                  if (loan.direction == LoanDirection.payable)
                    _LoanInfoRow(
                      label: strings.fundingModeFieldLabel,
                      value: strings.fundingModeLabel(loan.fundingMode),
                    ),
                  if (loan.accountId != null)
                    _LoanInfoRow(
                      label: strings.txAccountLabel,
                      value:
                          widget.accountsById[loan.accountId!]?.name ??
                          loan.accountId!,
                    ),
                  _LoanInfoRow(
                    label: strings.loanDateLabel,
                    value: DateWibFormatter.formatWibDateTime(
                      loan.loanDateWib,
                      localeCode: strings.language.code,
                    ),
                  ),
                  if (loan.dueDateCalendar != null)
                    _LoanInfoRow(
                      label: strings.dueDateOptionalLabel,
                      value: DateWibFormatter.formatDate(
                        loan.dueDateCalendar!,
                        localeCode: strings.language.code,
                      ),
                    ),
                  if (loan.note != null && loan.note!.trim().isNotEmpty)
                    _LoanInfoRow(
                      label: strings.noteOptionalLabel,
                      value: loan.note!,
                    ),
                ],
              ),
            ),
          ),
          if (loan.mutations.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      strings.loanMutationsTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...loan.mutations.map((m) {
                      final accName =
                          widget.accountsById[m.accountId]?.name ?? m.accountId;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${strings.transactionTypeLabel(m.type)} • $accName',
                                    style: textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    DateWibFormatter.formatWibDateTime(
                                      m.transactionDateWib,
                                      localeCode: strings.language.code,
                                    ),
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 128),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  CurrencyFormatter.format(m.amount),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!loan.isSettled) ...<Widget>[
            FilledButton.icon(
              key: const Key('loan_detail_repay_button'),
              onPressed: _isDeleting ? null : _handleRepay,
              icon: const Icon(LucideIcons.banknote, size: 18),
              label: Text(strings.repayButton),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('loan_detail_edit_button'),
                  onPressed: _isDeleting ? null : _handleEdit,
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  label: Text(strings.editButton),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('loan_detail_delete_button'),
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

class _LoanInfoRow extends StatelessWidget {
  const _LoanInfoRow({required this.label, required this.value});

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
