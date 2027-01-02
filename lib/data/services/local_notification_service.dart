import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_wib_formatter.dart';
import '../models/schedule_model.dart';

enum LocalNotificationSyncStatus {
  scheduled,
  cancelled,
  permissionDenied,
  skippedPast,
  skippedDisabled,
  skippedCompleted,
  unsupportedPlatform,
  failed,
}

class LocalNotificationResult {
  const LocalNotificationResult({
    required this.status,
    this.errorMessage,
    this.usedInexactFallback = false,
  });

  final LocalNotificationSyncStatus status;
  final String? errorMessage;
  final bool usedInexactFallback;

  bool get isScheduled => status == LocalNotificationSyncStatus.scheduled;
}

/// Deterministic 31-bit non-negative notification ID from a UUID/string key.
int stableScheduleNotificationId(String scheduleId) {
  var hash = 0x811c9dc5;
  for (var i = 0; i < scheduleId.length; i++) {
    hash ^= scheduleId.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}

/// Abstracts `flutter_local_notifications` with explicit on-demand initialization
/// and permission requests strictly in `Asia/Jakarta` (WIB).
abstract class LocalNotificationService {
  Set<String> loadScheduledReminderIds();

  bool hasScheduledReminder(String scheduleId);

  bool isReminderSuppressed(String scheduleId);

  Future<void> setReminderSuppressed(String scheduleId, bool suppressed);

  Future<LocalNotificationResult> scheduleForSchedule(
    ScheduleModel schedule, {
    bool promptPermissions = true,
  });

  Future<LocalNotificationResult> sendTestNotification({
    required String title,
    required String body,
  });

  /// Returns `true` only if notifications are already enabled without triggering
  /// any OS permission prompt.
  Future<bool> areNotificationsAllowedSilently();

  /// Reloads persisted notification state from disk so updates made by a
  /// background WorkManager isolate are visible to the foreground UI isolate.
  Future<void> reloadPreferencesCache();

  /// Returns the persisted WIB timestamp when this app install first initialized
  /// notification tracking, preventing pre-install past alerts from firing.
  Future<DateTime> getOrInitInstallBaselineWib();

  /// Returns silent diagnostic status: whether OS notifications and exact alarms
  /// are enabled, plus the last background sync info string if any.
  Future<
    ({bool notificationsEnabled, bool exactAlarmsEnabled, String? lastBgSync})
  >
  getPermissionDiagnostics();

  /// Requests OS notification permission interactively on demand.
  Future<bool> requestNotificationsPermissionOnDemand();

  /// Requests exact alarm permission ("Alarms & reminders") interactively on demand.
  Future<bool> requestExactAlarmPermissionOnly();

  /// Cancels all pending scheduled local notifications and clears local reminder tracking.
  Future<void> cancelAllPendingNotifications();

  /// Delivers an immediate catch-up notification at most once per WIB date for
  /// [dedupKey] (used when network connectivity returns with held alerts/reminders).
  Future<bool> deliverCatchUpNotification({
    required String dedupKey,
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  });

  Future<void> cancelForSchedule(String scheduleId);
}

class PluginLocalNotificationService implements LocalNotificationService {
  PluginLocalNotificationService({
    this.prefs,
    FlutterLocalNotificationsPlugin? plugin,
    DateTime Function()? nowWibProvider,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _nowWibProvider = nowWibProvider ?? DateWibFormatter.nowWib;

  final SharedPreferences? prefs;
  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _nowWibProvider;
  bool _initialized = false;

  bool get _isSupportedMobilePlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  Set<String> loadScheduledReminderIds() {
    final stored = prefs?.getStringList(StorageKeys.localReminderIds);
    return stored == null ? <String>{} : stored.toSet();
  }

  Future<void> _saveIds(Set<String> ids) async {
    await prefs?.setStringList(
      StorageKeys.localReminderIds,
      ids.toList(growable: false),
    );
  }

  @override
  bool hasScheduledReminder(String scheduleId) =>
      loadScheduledReminderIds().contains(scheduleId);

  Set<String> _loadSuppressedIds() {
    final stored = prefs?.getStringList(StorageKeys.suppressedReminderIds);
    return stored == null ? <String>{} : stored.toSet();
  }

  @override
  bool isReminderSuppressed(String scheduleId) =>
      _loadSuppressedIds().contains(scheduleId);

  @override
  Future<void> setReminderSuppressed(String scheduleId, bool suppressed) async {
    final set = _loadSuppressedIds();
    if (suppressed) {
      set.add(scheduleId);
    } else {
      set.remove(scheduleId);
    }
    await prefs?.setStringList(
      StorageKeys.suppressedReminderIds,
      set.toList(growable: false),
    );
  }

  static const String _channelId = 'asisten_hub_reminders_v2';
  static const String _channelName = 'Pengingat Jadwal Agenda';
  static const String _channelDescription =
      'Notifikasi pengingat jadwal Asisten Hub dalam zona waktu WIB.';

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );
    await _plugin.initialize(initSettings);

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );
    }

    _initialized = true;
  }

  Future<bool> _requestPermissionOnDemand() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidImpl == null) return true;
      final requested = await androidImpl.requestNotificationsPermission();
      if (requested == false) return false;
      final enabled = await androidImpl.areNotificationsEnabled();
      return enabled ?? (requested ?? true);
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosImpl = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (iosImpl == null) return true;
      final granted = await iosImpl.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return false;
  }

  Future<bool> _ensureExactAlarmPermissionOnDemand() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidImpl == null) return true;
    final alreadyAllowed = await androidImpl.canScheduleExactNotifications();
    if (alreadyAllowed == true) return true;
    await androidImpl.requestExactAlarmsPermission();
    final rechecked = await androidImpl.canScheduleExactNotifications();
    return rechecked ?? false;
  }

  static const NotificationDetails _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.reminder,
      playSound: true,
      enableVibration: true,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  @override
  Future<bool> areNotificationsAllowedSilently() async {
    if (!_isSupportedMobilePlatform) return false;
    try {
      await _ensureInitialized();
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final enabled = await androidImpl?.areNotificationsEnabled();
        return enabled == true;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosImpl = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final perms = await iosImpl?.checkPermissions();
        return perms?.isEnabled == true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> reloadPreferencesCache() async {
    try {
      await prefs?.reload();
    } catch (_) {
      // Ignore in test environments where SharedPreferences mock has no disk store.
    }
  }

  @override
  Future<DateTime> getOrInitInstallBaselineWib() async {
    final stored = prefs?.getString(StorageKeys.notifInstallBaselineWib);
    final parsed = DateWibFormatter.parseTimestampToWib(stored);
    if (parsed != null) return parsed;
    final now = _nowWibProvider();
    await prefs?.setString(
      StorageKeys.notifInstallBaselineWib,
      DateWibFormatter.formatWibWallClockAsIso(now),
    );
    return now;
  }

  @override
  Future<
    ({bool notificationsEnabled, bool exactAlarmsEnabled, String? lastBgSync})
  >
  getPermissionDiagnostics() async {
    await reloadPreferencesCache();
    final lastBg = prefs?.getString(StorageKeys.lastBgSyncInfo);
    if (!_isSupportedMobilePlatform) {
      return (
        notificationsEnabled: false,
        exactAlarmsEnabled: false,
        lastBgSync: lastBg,
      );
    }
    final notifEnabled = await areNotificationsAllowedSilently();
    var exactEnabled = defaultTargetPlatform != TargetPlatform.android;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _ensureInitialized();
        final androidImpl = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        exactEnabled =
            (await androidImpl?.canScheduleExactNotifications()) ?? false;
      } catch (_) {
        exactEnabled = false;
      }
    }
    return (
      notificationsEnabled: notifEnabled,
      exactAlarmsEnabled: exactEnabled,
      lastBgSync: lastBg,
    );
  }

  @override
  Future<bool> requestNotificationsPermissionOnDemand() async {
    if (!_isSupportedMobilePlatform) return false;
    try {
      await _ensureInitialized();
      return await _requestPermissionOnDemand();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestExactAlarmPermissionOnly() async {
    if (!_isSupportedMobilePlatform) return false;
    try {
      await _ensureInitialized();
      return await _ensureExactAlarmPermissionOnDemand();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> deliverCatchUpNotification({
    required String dedupKey,
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_isSupportedMobilePlatform) return false;
    await reloadPreferencesCache();
    final todayPrefix = DateWibFormatter.formatDateIso(_nowWibProvider());
    final fullKey = '$todayPrefix:$dedupKey';
    final stored =
        prefs?.getStringList(StorageKeys.deliveredCatchUpNotifKeys) ??
        const <String>[];
    final todayKeys = stored
        .where((entry) => entry.startsWith('$todayPrefix:'))
        .toSet();
    if (todayKeys.contains(fullKey)) {
      return false;
    }

    final allowed = await areNotificationsAllowedSilently();
    if (!allowed) return false;

    try {
      await _ensureInitialized();
      await _plugin.show(
        notificationId,
        title,
        body,
        _reminderDetails,
        payload: payload,
      );
      todayKeys.add(fullKey);
      await prefs?.setStringList(
        StorageKeys.deliveredCatchUpNotifKeys,
        todayKeys.toList(growable: false),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<LocalNotificationResult> sendTestNotification({
    required String title,
    required String body,
  }) async {
    if (!_isSupportedMobilePlatform) {
      return const LocalNotificationResult(
        status: LocalNotificationSyncStatus.unsupportedPlatform,
      );
    }
    try {
      await _ensureInitialized();
      final granted = await _requestPermissionOnDemand();
      if (!granted) {
        return const LocalNotificationResult(
          status: LocalNotificationSyncStatus.permissionDenied,
        );
      }
      final canExact = await _ensureExactAlarmPermissionOnDemand();
      await _plugin.show(999901, title, body, _reminderDetails);
      return LocalNotificationResult(
        status: LocalNotificationSyncStatus.scheduled,
        usedInexactFallback: !canExact,
      );
    } catch (err) {
      return LocalNotificationResult(
        status: LocalNotificationSyncStatus.failed,
        errorMessage: err.toString(),
      );
    }
  }

  @override
  Future<LocalNotificationResult> scheduleForSchedule(
    ScheduleModel schedule, {
    bool promptPermissions = true,
  }) async {
    final nowWib = _nowWibProvider();
    final availability = schedule.evaluateReminderAvailability(nowWib: nowWib);
    switch (availability) {
      case ScheduleReminderAvailability.completed:
        await cancelForSchedule(schedule.id);
        return const LocalNotificationResult(
          status: LocalNotificationSyncStatus.skippedCompleted,
        );
      case ScheduleReminderAvailability.disabled:
        await cancelForSchedule(schedule.id);
        return const LocalNotificationResult(
          status: LocalNotificationSyncStatus.skippedDisabled,
        );
      case ScheduleReminderAvailability.expired:
        await cancelForSchedule(schedule.id);
        return const LocalNotificationResult(
          status: LocalNotificationSyncStatus.skippedPast,
        );
      case ScheduleReminderAvailability.available:
        break;
    }

    final startTz = DateWibFormatter.toJakartaTzDateTime(schedule.startAtWib);
    final triggerTz = startTz.subtract(
      Duration(minutes: schedule.remindMinutesBefore),
    );
    final nowJakarta = DateWibFormatter.toJakartaTzDateTime(nowWib);

    if (!triggerTz.isAfter(nowJakarta)) {
      await cancelForSchedule(schedule.id);
      return const LocalNotificationResult(
        status: LocalNotificationSyncStatus.skippedPast,
      );
    }

    if (!_isSupportedMobilePlatform) {
      return const LocalNotificationResult(
        status: LocalNotificationSyncStatus.unsupportedPlatform,
      );
    }

    try {
      await _ensureInitialized();
      final granted = promptPermissions
          ? await _requestPermissionOnDemand()
          : await areNotificationsAllowedSilently();
      if (!granted) {
        return const LocalNotificationResult(
          status: LocalNotificationSyncStatus.permissionDenied,
        );
      }

      bool canExact;
      if (promptPermissions) {
        canExact = await _ensureExactAlarmPermissionOnDemand();
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        canExact =
            (await androidImpl?.canScheduleExactNotifications()) ?? false;
      } else {
        canExact = true;
      }
      final scheduleMode = canExact
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.inexactAllowWhileIdle;

      final notificationId = stableScheduleNotificationId(schedule.id);
      final timeLabel = DateWibFormatter.formatTime24(schedule.startAtWib);
      final bodyText = schedule.isAllDay
          ? '${schedule.category} • Seharian (WIB)'
          : '${schedule.category} • $timeLabel WIB';

      await _plugin.zonedSchedule(
        notificationId,
        schedule.title,
        bodyText,
        triggerTz,
        _reminderDetails,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: scheduleMode,
        payload: 'schedule:${schedule.id}',
      );

      final ids = loadScheduledReminderIds()..add(schedule.id);
      await _saveIds(ids);

      return LocalNotificationResult(
        status: LocalNotificationSyncStatus.scheduled,
        usedInexactFallback: !canExact,
      );
    } catch (err) {
      return LocalNotificationResult(
        status: LocalNotificationSyncStatus.failed,
        errorMessage: err.toString(),
      );
    }
  }

  @override
  Future<void> cancelForSchedule(String scheduleId) async {
    final ids = loadScheduledReminderIds();
    ids.remove(scheduleId);
    await _saveIds(ids);

    if (!_isSupportedMobilePlatform) return;
    try {
      await _ensureInitialized();
      await _plugin.cancel(stableScheduleNotificationId(scheduleId));
    } catch (_) {
      // Best-effort cancellation on platform channel.
    }
  }

  @override
  Future<void> cancelAllPendingNotifications() async {
    await _saveIds(<String>{});

    if (!_isSupportedMobilePlatform) return;
    try {
      await _ensureInitialized();
      await _plugin.cancelAll();
    } catch (_) {
      // Best-effort cancellation on platform channel.
    }
  }
}
