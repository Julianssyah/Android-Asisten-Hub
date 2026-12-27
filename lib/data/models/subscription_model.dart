import '../../core/constants/app_constants.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';

class SubscriptionModel {
  const SubscriptionModel({
    required this.id,
    required this.name,
    required this.amount,
    required this.category,
    this.defaultAccountId,
    required this.billingCycle,
    required this.nextDueDate,
    required this.remindDaysBefore,
    required this.isActive,
    this.note,
    required this.daysUntilDue,
  });

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final name = json['name'] as String?;
    final nextDueDate = (json['next_due_date'] as String?) ?? '';
    final amount = CurrencyFormatter.tryParseBigIntFromJson(json['amount']);
    if (id == null ||
        id.isEmpty ||
        name == null ||
        nextDueDate.isEmpty ||
        amount == null) {
      throw const FormatException('Invalid SubscriptionModel payload');
    }
    return SubscriptionModel(
      id: id,
      name: name,
      amount: amount,
      category: (json['category'] as String?) ?? 'Tagihan & Pulsa',
      defaultAccountId: json['default_account_id'] as String?,
      billingCycle: _parseCycle(json['billing_cycle'] as String?),
      nextDueDate: nextDueDate,
      remindDaysBefore:
          CurrencyFormatter.tryParseBigIntFromJson(
            json['remind_days_before'],
          ) ??
          AppConstants.defaultBillRemindDays,
      isActive: json['is_active'] != false,
      note: json['note'] as String?,
      daysUntilDue:
          CurrencyFormatter.tryParseBigIntFromJson(json['days_until_due']) ?? 0,
    );
  }

  static BillingCycle _parseCycle(String? raw) {
    for (final cycle in BillingCycle.values) {
      if (cycle.value == raw) return cycle;
    }
    return BillingCycle.monthly;
  }

  DateTime? get nextDueCalendar => DateWibFormatter.parseDateOnly(nextDueDate);

  bool get isOverdue => daysUntilDue < 0;
  bool get isDueSoon => daysUntilDue >= 0 && daysUntilDue <= remindDaysBefore;

  final String id;
  final String name;
  final int amount;
  final String category;
  final String? defaultAccountId;
  final BillingCycle billingCycle;
  final String nextDueDate;
  final int remindDaysBefore;
  final bool isActive;
  final String? note;
  final int daysUntilDue;
}
