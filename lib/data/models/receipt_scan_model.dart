import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';

/// Represents server-authoritative / locally cached AI rate-limit lock state.
class AiRateLimitLockState {
  const AiRateLimitLockState({
    required this.locked,
    this.limitType,
    this.unlockAtIso,
    this.unlockAtUtc,
    this.retryAfterSeconds = 0,
    this.message,
  });

  static const AiRateLimitLockState unlocked = AiRateLimitLockState(
    locked: false,
  );

  factory AiRateLimitLockState.fromStatusJson(Map<String, dynamic> json) {
    final isLocked = json['locked'] == true;
    final unlockAtStr = json['unlockAt'] as String?;
    final retryAfter =
        CurrencyFormatter.tryParseBigIntFromJson(json['retryAfterSeconds']) ??
        0;
    final parsedUnlockUtc = _parseUnlockUtc(unlockAtStr, retryAfter);

    if (!isLocked || parsedUnlockUtc == null) {
      return unlocked;
    }

    return AiRateLimitLockState(
      locked: true,
      limitType: json['limitType'] as String?,
      unlockAtIso: unlockAtStr,
      unlockAtUtc: parsedUnlockUtc,
      retryAfterSeconds: retryAfter,
      message: json['message'] as String?,
    );
  }

  factory AiRateLimitLockState.fromApiException(AppApiException err) {
    final unlockAtStr = err.extra['unlockAt'] as String?;
    final retryAfter =
        CurrencyFormatter.tryParseBigIntFromJson(
          err.extra['retryAfterSeconds'],
        ) ??
        60;
    final parsedUnlockUtc =
        _parseUnlockUtc(unlockAtStr, retryAfter) ??
        DateTime.now().toUtc().add(Duration(seconds: retryAfter));

    return AiRateLimitLockState(
      locked: true,
      limitType: err.extra['limitType'] as String?,
      unlockAtIso:
          unlockAtStr ??
          DateWibFormatter.formatWibWallClockAsIso(
            DateWibFormatter.toWibWallClock(parsedUnlockUtc),
          ),
      unlockAtUtc: parsedUnlockUtc,
      retryAfterSeconds: retryAfter,
      message: err.message,
    );
  }

  factory AiRateLimitLockState.fromStoredUnlockAt(
    String rawUnlockAt, {
    DateTime? nowUtc,
  }) {
    final parsedUtc = DateTime.tryParse(rawUnlockAt.trim())?.toUtc();
    if (parsedUtc == null) return unlocked;
    final refNow = nowUtc ?? DateTime.now().toUtc();
    if (!parsedUtc.isAfter(refNow)) return unlocked;

    final remaining = ((parsedUtc.difference(refNow).inMilliseconds) / 1000)
        .ceil()
        .clamp(1, 86400 * 7);
    return AiRateLimitLockState(
      locked: true,
      unlockAtIso: rawUnlockAt.trim(),
      unlockAtUtc: parsedUtc,
      retryAfterSeconds: remaining,
    );
  }

  static DateTime? _parseUnlockUtc(String? rawUnlockAt, int retryAfterSeconds) {
    if (rawUnlockAt != null && rawUnlockAt.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(rawUnlockAt.trim())?.toUtc();
      if (parsed != null) return parsed;
    }
    if (retryAfterSeconds > 0) {
      return DateTime.now().toUtc().add(Duration(seconds: retryAfterSeconds));
    }
    return null;
  }

  final bool locked;
  final String? limitType;
  final String? unlockAtIso;
  final DateTime? unlockAtUtc;
  final int retryAfterSeconds;
  final String? message;

  int remainingSecondsAt(DateTime nowUtc) {
    if (!locked || unlockAtUtc == null) return 0;
    final diffMs = unlockAtUtc!.difference(nowUtc).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  bool isActiveAt(DateTime nowUtc) => remainingSecondsAt(nowUtc) > 0;

  String formattedCountdownAt(DateTime nowUtc) {
    final secs = remainingSecondsAt(nowUtc);
    if (secs <= 0) return '00:00';
    final hours = secs ~/ 3600;
    final minutes = (secs % 3600) ~/ 60;
    final remSeconds = secs % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remSeconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${remSeconds.toString().padLeft(2, '0')}';
  }

  String? unlockWibLabel({String localeCode = 'id', DateTime? clock}) {
    if (unlockAtUtc == null) return null;
    final wib = DateWibFormatter.toWibWallClock(unlockAtUtc!);
    final nowWib = DateWibFormatter.nowWib(clock: clock);
    final sameDay =
        wib.year == nowWib.year &&
        wib.month == nowWib.month &&
        wib.day == nowWib.day;
    if (sameDay) {
      return '${DateWibFormatter.formatTime24(wib)} WIB';
    }
    return '${DateWibFormatter.formatWibDateTime(wib, localeCode: localeCode)} WIB';
  }
}

/// Editable receipt item draft where [lineTotal] is the row subtotal matching
/// `AGENT.md §13.8` and `documentation/_lib/receipt.js`.
class ReceiptItemDraft {
  const ReceiptItemDraft({
    required this.name,
    required this.qty,
    required this.lineTotal,
  });

  factory ReceiptItemDraft.fromJson(Map<String, dynamic> json) {
    final rawName = (json['name'] as String?)?.trim() ?? '';
    final parsedQty =
        CurrencyFormatter.tryParseBigIntFromJson(json['qty']) ?? 1;
    final qty = parsedQty < 1 ? 1 : parsedQty;

    final rawLineTotal = CurrencyFormatter.tryParseBigIntFromJson(
      json['line_total'] ?? json['price'],
    );
    final rawUnitPrice = CurrencyFormatter.tryParseBigIntFromJson(
      json['unit_price'],
    );
    final lineTotal =
        rawLineTotal ?? (rawUnitPrice != null ? rawUnitPrice * qty : 0);

    return ReceiptItemDraft(
      name: rawName.isEmpty ? 'Item Struk' : rawName,
      qty: qty,
      lineTotal: lineTotal < 0 ? 0 : lineTotal,
    );
  }

  ReceiptItemDraft copyWith({String? name, int? qty, int? lineTotal}) {
    return ReceiptItemDraft(
      name: name ?? this.name,
      qty: qty ?? this.qty,
      lineTotal: lineTotal ?? this.lineTotal,
    );
  }

  Map<String, dynamic> toTransactionItemJson() {
    final safeQty = qty < 1 ? 1 : qty;
    final safeLineTotal = lineTotal < 0 ? 0 : lineTotal;
    final unitPrice = (safeLineTotal / safeQty).round();
    return <String, dynamic>{
      'name': name.trim(),
      'qty': safeQty,
      'unit_price': unitPrice,
      'price': safeLineTotal,
      'line_total': safeLineTotal,
    };
  }

  final String name;
  final int qty;
  final int lineTotal;
}

/// Parsed response from `POST /api/v1/scan-receipt`.
class ReceiptScanResult {
  const ReceiptScanResult({
    required this.merchant,
    required this.category,
    this.transactionDateWib,
    required this.items,
    this.extraFee = 0,
    this.discountAmount = 0,
    required this.serverTotalAmount,
    required this.totalMismatch,
  });

  factory ReceiptScanResult.fromJson(Map<String, dynamic> json) {
    final rawMerchant = (json['merchant'] as String?)?.trim() ?? '';
    final rawCategory = (json['category'] as String?)?.trim() ?? '';
    final category = AppConstants.expenseCategories.contains(rawCategory)
        ? rawCategory
        : 'Lainnya';

    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(ReceiptItemDraft.fromJson)
              .toList(growable: false)
        : const <ReceiptItemDraft>[];

    final legacyAdjustmentFee =
        CurrencyFormatter.tryParseBigIntFromJson(json['adjustment_fee']) ?? 0;
    final parsedExtraFee = CurrencyFormatter.tryParseBigIntFromJson(
      json['extra_fee'],
    );
    final parsedDiscount = CurrencyFormatter.tryParseBigIntFromJson(
      json['discount_amount'],
    );
    final extraFee = parsedExtraFee != null
        ? (parsedExtraFee < 0 ? 0 : parsedExtraFee)
        : (legacyAdjustmentFee > 0 ? legacyAdjustmentFee : 0);
    final discountAmount = parsedDiscount != null
        ? (parsedDiscount < 0 ? 0 : parsedDiscount)
        : (legacyAdjustmentFee < 0 ? -legacyAdjustmentFee : 0);

    final totalAmount =
        CurrencyFormatter.tryParseBigIntFromJson(json['total_amount']) ?? 0;

    return ReceiptScanResult(
      merchant: rawMerchant.isEmpty ? 'Struk Belanja' : rawMerchant,
      category: category,
      transactionDateWib: DateWibFormatter.parseTimestampToWib(
        json['transaction_date'] as String?,
      ),
      items: items,
      extraFee: extraFee,
      discountAmount: discountAmount,
      serverTotalAmount: totalAmount,
      totalMismatch: json['total_mismatch'] == true,
    );
  }

  int get itemsSubtotal =>
      items.fold<int>(0, (sum, item) => sum + item.lineTotal);

  int get adjustmentFee => extraFee - discountAmount;

  int get computedTotal => itemsSubtotal + extraFee - discountAmount;

  final String merchant;
  final String category;
  final DateTime? transactionDateWib;
  final List<ReceiptItemDraft> items;
  final int extraFee;
  final int discountAmount;
  final int serverTotalAmount;
  final bool totalMismatch;
}
