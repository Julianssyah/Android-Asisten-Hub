import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_locale.dart';
import '../../../core/utils/date_wib_formatter.dart';
import '../../../data/models/dashboard_overview_model.dart';
import '../../../data/models/schedule_model.dart';
import '../../../data/services/background_sync_service.dart';
import '../../../data/services/connectivity_service.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../finance/providers/finance_providers.dart';
import 'agenda_providers.dart';

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => PlatformConnectivityService(),
);

class OnlineStatusNotifier extends Notifier<bool> {
  StreamSubscription<bool>? _sub;
  bool _wasEverOffline = false;

  @override
  bool build() {
    final service = ref.watch(connectivityServiceProvider);
    _sub?.cancel();
    _sub = service.onlineStatusStream.listen(_handleStatus);
    unawaited(
      service.isOnline().then((connected) {
        _handleStatus(connected);
      }),
    );
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });
    return true;
  }

  void _handleStatus(bool connected) {
    final prev = state;
    if (!connected) {
      _wasEverOffline = true;
      unawaited(
        ref.read(backgroundWorkSchedulerProvider).enqueueReconnectCatchUpSync(),
      );
    }
    if (prev != connected) {
      state = connected;
      if (connected && _wasEverOffline) {
        _wasEverOffline = false;
        ref.read(notificationSyncCoordinatorProvider).onConnectivityRestored();
      }
    }
  }
}

final onlineStatusProvider = NotifierProvider<OnlineStatusNotifier, bool>(
  OnlineStatusNotifier.new,
);

/// Coordinates network reconnect refreshes and catch-up delivery of held
/// notifications (missed schedule reminders while offline & urgent bill alerts).
class NotificationSyncCoordinator {
  NotificationSyncCoordinator(this._ref);

  final Ref _ref;
  bool _pendingReconnectDelivery = false;
  int _lastDeliveredCount = 0;
  Future<int>? _inFlightSync;

  void onConnectivityRestored() {
    _pendingReconnectDelivery = true;
    _ref.invalidate(dashboardOverviewProvider);
    _ref.invalidate(agendaMonthSchedulesProvider);
    _ref.invalidate(agendaTodosProvider);
    _ref.invalidate(userSettingsProvider);
    _ref.invalidate(accountsSnapshotProvider);
    _ref.invalidate(financeLedgerProvider);
  }

  int consumeReconnectDeliveredCount() {
    final reconnected = _pendingReconnectDelivery;
    _pendingReconnectDelivery = false;
    if (!reconnected) return 0;
    final count = _lastDeliveredCount;
    _lastDeliveredCount = 0;
    return count;
  }

  Future<int> syncHeldNotificationsFromOverview(
    DashboardOverviewModel overview,
  ) {
    final running = _inFlightSync;
    if (running != null) return running;
    final future = _runSync(overview)
        .then((count) {
          if (count > 0) _lastDeliveredCount = count;
          return count;
        })
        .whenComplete(() => _inFlightSync = null);
    _inFlightSync = future;
    return future;
  }

  Future<int> _runSync(DashboardOverviewModel overview) async {
    final notifications = _ref.read(localNotificationServiceProvider);
    final allowed = await notifications.areNotificationsAllowedSilently();
    if (!allowed) return 0;

    final prefs = _ref.read(sharedPreferencesProvider);
    var agendaNotificationsEnabled =
        prefs?.getBool(StorageKeys.agendaNotificationsEnabled) ?? false;
    try {
      final settings = await _ref.read(agendaRepositoryProvider).fetchSettings();
      agendaNotificationsEnabled = settings.agendaNotificationsEnabled;
      await prefs?.setBool(
        StorageKeys.agendaNotificationsEnabled,
        agendaNotificationsEnabled,
      );
    } catch (_) {
      // Keep cached preference if settings endpoint fails transiently.
    }

    if (!agendaNotificationsEnabled) {
      await notifications.cancelAllPendingNotifications();
      _ref.read(nativeSyncRevisionProvider.notifier).bump();
      return 0;
    }

    unawaited(
      _ref.read(backgroundWorkSchedulerProvider).ensurePeriodicSyncRegistered(),
    );

    final strings = _ref.read(appStringsProvider);
    final nowWib = _ref.read(wibClockProvider)();
    final startDate = DateWibFormatter.formatDateIso(nowWib);
    final endDate = DateWibFormatter.formatDateIso(
      DateTime(nowWib.year, nowWib.month, nowWib.day + 8),
    );
    var upcomingSchedules = const <ScheduleModel>[];
    try {
      final snap = await _ref
          .read(agendaRepositoryProvider)
          .fetchSchedulesForRange(startDate: startDate, endDate: endDate);
      upcomingSchedules = snap.items;
    } catch (_) {
      // Fallback to overview.todaySchedules if range request fails transiently.
    }

    return deliverOverviewNotifications(
      overview: overview,
      notifications: notifications,
      strings: strings,
      nowWib: nowWib,
      upcomingSchedules: upcomingSchedules,
      agendaNotificationsEnabled: true,
    );
  }
}

final notificationSyncCoordinatorProvider =
    Provider<NotificationSyncCoordinator>(
      (ref) => NotificationSyncCoordinator(ref),
    );
