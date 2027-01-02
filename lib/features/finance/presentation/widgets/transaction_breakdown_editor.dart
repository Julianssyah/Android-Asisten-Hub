import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/receipt_scan_model.dart';
import '../../../../data/models/transaction_model.dart';

/// Mutable controller row for an item line inside manual transaction & receipt forms.
class EditableBreakdownItem {
  EditableBreakdownItem({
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

  ReceiptItemDraft toReceiptItemDraft() {
    return ReceiptItemDraft(
      name: nameController.text.trim(),
      qty: parsedQty,
      lineTotal: parsedLineTotal,
    );
  }

  TransactionItemModel toTransactionItemModel() {
    final safeQty = parsedQty;
    final safeLineTotal = parsedLineTotal;
    final unitPrice = (safeLineTotal / safeQty).round();
    return TransactionItemModel(
      name: nameController.text.trim(),
      qty: safeQty,
      unitPrice: unitPrice,
      lineTotal: safeLineTotal,
    );
  }

  void dispose() {
    nameController.dispose();
    qtyController.dispose();
    subtotalController.dispose();
  }
}

/// Shared editor for line items (`items`), extra fee (`extra_fee >= 0`), and
/// discount (`discount_amount >= 0`), used consistently across manual
/// transaction forms and AI receipt review.
class TransactionBreakdownEditor extends StatelessWidget {
  const TransactionBreakdownEditor({
    super.key,
    required this.keyPrefix,
    required this.sectionTitle,
    required this.items,
    required this.extraFeeController,
    required this.discountController,
    required this.strings,
    required this.enabled,
    required this.onChanged,
    required this.onAddItem,
    required this.onDeleteItem,
    this.showSummaryCard = true,
    this.totalLabel,
    this.totalValueKey,
    this.manualBaseAmount,
  });

  final String keyPrefix;
  final String sectionTitle;
  final List<EditableBreakdownItem> items;
  final TextEditingController extraFeeController;
  final TextEditingController discountController;
  final AppStrings strings;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onAddItem;
  final ValueChanged<int> onDeleteItem;
  final bool showSummaryCard;
  final String? totalLabel;
  final Key? totalValueKey;
  final int? manualBaseAmount;

  int get _itemsSubtotal =>
      items.fold<int>(0, (sum, row) => sum + row.parsedLineTotal);

  int get _extraFee =>
      CurrencyFormatter.parseNonNegativeInput(extraFeeController.text) ?? 0;

  int get _discountAmount =>
      CurrencyFormatter.parseNonNegativeInput(discountController.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final itemsSubtotal = _itemsSubtotal;
    final extraFee = _extraFee;
    final discountAmount = _discountAmount;
    final effectiveTotal = items.isNotEmpty
        ? itemsSubtotal + extraFee - discountAmount
        : (manualBaseAmount ?? 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                sectionTitle,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton.icon(
              key: Key('${keyPrefix}_add_item_button'),
              onPressed: enabled ? onAddItem : null,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(strings.addReceiptItemButton),
            ),
          ],
        ),
        if (items.isNotEmpty) const SizedBox(height: 6),
        for (var i = 0; i < items.length; i++) ...<Widget>[
          _BreakdownItemCard(
            keyPrefix: keyPrefix,
            index: i,
            row: items[i],
            strings: strings,
            enabled: enabled,
            onChanged: onChanged,
            onDelete: () => onDeleteItem(i),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) {
            final extraField = TextFormField(
              key: Key('${keyPrefix}_extra_fee_field'),
              controller: extraFeeController,
              enabled: enabled,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                ThousandsSeparatorInputFormatter(),
              ],
              decoration: InputDecoration(
                labelText: strings.txExtraFeeLabel,
                prefixText: 'Rp ',
                isDense: true,
              ),
              onChanged: (_) => onChanged(),
              validator: (val) {
                final text = val?.trim() ?? '';
                if (text.isEmpty) return null;
                if (CurrencyFormatter.parseNonNegativeInput(text) == null) {
                  return strings.actualBalanceInvalidError;
                }
                return null;
              },
            );
            final discountField = TextFormField(
              key: Key('${keyPrefix}_discount_field'),
              controller: discountController,
              enabled: enabled,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                ThousandsSeparatorInputFormatter(),
              ],
              decoration: InputDecoration(
                labelText: strings.txDiscountAmountLabel,
                prefixText: 'Rp ',
                isDense: true,
              ),
              onChanged: (_) => onChanged(),
              validator: (val) {
                final text = val?.trim() ?? '';
                if (text.isEmpty) return null;
                if (CurrencyFormatter.parseNonNegativeInput(text) == null) {
                  return strings.actualBalanceInvalidError;
                }
                return null;
              },
            );

            if (constraints.maxWidth >= 420) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: extraField),
                  const SizedBox(width: 10),
                  Expanded(child: discountField),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                extraField,
                const SizedBox(height: 10),
                discountField,
              ],
            );
          },
        ),
        if (showSummaryCard) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.highlight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.highlightBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (items.isNotEmpty)
                  _SummaryLine(
                    label: strings.txItemsSubtotalLabel,
                    value: CurrencyFormatter.format(itemsSubtotal),
                  ),
                if (extraFee > 0) ...<Widget>[
                  if (items.isNotEmpty) const SizedBox(height: 4),
                  _SummaryLine(
                    label: strings.txExtraFeeLabel,
                    value: '+${CurrencyFormatter.format(extraFee)}',
                  ),
                ],
                if (discountAmount > 0) ...<Widget>[
                  if (items.isNotEmpty || extraFee > 0)
                    const SizedBox(height: 4),
                  _SummaryLine(
                    label: strings.txDiscountAmountLabel,
                    value: '-${CurrencyFormatter.format(discountAmount)}',
                    valueColor: AppColors.income,
                  ),
                ],
                if (items.isNotEmpty ||
                    extraFee > 0 ||
                    discountAmount > 0) ...<Widget>[
                  const Divider(height: 16),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        totalLabel ?? strings.txFinalTotalLabel,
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
                          CurrencyFormatter.format(effectiveTotal),
                          key: totalValueKey,
                          maxLines: 1,
                          softWrap: false,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: effectiveTotal > 0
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
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppColors.textPrimary,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _BreakdownItemCard extends StatelessWidget {
  const _BreakdownItemCard({
    required this.keyPrefix,
    required this.index,
    required this.row,
    required this.strings,
    required this.enabled,
    required this.onChanged,
    required this.onDelete,
  });

  final String keyPrefix;
  final int index;
  final EditableBreakdownItem row;
  final AppStrings strings;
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
                  key: Key('${keyPrefix}_item_name_$index'),
                  controller: row.nameController,
                  enabled: enabled,
                  decoration: InputDecoration(
                    labelText: strings.receiptItemNameLabel,
                    isDense: true,
                  ),
                  onChanged: (_) => onChanged(),
                  validator: (val) {
                    if ((val?.trim() ?? '').isEmpty) {
                      return strings.receiptItemNameRequiredError;
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                key: Key('${keyPrefix}_item_delete_$index'),
                onPressed: enabled ? onDelete : null,
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: AppColors.expense,
                ),
                tooltip: strings.deleteButton,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              SizedBox(
                width: 82,
                child: TextFormField(
                  key: Key('${keyPrefix}_item_qty_$index'),
                  controller: row.qtyController,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText: strings.receiptItemQtyLabel,
                    isDense: true,
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  key: Key('${keyPrefix}_item_price_$index'),
                  controller: row.subtotalController,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    ThousandsSeparatorInputFormatter(),
                  ],
                  decoration: InputDecoration(
                    labelText: strings.receiptItemSubtotalLabel,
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
