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
import '../../../../data/models/transaction_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';
import '../widgets/transaction_breakdown_editor.dart';
import 'account_form_sheet.dart';

Future<bool> showTransactionFormSheet(
  BuildContext context, {
  TransactionModel? editing,
  TransactionType? initialType,
  String? initialAccountId,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (context) => TransactionFormSheet(
      editing: editing,
      initialType: initialType,
      initialAccountId: initialAccountId,
    ),
  );
  return result == true;
}

class TransactionFormSheet extends ConsumerStatefulWidget {
  const TransactionFormSheet({
    super.key,
    this.editing,
    this.initialType,
    this.initialAccountId,
  });

  final TransactionModel? editing;
  final TransactionType? initialType;
  final String? initialAccountId;

  @override
  ConsumerState<TransactionFormSheet> createState() =>
      _TransactionFormSheetState();
}

class _TransactionFormSheetState extends ConsumerState<TransactionFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _actualBalanceController;
  late final TextEditingController _extraFeeController;
  late final TextEditingController _discountController;
  late final TextEditingController _noteController;
  late final List<EditableBreakdownItem> _itemRows;

  late TransactionType _type;
  late String _category;
  late DateTime _selectedDateTimeWib;
  bool _recordToLastMonth = false;
  bool _actualBalanceInitialized = false;
  bool _showBreakdownEditor = false;
  String? _accountId;
  String? _toAccountId;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.editing != null;

  bool get _supportsBreakdown =>
      _type == TransactionType.income || _type == TransactionType.expense;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) {
      _type = editing.type;
      _category = editing.category;
      _selectedDateTimeWib = editing.transactionDateWib;
      _accountId = editing.accountId;
      _toAccountId = editing.toAccountId;
      _titleController = TextEditingController(text: editing.title);
      _amountController = TextEditingController(
        text: CurrencyFormatter.formatNumberOnly(editing.amount.abs()),
      );
      if (editing.type == TransactionType.adjustment) {
        final prevEnd = _previousMonthEndWib();
        final txDate = editing.transactionDateWib;
        _recordToLastMonth =
            txDate.year == prevEnd.year &&
            txDate.month == prevEnd.month &&
            txDate.day == prevEnd.day &&
            txDate.hour == 23 &&
            txDate.minute == 59;
        if (editing.realBalanceSnapshot != null) {
          _actualBalanceController = TextEditingController(
            text: CurrencyFormatter.formatNumberOnly(
              editing.realBalanceSnapshot!,
            ),
          );
          _actualBalanceInitialized = true;
        } else {
          _actualBalanceController = TextEditingController();
        }
        _itemRows = <EditableBreakdownItem>[];
        _extraFeeController = TextEditingController();
        _discountController = TextEditingController();
        _noteController = TextEditingController(text: editing.note ?? '');
      } else {
        _actualBalanceController = TextEditingController();
        _itemRows = editing.effectiveItems
            .map(
              (item) => EditableBreakdownItem(
                name: item.name,
                qty: item.qty,
                lineTotal: item.lineTotal,
              ),
            )
            .toList();
        _extraFeeController = TextEditingController(
          text: editing.effectiveExtraFee > 0
              ? CurrencyFormatter.formatNumberOnly(editing.effectiveExtraFee)
              : '',
        );
        _discountController = TextEditingController(
          text: editing.effectiveDiscountAmount > 0
              ? CurrencyFormatter.formatNumberOnly(
                  editing.effectiveDiscountAmount,
                )
              : '',
        );
        _noteController = TextEditingController(
          text: editing.cleanUserNote ?? '',
        );
        _showBreakdownEditor =
            _itemRows.isNotEmpty ||
            editing.effectiveExtraFee > 0 ||
            editing.effectiveDiscountAmount > 0;
      }
    } else {
      final initialType =
          widget.initialType != null &&
              AppConstants.userCreatableTypes.contains(widget.initialType)
          ? widget.initialType!
          : TransactionType.expense;
      _type = initialType;
      _category = _defaultCategoryFor(initialType);
      _accountId = widget.initialAccountId;
      _selectedDateTimeWib = DateWibFormatter.nowWib();
      final defaultTitle = initialType == TransactionType.adjustment
          ? ref.read(appStringsProvider).defaultAdjustmentTitle
          : '';
      _titleController = TextEditingController(text: defaultTitle);
      _amountController = TextEditingController();
      _actualBalanceController = TextEditingController();
      _extraFeeController = TextEditingController();
      _discountController = TextEditingController();
      _noteController = TextEditingController();
      _itemRows = <EditableBreakdownItem>[];
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _actualBalanceController.dispose();
    _extraFeeController.dispose();
    _discountController.dispose();
    _noteController.dispose();
    for (final row in _itemRows) {
      row.dispose();
    }
    super.dispose();
  }

  String _defaultCategoryFor(TransactionType type) {
    return switch (type) {
      TransactionType.income => AppConstants.incomeCategories.first,
      TransactionType.expense => AppConstants.expenseCategories.first,
      TransactionType.adjustment => AppConstants.adjustmentCategory,
      TransactionType.internalTransfer => AppConstants.internalTransferCategory,
      _ => AppConstants.expenseCategories.first,
    };
  }

  DateTime _previousMonthEndWib() {
    final now = DateWibFormatter.nowWib();
    final lastDayPrev = DateTime(now.year, now.month, 0);
    return DateTime(
      lastDayPrev.year,
      lastDayPrev.month,
      lastDayPrev.day,
      23,
      59,
      59,
    );
  }

  int _effectiveSystemBalance(AccountBalanceModel account) {
    if (_isEditing &&
        widget.editing!.type == TransactionType.adjustment &&
        widget.editing!.accountId == account.id) {
      return account.balance - widget.editing!.amount;
    }
    return account.balance;
  }

  List<String> get _availableCategories {
    if (_type == TransactionType.income) {
      return AppConstants.incomeCategories;
    }
    return AppConstants.expenseCategories;
  }

  int get _extraFee =>
      CurrencyFormatter.parseNonNegativeInput(_extraFeeController.text) ?? 0;

  int get _discountAmount =>
      CurrencyFormatter.parseNonNegativeInput(_discountController.text) ?? 0;

  int get _itemsSubtotal =>
      _itemRows.fold<int>(0, (sum, row) => sum + row.parsedLineTotal);

  int get _computedBreakdownTotal =>
      _itemsSubtotal + _extraFee - _discountAmount;

  void _syncAmountFromBreakdown() {
    if (!_supportsBreakdown || _itemRows.isEmpty) return;
    final total = _computedBreakdownTotal;
    _amountController.text = total > 0
        ? CurrencyFormatter.formatNumberOnly(total)
        : '0';
  }

  void _addBreakdownItem() {
    setState(() {
      _itemRows.add(EditableBreakdownItem(name: '', qty: 1, lineTotal: 0));
      _syncAmountFromBreakdown();
    });
  }

  void _removeBreakdownItem(int index) {
    setState(() {
      final removed = _itemRows.removeAt(index);
      removed.dispose();
      _syncAmountFromBreakdown();
    });
  }

  void _onBreakdownChanged() {
    setState(() {
      _syncAmountFromBreakdown();
    });
  }

  void _onTypeChanged(TransactionType nextType) {
    final defaultAdjTitle = ref.read(appStringsProvider).defaultAdjustmentTitle;
    setState(() {
      _type = nextType;
      _errorMessage = null;
      _category = _defaultCategoryFor(nextType);
      if (nextType == TransactionType.adjustment) {
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = defaultAdjTitle;
        }
      } else {
        _recordToLastMonth = false;
        if (_titleController.text.trim() == defaultAdjTitle) {
          _titleController.clear();
        }
      }
      if (_supportsBreakdown && _itemRows.isNotEmpty) {
        _syncAmountFromBreakdown();
      }
    });
  }

  Future<void> _pickDateTime() async {
    final initialDate = DateTime(
      _selectedDateTimeWib.year,
      _selectedDateTimeWib.month,
      _selectedDateTimeWib.day,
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
        hour: _selectedDateTimeWib.hour,
        minute: _selectedDateTimeWib.minute,
      ),
    );
    if (!mounted) return;

    setState(() {
      _selectedDateTimeWib = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _selectedDateTimeWib.hour,
        pickedTime?.minute ?? _selectedDateTimeWib.minute,
      );
    });
  }

  String _resolvedCategory() {
    if (_type == TransactionType.adjustment) {
      return AppConstants.adjustmentCategory;
    }
    if (_type == TransactionType.internalTransfer) {
      return AppConstants.internalTransferCategory;
    }
    return _availableCategories.contains(_category)
        ? _category
        : _availableCategories.first;
  }

  Future<void> _submit(List<AccountBalanceModel> accounts) async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final selectedAccountObj = accounts.firstWhere(
      (a) => a.id == _accountId,
      orElse: () => accounts.first,
    );
    final selectedAccount = selectedAccountObj.id;

    String? selectedTarget;
    if (_type == TransactionType.internalTransfer) {
      selectedTarget = accounts.any((a) => a.id == _toAccountId)
          ? _toAccountId!
          : accounts
                .firstWhere(
                  (a) => a.id != selectedAccount,
                  orElse: () => accounts.first,
                )
                .id;
      if (selectedTarget == selectedAccount) {
        setState(() => _errorMessage = strings.txSameTransferAccountError);
        return;
      }
    }

    final int finalAmount;
    int? realBalanceSnapshot;
    List<TransactionItemModel>? payloadItems;
    int? payloadExtraFee;
    int? payloadDiscountAmount;

    if (_type == TransactionType.adjustment) {
      final actualBalance = CurrencyFormatter.parseNonNegativeInput(
        _actualBalanceController.text,
      );
      if (actualBalance == null || actualBalance < 0) {
        setState(() => _errorMessage = strings.actualBalanceInvalidError);
        return;
      }
      final systemBalance = _effectiveSystemBalance(selectedAccountObj);
      final difference = actualBalance - systemBalance;
      if (difference == 0) {
        setState(() => _errorMessage = strings.adjustmentZeroDifferenceError);
        return;
      }
      finalAmount = difference;
      realBalanceSnapshot = actualBalance;
    } else if (_supportsBreakdown && _itemRows.isNotEmpty) {
      final total = _computedBreakdownTotal;
      if (total <= 0) {
        setState(() => _errorMessage = strings.txAmountInvalidError);
        return;
      }
      finalAmount = total;
      payloadItems = _itemRows
          .where((r) => r.nameController.text.trim().isNotEmpty)
          .map((r) => r.toTransactionItemModel())
          .toList(growable: false);
      payloadExtraFee = _extraFee;
      payloadDiscountAmount = _discountAmount;
    } else {
      final parsedPositive = CurrencyFormatter.parsePositiveInput(
        _amountController.text,
      );
      if (parsedPositive == null || parsedPositive <= 0) {
        setState(() => _errorMessage = strings.txAmountInvalidError);
        return;
      }
      finalAmount = parsedPositive;
      if (_supportsBreakdown) {
        payloadItems = const <TransactionItemModel>[];
        payloadExtraFee = _extraFee;
        payloadDiscountAmount = _discountAmount;
      }
    }

    final effectiveDateWib =
        _type == TransactionType.adjustment && _recordToLastMonth
        ? _previousMonthEndWib()
        : _selectedDateTimeWib;
    final dateIso = DateWibFormatter.formatWibWallClockAsIso(effectiveDateWib);

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final actions = ref.read(financeActionsProvider);
      if (_isEditing) {
        await actions.updateTransaction(
          id: widget.editing!.id,
          title: _titleController.text.trim(),
          category: _resolvedCategory(),
          amount: finalAmount,
          accountId: selectedAccount,
          transactionDateIso: dateIso,
          items: payloadItems,
          extraFee: payloadExtraFee,
          discountAmount: payloadDiscountAmount,
          note: _noteController.text,
        );
      } else {
        await actions.createTransaction(
          type: _type,
          title: _titleController.text.trim(),
          category: _resolvedCategory(),
          amount: finalAmount,
          accountId: selectedAccount,
          toAccountId: selectedTarget,
          transactionDateIso: dateIso,
          realBalanceSnapshot: realBalanceSnapshot,
          items: payloadItems,
          extraFee: payloadExtraFee,
          discountAmount: payloadDiscountAmount,
          sourceMethod: 'manual',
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
              title: _isEditing
                  ? strings.txFormEditTitle
                  : strings.quickTxSheetTitle,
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
                if (accounts.isEmpty) {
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

                final selectedAccountObj = accounts.firstWhere(
                  (a) => a.id == _accountId,
                  orElse: () => accounts.first,
                );
                final effectiveAccountId = selectedAccountObj.id;
                final fallbackTarget = accounts
                    .firstWhere(
                      (a) => a.id != effectiveAccountId,
                      orElse: () => accounts.first,
                    )
                    .id;
                final effectiveTargetId =
                    accounts.any((a) => a.id == _toAccountId)
                    ? _toAccountId!
                    : fallbackTarget;

                if (_isEditing &&
                    _type == TransactionType.adjustment &&
                    !_actualBalanceInitialized) {
                  final initialActual = selectedAccountObj.balance < 0
                      ? 0
                      : selectedAccountObj.balance;
                  _actualBalanceController.text =
                      CurrencyFormatter.formatNumberOnly(initialActual);
                  _actualBalanceInitialized = true;
                }

                final systemBalance = _effectiveSystemBalance(
                  selectedAccountObj,
                );
                final actualParsed = _type == TransactionType.adjustment
                    ? CurrencyFormatter.parseNonNegativeInput(
                        _actualBalanceController.text,
                      )
                    : null;
                final adjustmentDifference = actualParsed == null
                    ? null
                    : actualParsed - systemBalance;

                final displayDateTimeWib =
                    _type == TransactionType.adjustment && _recordToLastMonth
                    ? _previousMonthEndWib()
                    : _selectedDateTimeWib;

                final hasBreakdownItems =
                    _supportsBreakdown && _itemRows.isNotEmpty;
                final showBreakdownSummary =
                    _supportsBreakdown &&
                    (_itemRows.isNotEmpty ||
                        _extraFee > 0 ||
                        _discountAmount > 0);
                final manualBaseAmount =
                    CurrencyFormatter.parseNonNegativeInput(
                      _amountController.text,
                    ) ??
                    0;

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
                            label: Text(strings.transactionTypeLabel(_type)),
                            backgroundColor: AppColors.highlight,
                            side: const BorderSide(
                              color: AppColors.highlightBorder,
                            ),
                          ),
                        )
                      else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SegmentedButton<TransactionType>(
                            showSelectedIcon: false,
                            segments: AppConstants.userCreatableTypes
                                .map(
                                  (type) => ButtonSegment<TransactionType>(
                                    value: type,
                                    label: Text(
                                      strings.transactionTypeLabel(type),
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            selected: <TransactionType>{_type},
                            onSelectionChanged: _isSubmitting
                                ? null
                                : (selection) {
                                    if (selection.isNotEmpty) {
                                      _onTypeChanged(selection.first);
                                    }
                                  },
                          ),
                        ),
                      const SizedBox(height: 14),
                      if (_type == TransactionType.adjustment) ...<Widget>[
                        AccountDropdownField(
                          label: strings.txAccountLabel,
                          accounts: accounts,
                          selectedAccountId: effectiveAccountId,
                          strings: strings,
                          enabled: !_isSubmitting,
                          onChanged: (val) => setState(() => _accountId = val),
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
                                    CurrencyFormatter.format(systemBalance),
                                    key: const Key('tx_form_system_balance'),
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
                          key: const Key('tx_form_actual_balance_field'),
                          controller: _actualBalanceController,
                          enabled: !_isSubmitting,
                          keyboardType: TextInputType.number,
                          inputFormatters: <TextInputFormatter>[
                            ThousandsSeparatorInputFormatter(),
                          ],
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: strings.actualBalanceLabel,
                            prefixText: 'Rp ',
                          ),
                          onChanged: (_) => setState(() {}),
                          validator: (value) {
                            final parsed =
                                CurrencyFormatter.parseNonNegativeInput(
                                  value ?? '',
                                );
                            if (parsed == null || parsed < 0) {
                              return strings.actualBalanceInvalidError;
                            }
                            if (parsed - systemBalance == 0) {
                              return strings.adjustmentZeroDifferenceError;
                            }
                            return null;
                          },
                        ),
                        if (adjustmentDifference != null) ...<Widget>[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: adjustmentDifference == 0
                                  ? AppColors.background
                                  : AppColors.warningSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    (adjustmentDifference == 0
                                            ? AppColors.border
                                            : AppColors.warning)
                                        .withValues(alpha: 0.45),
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
                                            adjustmentDifference,
                                          ),
                                          key: const Key(
                                            'tx_form_adjustment_diff',
                                          ),
                                          maxLines: 1,
                                          softWrap: false,
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: adjustmentDifference == 0
                                                ? AppColors.textSecondary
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
                                if (adjustmentDifference == 0) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    strings.adjustmentZeroDifferenceHint,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const Key('tx_form_title_field'),
                          controller: _titleController,
                          enabled: !_isSubmitting,
                          maxLength: 200,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: strings.txTitleLabel,
                            hintText: strings.defaultAdjustmentTitle,
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return strings.txTitleRequiredError;
                            }
                            if (trimmed.length > 200) {
                              return strings.txTitleTooLongError;
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 4),
                        CheckboxListTile(
                          key: const Key('tx_form_record_last_month_checkbox'),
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
                      ] else ...<Widget>[
                        TextFormField(
                          key: const Key('tx_form_title_field'),
                          controller: _titleController,
                          enabled: !_isSubmitting,
                          maxLength: 200,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: strings.txTitleLabel,
                            hintText: strings.txTitleHint,
                          ),
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return strings.txTitleRequiredError;
                            }
                            if (trimmed.length > 200) {
                              return strings.txTitleTooLongError;
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const Key('tx_form_amount_field'),
                          controller: _amountController,
                          enabled: !_isSubmitting && !hasBreakdownItems,
                          keyboardType: TextInputType.number,
                          inputFormatters: <TextInputFormatter>[
                            ThousandsSeparatorInputFormatter(),
                          ],
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: strings.txAmountLabel,
                            prefixText: 'Rp ',
                            helperText: hasBreakdownItems
                                ? strings.txComputedFromItemsHint
                                : null,
                            helperMaxLines: 2,
                          ),
                          onChanged: (_) {
                            if (_supportsBreakdown) {
                              setState(() {});
                            }
                          },
                          validator: (value) {
                            if (hasBreakdownItems) {
                              if (_computedBreakdownTotal <= 0) {
                                return strings.txAmountInvalidError;
                              }
                              return null;
                            }
                            final parsed = CurrencyFormatter.parsePositiveInput(
                              value ?? '',
                            );
                            if (parsed == null) {
                              return strings.txAmountInvalidError;
                            }
                            return null;
                          },
                        ),
                        if (_supportsBreakdown) ...<Widget>[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: ValueKey<String>(
                              'tx_form_cat_${_type.value}_$_category',
                            ),
                            initialValue:
                                _availableCategories.contains(_category)
                                ? _category
                                : _availableCategories.first,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: strings.txCategoryLabel,
                            ),
                            items: _availableCategories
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
                                    if (val != null) {
                                      setState(() => _category = val);
                                    }
                                  },
                          ),
                        ],
                        const SizedBox(height: 12),
                        AccountDropdownField(
                          label: _type == TransactionType.internalTransfer
                              ? strings.txSourceAccountLabel
                              : strings.txAccountLabel,
                          accounts: accounts,
                          selectedAccountId: effectiveAccountId,
                          strings: strings,
                          enabled: !_isSubmitting,
                          onChanged: (val) => setState(() => _accountId = val),
                        ),
                        if (_type ==
                            TransactionType.internalTransfer) ...<Widget>[
                          const SizedBox(height: 12),
                          AccountDropdownField(
                            label: strings.txTargetAccountLabel,
                            accounts: accounts,
                            selectedAccountId: effectiveTargetId,
                            strings: strings,
                            enabled: !_isSubmitting,
                            onChanged: (val) =>
                                setState(() => _toAccountId = val),
                          ),
                        ],
                        if (_supportsBreakdown) ...<Widget>[
                          const SizedBox(height: 12),
                          if (!_showBreakdownEditor)
                            OutlinedButton.icon(
                              key: const Key('tx_toggle_breakdown_button'),
                              onPressed: _isSubmitting
                                  ? null
                                  : () => setState(
                                      () => _showBreakdownEditor = true,
                                    ),
                              icon: const Icon(LucideIcons.receipt, size: 16),
                              label: Text(strings.txBreakdownSectionTitle),
                            )
                          else
                            TransactionBreakdownEditor(
                              keyPrefix: 'tx',
                              sectionTitle: strings.txBreakdownSectionTitle,
                              items: _itemRows,
                              extraFeeController: _extraFeeController,
                              discountController: _discountController,
                              strings: strings,
                              enabled: !_isSubmitting,
                              onChanged: _onBreakdownChanged,
                              onAddItem: _addBreakdownItem,
                              onDeleteItem: _removeBreakdownItem,
                              showSummaryCard: showBreakdownSummary,
                              totalLabel: strings.txFinalTotalLabel,
                              totalValueKey: const Key(
                                'tx_form_computed_total',
                              ),
                              manualBaseAmount: manualBaseAmount,
                            ),
                        ],
                        const SizedBox(height: 12),
                      ],
                      InkWell(
                        onTap:
                            (_isSubmitting ||
                                (_type == TransactionType.adjustment &&
                                    _recordToLastMonth))
                            ? null
                            : _pickDateTime,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: strings.txDateTimeLabel,
                            prefixIcon: const Icon(LucideIcons.calendarClock),
                            enabled:
                                !(_type == TransactionType.adjustment &&
                                    _recordToLastMonth),
                          ),
                          child: Text(
                            DateWibFormatter.formatWibDateTime(
                              displayDateTimeWib,
                              localeCode: strings.language.code,
                            ),
                            style:
                                (_type == TransactionType.adjustment &&
                                    _recordToLastMonth)
                                ? textTheme.bodyLarge?.copyWith(
                                    color: AppColors.textSecondary,
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const Key('tx_form_note_field'),
                        controller: _noteController,
                        enabled: !_isSubmitting,
                        maxLines: 2,
                        maxLength: 2000,
                        decoration: InputDecoration(
                          labelText: strings.noteOptionalLabel,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        key: const Key('tx_form_submit_button'),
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
