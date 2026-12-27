import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_providers.dart';
import '../../../data/models/dashboard_overview_model.dart';
import '../../../data/repositories/dashboard_repository.dart';
import '../../agenda/providers/agenda_providers.dart';
import '../../agenda/providers/notification_sync_coordinator.dart';
import '../../finance/providers/finance_providers.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiDashboardRepository(apiClient);
});

class DashboardOverviewNotifier extends AsyncNotifier<DashboardOverviewModel> {
  Future<DashboardOverviewModel> _fetchAndSync() async {
    final repo = ref.read(dashboardRepositoryProvider);
    final overview = await repo.fetchDashboardOverview();
    await ref
        .read(notificationSyncCoordinatorProvider)
        .syncHeldNotificationsFromOverview(overview);
    return overview;
  }

  @override
  Future<DashboardOverviewModel> build() async {
    ref.watch(ledgerRevisionProvider);
    ref.watch(agendaRevisionProvider);
    ref.watch(dashboardRepositoryProvider);
    return _fetchAndSync();
  }

  Future<void> refresh() async {
    state = const AsyncValue<DashboardOverviewModel>.loading();
    state = await AsyncValue.guard(_fetchAndSync);
  }

  Future<void> dismissMonthlyAudit(String periodMonth) async {
    final repo = ref.read(dashboardRepositoryProvider);
    await repo.dismissMonthlyAudit(periodMonth: periodMonth);
    await refresh();
  }

  Future<void> completeMonthlyAudit({
    required String periodMonth,
    required String accountId,
    required int actualBalance,
    required bool recordToLastMonth,
    String? note,
  }) async {
    final repo = ref.read(dashboardRepositoryProvider);
    await repo.completeMonthlyAudit(
      periodMonth: periodMonth,
      accountId: accountId,
      actualBalance: actualBalance,
      recordToLastMonth: recordToLastMonth,
      note: note,
    );
    ref.read(ledgerRevisionProvider.notifier).bump();
    await future;
  }

  Future<void> paySubscription({
    required String subscriptionId,
    required String accountId,
    int? paidAmount,
  }) async {
    final repo = ref.read(dashboardRepositoryProvider);
    await repo.paySubscription(
      subscriptionId: subscriptionId,
      accountId: accountId,
      paidAmount: paidAmount,
    );
    ref.read(ledgerRevisionProvider.notifier).bump();
    await future;
  }

  Future<void> toggleTodoDone({
    required String todoId,
    required bool isDone,
  }) async {
    final repo = ref.read(dashboardRepositoryProvider);
    await repo.toggleTodoDone(todoId: todoId, isDone: isDone);
    _refReadAgendaBump();
    await future;
  }

  void _refReadAgendaBump() {
    ref.read(agendaRevisionProvider.notifier).bump();
  }
}

final dashboardOverviewProvider =
    AsyncNotifierProvider<DashboardOverviewNotifier, DashboardOverviewModel>(
      DashboardOverviewNotifier.new,
    );
