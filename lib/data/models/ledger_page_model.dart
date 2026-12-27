import '../../core/utils/currency_formatter.dart';
import 'transaction_model.dart';

class PeriodSummary {
  const PeriodSummary({
    required this.income,
    required this.expense,
    required this.adjustment,
  });

  factory PeriodSummary.fromJson(Map<String, dynamic> json) {
    return PeriodSummary(
      income:
          CurrencyFormatter.tryParseBigIntFromJson(json['periodIncome']) ?? 0,
      expense:
          CurrencyFormatter.tryParseBigIntFromJson(json['periodExpense']) ?? 0,
      adjustment:
          CurrencyFormatter.tryParseBigIntFromJson(json['periodAdjustment']) ??
          0,
    );
  }

  final int income;
  final int expense;
  final int adjustment;
}

class LedgerPage {
  const LedgerPage({
    required this.items,
    required this.totalCount,
    required this.limit,
    required this.offset,
    required this.hasMore,
    required this.summary,
    required this.realBalance,
    required this.totalTransactions,
  });

  factory LedgerPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final parsedItems = <TransactionModel>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map<String, dynamic>) {
          try {
            parsedItems.add(TransactionModel.fromJson(entry));
          } on FormatException {
            // Skip malformed items without breaking the rest of the page.
          }
        }
      }
    }

    final summaryMap =
        (json['periodSummary'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};
    final overviewMap =
        (json['overview'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};

    return LedgerPage(
      items: parsedItems,
      totalCount:
          CurrencyFormatter.tryParseBigIntFromJson(json['totalCount']) ??
          parsedItems.length,
      limit: CurrencyFormatter.tryParseBigIntFromJson(json['limit']) ?? 50,
      offset: CurrencyFormatter.tryParseBigIntFromJson(json['offset']) ?? 0,
      hasMore: json['hasMore'] == true,
      summary: PeriodSummary.fromJson(summaryMap),
      realBalance:
          CurrencyFormatter.tryParseBigIntFromJson(
            overviewMap['realBalance'],
          ) ??
          0,
      totalTransactions:
          CurrencyFormatter.tryParseBigIntFromJson(
            overviewMap['totalTransactions'],
          ) ??
          0,
    );
  }

  final List<TransactionModel> items;
  final int totalCount;
  final int limit;
  final int offset;
  final bool hasMore;
  final PeriodSummary summary;
  final int realBalance;
  final int totalTransactions;
}
