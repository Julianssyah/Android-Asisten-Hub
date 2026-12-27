import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../providers/finance_providers.dart';

/// Horizontal strip of account balance cards followed by an "Add Account" card.
class AccountsStrip extends ConsumerWidget {
  const AccountsStrip({
    super.key,
    required this.strings,
    required this.selectedAccountId,
    required this.onTapAccount,
    required this.onTapAddAccount,
    this.compactAmounts = false,
  });

  final AppStrings strings;
  final String? selectedAccountId;
  final ValueChanged<AccountBalanceModel> onTapAccount;
  final VoidCallback onTapAddAccount;
  final bool compactAmounts;

  IconData _kindIcon(AccountKind kind) {
    return switch (kind) {
      AccountKind.cash => LucideIcons.wallet,
      AccountKind.bank => LucideIcons.landmark,
      AccountKind.ewallet => LucideIcons.smartphone,
      AccountKind.investment => LucideIcons.trendingUp,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshotAsync = ref.watch(accountsSnapshotProvider);
    final textTheme = Theme.of(context).textTheme;
    final localeCode = strings.language.code;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              strings.accountsSectionTitle,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 12),
            if (snapshotAsync.hasValue)
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      strings.accountsTotalCaption(
                        CurrencyFormatter.formatDisplay(
                          snapshotAsync.value!.totalBalance,
                          compact: compactAmounts,
                          localeCode: localeCode,
                        ),
                      ),
                      maxLines: 1,
                      softWrap: false,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        snapshotAsync.when(
          loading: () => const SizedBox(
            height: 108,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.circleAlert,
                    color: AppColors.expense,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      strings.friendlyApiError(err),
                      style: textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(accountsSnapshotProvider),
                    child: Text(strings.retryButton),
                  ),
                ],
              ),
            ),
          ),
          data: (snapshot) {
            final accounts = snapshot.accounts;
            return SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: accounts.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  if (index == accounts.length) {
                    return _AddAccountCard(
                      key: const Key('add_account_card'),
                      label: strings.addAccountLabel,
                      onTap: onTapAddAccount,
                    );
                  }
                  final account = accounts[index];
                  final isSelected = account.id == selectedAccountId;
                  return SizedBox(
                    width: 176,
                    child: InkWell(
                      key: Key('account_card_${account.id}'),
                      onTap: () => onTapAccount(account),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.highlight
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  _kindIcon(account.kind),
                                  size: 16,
                                  color: AppColors.primaryPressed,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    strings.accountKindLabel(account.kind),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              account.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                CurrencyFormatter.formatDisplay(
                                  account.balance,
                                  compact: compactAmounts,
                                  localeCode: localeCode,
                                ),
                                maxLines: 1,
                                softWrap: false,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? AppColors.primaryPressed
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
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _AddAccountCard extends StatelessWidget {
  const _AddAccountCard({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: 132,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.highlight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.highlightBorder),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(
                LucideIcons.plus,
                color: AppColors.primaryPressed,
                size: 22,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.primaryPressed,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
