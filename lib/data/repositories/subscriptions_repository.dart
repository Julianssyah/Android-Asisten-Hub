import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/utils/date_wib_formatter.dart';
import '../models/subscription_payment_model.dart';

/// Data boundary for recurring bills (`subscriptions`) & payment history via `/api/v1/subscriptions*`.
abstract class SubscriptionsRepository {
  Future<SubscriptionsSnapshot> fetchSubscriptions({
    String? todayWib,
    bool includePayments = true,
  });

  Future<void> createSubscription({
    required String name,
    required int amount,
    required String category,
    String? defaultAccountId,
    required BillingCycle billingCycle,
    required String nextDueDate,
    required int remindDaysBefore,
    required bool isActive,
    String? note,
  });

  Future<void> updateSubscription({
    required String id,
    String? name,
    int? amount,
    String? category,
    String? defaultAccountId,
    bool clearDefaultAccount = false,
    BillingCycle? billingCycle,
    String? nextDueDate,
    int? remindDaysBefore,
    bool? isActive,
    String? note,
    bool clearNote = false,
  });

  Future<void> deleteSubscription(String id);
}

class ApiSubscriptionsRepository implements SubscriptionsRepository {
  const ApiSubscriptionsRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<SubscriptionsSnapshot> fetchSubscriptions({
    String? todayWib,
    bool includePayments = true,
  }) async {
    final today = todayWib ?? DateWibFormatter.todayDateString();
    final data = await _apiClient.get(
      ApiEndpoints.subscriptions,
      queryParameters: <String, dynamic>{
        'today': today,
        if (includePayments) 'include_payments': 'true',
      },
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons tagihan rutin tidak valid.',
      );
    }
    return SubscriptionsSnapshot.fromJson(data);
  }

  @override
  Future<void> createSubscription({
    required String name,
    required int amount,
    required String category,
    String? defaultAccountId,
    required BillingCycle billingCycle,
    required String nextDueDate,
    required int remindDaysBefore,
    required bool isActive,
    String? note,
  }) async {
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;

    await _apiClient.post(
      ApiEndpoints.subscriptions,
      data: <String, dynamic>{
        'name': name.trim(),
        'amount': amount,
        'category': category,
        'default_account_id': ?defaultAccountId,
        'billing_cycle': billingCycle.value,
        'next_due_date': nextDueDate,
        'remind_days_before': remindDaysBefore,
        'is_active': isActive,
        'note': ?effectiveNote,
      },
    );
  }

  @override
  Future<void> updateSubscription({
    required String id,
    String? name,
    int? amount,
    String? category,
    String? defaultAccountId,
    bool clearDefaultAccount = false,
    BillingCycle? billingCycle,
    String? nextDueDate,
    int? remindDaysBefore,
    bool? isActive,
    String? note,
    bool clearNote = false,
  }) async {
    final trimmedNote = note?.trim();
    final patch = <String, dynamic>{};
    if (name != null) patch['name'] = name.trim();
    if (amount != null) patch['amount'] = amount;
    if (category != null) patch['category'] = category;
    if (clearDefaultAccount) {
      patch['default_account_id'] = null;
    } else if (defaultAccountId != null) {
      patch['default_account_id'] = defaultAccountId;
    }
    if (billingCycle != null) patch['billing_cycle'] = billingCycle.value;
    if (nextDueDate != null) patch['next_due_date'] = nextDueDate;
    if (remindDaysBefore != null) {
      patch['remind_days_before'] = remindDaysBefore;
    }
    if (isActive != null) patch['is_active'] = isActive;
    if (clearNote) {
      patch['note'] = null;
    } else if (trimmedNote != null) {
      patch['note'] = trimmedNote.isEmpty ? null : trimmedNote;
    }

    await _apiClient.patch(ApiEndpoints.subscriptionById(id), data: patch);
  }

  @override
  Future<void> deleteSubscription(String id) async {
    await _apiClient.delete(ApiEndpoints.subscriptionById(id));
  }
}
