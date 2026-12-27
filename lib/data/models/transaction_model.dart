import '../../core/constants/app_constants.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';

class TransactionItemModel {
  const TransactionItemModel({
    required this.name,
    required this.qty,
    required this.unitPrice,
    required this.lineTotal,
  });

  factory TransactionItemModel.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String?)?.trim() ?? '';
    final qty = CurrencyFormatter.tryParseBigIntFromJson(json['qty']) ?? 1;
    final rawLineTotal = CurrencyFormatter.tryParseBigIntFromJson(
      json['line_total'] ?? json['price'],
    );
    final rawUnitPrice = CurrencyFormatter.tryParseBigIntFromJson(
      json['unit_price'],
    );

    final effectiveQty = qty < 1 ? 1 : qty;
    final lineTotal =
        rawLineTotal ??
        (rawUnitPrice != null ? rawUnitPrice * effectiveQty : 0);
    final unitPrice = rawUnitPrice ?? (lineTotal ~/ effectiveQty);

    return TransactionItemModel(
      name: name,
      qty: effectiveQty,
      unitPrice: unitPrice,
      lineTotal: lineTotal,
    );
  }

  final String name;
  final int qty;
  final int unitPrice;
  final int lineTotal;
}

class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.type,
    required this.title,
    required this.category,
    required this.amount,
    this.note,
    required this.items,
    required this.sourceMethod,
    this.realBalanceSnapshot,
    required this.accountId,
    this.toAccountId,
    this.loanId,
    required this.transactionDateWib,
    this.createdAtWib,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final type = TransactionType.fromValue(json['type'] as String?);
    final title = (json['title'] as String?) ?? '';
    final category = (json['category'] as String?) ?? '';
    final amount = CurrencyFormatter.tryParseBigIntFromJson(json['amount']);
    final accountId = json['account_id'] as String?;
    final transactionDateWib = DateWibFormatter.parseTimestampToWib(
      json['transaction_date'] as String?,
    );

    if (id == null ||
        id.isEmpty ||
        type == null ||
        accountId == null ||
        accountId.isEmpty ||
        transactionDateWib == null ||
        amount == null) {
      throw const FormatException('Invalid TransactionModel payload');
    }

    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(TransactionItemModel.fromJson)
              .toList(growable: false)
        : const <TransactionItemModel>[];

    return TransactionModel(
      id: id,
      type: type,
      title: title,
      category: category,
      amount: amount,
      note: json['note'] as String?,
      items: items,
      sourceMethod: (json['source_method'] as String?) ?? 'manual',
      realBalanceSnapshot: CurrencyFormatter.tryParseBigIntFromJson(
        json['real_balance_snapshot'],
      ),
      accountId: accountId,
      toAccountId: json['to_account_id'] as String?,
      loanId: json['loan_id'] as String?,
      transactionDateWib: transactionDateWib,
      createdAtWib: DateWibFormatter.parseTimestampToWib(
        json['created_at'] as String?,
      ),
    );
  }

  final String id;
  final TransactionType type;
  final String title;
  final String category;
  final int amount;
  final String? note;
  final List<TransactionItemModel> items;
  final String sourceMethod;
  final int? realBalanceSnapshot;
  final String accountId;
  final String? toAccountId;
  final String? loanId;
  final DateTime transactionDateWib;
  final DateTime? createdAtWib;

  bool get isEditable => AppConstants.userEditableTypes.contains(type);

  bool get isDeletableHere =>
      type != TransactionType.loanOut && type != TransactionType.debtIn;

  /// Returns the signed impact of this transaction for ledger display.
  ///
  /// For `internal_transfer`: returns `0` when [accountFilterId] is null,
  /// `-amount` when outgoing from [accountFilterId], and `+amount` when
  /// incoming to [accountFilterId].
  int signedDeltaFor(String? accountFilterId) {
    switch (type) {
      case TransactionType.income:
      case TransactionType.loanRepayment:
      case TransactionType.debtIn:
      case TransactionType.openingBalance:
        return amount;
      case TransactionType.expense:
      case TransactionType.loanOut:
      case TransactionType.debtRepayment:
        return -amount;
      case TransactionType.adjustment:
        return amount;
      case TransactionType.internalTransfer:
        if (accountFilterId == null) return 0;
        if (accountId == accountFilterId) return -amount;
        if (toAccountId == accountFilterId) return amount;
        return 0;
    }
  }
}
