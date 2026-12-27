import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/transaction_model.dart';

/// Ledger list item showing title, category, account(s), WIB HH:mm, and signed/coloured amount.
class LedgerTile extends StatelessWidget {
  const LedgerTile({
    super.key,
    required this.transaction,
    required this.accountsById,
    required this.accountFilterId,
    required this.strings,
    required this.onTap,
    this.compactAmounts = false,
  });

  final TransactionModel transaction;
  final Map<String, AccountBalanceModel> accountsById;
  final String? accountFilterId;
  final AppStrings strings;
  final VoidCallback onTap;
  final bool compactAmounts;

  Color _amountColor() {
    switch (transaction.type) {
      case TransactionType.income:
      case TransactionType.loanRepayment:
      case TransactionType.debtIn:
      case TransactionType.openingBalance:
        return AppColors.income;
      case TransactionType.expense:
      case TransactionType.loanOut:
      case TransactionType.debtRepayment:
        return AppColors.expense;
      case TransactionType.adjustment:
        return AppColors.warning;
      case TransactionType.internalTransfer:
        return AppColors.primaryPressed;
    }
  }

  String _formattedAmount() {
    final localeCode = strings.language.code;
    if (transaction.type == TransactionType.internalTransfer) {
      if (accountFilterId == null) {
        final formatted = CurrencyFormatter.formatDisplay(
          transaction.amount,
          compact: compactAmounts,
          localeCode: localeCode,
        );
        return '⇄ $formatted';
      }
      final delta = transaction.signedDeltaFor(accountFilterId);
      return CurrencyFormatter.formatSignedDisplay(
        delta,
        compact: compactAmounts,
        localeCode: localeCode,
      );
    }
    return CurrencyFormatter.formatSignedDisplay(
      transaction.signedDeltaFor(accountFilterId),
      compact: compactAmounts,
      localeCode: localeCode,
    );
  }

  IconData _leadingIcon() {
    return switch (transaction.type) {
      TransactionType.income ||
      TransactionType.loanRepayment ||
      TransactionType.debtIn ||
      TransactionType.openingBalance => LucideIcons.arrowDownLeft,
      TransactionType.expense ||
      TransactionType.loanOut ||
      TransactionType.debtRepayment => LucideIcons.arrowUpRight,
      TransactionType.adjustment => LucideIcons.slidersHorizontal,
      TransactionType.internalTransfer => LucideIcons.arrowLeftRight,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = _amountColor();
    final sourceAccName =
        accountsById[transaction.accountId]?.name ?? transaction.accountId;
    final targetAccName = transaction.toAccountId != null
        ? (accountsById[transaction.toAccountId!]?.name ??
              transaction.toAccountId!)
        : null;
    final accountLabel = targetAccName != null
        ? '$sourceAccName → $targetAccName'
        : sourceAccName;
    final timeStr = DateWibFormatter.formatTime24(
      transaction.transactionDateWib,
    );

    return Card(
      key: Key('ledger_tile_${transaction.id}'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_leadingIcon(), size: 18, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      transaction.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          '${strings.categoryDisplayLabel(transaction.category)} • $accountLabel • $timeStr',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (transaction.sourceMethod != 'manual')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.highlight,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.highlightBorder,
                              ),
                            ),
                            child: Text(
                              strings.sourceMethodLabel(
                                transaction.sourceMethod,
                              ),
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.primaryPressed,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 136),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _formattedAmount(),
                    maxLines: 1,
                    softWrap: false,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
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
    );
  }
}
