import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../../finance/providers/finance_providers.dart';
import '../../providers/dashboard_provider.dart';

Future<bool> showMonthlyAuditSheet(
  BuildContext context, {
  required String periodMonth,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => MonthlyAuditSheet(periodMonth: periodMonth),
  );
  return result == true;
}

class MonthlyAuditSheet extends ConsumerStatefulWidget {
  const MonthlyAuditSheet({super.key, required this.periodMonth});

  final String periodMonth;

  @override
  ConsumerState<MonthlyAuditSheet> createState() => _MonthlyAuditSheetState();
}

class _MonthlyAuditSheetState extends ConsumerState<MonthlyAuditSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _actualController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String? _selectedAccountId;
  bool _recordToLastMonth = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _actualController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int? _parseActualBalance(String raw) {
    return CurrencyFormatter.parseNonNegativeInput(raw);
  }

  Future<void> _submit(List<AccountBalanceModel> accounts) async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final actualBalance = _parseActualBalance(_actualController.text);
    if (actualBalance == null || actualBalance < 0) {
      setState(() {
        _errorMessage = strings.actualBalanceInvalidError;
      });
      return;
    }

    final accountId = _selectedAccountId ?? accounts.first.id;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(dashboardOverviewProvider.notifier)
          .completeMonthlyAudit(
            periodMonth: widget.periodMonth,
            accountId: accountId,
            actualBalance: actualBalance,
            recordToLastMonth: _recordToLastMonth,
            note: _noteController.text,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = strings.friendlyApiError(err);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final accountsAsync = ref.watch(accountBalancesProvider);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SheetHeader(
              title: strings.auditSheetTitle,
              subtitle: widget.periodMonth,
              onClose: () => Navigator.of(context).pop(false),
              closeTooltip: strings.closeButton,
            ),
            const SizedBox(height: 12),
            accountsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SheetErrorBanner(message: strings.friendlyApiError(err)),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(accountBalancesProvider),
                    child: Text(strings.retryButton),
                  ),
                ],
              ),
              data: (accounts) {
                if (accounts.isEmpty) {
                  return SheetErrorBanner(message: strings.noAccountsAvailable);
                }

                final selectedAccount = accounts.firstWhere(
                  (a) => a.id == _selectedAccountId,
                  orElse: () => accounts.first,
                );
                final actualParsed = _parseActualBalance(
                  _actualController.text,
                );
                final difference = actualParsed == null
                    ? null
                    : actualParsed - selectedAccount.balance;

                return Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_errorMessage != null) ...<Widget>[
                        SheetErrorBanner(message: _errorMessage!),
                        const SizedBox(height: 12),
                      ],
                      AccountDropdownField(
                        label: strings.selectAccountLabel,
                        accounts: accounts,
                        selectedAccountId: selectedAccount.id,
                        strings: strings,
                        enabled: !_isSubmitting,
                        onChanged: (val) =>
                            setState(() => _selectedAccountId = val),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                strings.systemBalanceLabel,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  CurrencyFormatter.format(
                                    selectedAccount.balance,
                                  ),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: textTheme.titleSmall?.copyWith(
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
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const Key('audit_actual_balance_field'),
                        controller: _actualController,
                        enabled: !_isSubmitting,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          ThousandsSeparatorInputFormatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: strings.actualBalanceLabel,
                          prefixText: 'Rp ',
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          final parsed = _parseActualBalance(value ?? '');
                          if (parsed == null || parsed < 0) {
                            return strings.actualBalanceInvalidError;
                          }
                          return null;
                        },
                      ),
                      if (difference != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: difference == 0
                                ? AppColors.incomeSurface
                                : AppColors.warningSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  (difference == 0
                                          ? AppColors.income
                                          : AppColors.warning)
                                      .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      strings.differenceLabel,
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        CurrencyFormatter.formatSigned(
                                          difference,
                                        ),
                                        maxLines: 1,
                                        softWrap: false,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: difference == 0
                                              ? AppColors.income
                                              : AppColors.warning,
                                          fontFeatures: const <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (difference == 0) ...<Widget>[
                                const SizedBox(height: 4),
                                Text(
                                  strings.noDifferenceHint,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        value: _recordToLastMonth,
                        onChanged: _isSubmitting
                            ? null
                            : (checked) {
                                setState(() {
                                  _recordToLastMonth = checked ?? false;
                                });
                              },
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          strings.recordLastMonthLabel,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          strings.recordLastMonthHint,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _noteController,
                        enabled: !_isSubmitting,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: strings.noteOptionalLabel,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        key: const Key('audit_submit_button'),
                        onPressed: _isSubmitting
                            ? null
                            : () => _submit(accounts),
                        child: _isSubmitting
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(strings.savingButton),
                                ],
                              )
                            : Text(strings.saveButton),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
