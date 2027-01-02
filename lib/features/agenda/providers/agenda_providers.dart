import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_locale.dart';
import '../../../core/utils/date_wib_formatter.dart';
import '../../../data/models/agenda_models.dart';
import '../../../data/models/schedule_model.dart';
import '../../../data/models/todo_model.dart';
import '../../../data/repositories/agenda_repository.dart';
import '../../../data/services/background_sync_service.dart';
import '../../../data/services/local_notification_service.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import 'notification_sync_coordinator.dart';

final agendaRepositoryProvider = Provider<AgendaRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiAgendaRepository(apiClient);
});

final localNotificationServiceProvider = Provider<LocalNotificationService>((
  ref,
) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return PluginLocalNotificationService(prefs: prefs);
});

final backgroundWorkSchedulerProvider = Provider<BackgroundWorkScheduler>(
  (ref) => PluginBackgroundWorkScheduler(),
);

final wibClockProvider = Provider<DateTime Function()>(
  (ref) => DateWibFormatter.nowWib,
);

class AgendaRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final agendaRevisionProvider = NotifierProvider<AgendaRevisionNotifier, int>(
  AgendaRevisionNotifier.new,
);

class NativeSyncRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final nativeSyncRevisionProvider =
    NotifierProvider<NativeSyncRevisionNotifier, int>(
      NativeSyncRevisionNotifier.new,
    );

class AgendaCalendarSelection {
  const AgendaCalendarSelection({
    required this.focusedMonth,
    required this.selectedDate,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;

  String get monthKey =>
      '${focusedMonth.year.toString().padLeft(4, '0')}-${focusedMonth.month.toString().padLeft(2, '0')}';

  String get selectedDateIso => DateWibFormatter.formatDateIso(selectedDate);
}

class AgendaCalendarNotifier extends Notifier<AgendaCalendarSelection> {
  @override
  AgendaCalendarSelection build() {
    final now = DateWibFormatter.nowWib();
    final today = DateTime(now.year, now.month, now.day);
    return AgendaCalendarSelection(
      focusedMonth: DateTime(today.year, today.month, 1),
      selectedDate: today,
    );
  }

  void selectDate(DateTime day) {
    final normalized = DateTime(day.year, day.month, day.day);
    state = AgendaCalendarSelection(
      focusedMonth: DateTime(normalized.year, normalized.month, 1),
      selectedDate: normalized,
    );
  }

  void previousMonth() {
    final cur = state.focusedMonth;
    final prev = cur.month == 1
        ? DateTime(cur.year - 1, 12, 1)
        : DateTime(cur.year, cur.month - 1, 1);
    state = AgendaCalendarSelection(focusedMonth: prev, selectedDate: prev);
  }

  void nextMonth() {
    final cur = state.focusedMonth;
    final next = cur.month == 12
        ? DateTime(cur.year + 1, 1, 1)
        : DateTime(cur.year, cur.month + 1, 1);
    state = AgendaCalendarSelection(focusedMonth: next, selectedDate: next);
  }

  void jumpToToday() {
    final now = DateWibFormatter.nowWib();
    final today = DateTime(now.year, now.month, now.day);
    state = AgendaCalendarSelection(
      focusedMonth: DateTime(today.year, today.month, 1),
      selectedDate: today,
    );
  }
}

final agendaCalendarProvider =
    NotifierProvider<AgendaCalendarNotifier, AgendaCalendarSelection>(
      AgendaCalendarNotifier.new,
    );

final agendaMonthSchedulesProvider = FutureProvider<AgendaSchedulesSnapshot>((
  ref,
) async {
  ref.watch(agendaRevisionProvider);
  final monthKey = ref.watch(agendaCalendarProvider.select((s) => s.monthKey));
  final repo = ref.watch(agendaRepositoryProvider);
  return repo.fetchSchedulesForMonth(monthKey);
});

final agendaTodosProvider = FutureProvider<AgendaTodosSnapshot>((ref) async {
  ref.watch(agendaRevisionProvider);
  final repo = ref.watch(agendaRepositoryProvider);
  return repo.fetchTodos();
});

final userSettingsProvider = FutureProvider<UserSettingsModel>((ref) async {
  ref.watch(agendaRevisionProvider);
  final repo = ref.watch(agendaRepositoryProvider);
  final settings = await repo.fetchSettings();
  await ref
      .read(sharedPreferencesProvider)
      ?.setBool(
        StorageKeys.agendaNotificationsEnabled,
        settings.agendaNotificationsEnabled,
      );
  if (!settings.agendaNotificationsEnabled) {
    final notifications = ref.read(localNotificationServiceProvider);
    if (notifications.loadScheduledReminderIds().isNotEmpty) {
      await notifications.cancelAllPendingNotifications();
    }
  }
  return settings;
});

final notificationDiagnosticsProvider =
    FutureProvider<
      ({bool notificationsEnabled, bool exactAlarmsEnabled, String? lastBgSync})
    >((ref) async {
      ref.watch(nativeSyncRevisionProvider);
      final service = ref.watch(localNotificationServiceProvider);
      return service.getPermissionDiagnostics();
    });

class AgendaActions {
  const AgendaActions(this._ref);

  final Ref _ref;

  AgendaRepository get _repo => _ref.read(agendaRepositoryProvider);
  LocalNotificationService get _notifications =>
      _ref.read(localNotificationServiceProvider);

  Future<bool> _isAgendaNotificationsEnabled() async {
    final loaded = _ref.read(userSettingsProvider).value;
    if (loaded != null) return loaded.agendaNotificationsEnabled;
    final cached = _ref
        .read(sharedPreferencesProvider)
        ?.getBool(StorageKeys.agendaNotificationsEnabled);
    if (cached != null) return cached;
    try {
      final fetched = await _repo.fetchSettings();
      await _ref
          .read(sharedPreferencesProvider)
          ?.setBool(
            StorageKeys.agendaNotificationsEnabled,
            fetched.agendaNotificationsEnabled,
          );
      return fetched.agendaNotificationsEnabled;
    } catch (_) {
      return false;
    }
  }

  Future<ScheduleModel> createSchedule({
    required String title,
    String? description,
    required String category,
    required String startAtIso,
    String? endAtIso,
    required bool isAllDay,
    required int remindMinutesBefore,
  }) async {
    final created = await _repo.createSchedule(
      title: title,
      description: description,
      category: category,
      startAtIso: startAtIso,
      endAtIso: endAtIso,
      isAllDay: isAllDay,
      remindMinutesBefore: remindMinutesBefore,
    );
    if (created.remindMinutesBefore > 0 && !created.isCompleted) {
      await _notifications.setReminderSuppressed(created.id, false);
      final enabled = await _isAgendaNotificationsEnabled();
      if (enabled && await _notifications.areNotificationsAllowedSilently()) {
        await _notifications.scheduleForSchedule(
          created,
          promptPermissions: false,
        );
        _ref.read(nativeSyncRevisionProvider.notifier).bump();
      }
    }
    _ref.read(agendaRevisionProvider.notifier).bump();
    return created;
  }

  Future<ScheduleModel> updateSchedule({
    required String id,
    String? title,
    String? description,
    bool clearDescription = false,
    String? category,
    String? startAtIso,
    String? endAtIso,
    bool clearEndAt = false,
    bool? isAllDay,
    int? remindMinutesBefore,
    bool? isCompleted,
  }) async {
    final updated = await _repo.updateSchedule(
      id: id,
      title: title,
      description: description,
      clearDescription: clearDescription,
      category: category,
      startAtIso: startAtIso,
      endAtIso: endAtIso,
      clearEndAt: clearEndAt,
      isAllDay: isAllDay,
      remindMinutesBefore: remindMinutesBefore,
      isCompleted: isCompleted,
    );

    if (updated.isCompleted) {
      await _notifications.cancelForSchedule(updated.id);
      _ref.read(nativeSyncRevisionProvider.notifier).bump();
    } else if (_notifications.hasScheduledReminder(updated.id)) {
      final enabled = await _isAgendaNotificationsEnabled();
      if (!enabled) {
        await _notifications.cancelAllPendingNotifications();
      } else {
        await _notifications.scheduleForSchedule(updated);
      }
      _ref.read(nativeSyncRevisionProvider.notifier).bump();
    }

    _ref.read(agendaRevisionProvider.notifier).bump();
    return updated;
  }

  Future<void> deleteSchedule(String id) async {
    await _repo.deleteSchedule(id);
    await _notifications.cancelForSchedule(id);
    _ref.read(nativeSyncRevisionProvider.notifier).bump();
    _ref.read(agendaRevisionProvider.notifier).bump();
  }

  Future<LocalNotificationResult> scheduleLocalReminder(
    ScheduleModel schedule,
  ) async {
    final enabled = await _isAgendaNotificationsEnabled();
    if (!enabled) {
      await _notifications.cancelAllPendingNotifications();
      _ref.read(nativeSyncRevisionProvider.notifier).bump();
      return const LocalNotificationResult(
        status: LocalNotificationSyncStatus.skippedDisabled,
      );
    }
    await _notifications.setReminderSuppressed(schedule.id, false);
    final result = await _notifications.scheduleForSchedule(schedule);
    if (result.isScheduled) {
      await _ref
          .read(backgroundWorkSchedulerProvider)
          .ensurePeriodicSyncRegistered();
    }
    _ref.read(nativeSyncRevisionProvider.notifier).bump();
    return result;
  }

  Future<LocalNotificationResult> sendTestLocalNotification({
    required String title,
    required String body,
  }) async {
    final result = await _notifications.sendTestNotification(
      title: title,
      body: body,
    );
    if (result.status == LocalNotificationSyncStatus.scheduled) {
      await _ref
          .read(backgroundWorkSchedulerProvider)
          .ensurePeriodicSyncRegistered();
    }
    _ref.read(nativeSyncRevisionProvider.notifier).bump();
    return result;
  }

  Future<bool> requestExactAlarmPermission() async {
    final granted = await _notifications.requestExactAlarmPermissionOnly();
    _ref.read(nativeSyncRevisionProvider.notifier).bump();
    return granted;
  }

  Future<void> cancelLocalReminder(String scheduleId) async {
    await _notifications.setReminderSuppressed(scheduleId, true);
    await _notifications.cancelForSchedule(scheduleId);
    _ref.read(nativeSyncRevisionProvider.notifier).bump();
  }

  Future<TodoModel> createTodo({
    required String taskTitle,
    required String targetDate,
    required TodoPriority priority,
    required bool autoRollover,
  }) async {
    final created = await _repo.createTodo(
      taskTitle: taskTitle,
      targetDate: targetDate,
      priority: priority,
      autoRollover: autoRollover,
    );
    _ref.read(agendaRevisionProvider.notifier).bump();
    return created;
  }

  Future<TodoModel> updateTodo({
    required String id,
    String? taskTitle,
    String? targetDate,
    TodoPriority? priority,
    bool? isDone,
    bool? autoRollover,
  }) async {
    final updated = await _repo.updateTodo(
      id: id,
      taskTitle: taskTitle,
      targetDate: targetDate,
      priority: priority,
      isDone: isDone,
      autoRollover: autoRollover,
    );
    _ref.read(agendaRevisionProvider.notifier).bump();
    return updated;
  }

  Future<void> deleteTodo(String id) async {
    await _repo.deleteTodo(id);
    _ref.read(agendaRevisionProvider.notifier).bump();
  }

  Future<UserSettingsModel> updateSettings({
    bool? autoRolloverTodos,
    int? defaultBillRemindDays,
    bool? agendaNotificationsEnabled,
  }) async {
    final updated = await _repo.updateSettings(
      autoRolloverTodos: autoRolloverTodos,
      defaultBillRemindDays: defaultBillRemindDays,
      agendaNotificationsEnabled: agendaNotificationsEnabled,
    );
    await _ref
        .read(sharedPreferencesProvider)
        ?.setBool(
          StorageKeys.agendaNotificationsEnabled,
          updated.agendaNotificationsEnabled,
        );

    if (!updated.agendaNotificationsEnabled) {
      await _notifications.cancelAllPendingNotifications();
      _ref.read(nativeSyncRevisionProvider.notifier).bump();
    } else if (agendaNotificationsEnabled == true) {
      await _notifications.requestNotificationsPermissionOnDemand();
      if (await _notifications.areNotificationsAllowedSilently()) {
        await _ref
            .read(backgroundWorkSchedulerProvider)
            .ensurePeriodicSyncRegistered();
        final overview =
            _ref.read(dashboardOverviewProvider).value ??
            await _ref.read(dashboardRepositoryProvider).fetchDashboardOverview();
        await _ref
            .read(notificationSyncCoordinatorProvider)
            .syncHeldNotificationsFromOverview(overview);
      }
      _ref.read(nativeSyncRevisionProvider.notifier).bump();
    }

    _ref.read(agendaRevisionProvider.notifier).bump();
    return updated;
  }
}

final agendaActionsProvider = Provider<AgendaActions>(AgendaActions.new);
