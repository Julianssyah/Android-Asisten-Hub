import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/config/env_config.dart';
import '../../core/config/supabase_config.dart';
import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_locale.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';
import '../models/dashboard_overview_model.dart';
import '../models/schedule_model.dart';
import '../repositories/agenda_repository.dart';
import '../repositories/dashboard_repository.dart';
import 'local_notification_service.dart';

const String kBackgroundPeriodicSyncUniqueName = 'asisten_hub_periodic_sync';
const String kBackgroundPeriodicSyncTaskName = 'periodicNotificationSync';
const String kBackgroundReconnectSyncUniqueName =
    'asisten_hub_reconnect_catchup';
const String kBackgroundReconnectSyncTaskName = 'reconnectCatchUpSync';

/// Shared helper used by both foreground API refreshes and headless WorkManager
/// background runs to deliver held schedule reminders, today's To-Dos, bill
/// alerts, and arm upcoming schedule alarms (including multi-day/H-1 and
/// `is_all_day` schedules) when [agendaNotificationsEnabled] and OS permissions
/// are enabled. When [agendaNotificationsEnabled] is `false`, all pending local
/// notifications are cancelled.
Future<int> deliverOverviewNotifications({
  required DashboardOverviewModel overview,
  required LocalNotificationService notifications,
  required AppStrings strings,
  required DateTime nowWib,
  List<ScheduleModel> upcomingSchedules = const <ScheduleModel>[],
  bool agendaNotificationsEnabled = true,
}) async {
  await notifications.reloadPreferencesCache();
  if (!agendaNotificationsEnabled) {
    await notifications.cancelAllPendingNotifications();
    return 0;
  }

  final allowed = await notifications.areNotificationsAllowedSilently();
  if (!allowed) return 0;

  final baselineWib = await notifications.getOrInitInstallBaselineWib();
  final baselineDate = DateTime(
    baselineWib.year,
    baselineWib.month,
    baselineWib.day,
  );
  var delivered = 0;

  final mergedSchedules = <String, ScheduleModel>{
    for (final s in overview.todaySchedules) s.id: s,
    for (final s in upcomingSchedules) s.id: s,
  };

  for (final ScheduleModel s in mergedSchedules.values) {
    if (s.isCompleted || s.remindMinutesBefore <= 0) {
      if (notifications.hasScheduledReminder(s.id)) {
        await notifications.cancelForSchedule(s.id);
      }
      continue;
    }
    final triggerWib = s.reminderTriggerWib;
    if (triggerWib == null) continue;
    final effectiveEnd =
        s.endAtWib ?? s.startAtWib.add(const Duration(hours: 1));

    // Only fire a catch-up notification when:
    // 1. Trigger passed AFTER install baseline and the schedule is still active.
    // 2. It was NOT already armed locally via zonedSchedule (which fires on OS
    //    AlarmManager independently in background) and NOT manually suppressed.
    if (!triggerWib.isAfter(nowWib) &&
        triggerWib.isAfter(baselineWib) &&
        effectiveEnd.isAfter(nowWib) &&
        !notifications.hasScheduledReminder(s.id) &&
        !notifications.isReminderSuppressed(s.id)) {
      final didDeliver = await notifications.deliverCatchUpNotification(
        dedupKey: 'sch_${s.id}',
        notificationId: stableScheduleNotificationId('catchup:${s.id}'),
        title: strings.catchUpScheduleTitle(s.title),
        body: strings.catchUpScheduleBody(
          strings.scheduleCategoryDisplayLabel(s.category),
          DateWibFormatter.formatTime24(s.startAtWib),
          s.isAllDay,
        ),
        payload: 'schedule:${s.id}',
      );
      if (didDeliver) delivered += 1;
    } else if (triggerWib.isAfter(nowWib) &&
        !notifications.isReminderSuppressed(s.id)) {
      await notifications.scheduleForSchedule(s, promptPermissions: false);
    }
  }

  final pendingTodayTodos = overview.todayTodos
      .where((todo) => !todo.isDone)
      .toList(growable: false);
  if (pendingTodayTodos.isNotEmpty) {
    final dayKey = overview.today.isNotEmpty
        ? overview.today
        : DateWibFormatter.formatDateIso(nowWib);
    final didDeliverTodo = await notifications.deliverCatchUpNotification(
      dedupKey: 'todos_$dayKey',
      notificationId: stableScheduleNotificationId('todos:$dayKey'),
      title: strings.catchUpTodoSummaryTitle(pendingTodayTodos.length),
      body: strings.catchUpTodoSummaryBody(
        pendingTodayTodos.map((t) => t.taskTitle).toList(growable: false),
      ),
      payload: 'todos:$dayKey',
    );
    if (didDeliverTodo) delivered += 1;
  }

  for (final bill in overview.alertBills) {
    final dueDate = bill.nextDueCalendar;
    // Skip bills that were already overdue before this APK was installed.
    if (bill.daysUntilDue < 0 &&
        dueDate != null &&
        dueDate.isBefore(baselineDate)) {
      continue;
    }
    final didDeliver = await notifications.deliverCatchUpNotification(
      dedupKey: 'bill_${bill.id}',
      notificationId: stableScheduleNotificationId('bill:${bill.id}'),
      title: strings.catchUpBillTitle(bill.name, bill.isOverdue),
      body: strings.catchUpBillBody(
        CurrencyFormatter.format(bill.amount),
        bill.daysUntilDue,
      ),
      payload: 'bill:${bill.id}',
    );
    if (didDeliver) delivered += 1;
  }

  return delivered;
}

/// Top-level headless WorkManager entrypoint invoked by Android even when the
/// app is closed or swiped away.
@pragma('vm:entry-point')
void backgroundNotificationCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    DateWibFormatter.ensureInitialized();

    final prefs = await SharedPreferences.getInstance();
    final notifications = PluginLocalNotificationService(prefs: prefs);
    final allowed = await notifications.areNotificationsAllowedSilently();
    if (!allowed) {
      // Never request permissions from background; wait until user opts in.
      return true;
    }

    final env = EnvConfig.fromEnvironment();
    final bootstrap = await SupabaseConfig.initialize(
      env,
      headlessBackground: true,
    );
    if (!bootstrap.initialized) {
      return true;
    }

    final client = SupabaseConfig.clientOrNull;
    var session = client?.auth.currentSession;
    if (session == null) {
      return true;
    }

    Future<void> saveDiag(String status) async {
      final stamp = DateWibFormatter.formatTime24(DateWibFormatter.nowWib());
      await prefs.setString(StorageKeys.lastBgSyncInfo, '$stamp WIB | $status');
    }

    try {
      if (session.isExpired) {
        final refreshed = await client!.auth.refreshSession();
        session = refreshed.session ?? client.auth.currentSession;
        if (session == null) {
          await saveDiag('sesi habis');
          return true;
        }
      }

      final apiClient = ApiClient(
        envConfig: env,
        accessTokenReader: () =>
            SupabaseConfig.clientOrNull?.auth.currentSession?.accessToken,
      );
      final repo = ApiDashboardRepository(apiClient);
      final agendaRepo = ApiAgendaRepository(apiClient);
      var agendaNotificationsEnabled =
          prefs.getBool(StorageKeys.agendaNotificationsEnabled) ?? false;
      try {
        final settings = await agendaRepo.fetchSettings();
        agendaNotificationsEnabled = settings.agendaNotificationsEnabled;
        await prefs.setBool(
          StorageKeys.agendaNotificationsEnabled,
          agendaNotificationsEnabled,
        );
      } catch (_) {
        // Keep last cached value if settings endpoint fails transiently.
      }

      if (!agendaNotificationsEnabled) {
        await notifications.cancelAllPendingNotifications();
        await saveDiag('nonaktif (0 notif)');
        return true;
      }

      final nowWib = DateWibFormatter.nowWib();
      final startDate = DateWibFormatter.formatDateIso(nowWib);
      final endDate = DateWibFormatter.formatDateIso(
        DateTime(nowWib.year, nowWib.month, nowWib.day + 8),
      );

      final overview = await repo.fetchDashboardOverview(todayWib: startDate);
      var upcomingSchedules = const <ScheduleModel>[];
      try {
        final snap = await agendaRepo.fetchSchedulesForRange(
          startDate: startDate,
          endDate: endDate,
        );
        upcomingSchedules = snap.items;
      } catch (_) {
        // Fallback to overview.todaySchedules if range query fails transiently.
      }

      final language = AppLanguage.fromCode(
        prefs.getString(StorageKeys.appLocaleCode),
      );
      final delivered = await deliverOverviewNotifications(
        overview: overview,
        notifications: notifications,
        strings: AppStrings(language),
        nowWib: nowWib,
        upcomingSchedules: upcomingSchedules,
        agendaNotificationsEnabled: agendaNotificationsEnabled,
      );
      await saveDiag('ok ($delivered notif)');
      return true;
    } on AppApiException catch (err) {
      await saveDiag(err.errorCode);
      if (err.isUnauthorized) return true;
      // Retry via WorkManager backoff on transient offline/timeout errors.
      return false;
    } catch (err) {
      await saveDiag('retry (${err.runtimeType})');
      return false;
    }
  });
}

/// Abstraction over WorkManager scheduling so UI/provider tests never invoke
/// native WorkManager channels.
abstract class BackgroundWorkScheduler {
  Future<void> initialize();

  Future<void> ensurePeriodicSyncRegistered();

  Future<void> enqueueReconnectCatchUpSync();
}

class PluginBackgroundWorkScheduler implements BackgroundWorkScheduler {
  bool _initialized = false;

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<bool> _safeRun(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on UnimplementedError {
      return false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> initialize() async {
    if (_initialized || !_isSupportedPlatform) return;
    _initialized = await _safeRun(
      () => Workmanager().initialize(backgroundNotificationCallbackDispatcher),
    );
  }

  @override
  Future<void> ensurePeriodicSyncRegistered() async {
    if (!_isSupportedPlatform) return;
    await initialize();
    if (!_initialized) return;
    await _safeRun(
      () => Workmanager().registerPeriodicTask(
        kBackgroundPeriodicSyncUniqueName,
        kBackgroundPeriodicSyncTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        constraints: Constraints(networkType: NetworkType.connected),
      ),
    );
  }

  @override
  Future<void> enqueueReconnectCatchUpSync() async {
    if (!_isSupportedPlatform) return;
    await initialize();
    if (!_initialized) return;
    await _safeRun(
      () => Workmanager().registerOneOffTask(
        kBackgroundReconnectSyncUniqueName,
        kBackgroundReconnectSyncTaskName,
        existingWorkPolicy: ExistingWorkPolicy.replace,
        expedited: true,
        outOfQuotaPolicy: OutOfQuotaPolicy.runAsNonExpeditedWorkRequest,
        constraints: Constraints(networkType: NetworkType.connected),
      ),
    );
  }
}
