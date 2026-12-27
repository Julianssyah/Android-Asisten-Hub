import '../../core/constants/app_constants.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';

/// Represents a single ledger mutation row attached to a loan (`transactions`).
class LoanMutationModel {
  const LoanMutationModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    required this.transactionDateWib,
    this.note,
  });

  factory LoanMutationModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final type = TransactionType.fromValue(json['type'] as String?);
    final amount = CurrencyFormatter.tryParseBigIntFromJson(json['amount']);
    final accountId = json['account_id'] as String?;
    final transactionDateWib = DateWibFormatter.parseTimestampToWib(
      json['transaction_date'] as String?,
    );

    if (id == null ||
        id.isEmpty ||
        type == null ||
        amount == null ||
        accountId == null ||
        accountId.isEmpty ||
        transactionDateWib == null) {
      throw const FormatException('Invalid LoanMutationModel payload');
    }

    return LoanMutationModel(
      id: id,
      type: type,
      amount: amount,
      accountId: accountId,
      transactionDateWib: transactionDateWib,
      note: json['note'] as String?,
    );
  }

  final String id;
  final TransactionType type;
  final int amount;
  final String accountId;
  final DateTime transactionDateWib;
  final String? note;
}

/// Typed representation of a `finance_loans` item enriched with backend `derived` values.
class FinanceLoanModel {
  const FinanceLoanModel({
    required this.id,
    required this.direction,
    required this.fundingMode,
    required this.borrowerName,
    required this.principalAmount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.status,
    required this.loanDateWib,
    this.dueDateCalendar,
    this.note,
    this.accountId,
    required this.mutations,
  });

  factory FinanceLoanModel.fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? derivedJson,
  }) {
    final id = json['id'] as String?;
    final borrowerName = (json['borrower_name'] as String?)?.trim();
    final principalAmount = CurrencyFormatter.tryParseBigIntFromJson(
      json['principal_amount'],
    );
    final loanDateWib = DateWibFormatter.parseTimestampToWib(
      json['loan_date'] as String?,
    );

    if (id == null ||
        id.isEmpty ||
        borrowerName == null ||
        borrowerName.isEmpty ||
        principalAmount == null ||
        loanDateWib == null) {
      throw const FormatException('Invalid FinanceLoanModel payload');
    }

    final direction = LoanDirection.fromValue(json['direction'] as String?);
    final fundingMode = direction == LoanDirection.receivable
        ? PayableFundingMode.account
        : PayableFundingMode.fromValue(json['funding_mode'] as String?);

    final rawMutations = json['transactions'];
    final mutations = <LoanMutationModel>[];
    if (rawMutations is List) {
      for (final entry in rawMutations) {
        if (entry is Map<String, dynamic>) {
          try {
            mutations.add(LoanMutationModel.fromJson(entry));
          } on FormatException {
            // Skip malformed mutation entries.
          }
        }
      }
    }
    mutations.sort(
      (a, b) => b.transactionDateWib.compareTo(a.transactionDateWib),
    );

    final originType = direction == LoanDirection.payable
        ? TransactionType.debtIn
        : TransactionType.loanOut;
    String? originAccountId;
    for (final m in mutations) {
      if (m.type == originType) {
        originAccountId = m.accountId;
        break;
      }
    }

    final repaymentType = direction == LoanDirection.payable
        ? TransactionType.debtRepayment
        : TransactionType.loanRepayment;
    final fallbackPaid = mutations
        .where((m) => m.type == repaymentType)
        .fold<int>(0, (sum, m) => sum + m.amount);

    final paidAmount =
        CurrencyFormatter.tryParseBigIntFromJson(derivedJson?['paid']) ??
        fallbackPaid;
    final fallbackRemaining = (principalAmount - paidAmount).clamp(
      0,
      principalAmount,
    );
    final remainingAmount =
        CurrencyFormatter.tryParseBigIntFromJson(derivedJson?['remaining']) ??
        fallbackRemaining;
    final status = derivedJson?['status'] is String
        ? LoanStatus.fromValue(derivedJson?['status'] as String?)
        : (remainingAmount == 0 ? LoanStatus.lunas : LoanStatus.hutang);

    return FinanceLoanModel(
      id: id,
      direction: direction,
      fundingMode: fundingMode,
      borrowerName: borrowerName,
      principalAmount: principalAmount,
      paidAmount: paidAmount,
      remainingAmount: remainingAmount,
      status: status,
      loanDateWib: loanDateWib,
      dueDateCalendar: DateWibFormatter.parseDateOnly(
        json['due_date'] as String?,
      ),
      note: json['note'] as String?,
      accountId: originAccountId,
      mutations: List<LoanMutationModel>.unmodifiable(mutations),
    );
  }

  bool get isSettled => status == LoanStatus.lunas || remainingAmount == 0;

  final String id;
  final LoanDirection direction;
  final PayableFundingMode fundingMode;
  final String borrowerName;
  final int principalAmount;
  final int paidAmount;
  final int remainingAmount;
  final LoanStatus status;
  final DateTime loanDateWib;
  final DateTime? dueDateCalendar;
  final String? note;
  final String? accountId;
  final List<LoanMutationModel> mutations;
}

class LoansSummary {
  const LoansSummary({
    required this.totalPrincipal,
    required this.totalPaid,
    required this.totalRemaining,
    required this.activeCount,
    required this.settledCount,
  });

  factory LoansSummary.fromJson(Map<String, dynamic> json) {
    return LoansSummary(
      totalPrincipal:
          CurrencyFormatter.tryParseBigIntFromJson(json['totalPrincipal']) ?? 0,
      totalPaid:
          CurrencyFormatter.tryParseBigIntFromJson(json['totalPaid']) ?? 0,
      totalRemaining:
          CurrencyFormatter.tryParseBigIntFromJson(json['totalRemaining']) ?? 0,
      activeCount:
          CurrencyFormatter.tryParseBigIntFromJson(json['activeCount']) ?? 0,
      settledCount:
          CurrencyFormatter.tryParseBigIntFromJson(json['settledCount']) ?? 0,
    );
  }

  final int totalPrincipal;
  final int totalPaid;
  final int totalRemaining;
  final int activeCount;
  final int settledCount;
}

class LoansOverviewSnapshot {
  const LoansOverviewSnapshot({
    required this.items,
    required this.summary,
    required this.receivableSummary,
    required this.payableSummary,
  });

  factory LoansOverviewSnapshot.fromJson(Map<String, dynamic> json) {
    final derivedById = <String, Map<String, dynamic>>{};
    final rawDerived = json['derived'];
    if (rawDerived is List) {
      for (final entry in rawDerived) {
        if (entry is Map<String, dynamic>) {
          final id = entry['id'] as String?;
          if (id != null && id.isNotEmpty) {
            derivedById[id] = entry;
          }
        }
      }
    }

    final parsedItems = <FinanceLoanModel>[];
    final rawItems = json['items'];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map<String, dynamic>) {
          try {
            final id = entry['id'] as String?;
            parsedItems.add(
              FinanceLoanModel.fromJson(
                entry,
                derivedJson: id != null ? derivedById[id] : null,
              ),
            );
          } on FormatException {
            // Skip malformed loan entries.
          }
        }
      }
    }

    return LoansOverviewSnapshot(
      items: List<FinanceLoanModel>.unmodifiable(parsedItems),
      summary: LoansSummary.fromJson(
        (json['summary'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      receivableSummary: LoansSummary.fromJson(
        (json['receivableSummary'] as Map<String, dynamic>?) ??
            const <String, dynamic>{},
      ),
      payableSummary: LoansSummary.fromJson(
        (json['payableSummary'] as Map<String, dynamic>?) ??
            const <String, dynamic>{},
      ),
    );
  }

  final List<FinanceLoanModel> items;
  final LoansSummary summary;
  final LoansSummary receivableSummary;
  final LoansSummary payableSummary;
}
