import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';
import 'subscription_model.dart';

class SubscriptionPaymentModel {
  const SubscriptionPaymentModel({
    required this.id,
    required this.subscriptionId,
    required this.transactionId,
    required this.dueDate,
    required this.paidAmount,
    required this.paidAtWib,
  });

  factory SubscriptionPaymentModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final subscriptionId = json['subscription_id'] as String?;
    final paidAmount = CurrencyFormatter.tryParseBigIntFromJson(
      json['paid_amount'],
    );
    final paidAtWib = DateWibFormatter.parseTimestampToWib(
      json['paid_at'] as String?,
    );

    if (id == null ||
        id.isEmpty ||
        subscriptionId == null ||
        subscriptionId.isEmpty ||
        paidAmount == null ||
        paidAtWib == null) {
      throw const FormatException('Invalid SubscriptionPaymentModel payload');
    }

    return SubscriptionPaymentModel(
      id: id,
      subscriptionId: subscriptionId,
      transactionId: json['transaction_id'] as String?,
      dueDate: (json['due_date'] as String?) ?? '',
      paidAmount: paidAmount,
      paidAtWib: paidAtWib,
    );
  }

  final String id;
  final String subscriptionId;
  final String? transactionId;
  final String dueDate;
  final int paidAmount;
  final DateTime paidAtWib;
}

class SubscriptionsSnapshot {
  const SubscriptionsSnapshot({
    required this.today,
    required this.items,
    required this.recentPayments,
  });

  factory SubscriptionsSnapshot.fromJson(Map<String, dynamic> json) {
    final items = <SubscriptionModel>[];
    final rawItems = json['items'];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map<String, dynamic>) {
          try {
            items.add(SubscriptionModel.fromJson(entry));
          } on FormatException {
            // Skip malformed subscription rows.
          }
        }
      }
    }

    final payments = <SubscriptionPaymentModel>[];
    final rawPayments = json['recentPayments'];
    if (rawPayments is List) {
      for (final entry in rawPayments) {
        if (entry is Map<String, dynamic>) {
          try {
            payments.add(SubscriptionPaymentModel.fromJson(entry));
          } on FormatException {
            // Skip malformed payment rows.
          }
        }
      }
    }

    return SubscriptionsSnapshot(
      today: (json['today'] as String?) ?? '',
      items: List<SubscriptionModel>.unmodifiable(items),
      recentPayments: List<SubscriptionPaymentModel>.unmodifiable(payments),
    );
  }

  final String today;
  final List<SubscriptionModel> items;
  final List<SubscriptionPaymentModel> recentPayments;
}
