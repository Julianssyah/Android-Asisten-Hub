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
import '../../../../data/models/receipt_scan_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';
import '../../providers/receipt_scan_providers.dart';
import 'account_form_sheet.dart';

Future<bool> showReceiptReviewSheet(
  BuildContext context, {
  required ReceiptScanResult scanResult,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => ReceiptReviewSheet(scanResult: scanResult),
  );
  return result == true;
}

class _EditableReceiptItemRow {
  _EditableReceiptItemRow({
    required String name,
    required int qty,
    required int lineTotal,
  }) : nameController = TextEditingController(text: name),
       qtyController = TextEditingController(text: qty.toString()),
       subtotalController = TextEditingController(
         text: CurrencyFormatter.formatNumberOnly(lineTotal),
       );

  final TextEditingController nameController;
  final TextEditingController qtyController;
  final TextEditingController subtotalController;

  int get parsedQty {
    final val = int.tryParse(qtyController.text.trim()) ?? 1;
    return val < 1 ? 1 : val;
  }

  int get parsedLineTotal {
    return CurrencyFormatter.parseNonNegativeInput(subtotalController.text) ??
        0;
  }

  ReceiptItemDraft toDraft() {
    return ReceiptItemDraft(
      name: nameController.text.trim(),
      qty: parsedQty,
      lineTotal: parsedLineTotal,
    );
  }

  void dispose() {
    nameController.dispose();
    qtyController.dispose();
    subtotalController.dispose();
  }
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
  late final TextEditingController _adjustmentController;
  late final TextEditingController _noteController;
  late final List<_EditableReceiptItemRow> _itemRows;

  late String _category;
  late DateTime _transactionDateWib;
  late int _adjustmentSign;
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
    _adjustmentSign = scan.adjustmentFee < 0 ? -1 : 1;
    _adjustmentController = TextEditingController(
      text: CurrencyFormatter.formatNumberOnly(scan.adjustmentFee.abs()),
    );

    _itemRows = scan.items
        .map(
          (item) => _EditableReceiptItemRow(
            name: item.name,
            qty: item.qty,
            lineTotal: item.lineTotal,
          ),
        )
        .toList();

    final itemSummary = scan.items.map((e) => '${e.name} x${e.qty}').join(', ');
    final clippedSummary = itemSummary.length > 400
        ? '${itemSummary.substring(0, 397)}...'
        : itemSummary;
    _noteController = TextEditingController(text: clippedSummary);
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _adjustmentController.dispose();
    _noteController.dispose();
    for (final row in _itemRows) {
      row.dispose();
    }
    super.dispose();
  }

  int get _adjustmentSignedValue {
    final absVal =
        CurrencyFormatter.parseNonNegativeInput(_adjustmentController.text) ??
        0;
    return absVal == 0 ? 0 : _adjustmentSign * absVal;
  }

  int get _computedTotal {
    final itemsSum = _itemRows.fold<int>(
      0,
      (sum, row) => sum + row.parsedLineTotal,
    );
    return itemsSum + _adjustmentSignedValue;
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
      _itemRows.add(_EditableReceiptItemRow(name: '', qty: 1, lineTotal: 0));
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
        .map((r) => r.toDraft())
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
    final computedTotal = _computedTotal;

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
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              strings.receiptItemsSectionTitle,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: const Key('receipt_add_item_button'),
                            onPressed: _isSubmitting ? null : _addItemRow,
                            icon: const Icon(LucideIcons.plus, size: 16),
                            label: Text(strings.addReceiptItemButton),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (var i = 0; i < _itemRows.length; i++) ...<Widget>[
                        _ReceiptItemEditorCard(
                          index: i,
                          row: _itemRows[i],
                          strings: strings,
                          enabled: !_isSubmitting,
                          onChanged: () => setState(() {}),
                          onDelete: () => _removeItemRow(i),
                        ),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 6),
                      SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: <ButtonSegment<int>>[
                          ButtonSegment<int>(
                            value: 1,
                            label: Text(strings.receiptAdjustmentAddLabel),
                          ),
                          ButtonSegment<int>(
                            value: -1,
                            label: Text(strings.receiptAdjustmentDiscountLabel),
                          ),
                        ],
                        selected: <int>{_adjustmentSign},
                        onSelectionChanged: _isSubmitting
                            ? null
                            : (selection) {
                                if (selection.isNotEmpty) {
                                  setState(
                                    () => _adjustmentSign = selection.first,
                                  );
                                }
                              },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        key: const Key('receipt_adjustment_field'),
                        controller: _adjustmentController,
                        enabled: !_isSubmitting,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          ThousandsSeparatorInputFormatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: strings.receiptAdjustmentFeeLabel,
                          prefixText: 'Rp ',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.highlight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.highlightBorder),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                strings.receiptComputedTotalLabel,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 150),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  CurrencyFormatter.format(computedTotal),
                                  key: const Key('receipt_review_total'),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: computedTotal > 0
                                        ? AppColors.primaryPressed
                                        : AppColors.expense,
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

class _ReceiptItemEditorCard extends StatelessWidget {
  const _ReceiptItemEditorCard({
    required this.index,
    required this.row,
    required this.strings,
    required this.enabled,
    required this.onChanged,
    required this.onDelete,
  });

  final int index;
  final _EditableReceiptItemRow row;
  final dynamic strings;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TextFormField(
                  key: Key('receipt_item_name_$index'),
                  controller: row.nameController,
                  enabled: enabled,
                  decoration: InputDecoration(
                    labelText: strings.receiptItemNameLabel as String,
                    isDense: true,
                  ),
                  onChanged: (_) => onChanged(),
                  validator: (val) {
                    if ((val?.trim() ?? '').isEmpty) {
                      return strings.receiptItemNameRequiredError as String;
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                key: Key('receipt_item_delete_$index'),
                onPressed: enabled ? onDelete : null,
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: AppColors.expense,
                ),
                tooltip: strings.deleteButton as String,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              SizedBox(
                width: 82,
                child: TextFormField(
                  key: Key('receipt_item_qty_$index'),
                  controller: row.qtyController,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText: strings.receiptItemQtyLabel as String,
                    isDense: true,
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  key: Key('receipt_item_price_$index'),
                  controller: row.subtotalController,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    ThousandsSeparatorInputFormatter(),
                  ],
                  decoration: InputDecoration(
                    labelText: strings.receiptItemSubtotalLabel as String,
                    prefixText: 'Rp ',
                    isDense: true,
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
