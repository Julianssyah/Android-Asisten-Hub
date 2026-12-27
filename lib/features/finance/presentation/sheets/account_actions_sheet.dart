import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';
import 'account_form_sheet.dart';
import 'transaction_form_sheet.dart';

Future<void> showAccountActionsSheet(
  BuildContext context, {
  required AccountBalanceModel account,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (sheetContext) =>
        AccountActionsSheet(account: account, parentContext: context),
  );
}

class AccountActionsSheet extends ConsumerStatefulWidget {
  const AccountActionsSheet({
    super.key,
    required this.account,
    required this.parentContext,
  });

  final AccountBalanceModel account;
  final BuildContext parentContext;

  @override
  ConsumerState<AccountActionsSheet> createState() =>
      _AccountActionsSheetState();
}

class _AccountActionsSheetState extends ConsumerState<AccountActionsSheet> {
  bool _isDeleting = false;

  Future<void> _handleDelete() async {
    if (_isDeleting) return;
    final strings = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteAccountConfirmTitle),
        content: Text(strings.deleteAccountConfirmBody(widget.account.name)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('account_delete_confirm_button'),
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
      await ref.read(financeActionsProvider).deleteAccount(widget.account.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(strings.accountDeletedSuccess)),
          );
      }
    } catch (err) {
      if (mounted) {
        setState(() => _isDeleting = false);
        Navigator.of(context).pop();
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

  Future<void> _handleAdjustBalance() async {
    final strings = ref.read(appStringsProvider);
    final parentCtx = widget.parentContext;
    Navigator.of(context).pop();
    if (!parentCtx.mounted) return;
    ScaffoldMessenger.of(parentCtx).hideCurrentSnackBar();
    final saved = await showTransactionFormSheet(
      parentCtx,
      initialType: TransactionType.adjustment,
      initialAccountId: widget.account.id,
    );
    if (saved && parentCtx.mounted) {
      ScaffoldMessenger.of(parentCtx)
          .showSnackBar(SnackBar(content: Text(strings.txSavedSuccess)));
    }
  }

  Future<void> _handleRename() async {
    final strings = ref.read(appStringsProvider);
    final parentCtx = widget.parentContext;
    Navigator.of(context).pop();
    if (!parentCtx.mounted) return;
    ScaffoldMessenger.of(parentCtx).hideCurrentSnackBar();
    final updated = await showAccountFormSheet(
      parentCtx,
      editing: widget.account,
    );
    if (updated && parentCtx.mounted) {
      ScaffoldMessenger.of(parentCtx)
          .showSnackBar(SnackBar(content: Text(strings.accountRenamedSuccess)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SheetHeader(
            title: widget.account.name,
            subtitle:
                '${strings.accountKindLabel(widget.account.kind)} • ${CurrencyFormatter.format(widget.account.balance)}',
            onClose: () => Navigator.of(context).pop(),
            closeTooltip: strings.closeButton,
          ),
          const SizedBox(height: 6),
          Text(
            strings.accountMovementCountLabel(widget.account.movementCount),
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            key: const Key('account_action_view_history'),
            leading: const Icon(
              LucideIcons.listFilter,
              color: AppColors.primary,
            ),
            title: Text(strings.viewHistoryLabel),
            onTap: _isDeleting
                ? null
                : () {
                    ref
                        .read(financeFilterProvider.notifier)
                        .setAccount(widget.account.id);
                    Navigator.of(context).pop();
                  },
          ),
          ListTile(
            key: const Key('account_action_adjust'),
            leading: const Icon(
              LucideIcons.slidersHorizontal,
              color: AppColors.warning,
            ),
            title: Text(strings.adjustBalanceActionLabel),
            onTap: _isDeleting ? null : _handleAdjustBalance,
          ),
          ListTile(
            key: const Key('account_action_rename'),
            leading: const Icon(
              LucideIcons.pencil,
              color: AppColors.textPrimary,
            ),
            title: Text(strings.renameAccountLabel),
            onTap: _isDeleting ? null : _handleRename,
          ),
          ListTile(
            key: const Key('account_action_delete'),
            leading: const Icon(LucideIcons.trash2, color: AppColors.expense),
            title: Text(
              strings.deleteAccountLabel,
              style: const TextStyle(color: AppColors.expense),
            ),
            onTap: _isDeleting ? null : _handleDelete,
          ),
        ],
      ),
    );
  }
}
