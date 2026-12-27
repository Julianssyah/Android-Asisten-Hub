import 'package:flutter/services.dart';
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
import '../../../finance/providers/finance_providers.dart';
import '../../providers/loans_providers.dart';
import 'account_form_sheet.dart';

Future<bool> showLoanFormSheet(
  BuildContext context, {
  FinanceLoanModel? editing,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => LoanFormSheet(editing: editing),
  );
  return result == true;
}

class LoanFormSheet extends ConsumerStatefulWidget {
  const LoanFormSheet({super.key, this.editing});

  final FinanceLoanModel? editing;

  @override
  ConsumerState<LoanFormSheet> createState() => _LoanFormSheetState();
}

class _LoanFormSheetState extends ConsumerState<LoanFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _borrowerController;
  late final TextEditingController _principalController;
  late final TextEditingController _noteController;

  late LoanDirection _direction;
  late PayableFundingMode _fundingMode;
  late DateTime _loanDateWib;
  DateTime? _dueDate;
  String? _accountId;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) {
      _direction = editing.direction;
      _fundingMode = editing.fundingMode;
      _loanDateWib = editing.loanDateWib;
      _dueDate = editing.dueDateCalendar;
      _accountId = editing.accountId;
      _borrowerController = TextEditingController(text: editing.borrowerName);
      _principalController = TextEditingController(
        text: CurrencyFormatter.formatNumberOnly(editing.principalAmount),
      );
      _noteController = TextEditingController(text: editing.note ?? '');
    } else {
      _direction = LoanDirection.receivable;
      _fundingMode = PayableFundingMode.account;
      _loanDateWib = DateWibFormatter.nowWib();
      _borrowerController = TextEditingController();
      _principalController = TextEditingController();
      _noteController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _borrowerController.dispose();
    _principalController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _requiresAccount =>
      _direction == LoanDirection.receivable ||
      _fundingMode == PayableFundingMode.account;

  Future<void> _pickLoanDateTime() async {
    final initialDate = DateTime(
      _loanDateWib.year,
      _loanDateWib.month,
      _loanDateWib.day,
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
        hour: _loanDateWib.hour,
        minute: _loanDateWib.minute,
      ),
    );
    if (!mounted) return;

    setState(() {
      _loanDateWib = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _loanDateWib.hour,
        pickedTime?.minute ?? _loanDateWib.minute,
      );
    });
  }

  Future<void> _pickDueDate() async {
    final now = DateWibFormatter.nowWib();
    final initialDate = _dueDate ?? DateTime(now.year, now.month, now.day + 7);
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (pickedDate == null || !mounted) return;

    setState(() {
      _dueDate = DateTime(pickedDate.year, pickedDate.month, pickedDate.day);
    });
  }

  Future<void> _submit(List<AccountBalanceModel> accounts) async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final principal = CurrencyFormatter.parsePositiveInput(
      _principalController.text,
    );
    if (principal == null) {
      setState(() => _errorMessage = strings.txAmountInvalidError);
      return;
    }

    String? effectiveAccountId;
    if (_requiresAccount) {
      if (accounts.isEmpty) {
        setState(() => _errorMessage = strings.noAccountsAvailable);
        return;
      }
      effectiveAccountId = accounts.any((a) => a.id == _accountId)
          ? _accountId!
          : accounts.first.id;
    }

    final effectiveFundingMode = _direction == LoanDirection.receivable
        ? PayableFundingMode.account
        : _fundingMode;
    final loanDateIso = DateWibFormatter.formatWibWallClockAsIso(_loanDateWib);
    final dueDateStr = _dueDate != null
        ? DateWibFormatter.formatDateIso(_dueDate!)
        : null;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final actions = ref.read(loansActionsProvider);
      if (_isEditing) {
        await actions.updateLoan(
          id: widget.editing!.id,
          direction: _direction,
          fundingMode: effectiveFundingMode,
          borrowerName: _borrowerController.text,
          principalAmount: principal,
          accountId: effectiveAccountId,
          loanDateIso: loanDateIso,
          dueDate: dueDateStr,
          note: _noteController.text,
        );
      } else {
        await actions.createLoan(
          direction: _direction,
          fundingMode: effectiveFundingMode,
          borrowerName: _borrowerController.text,
          principalAmount: principal,
          accountId: effectiveAccountId,
          loanDateIso: loanDateIso,
          dueDate: dueDateStr,
          note: _noteController.text,
        );
      }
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

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SheetHeader(
              title: _isEditing ? strings.editLoanTitle : strings.addLoanButton,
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
                    onPressed: () => ref.invalidate(accountsSnapshotProvider),
                    child: Text(strings.retryButton),
                  ),
                ],
              ),
              data: (accounts) {
                if (_requiresAccount && accounts.isEmpty) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SheetErrorBanner(message: strings.noAccountsAvailable),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => showAccountFormSheet(context),
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: Text(strings.addAccountLabel),
                      ),
                    ],
                  );
                }

                final effectiveAccountId =
                    accounts.any((a) => a.id == _accountId)
                    ? _accountId
                    : (accounts.isNotEmpty ? accounts.first.id : null);

                return Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_errorMessage != null) ...<Widget>[
                        SheetErrorBanner(message: _errorMessage!),
                        const SizedBox(height: 12),
                      ],
                      if (_isEditing)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Chip(
                            label: Text(strings.loanDirectionLabel(_direction)),
                            backgroundColor: AppColors.highlight,
                            side: const BorderSide(
                              color: AppColors.highlightBorder,
                            ),
                          ),
                        )
                      else
                        SegmentedButton<LoanDirection>(
                          key: const Key('loan_form_direction_segment'),
                          showSelectedIcon: false,
                          segments: <ButtonSegment<LoanDirection>>[
                            ButtonSegment<LoanDirection>(
                              value: LoanDirection.receivable,
                              label: Text(strings.receivablesTabLabel),
                            ),
                            ButtonSegment<LoanDirection>(
                              value: LoanDirection.payable,
                              label: Text(strings.payablesTabLabel),
                            ),
                          ],
                          selected: <LoanDirection>{_direction},
                          onSelectionChanged: _isSubmitting
                              ? null
                              : (selection) {
                                  if (selection.isNotEmpty) {
                                    setState(() {
                                      _direction = selection.first;
                                      _errorMessage = null;
                                    });
                                  }
                                },
                        ),
                      if (_direction == LoanDirection.payable) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          strings.fundingModeFieldLabel,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        SegmentedButton<PayableFundingMode>(
                          key: const Key('loan_form_funding_segment'),
                          showSelectedIcon: false,
                          segments: PayableFundingMode.values
                              .map(
                                (mode) => ButtonSegment<PayableFundingMode>(
                                  value: mode,
                                  label: Text(strings.fundingModeLabel(mode)),
                                ),
                              )
                              .toList(growable: false),
                          selected: <PayableFundingMode>{_fundingMode},
                          onSelectionChanged: _isSubmitting
                              ? null
                              : (selection) {
                                  if (selection.isNotEmpty) {
                                    setState(
                                      () => _fundingMode = selection.first,
                                    );
                                  }
                                },
                        ),
                        const SizedBox(height: 6),
                        Text(
                          strings.fundingModeHint,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        key: const Key('loan_form_borrower_field'),
                        controller: _borrowerController,
                        enabled: !_isSubmitting,
                        maxLength: 120,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: strings.borrowerFieldLabel(_direction),
                        ),
                        validator: (value) {
                          if ((value?.trim() ?? '').isEmpty) {
                            return strings.borrowerRequiredError;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        key: const Key('loan_form_principal_field'),
                        controller: _principalController,
                        enabled: !_isSubmitting,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          ThousandsSeparatorInputFormatter(),
                        ],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: strings.principalAmountLabel,
                          prefixText: 'Rp ',
                        ),
                        validator: (value) {
                          if (CurrencyFormatter.parsePositiveInput(
                                value ?? '',
                              ) ==
                              null) {
                            return strings.txAmountInvalidError;
                          }
                          return null;
                        },
                      ),
                      if (_requiresAccount && accounts.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        AccountDropdownField(
                          label: strings.txAccountLabel,
                          accounts: accounts,
                          selectedAccountId: effectiveAccountId,
                          strings: strings,
                          enabled: !_isSubmitting,
                          onChanged: (val) => setState(() => _accountId = val),
                        ),
                      ],
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _isSubmitting ? null : _pickLoanDateTime,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: strings.loanDateLabel,
                            prefixIcon: const Icon(LucideIcons.calendarClock),
                          ),
                          child: Text(
                            DateWibFormatter.formatWibDateTime(
                              _loanDateWib,
                              localeCode: strings.language.code,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _isSubmitting ? null : _pickDueDate,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: strings.dueDateOptionalLabel,
                            prefixIcon: const Icon(LucideIcons.calendar),
                            suffixIcon: _dueDate != null
                                ? IconButton(
                                    onPressed: _isSubmitting
                                        ? null
                                        : () => setState(() => _dueDate = null),
                                    icon: const Icon(LucideIcons.x, size: 16),
                                  )
                                : null,
                          ),
                          child: Text(
                            _dueDate != null
                                ? DateWibFormatter.formatDate(
                                    _dueDate!,
                                    localeCode: strings.language.code,
                                  )
                                : strings.noDueDateLabel,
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
                        key: const Key('loan_form_submit_button'),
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
