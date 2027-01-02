import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/receipt_scan_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';
import '../../providers/receipt_scan_providers.dart';
import '../widgets/transaction_breakdown_editor.dart';
import 'account_form_sheet.dart';

Future<bool> showReceiptReviewSheet(
  BuildContext context, {
  required ReceiptScanResult scanResult,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (sheetContext) => ReceiptReviewSheet(scanResult: scanResult),
  );
  return result == true;
}

class ReceiptReviewSheet extends ConsumerStatefulWidget {
  const ReceiptReviewSheet({super.key, required this.scanResult});

  final ReceiptScanResult scanResult;

  @override
  ConsumerState<ReceiptReviewSheet> createState() => _ReceiptReviewSheetState();
}

class _ReceiptReviewSheetState extends ConsumerState<ReceiptReviewSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _merchantController;
  late final TextEditingController _extraFeeController;
  late final TextEditingController _discountController;
  late final TextEditingController _noteController;
  late final List<EditableBreakdownItem> _itemRows;

  late String _category;
  late DateTime _transactionDateWib;
  String? _accountId;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final scan = widget.scanResult;
    _merchantController = TextEditingController(text: scan.merchant);
    _category = AppConstants.expenseCategories.contains(scan.category)
        ? scan.category
        : 'Lainnya';
    _transactionDateWib = scan.transactionDateWib ?? DateWibFormatter.nowWib();
    _extraFeeController = TextEditingController(
      text: scan.extraFee > 0
          ? CurrencyFormatter.formatNumberOnly(scan.extraFee)
          : '',
    );
    _discountController = TextEditingController(
      text: scan.discountAmount > 0
          ? CurrencyFormatter.formatNumberOnly(scan.discountAmount)
          : '',
    );

    _itemRows = scan.items
        .map(
          (item) => EditableBreakdownItem(
            name: item.name,
            qty: item.qty,
            lineTotal: item.lineTotal,
          ),
        )
        .toList();

    // Pure optional user note only — never duplicate item/fee/discount text into note.
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _extraFeeController.dispose();
    _discountController.dispose();
    _noteController.dispose();
    for (final row in _itemRows) {
      row.dispose();
    }
    super.dispose();
  }

  int get _extraFee =>
      CurrencyFormatter.parseNonNegativeInput(_extraFeeController.text) ?? 0;

  int get _discountAmount =>
      CurrencyFormatter.parseNonNegativeInput(_discountController.text) ?? 0;

  int get _computedTotal {
    final itemsSum = _itemRows.fold<int>(
      0,
      (sum, row) => sum + row.parsedLineTotal,
    );
    return itemsSum + _extraFee - _discountAmount;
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

  void _addItemRow() {
    setState(() {
      _itemRows.add(EditableBreakdownItem(name: '', qty: 1, lineTotal: 0));
    });
  }

  void _removeItemRow(int index) {
    setState(() {
      final removed = _itemRows.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _submit(List<AccountBalanceModel> accounts) async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final total = _computedTotal;
    if (total <= 0) {
      setState(() => _errorMessage = strings.receiptTotalInvalidError);
      return;
    }

    final selectedAccount = accounts.any((a) => a.id == _accountId)
        ? _accountId!
        : accounts.first.id;
    final drafts = _itemRows
        .where((r) => r.nameController.text.trim().isNotEmpty)
        .map((r) => r.toReceiptItemDraft())
        .toList(growable: false);

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(receiptScanActionsProvider)
          .saveScannedReceipt(
            merchant: _merchantController.text,
            category: _category,
            amount: total,
            accountId: selectedAccount,
            transactionDateIso: DateWibFormatter.formatWibWallClockAsIso(
              _transactionDateWib,
            ),
            items: drafts,
            extraFee: _extraFee,
            discountAmount: _discountAmount,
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
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SheetHeader(
              title: strings.receiptReviewTitle,
              subtitle: strings.receiptReviewSubtitle,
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

                final effectiveAccountId =
                    accounts.any((a) => a.id == _accountId)
                    ? _accountId!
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
                      if (widget.scanResult.totalMismatch) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.warningSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                LucideIcons.triangleAlert,
                                size: 16,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  strings.receiptTotalMismatchHint,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextFormField(
                        key: const Key('receipt_review_merchant_field'),
                        controller: _merchantController,
                        enabled: !_isSubmitting,
                        maxLength: 200,
                        decoration: InputDecoration(
                          labelText: strings.receiptMerchantLabel,
                        ),
                        validator: (val) {
                          if ((val?.trim() ?? '').isEmpty) {
                            return strings.receiptMerchantRequiredError;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        key: ValueKey<String>('receipt_cat_$_category'),
                        initialValue: _category,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: strings.txCategoryLabel,
                        ),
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
                                if (val != null) {
                                  setState(() => _category = val);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      AccountDropdownField(
                        label: strings.txAccountLabel,
                        accounts: accounts,
                        selectedAccountId: effectiveAccountId,
                        strings: strings,
                        enabled: !_isSubmitting,
                        onChanged: (val) => setState(() => _accountId = val),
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
                      if (widget.scanResult.transactionDateWib ==
                          null) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          strings.receiptDateMissingHint,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TransactionBreakdownEditor(
                        keyPrefix: 'receipt',
                        sectionTitle: strings.receiptItemsSectionTitle,
                        items: _itemRows,
                        extraFeeController: _extraFeeController,
                        discountController: _discountController,
                        strings: strings,
                        enabled: !_isSubmitting,
                        onChanged: () => setState(() {}),
                        onAddItem: _addItemRow,
                        onDeleteItem: _removeItemRow,
                        showSummaryCard: true,
                        totalLabel: strings.receiptComputedTotalLabel,
                        totalValueKey: const Key('receipt_review_total'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const Key('receipt_review_note_field'),
                        controller: _noteController,
                        enabled: !_isSubmitting,
                        maxLines: 2,
                        maxLength: 2000,
                        decoration: InputDecoration(
                          labelText: strings.noteOptionalLabel,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('receipt_review_submit_button'),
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
