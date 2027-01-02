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
      unitPrice: unitPrice < 0 ? 0 : unitPrice,
      lineTotal: lineTotal < 0 ? 0 : lineTotal,
    );
  }

  Map<String, dynamic> toJson() {
    final safeQty = qty < 1 ? 1 : qty;
    final safeLineTotal = lineTotal < 0 ? 0 : lineTotal;
    final resolvedUnit = (safeLineTotal / safeQty).round();
    return <String, dynamic>{
      'name': name.trim(),
      'qty': safeQty,
      'unit_price': resolvedUnit,
      'price': safeLineTotal,
      'line_total': safeLineTotal,
    };
  }

  final String name;
  final int qty;
  final int unitPrice;
  final int lineTotal;
}

class _ParsedLegacyNote {
  const _ParsedLegacyNote({
    this.items = const <TransactionItemModel>[],
    this.extraFee = 0,
    this.discountAmount = 0,
    this.cleanUserNote,
  });

  final List<TransactionItemModel> items;
  final int extraFee;
  final int discountAmount;
  final String? cleanUserNote;
}

class TransactionModel {
  TransactionModel({
    required this.id,
    required this.type,
    required this.title,
    required this.category,
    required this.amount,
    this.note,
    required this.items,
    this.extraFee = 0,
    this.discountAmount = 0,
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

    final parsedExtraFee =
        CurrencyFormatter.tryParseBigIntFromJson(json['extra_fee']) ?? 0;
    final parsedDiscount =
        CurrencyFormatter.tryParseBigIntFromJson(json['discount_amount']) ?? 0;

    return TransactionModel(
      id: id,
      type: type,
      title: title,
      category: category,
      amount: amount,
      note: json['note'] as String?,
      items: items,
      extraFee: parsedExtraFee < 0 ? 0 : parsedExtraFee,
      discountAmount: parsedDiscount < 0 ? 0 : parsedDiscount,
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
  final int extraFee;
  final int discountAmount;
  final String sourceMethod;
  final int? realBalanceSnapshot;
  final String accountId;
  final String? toAccountId;
  final String? loanId;
  final DateTime transactionDateWib;
  final DateTime? createdAtWib;

  late final _ParsedLegacyNote _legacyParsed = _parseLegacyNote(note, items);

  static final RegExp _legacyItemPattern = RegExp(
    r'([^,;\n]+?)\s*\(\s*(\d+)\s*[x×]\s*Rp\s*([\d.]+)\s*=\s*Rp\s*([\d.]+)\s*\)',
    caseSensitive: false,
  );
  static final RegExp _legacyFeePattern = RegExp(
    r'(?:^|[,;\n]\s*)(?:Biaya\s*(?:/\s*Pajak|Tambahan)?|Pajak)\s*:\s*(?:Rp\s*)?([\d.]+)',
    caseSensitive: false,
  );
  static final RegExp _legacyDiscountPattern = RegExp(
    r'(?:^|[,;\n]\s*)(?:Diskon|Promo|Potongan)\s*:\s*(?:-?\s*Rp\s*)?([\d.]+)',
    caseSensitive: false,
  );
  static final RegExp _legacyUserNotePattern = RegExp(
    r'(?:^|[,;\n]\s*)Catatan\s*:\s*(.*)$',
    caseSensitive: false,
    dotAll: true,
  );

  static int _parseDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  static _ParsedLegacyNote _parseLegacyNote(
    String? rawNote,
    List<TransactionItemModel> structuredItems,
  ) {
    final trimmed = rawNote?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return const _ParsedLegacyNote();
    }

    // Check if legacy ReceiptReviewSheet auto-filled "Item1 x2, Item2 x1".
    if (structuredItems.isNotEmpty) {
      final legacySummary = structuredItems
          .map((e) => '${e.name} x${e.qty}')
          .join(', ');
      final clippedLegacy = legacySummary.length > 400
          ? '${legacySummary.substring(0, 397)}...'
          : legacySummary;
      if (trimmed == legacySummary || trimmed == clippedLegacy) {
        return const _ParsedLegacyNote();
      }
    }

    final itemMatches = _legacyItemPattern.allMatches(trimmed).toList();
    final feeMatches = _legacyFeePattern.allMatches(trimmed).toList();
    final discountMatches = _legacyDiscountPattern.allMatches(trimmed).toList();
    final noteMatch = _legacyUserNotePattern.firstMatch(trimmed);

    final hasCombinedMetadata =
        itemMatches.isNotEmpty ||
        feeMatches.isNotEmpty ||
        discountMatches.isNotEmpty;

    if (!hasCombinedMetadata && noteMatch == null) {
      return _ParsedLegacyNote(cleanUserNote: trimmed);
    }

    final parsedItems = <TransactionItemModel>[];
    for (final m in itemMatches) {
      final itemName = (m.group(1) ?? '').trim();
      final qty = (int.tryParse(m.group(2) ?? '1') ?? 1).clamp(1, 999999);
      final unitPrice = _parseDigits(m.group(3) ?? '');
      final lineTotal = _parseDigits(m.group(4) ?? '');
      if (itemName.isNotEmpty) {
        parsedItems.add(
          TransactionItemModel(
            name: itemName,
            qty: qty,
            unitPrice: unitPrice,
            lineTotal: lineTotal > 0 ? lineTotal : qty * unitPrice,
          ),
        );
      }
    }

    var parsedFee = 0;
    for (final m in feeMatches) {
      parsedFee += _parseDigits(m.group(1) ?? '');
    }

    var parsedDiscount = 0;
    for (final m in discountMatches) {
      parsedDiscount += _parseDigits(m.group(1) ?? '');
    }

    String? cleanNote;
    if (noteMatch != null) {
      final extracted = (noteMatch.group(1) ?? '').trim();
      cleanNote = extracted.isEmpty ? null : extracted;
    } else if (hasCombinedMetadata) {
      final stripped = trimmed
          .replaceAll(_legacyItemPattern, '')
          .replaceAll(_legacyFeePattern, '')
          .replaceAll(_legacyDiscountPattern, '')
          .replaceAll(RegExp(r'^[\s,;]+|[\s,;]+$'), '')
          .trim();
      cleanNote = stripped.isEmpty ? null : stripped;
    }

    return _ParsedLegacyNote(
      items: List<TransactionItemModel>.unmodifiable(parsedItems),
      extraFee: parsedFee,
      discountAmount: parsedDiscount,
      cleanUserNote: cleanNote,
    );
  }

  List<TransactionItemModel> get effectiveItems =>
      items.isNotEmpty ? items : _legacyParsed.items;

  int get effectiveExtraFee =>
      extraFee > 0 ? extraFee : _legacyParsed.extraFee;

  int get effectiveDiscountAmount =>
      discountAmount > 0 ? discountAmount : _legacyParsed.discountAmount;

  int get effectiveItemsSubtotal =>
      effectiveItems.fold<int>(0, (sum, item) => sum + item.lineTotal);

  bool get hasStructuredBreakdown =>
      effectiveItems.isNotEmpty ||
      effectiveExtraFee > 0 ||
      effectiveDiscountAmount > 0;

  /// Pure user note with any legacy item/fee/discount summary stripped.
  String? get cleanUserNote => _legacyParsed.cleanUserNote;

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
