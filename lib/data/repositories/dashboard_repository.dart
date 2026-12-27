import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/utils/date_wib_formatter.dart';
import '../models/dashboard_overview_model.dart';

/// Data boundary for Dashboard & quick Dashboard actions via `/api/v1/*`.
abstract class DashboardRepository {
  Future<DashboardOverviewModel> fetchDashboardOverview({String? todayWib});
  Future<void> dismissMonthlyAudit({required String periodMonth});
  Future<void> completeMonthlyAudit({
    required String periodMonth,
    required String accountId,
    required int actualBalance,
    required bool recordToLastMonth,
    String? note,
  });
  Future<void> paySubscription({
    required String subscriptionId,
    required String accountId,
    int? paidAmount,
  });
  Future<void> toggleTodoDone({required String todoId, required bool isDone});
}

class ApiDashboardRepository implements DashboardRepository {
  const ApiDashboardRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    final today = todayWib ?? DateWibFormatter.todayDateString();
    final data = await _apiClient.get(
      ApiEndpoints.dashboard,
      queryParameters: <String, dynamic>{'today': today},
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons dashboard tidak valid.',
      );
    }
    return DashboardOverviewModel.fromJson(data);
  }

  @override
  Future<void> dismissMonthlyAudit({required String periodMonth}) async {
    await _apiClient.post(
      ApiEndpoints.monthlyAudit,
      data: <String, dynamic>{
        'period_month': periodMonth,
        'status': 'dismissed',
      },
    );
  }

  @override
  Future<void> completeMonthlyAudit({
    required String periodMonth,
    required String accountId,
    required int actualBalance,
    required bool recordToLastMonth,
    String? note,
  }) async {
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;
    await _apiClient.post(
      ApiEndpoints.monthlyAudit,
      data: <String, dynamic>{
        'period_month': periodMonth,
        'status': 'completed',
        'account_id': accountId,
        'actual_balance': actualBalance,
        'record_to_last_month': recordToLastMonth,
        'note': ?effectiveNote,
      },
    );
  }

  @override
  Future<void> paySubscription({
    required String subscriptionId,
    required String accountId,
    int? paidAmount,
  }) async {
    await _apiClient.post(
      ApiEndpoints.subscriptionPay(subscriptionId),
      data: <String, dynamic>{
        'account_id': accountId,
        'paid_amount': ?paidAmount,
      },
    );
  }

  @override
  Future<void> toggleTodoDone({
    required String todoId,
    required bool isDone,
  }) async {
    await _apiClient.patch(
      ApiEndpoints.todoById(todoId),
      data: <String, dynamic>{'is_done': isDone},
    );
  }
}
