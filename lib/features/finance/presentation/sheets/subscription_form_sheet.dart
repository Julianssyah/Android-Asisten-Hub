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
import '../../../../data/models/subscription_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';
import '../../providers/subscriptions_providers.dart';

Future<bool> showSubscriptionFormSheet(
  BuildContext context, {
  SubscriptionModel? editing,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SubscriptionFormSheet(editing: editing),
  );
  return result == true;
}

class SubscriptionFormSheet extends ConsumerStatefulWidget {
  const SubscriptionFormSheet({super.key, this.editing});

  final SubscriptionModel? editing;

  @override
  ConsumerState<SubscriptionFormSheet> createState() =>
      _SubscriptionFormSheetState();
}

class _SubscriptionFormSheetState extends ConsumerState<SubscriptionFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _remindController;
  late final TextEditingController _noteController;

  late String _category;
  String? _defaultAccountId;
  late BillingCycle _billingCycle;
  late DateTime _nextDueDate;
  late bool _isActive;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) {
      _nameController = TextEditingController(text: editing.name);
      _amountController = TextEditingController(
        text: CurrencyFormatter.formatNumberOnly(editing.amount),
      );
      _remindController = TextEditingController(
        text: editing.remindDaysBefore.toString(),
      );
      _noteController = TextEditingController(text: editing.note ?? '');
      _category = AppConstants.expenseCategories.contains(editing.category)
          ? editing.category
          : 'Tagihan & Pulsa';
      _defaultAccountId = editing.defaultAccountId;
      _billingCycle = editing.billingCycle;
      final now = DateWibFormatter.nowWib();
      _nextDueDate =
          editing.nextDueCalendar ?? DateTime(now.year, now.month, now.day + 1);
      _isActive = editing.isActive;
    } else {
      final now = DateWibFormatter.nowWib();
      _nameController = TextEditingController();
      _amountController = TextEditingController();
      _remindController = TextEditingController(
        text: AppConstants.defaultBillRemindDays.toString(),
      );
      _noteController = TextEditingController();
      _category = 'Tagihan & Pulsa';
      _defaultAccountId = null;
      _billingCycle = BillingCycle.monthly;
      _nextDueDate = DateTime(now.year, now.month, now.day + 7);
      _isActive = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _remindController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickNextDueDate() async {
    final now = DateWibFormatter.nowWib();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _nextDueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (pickedDate == null || !mounted) return;
    setState(() {
      _nextDueDate = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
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

    final remindDays = int.tryParse(_remindController.text.trim());
    if (remindDays == null || remindDays < 0 || remindDays > 365) {
      setState(() => _errorMessage = strings.remindDaysInvalidError);
      return;
    }

    final effectiveDefaultAccount =
        (_defaultAccountId != null &&
            accounts.any((a) => a.id == _defaultAccountId))
        ? _defaultAccountId
        : null;
    final dueDateIso = DateWibFormatter.formatDateIso(_nextDueDate);

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final actions = ref.read(subscriptionsActionsProvider);
      if (_isEditing) {
        await actions.updateSubscription(
          id: widget.editing!.id,
          name: _nameController.text,
          amount: amount,
          category: _category,
          defaultAccountId: effectiveDefaultAccount,
          clearDefaultAccount: effectiveDefaultAccount == null,
          billingCycle: _billingCycle,
          nextDueDate: dueDateIso,
          remindDaysBefore: remindDays,
          isActive: _isActive,
          note: _noteController.text,
          clearNote: _noteController.text.trim().isEmpty,
        );
      } else {
        await actions.createSubscription(
          name: _nameController.text,
          amount: amount,
          category: _category,
          defaultAccountId: effectiveDefaultAccount,
          billingCycle: _billingCycle,
          nextDueDate: dueDateIso,
          remindDaysBefore: remindDays,
          isActive: _isActive,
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
    final accounts =
        ref.watch(accountBalancesProvider).value ??
        const <AccountBalanceModel>[];

    final effectiveDefaultAcc =
        (_defaultAccountId != null &&
            accounts.any((a) => a.id == _defaultAccountId))
        ? _defaultAccountId
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SheetHeader(
                title: _isEditing
                    ? strings.editSubscriptionTitle
                    : strings.addSubscriptionButton,
                onClose: () => Navigator.of(context).pop(false),
                closeTooltip: strings.closeButton,
              ),
              const SizedBox(height: 12),
              if (_errorMessage != null) ...<Widget>[
                SheetErrorBanner(message: _errorMessage!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('sub_form_name_field'),
                controller: _nameController,
                enabled: !_isSubmitting,
                maxLength: 120,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.subscriptionNameLabel,
                ),
                validator: (value) {
                  if ((value?.trim() ?? '').isEmpty) {
                    return strings.subscriptionNameRequiredError;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('sub_form_amount_field'),
                controller: _amountController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  ThousandsSeparatorInputFormatter(),
                ],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.subscriptionAmountLabel,
                  prefixText: 'Rp ',
                ),
                validator: (value) {
                  if (CurrencyFormatter.parsePositiveInput(value ?? '') ==
                      null) {
                    return strings.txAmountInvalidError;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey<String>('sub_form_cat_$_category'),
                initialValue: _category,
                isExpanded: true,
                decoration: InputDecoration(labelText: strings.txCategoryLabel),
                items: AppConstants.expenseCategories
                    .map(
                      (cat) => DropdownMenuItem<String>(
                        value: cat,
                        child: Text(
                          strings.categoryDisplayLabel(cat),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                onChanged: _isSubmitting
                    ? null
                    : (val) {
                        if (val != null) setState(() => _category = val);
                      },
              ),
              const SizedBox(height: 12),
              Text(
                strings.billingCycleFieldLabel,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              SegmentedButton<BillingCycle>(
                key: const Key('sub_form_cycle_segment'),
                showSelectedIcon: false,
                segments: BillingCycle.values
                    .map(
                      (cycle) => ButtonSegment<BillingCycle>(
                        value: cycle,
                        label: Text(strings.billingCycleLabel(cycle)),
                      ),
                    )
                    .toList(growable: false),
                selected: <BillingCycle>{_billingCycle},
                onSelectionChanged: _isSubmitting
                    ? null
                    : (selection) {
                        if (selection.isNotEmpty) {
                          setState(() => _billingCycle = selection.first);
                        }
                      },
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _isSubmitting ? null : _pickNextDueDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: strings.nextDueDateFieldLabel,
                    prefixIcon: const Icon(LucideIcons.calendar),
                  ),
                  child: Text(
                    DateWibFormatter.formatDate(
                      _nextDueDate,
                      localeCode: strings.language.code,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('sub_form_remind_field'),
                controller: _remindController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: InputDecoration(labelText: strings.remindDaysLabel),
                validator: (value) {
                  final days = int.tryParse((value ?? '').trim());
                  if (days == null || days < 0 || days > 365) {
                    return strings.remindDaysInvalidError;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                key: ValueKey<String?>(
                  'sub_form_default_acc_$effectiveDefaultAcc',
                ),
                initialValue: effectiveDefaultAcc,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: strings.defaultAccountOptionalLabel,
                  prefixIcon: const Icon(LucideIcons.landmark),
                ),
                items: <DropdownMenuItem<String?>>[
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(
                      strings.noDefaultAccountLabel,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ...accounts.map(
                    (acc) => DropdownMenuItem<String?>(
                      value: acc.id,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${acc.name} (${strings.accountKindLabel(acc.kind)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 128),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                CurrencyFormatter.format(acc.balance),
                                maxLines: 1,
                                softWrap: false,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _defaultAccountId = val),
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                key: const Key('sub_form_active_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(strings.isActiveBillLabel),
                value: _isActive,
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _isActive = val),
              ),
              const SizedBox(height: 8),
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
                key: const Key('sub_form_submit_button'),
                onPressed: _isSubmitting ? null : () => _submit(accounts),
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
        ),
      ),
    );
  }
}
