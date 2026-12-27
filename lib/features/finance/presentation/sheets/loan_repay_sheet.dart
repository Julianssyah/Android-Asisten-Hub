import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/loan_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../../finance/providers/finance_providers.dart';
import '../../providers/loans_providers.dart';

Future<bool> showLoanRepaySheet(
  BuildContext context, {
  required FinanceLoanModel loan,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => LoanRepaySheet(loan: loan),
  );
  return result == true;
}

class LoanRepaySheet extends ConsumerStatefulWidget {
  const LoanRepaySheet({super.key, required this.loan});

  final FinanceLoanModel loan;

  @override
  ConsumerState<LoanRepaySheet> createState() => _LoanRepaySheetState();
}

class _LoanRepaySheetState extends ConsumerState<LoanRepaySheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  late DateTime _transactionDateWib;
  String? _selectedAccountId;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _transactionDateWib = DateWibFormatter.nowWib();
    _selectedAccountId = widget.loan.accountId;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final initialDate = DateTime(
      _transactionDateWib.year,
      _transactionDateWib.month,
      _transactionDateWib.day,
    );
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateWibFormatter.nowWib().year + 2, 12, 31),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _transactionDateWib.hour,
        minute: _transactionDateWib.minute,
      ),
    );
    if (!mounted) return;

    setState(() {
      _transactionDateWib = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _transactionDateWib.hour,
        pickedTime?.minute ?? _transactionDateWib.minute,
      );
    });
  }

  Future<void> _submit(List<AccountBalanceModel> accounts) async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final amount = CurrencyFormatter.parsePositiveInput(_amountController.text);
    if (amount == null) {
      setState(() => _errorMessage = strings.txAmountInvalidError);
      return;
    }
    if (amount > widget.loan.remainingAmount) {
      setState(() => _errorMessage = strings.repayExceedsRemainingError);
      return;
    }

    final accountId = accounts.any((a) => a.id == _selectedAccountId)
        ? _selectedAccountId!
        : accounts.first.id;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(loansActionsProvider)
          .repayLoan(
            id: widget.loan.id,
            amount: amount,
            accountId: accountId,
            transactionDateIso: DateWibFormatter.formatWibWallClockAsIso(
              _transactionDateWib,
            ),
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
    final remainingStr = CurrencyFormatter.format(widget.loan.remainingAmount);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SheetHeader(
              title: strings.repaySheetTitle,
              subtitle:
                  '${widget.loan.borrowerName} • ${strings.loanDirectionLabel(widget.loan.direction)}',
              onClose: () => Navigator.of(context).pop(false),
              closeTooltip: strings.closeButton,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.highlight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.highlightBorder),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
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
                            remainingStr,
                            maxLines: 1,
                            softWrap: false,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryPressed,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('repay_full_button'),
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            _amountController.text =
                                CurrencyFormatter.formatNumberOnly(
                                  widget.loan.remainingAmount,
                                );
                            setState(() => _errorMessage = null);
                          },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: AppColors.surface,
                    ),
                    child: Text(strings.payFullButton),
                  ),
                ],
              ),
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
                    onPressed: () => ref.invalidate(accountsSnapshotProvider),
                    child: Text(strings.retryButton),
                  ),
                ],
              ),
              data: (accounts) {
                if (accounts.isEmpty) {
                  return SheetErrorBanner(message: strings.noAccountsAvailable);
                }

                final effectiveAccountId =
                    accounts.any((a) => a.id == _selectedAccountId)
                    ? _selectedAccountId!
                    : accounts.first.id;

                return Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_errorMessage != null) ...<Widget>[
                        SheetErrorBanner(message: _errorMessage!),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        key: const Key('repay_amount_field'),
                        controller: _amountController,
                        enabled: !_isSubmitting,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          ThousandsSeparatorInputFormatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: strings.repayAmountLabel(remainingStr),
                          prefixText: 'Rp ',
                        ),
                        validator: (value) {
                          final parsed = CurrencyFormatter.parsePositiveInput(
                            value ?? '',
                          );
                          if (parsed == null) {
                            return strings.txAmountInvalidError;
                          }
                          if (parsed > widget.loan.remainingAmount) {
                            return strings.repayExceedsRemainingError;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      AccountDropdownField(
                        label: strings.repayAccountLabel,
                        accounts: accounts,
                        selectedAccountId: effectiveAccountId,
                        strings: strings,
                        enabled: !_isSubmitting,
                        onChanged: (val) =>
                            setState(() => _selectedAccountId = val),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _isSubmitting ? null : _pickDateTime,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: strings.txDateTimeLabel,
                            prefixIcon: const Icon(LucideIcons.calendarClock),
                          ),
                          child: Text(
                            DateWibFormatter.formatWibDateTime(
                              _transactionDateWib,
                              localeCode: strings.language.code,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _noteController,
                        enabled: !_isSubmitting,
                        maxLines: 2,
                        maxLength: 500,
                        decoration: InputDecoration(
                          labelText: strings.noteOptionalLabel,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        key: const Key('repay_submit_button'),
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
                            : Text(strings.confirmPayButton),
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
