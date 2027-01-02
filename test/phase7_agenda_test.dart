import 'dart:async';

import 'package:asisten_pribadi/core/config/app_providers.dart';
import 'package:asisten_pribadi/core/config/env_config.dart';
import 'package:asisten_pribadi/core/config/supabase_config.dart';
import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/l10n/app_locale.dart';
import 'package:asisten_pribadi/core/l10n/app_strings.dart';
import 'package:asisten_pribadi/core/utils/date_wib_formatter.dart';
import 'package:asisten_pribadi/data/models/account_balance_model.dart';
import 'package:asisten_pribadi/data/models/accounts_snapshot.dart';
import 'package:asisten_pribadi/data/models/agenda_models.dart';
import 'package:asisten_pribadi/data/models/dashboard_overview_model.dart';
import 'package:asisten_pribadi/data/models/ledger_page_model.dart';
import 'package:asisten_pribadi/data/models/monthly_audit_model.dart';
import 'package:asisten_pribadi/data/models/schedule_model.dart';
import 'package:asisten_pribadi/data/models/todo_model.dart';
import 'package:asisten_pribadi/data/models/transaction_model.dart';
import 'package:asisten_pribadi/data/repositories/agenda_repository.dart';
import 'package:asisten_pribadi/data/repositories/dashboard_repository.dart';
import 'package:asisten_pribadi/data/repositories/finance_repository.dart';
import 'package:asisten_pribadi/data/services/auth_service.dart';
import 'package:asisten_pribadi/data/services/background_sync_service.dart';
import 'package:asisten_pribadi/data/services/connectivity_service.dart';
import 'package:asisten_pribadi/data/services/local_notification_service.dart';
import 'package:asisten_pribadi/features/agenda/providers/agenda_providers.dart';
import 'package:asisten_pribadi/features/agenda/providers/notification_sync_coordinator.dart';
import 'package:asisten_pribadi/features/auth/providers/auth_provider.dart';
import 'package:asisten_pribadi/features/dashboard/providers/dashboard_provider.dart';
import 'package:asisten_pribadi/features/finance/providers/finance_providers.dart';
import 'package:asisten_pribadi/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tz;

class _FakeAuthService implements AuthService {
  @override
  bool get isConfigured => true;

  @override
  AuthUserSnapshot? get currentUser =>
      const AuthUserSnapshot(id: 'u-1', email: 'owner@example.com');

  @override
  Stream<AuthUserSnapshot?> get authStateChanges =>
      const Stream<AuthUserSnapshot?>.empty();

  @override
  Future<AuthUserSnapshot> signInWithPassword({
    required String email,
    required String password,
  }) async => currentUser!;

  @override
  Future<void> signOut() async {}
}

class _StubDashboardRepo implements DashboardRepository {
  List<Map<String, dynamic>> todaySchedulesPayload =
      const <Map<String, dynamic>>[];
  List<Map<String, dynamic>> alertBillsPayload = const <Map<String, dynamic>>[];
  bool failNextFetch = false;
  int fetchCalls = 0;

  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    fetchCalls += 1;
    if (failNextFetch) {
      failNextFetch = false;
      throw Exception('Offline');
    }
    return DashboardOverviewModel.fromJson(<String, dynamic>{
      'today': DateWibFormatter.todayDateString(),
      'period_month': DateWibFormatter.currentPeriodMonth(),
      'finance': <String, dynamic>{
        'real_balance': 500000,
        'total_transactions': 0,
        'month_income': 0,
        'month_expense': 0,
        'audit_status': 'completed',
        'needs_audit': false,
      },
      'today_schedules': todaySchedulesPayload,
      'today_todos': const <Map<String, dynamic>>[],
      'tomorrow_todos': const <Map<String, dynamic>>[],
      'upcoming_bills': const <Map<String, dynamic>>[],
      'alert_bills': alertBillsPayload,
    });
  }

  @override
  Future<void> dismissMonthlyAudit({required String periodMonth}) async {}

  @override
  Future<void> completeMonthlyAudit({
    required String periodMonth,
    required String accountId,
    required int actualBalance,
    required bool recordToLastMonth,
    String? note,
  }) async {}

  @override
  Future<void> paySubscription({
    required String subscriptionId,
    required String accountId,
    int? paidAmount,
  }) async {}

  @override
  Future<void> toggleTodoDone({
    required String todoId,
    required bool isDone,
  }) async {}
}

class _StubFinanceRepo implements FinanceRepository {
  @override
  Future<AccountsSnapshot> fetchAccounts() async => const AccountsSnapshot(
    accounts: <AccountBalanceModel>[],
    totalBalance: 0,
  );

  @override
  Future<LedgerPage> fetchLedger({
    required String startIso,
    required String endIso,
    TransactionType? type,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async => const LedgerPage(
    items: <TransactionModel>[],
    totalCount: 0,
    limit: 50,
    offset: 0,
    hasMore: false,
    summary: PeriodSummary(income: 0, expense: 0, adjustment: 0),
    realBalance: 0,
    totalTransactions: 0,
  );

  @override
  Future<void> createAccount({
    required AccountKind kind,
    required String name,
    required int openingBalance,
  }) async {}

  @override
  Future<void> renameAccount({
    required String id,
    required String name,
  }) async {}

  @override
  Future<void> deleteAccount(String id) async {}

  @override
  Future<void> createTransaction({
    required TransactionType type,
    required String title,
    required String category,
    required int amount,
    required String accountId,
    String? toAccountId,
    required String transactionDateIso,
    int? realBalanceSnapshot,
    List<TransactionItemModel>? items,
    int? extraFee,
    int? discountAmount,
    String sourceMethod = 'manual',
    String? note,
  }) async {}

  @override
  Future<void> updateTransaction({
    required String id,
    required String title,
    required String category,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    List<TransactionItemModel>? items,
    int? extraFee,
    int? discountAmount,
    String? note,
  }) async {}

  @override
  Future<void> deleteTransaction(String id) async {}

  @override
  Future<MonthlyAuditModel> fetchMonthlyAudit({String? periodMonth}) async {
    return MonthlyAuditModel(
      periodMonth: periodMonth ?? DateWibFormatter.currentPeriodMonth(),
      status: MonthlyAuditStatus.completed,
      schemaReady: true,
    );
  }
}

class _FakeAgendaRepository implements AgendaRepository {
  _FakeAgendaRepository() {
    final nowWib = DateWibFormatter.nowWib();
    final todayStr = DateWibFormatter.formatDateIso(nowWib);
    final tomorrow = DateTime(nowWib.year, nowWib.month, nowWib.day + 1);
    final tomorrowStr = DateWibFormatter.formatDateIso(tomorrow);

    schedules = <ScheduleModel>[
      ScheduleModel(
        id: 'sch-1',
        title: 'Sprint Review',
        category: 'Sekolah / Kerja',
        startAtWib: DateTime(nowWib.year, nowWib.month, nowWib.day, 14, 0),
        endAtWib: DateTime(nowWib.year, nowWib.month, nowWib.day, 15, 0),
        isAllDay: false,
        remindMinutesBefore: 30,
        isCompleted: false,
      ),
    ];
    todos = <TodoModel>[
      TodoModel(
        id: 'td-today-1',
        taskTitle: 'Bayar Listrik',
        targetDate: todayStr,
        priority: TodoPriority.high,
        isDone: false,
        autoRollover: true,
        rolledOverFrom: '2026-12-23',
      ),
      TodoModel(
        id: 'td-tom-1',
        taskTitle: 'Siapkan Presentasi',
        targetDate: tomorrowStr,
        priority: TodoPriority.low,
        isDone: false,
        autoRollover: true,
      ),
    ];
  }

  late List<ScheduleModel> schedules;
  late List<TodoModel> todos;
  bool autoRolloverEnabled = true;
  int defaultBillRemindDays = 3;
  bool agendaNotificationsEnabled = true;
  int rolledCount = 1;
  Map<String, dynamic>? lastSettingsPatch;

  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForMonth(
    String monthYYYYMM,
  ) async {
    return AgendaSchedulesSnapshot(
      items: List<ScheduleModel>.unmodifiable(schedules),
      rangeStart: '$monthYYYYMM-01',
      rangeEnd: '$monthYYYYMM-31',
      totalCount: schedules.length,
    );
  }

  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForRange({
    required String startDate,
    required String endDate,
  }) async {
    return AgendaSchedulesSnapshot(
      items: List<ScheduleModel>.unmodifiable(schedules),
      rangeStart: startDate,
      rangeEnd: endDate,
      totalCount: schedules.length,
    );
  }

  @override
  Future<ScheduleModel> createSchedule({
    required String title,
    String? description,
    required String category,
    required String startAtIso,
    String? endAtIso,
    required bool isAllDay,
    required int remindMinutesBefore,
  }) async {
    final created = ScheduleModel(
      id: 'sch-${schedules.length + 1}',
      title: title.trim(),
      description: description,
      category: category,
      startAtWib:
          DateWibFormatter.parseTimestampToWib(startAtIso) ??
          DateWibFormatter.nowWib(),
      endAtWib: endAtIso != null
          ? DateWibFormatter.parseTimestampToWib(endAtIso)
          : null,
      isAllDay: isAllDay,
      remindMinutesBefore: remindMinutesBefore,
      isCompleted: false,
    );
    schedules.add(created);
    return created;
  }

  @override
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
    final idx = schedules.indexWhere((s) => s.id == id);
    final old = schedules[idx];
    final updated = ScheduleModel(
      id: old.id,
      title: title ?? old.title,
      description: clearDescription ? null : (description ?? old.description),
      category: category ?? old.category,
      startAtWib: startAtIso != null
          ? (DateWibFormatter.parseTimestampToWib(startAtIso) ?? old.startAtWib)
          : old.startAtWib,
      endAtWib: clearEndAt
          ? null
          : (endAtIso != null
                ? DateWibFormatter.parseTimestampToWib(endAtIso)
                : old.endAtWib),
      isAllDay: isAllDay ?? old.isAllDay,
      remindMinutesBefore: remindMinutesBefore ?? old.remindMinutesBefore,
      isCompleted: isCompleted ?? old.isCompleted,
    );
    schedules[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteSchedule(String id) async {
    schedules.removeWhere((s) => s.id == id);
  }

  @override
  Future<AgendaTodosSnapshot> fetchTodos({String? todayWib}) async {
    final nowWib = DateWibFormatter.nowWib();
    final todayStr = todayWib ?? DateWibFormatter.formatDateIso(nowWib);
    final tomorrow = DateTime(nowWib.year, nowWib.month, nowWib.day + 1);
    final tomorrowStr = DateWibFormatter.formatDateIso(tomorrow);

    return AgendaTodosSnapshot(
      today: todayStr,
      tomorrow: tomorrowStr,
      items: List<TodoModel>.unmodifiable(todos),
      todayTodos: todos
          .where((t) => t.targetDate == todayStr)
          .toList(growable: false),
      tomorrowTodos: todos
          .where((t) => t.targetDate == tomorrowStr)
          .toList(growable: false),
      autoRolloverEnabled: autoRolloverEnabled,
      rolledCount: rolledCount,
    );
  }

  @override
  Future<TodoModel> createTodo({
    required String taskTitle,
    required String targetDate,
    required TodoPriority priority,
    required bool autoRollover,
  }) async {
    final created = TodoModel(
      id: 'td-${todos.length + 1}',
      taskTitle: taskTitle.trim(),
      targetDate: targetDate,
      priority: priority,
      isDone: false,
      autoRollover: autoRollover,
    );
    todos.add(created);
    return created;
  }

  @override
  Future<TodoModel> updateTodo({
    required String id,
    String? taskTitle,
    String? targetDate,
    TodoPriority? priority,
    bool? isDone,
    bool? autoRollover,
  }) async {
    final idx = todos.indexWhere((t) => t.id == id);
    final old = todos[idx];
    final updated = TodoModel(
      id: old.id,
      taskTitle: taskTitle ?? old.taskTitle,
      targetDate: targetDate ?? old.targetDate,
      priority: priority ?? old.priority,
      isDone: isDone ?? old.isDone,
      autoRollover: autoRollover ?? old.autoRollover,
      rolledOverFrom: old.rolledOverFrom,
    );
    todos[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteTodo(String id) async {
    todos.removeWhere((t) => t.id == id);
  }

  @override
  Future<UserSettingsModel> fetchSettings() async {
    return UserSettingsModel(
      autoRolloverTodos: autoRolloverEnabled,
      defaultBillRemindDays: defaultBillRemindDays,
      agendaNotificationsEnabled: agendaNotificationsEnabled,
    );
  }

  @override
  Future<UserSettingsModel> updateSettings({
    bool? autoRolloverTodos,
    int? defaultBillRemindDays,
    bool? agendaNotificationsEnabled,
  }) async {
    lastSettingsPatch = <String, dynamic>{
      'auto_rollover_todos': ?autoRolloverTodos,
      'default_bill_remind_days': ?defaultBillRemindDays,
      'agenda_notifications_enabled': ?agendaNotificationsEnabled,
    };
    if (autoRolloverTodos != null) {
      autoRolloverEnabled = autoRolloverTodos;
    }
    if (defaultBillRemindDays != null) {
      this.defaultBillRemindDays = defaultBillRemindDays;
    }
    if (agendaNotificationsEnabled != null) {
      this.agendaNotificationsEnabled = agendaNotificationsEnabled;
    }
    return fetchSettings();
  }
}

class _FakeConnectivityService implements ConnectivityService {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool currentOnline = true;

  @override
  Future<bool> isOnline() async => currentOnline;

  @override
  Stream<bool> get onlineStatusStream => _controller.stream;

  void emitStatus(bool online) {
    currentOnline = online;
    _controller.add(online);
  }

  Future<void> dispose() => _controller.close();
}

class _FakeBackgroundWorkScheduler implements BackgroundWorkScheduler {
  int initCalls = 0;
  int periodicCalls = 0;
  int reconnectEnqueueCalls = 0;

  @override
  Future<void> initialize() async => initCalls += 1;

  @override
  Future<void> ensurePeriodicSyncRegistered() async => periodicCalls += 1;

  @override
  Future<void> enqueueReconnectCatchUpSync() async =>
      reconnectEnqueueCalls += 1;
}

class _FakeLocalNotificationService implements LocalNotificationService {
  final Set<String> activeIds = <String>{};
  final Set<String> suppressedIds = <String>{};
  final Set<String> deliveredCatchUpKeys = <String>{};
  final List<String> deliveredCatchUpTitles = <String>[];
  bool denyPermission = false;
  bool silentPermissionAllowed = true;
  bool failNext = false;
  bool inexactNext = false;
  int cancelCalls = 0;
  int cancelAllCalls = 0;
  int permissionRequestCalls = 0;
  int testNotificationCalls = 0;

  @override
  Set<String> loadScheduledReminderIds() => activeIds;

  @override
  bool hasScheduledReminder(String scheduleId) =>
      activeIds.contains(scheduleId);

  @override
  bool isReminderSuppressed(String scheduleId) =>
      suppressedIds.contains(scheduleId);

  @override
  Future<void> setReminderSuppressed(String scheduleId, bool suppressed) async {
    if (suppressed) {
      suppressedIds.add(scheduleId);
    } else {
      suppressedIds.remove(scheduleId);
    }
  }

  DateTime? installBaselineOverride;

  @override
  Future<void> reloadPreferencesCache() async {}

  @override
  Future<DateTime> getOrInitInstallBaselineWib() async =>
      installBaselineOverride ?? DateWibFormatter.nowWib();

  @override
  Future<bool> areNotificationsAllowedSilently() async =>
      silentPermissionAllowed;

  @override
  Future<
    ({bool notificationsEnabled, bool exactAlarmsEnabled, String? lastBgSync})
  >
  getPermissionDiagnostics() async => (
    notificationsEnabled: silentPermissionAllowed,
    exactAlarmsEnabled: !inexactNext,
    lastBgSync: null,
  );

  @override
  Future<bool> requestNotificationsPermissionOnDemand() async {
    permissionRequestCalls += 1;
    return !denyPermission;
  }

  @override
  Future<bool> requestExactAlarmPermissionOnly() async => true;

  @override
  Future<void> cancelAllPendingNotifications() async {
    cancelAllCalls += 1;
    activeIds.clear();
  }

  @override
  Future<bool> deliverCatchUpNotification({
    required String dedupKey,
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!silentPermissionAllowed || deliveredCatchUpKeys.contains(dedupKey)) {
      return false;
    }
    deliveredCatchUpKeys.add(dedupKey);
    deliveredCatchUpTitles.add(title);
    return true;
  }

  @override
  Future<LocalNotificationResult> scheduleForSchedule(
    ScheduleModel schedule, {
    bool promptPermissions = true,
  }) async {
    if (denyPermission) {
      return const LocalNotificationResult(
        status: LocalNotificationSyncStatus.permissionDenied,
      );
    }
    if (failNext) {
      failNext = false;
      return const LocalNotificationResult(
        status: LocalNotificationSyncStatus.failed,
        errorMessage: 'Channel init failed',
      );
    }
    activeIds.add(schedule.id);
    final usedInexact = inexactNext;
    inexactNext = false;
    return LocalNotificationResult(
      status: LocalNotificationSyncStatus.scheduled,
      usedInexactFallback: usedInexact,
    );
  }

  @override
  Future<LocalNotificationResult> sendTestNotification({
    required String title,
    required String body,
  }) async {
    testNotificationCalls += 1;
    if (denyPermission) {
      return const LocalNotificationResult(
        status: LocalNotificationSyncStatus.permissionDenied,
      );
    }
    return const LocalNotificationResult(
      status: LocalNotificationSyncStatus.scheduled,
    );
  }

  @override
  Future<void> cancelForSchedule(String scheduleId) async {
    cancelCalls += 1;
    activeIds.remove(scheduleId);
  }
}

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  group('Phase 7 Agenda utilities & WIB overlap', () {
    test(
      'ScheduleModel.occursOnWibDate handles all-day and multi-day spans',
      () {
        final multiDay = ScheduleModel(
          id: 's1',
          title: 'Workshop',
          category: 'Acara / Event',
          startAtWib: DateTime(2026, 12, 24, 20, 0),
          endAtWib: DateTime(2026, 12, 26, 12, 0),
          isAllDay: false,
          remindMinutesBefore: 30,
          isCompleted: false,
        );
        expect(multiDay.occursOnWibDate(DateTime(2026, 12, 23)), isFalse);
        expect(multiDay.occursOnWibDate(DateTime(2026, 12, 24)), isTrue);
        expect(multiDay.occursOnWibDate(DateTime(2026, 12, 25)), isTrue);
        expect(multiDay.occursOnWibDate(DateTime(2026, 12, 26)), isTrue);
        expect(multiDay.occursOnWibDate(DateTime(2026, 12, 27)), isFalse);

        final tzWib = DateWibFormatter.toJakartaTzDateTime(
          DateTime(2026, 12, 25, 10, 0),
        );
        expect(tzWib.location.name, 'Asia/Jakarta');
        expect(tzWib.hour, 10);
        expect(stableScheduleNotificationId('sch-1'), greaterThan(0));
      },
    );

    test('ScheduleModel.evaluateReminderAvailability separates available, disabled, completed, and expired states', () {
      final fixedNow = DateTime(2026, 12, 25, 11, 0);
      final upcoming = ScheduleModel(
        id: 's-up',
        title: 'Rapat Sore',
        category: 'Sekolah / Kerja',
        startAtWib: DateTime(2026, 12, 25, 14, 0),
        isAllDay: false,
        remindMinutesBefore: 30,
        isCompleted: false,
      );
      expect(
        upcoming.evaluateReminderAvailability(nowWib: fixedNow),
        ScheduleReminderAvailability.available,
      );

      final pastAllDay = ScheduleModel(
        id: 's-allday-past',
        title: 'Hari Libur',
        category: 'Pribadi',
        startAtWib: DateTime(2026, 12, 25, 0, 0),
        isAllDay: true,
        remindMinutesBefore: 30,
        isCompleted: false,
      );
      expect(
        pastAllDay.evaluateReminderAvailability(nowWib: fixedNow),
        ScheduleReminderAvailability.expired,
      );

      final disabled = ScheduleModel(
        id: 's-off',
        title: 'Tanpa Pengingat',
        category: 'Pribadi',
        startAtWib: DateTime(2026, 12, 25, 16, 0),
        isAllDay: false,
        remindMinutesBefore: 0,
        isCompleted: false,
      );
      expect(
        disabled.evaluateReminderAvailability(nowWib: fixedNow),
        ScheduleReminderAvailability.disabled,
      );

      final done = ScheduleModel(
        id: 's-done',
        title: 'Selesai',
        category: 'Pribadi',
        startAtWib: DateTime(2026, 12, 25, 16, 0),
        isAllDay: false,
        remindMinutesBefore: 30,
        isCompleted: true,
      );
      expect(
        done.evaluateReminderAvailability(nowWib: fixedNow),
        ScheduleReminderAvailability.completed,
      );
    });
  });

  group('Phase 7 Agenda & Local Reminder UI', () {
    testWidgets(
      'renders calendar & schedules, handles denied/granted notification permissions cleanly, manages To-Dos & Settings rollover',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final agendaRepo = _FakeAgendaRepository();
        final notifService = _FakeLocalNotificationService();
        final nowWib = DateWibFormatter.nowWib();
        agendaRepo.schedules.addAll(<ScheduleModel>[
          ScheduleModel(
            id: 'sch-disabled',
            title: 'Jadwal Tanpa Pengingat',
            category: 'Pribadi',
            startAtWib: DateTime(nowWib.year, nowWib.month, nowWib.day, 16, 0),
            isAllDay: false,
            remindMinutesBefore: 0,
            isCompleted: false,
          ),
          ScheduleModel(
            id: 'sch-past',
            title: 'Jadwal Pagi Lewat',
            category: 'Pribadi',
            startAtWib: DateTime(nowWib.year, nowWib.month, nowWib.day, 6, 0),
            isAllDay: false,
            remindMinutesBefore: 30,
            isCompleted: false,
          ),
        ]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              wibClockProvider.overrideWithValue(
                () => DateTime(nowWib.year, nowWib.month, nowWib.day, 10, 0),
              ),
              sharedPreferencesProvider.overrideWithValue(prefs),
              envConfigProvider.overrideWithValue(
                const EnvConfig(
                  supabaseUrl: 'https://example.supabase.co',
                  supabaseAnonKey: 'public-anon-key-example',
                  vercelApiUrl: 'https://example.vercel.app',
                ),
              ),
              supabaseBootstrapProvider.overrideWithValue(
                const SupabaseBootstrapState(initialized: true),
              ),
              authServiceProvider.overrideWithValue(_FakeAuthService()),
              dashboardRepositoryProvider.overrideWithValue(
                _StubDashboardRepo(),
              ),
              financeRepositoryProvider.overrideWithValue(_StubFinanceRepo()),
              agendaRepositoryProvider.overrideWithValue(agendaRepo),
              localNotificationServiceProvider.overrideWithValue(notifService),
            ],
            child: const AsistenHubApp(useGoogleFonts: false),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Agenda'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agenda_month_title')), findsOneWidget);
        expect(find.text('Sprint Review'), findsOneWidget);
        expect(find.text('Simpan ke Kalender HP'), findsNothing);

        final mainList = find.byKey(const Key('agenda_main_listview'));
        final agendaScroll = find
            .descendant(of: mainList, matching: find.byType(Scrollable))
            .first;

        // Notification permission denied -> graceful fallback
        notifService.denyPermission = true;
        final remBtn = find.byKey(const Key('schedule_reminder_btn_sch-1'));
        await tester.scrollUntilVisible(remBtn, 200, scrollable: agendaScroll);
        await tester.pumpAndSettle();
        await tester.tap(remBtn);
        await tester.pumpAndSettle();
        expect(find.text('Pengingat Aktif'), findsNothing);
        ScaffoldMessenger.of(tester.element(remBtn)).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        // Notification platform failure -> shows failure message, NOT "sudah lewat"
        notifService.denyPermission = false;
        notifService.failNext = true;
        await tester.tap(remBtn);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Gagal menjadwalkan pengingat lokal'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Waktu pengingat sudah lewat'),
          findsNothing,
        );
        ScaffoldMessenger.of(tester.element(remBtn)).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        // Grant notification permission -> active badge
        await tester.tap(remBtn);
        await tester.pumpAndSettle();
        expect(find.text('Pengingat Aktif'), findsOneWidget);
        ScaffoldMessenger.of(tester.element(remBtn)).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        // Disabled & past schedules show explicit disabled status labels instead of clickable "Aktifkan Pengingat"
        final disabledRemBtn = find.byKey(
          const Key('schedule_reminder_btn_sch-disabled'),
        );
        await tester.scrollUntilVisible(
          disabledRemBtn,
          200,
          scrollable: agendaScroll,
        );
        await tester.pumpAndSettle();
        expect(find.text('Pengingat Mati'), findsOneWidget);
        final pastRemBtn = find.byKey(
          const Key('schedule_reminder_btn_sch-past'),
        );
        await tester.scrollUntilVisible(
          pastRemBtn,
          200,
          scrollable: agendaScroll,
        );
        await tester.pumpAndSettle();
        expect(find.text('Pengingat Lewat'), findsOneWidget);

        // Create a new schedule
        final addBtn = find.byKey(const Key('agenda_add_button'));
        await tester.scrollUntilVisible(addBtn, -250, scrollable: agendaScroll);
        await tester.pumpAndSettle();
        await tester.tap(addBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('schedule_form_title_field')),
          'Meeting Tim',
        );
        final saveSch = find.byKey(const Key('schedule_form_submit_button'));
        await tester.ensureVisible(saveSch);
        await tester.tap(saveSch);
        await tester.pumpAndSettle();
        expect(find.text('Meeting Tim'), findsOneWidget);

        // Switch to Papan To-Do -> check rollover banner, today vs tomorrow separation, toggle & add To-Do
        final viewSeg = find.byKey(const Key('agenda_view_segment'));
        await tester.scrollUntilVisible(
          viewSeg,
          -300,
          scrollable: agendaScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Papan To-Do'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agenda_rollover_banner')), findsOneWidget);
        expect(find.text('Bayar Listrik'), findsOneWidget);
        expect(find.text('Siapkan Presentasi'), findsOneWidget);

        await tester.tap(find.byKey(const Key('agenda_add_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('todo_form_title_field')),
          'Beli Kertas',
        );
        final saveTodo = find.byKey(const Key('todo_form_submit_button'));
        await tester.ensureVisible(saveTodo);
        await tester.tap(saveTodo);
        await tester.pumpAndSettle();
        expect(find.text('Beli Kertas'), findsOneWidget);

        // Open Settings -> toggle agenda_notifications_enabled, auto_rollover_todos & test notification button
        await tester.tap(find.byIcon(LucideIcons.settings));
        await tester.pumpAndSettle();

        final agendaNotifSwitch = find.byKey(
          const Key('settings_agenda_notifications_switch'),
        );
        await tester.scrollUntilVisible(agendaNotifSwitch, 200);
        await tester.pumpAndSettle();
        await tester.tap(agendaNotifSwitch);
        await tester.pumpAndSettle();
        expect(agendaRepo.agendaNotificationsEnabled, isFalse);
        expect(
          agendaRepo.lastSettingsPatch?['agenda_notifications_enabled'],
          isFalse,
        );
        expect(notifService.cancelAllCalls, greaterThanOrEqualTo(1));
        expect(notifService.activeIds, isEmpty);

        // Turn back ON -> requests permission & persists true
        await tester.tap(agendaNotifSwitch);
        await tester.pumpAndSettle();
        expect(agendaRepo.agendaNotificationsEnabled, isTrue);
        expect(
          agendaRepo.lastSettingsPatch?['agenda_notifications_enabled'],
          isTrue,
        );
        expect(notifService.permissionRequestCalls, 1);

        final rolloverSwitch = find.byKey(
          const Key('settings_auto_rollover_switch'),
        );
        await tester.scrollUntilVisible(rolloverSwitch, 200);
        await tester.pumpAndSettle();
        await tester.tap(rolloverSwitch);
        await tester.pumpAndSettle();
        expect(agendaRepo.autoRolloverEnabled, isFalse);

        final testNotifBtn = find.byKey(const Key('settings_test_notif_btn'));
        await tester.scrollUntilVisible(testNotifBtn, 200);
        await tester.pumpAndSettle();
        await tester.tap(testNotifBtn);
        await tester.pumpAndSettle();
        expect(notifService.testNotificationCalls, 1);
      },
    );

    testWidgets(
      'shows offline banner and flushes held schedule & bill notifications once internet reconnects without duplicates',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final nowWib = DateWibFormatter.nowWib();
        final fixedClock = DateTime(
          nowWib.year,
          nowWib.month,
          nowWib.day,
          10,
          0,
        );
        final connectivity = _FakeConnectivityService()..currentOnline = false;
        final scheduler = _FakeBackgroundWorkScheduler();
        final dashRepo = _StubDashboardRepo()..failNextFetch = true;
        final agendaRepo = _FakeAgendaRepository();
        final notifService = _FakeLocalNotificationService()
          ..silentPermissionAllowed = true
          ..installBaselineOverride = DateTime(
            nowWib.year,
            nowWib.month,
            nowWib.day,
            9,
            30,
          );

        addTearDown(connectivity.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              wibClockProvider.overrideWithValue(() => fixedClock),
              sharedPreferencesProvider.overrideWithValue(prefs),
              envConfigProvider.overrideWithValue(
                const EnvConfig(
                  supabaseUrl: 'https://example.supabase.co',
                  supabaseAnonKey: 'public-anon-key-example',
                  vercelApiUrl: 'https://example.vercel.app',
                ),
              ),
              supabaseBootstrapProvider.overrideWithValue(
                const SupabaseBootstrapState(initialized: true),
              ),
              authServiceProvider.overrideWithValue(_FakeAuthService()),
              dashboardRepositoryProvider.overrideWithValue(dashRepo),
              financeRepositoryProvider.overrideWithValue(_StubFinanceRepo()),
              agendaRepositoryProvider.overrideWithValue(agendaRepo),
              localNotificationServiceProvider.overrideWithValue(notifService),
              connectivityServiceProvider.overrideWithValue(connectivity),
              backgroundWorkSchedulerProvider.overrideWithValue(scheduler),
            ],
            child: const AsistenHubApp(useGoogleFonts: false),
          ),
        );
        await tester.pumpAndSettle();

        // While offline: banner is visible, WorkManager reconnect task is queued, and no catch-up notifications fired.
        expect(find.byKey(const Key('offline_status_banner')), findsOneWidget);
        expect(scheduler.reconnectEnqueueCalls, greaterThanOrEqualTo(1));
        expect(notifService.deliveredCatchUpTitles, isEmpty);

        // Prepare:
        // - pre-install past schedule (trigger 08:30 <= baseline 09:30) -> must NOT fire on fresh install
        // - post-install held schedule (trigger 09:45 > baseline 09:30, end 11:15 > 10:00) -> must fire
        // - due alert bill -> must fire
        dashRepo.todaySchedulesPayload = <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sch-preinstall-old',
            'title': 'Jadwal Sebelum Install',
            'category': 'Pribadi',
            'start_at': DateWibFormatter.formatWibWallClockAsIso(
              DateTime(nowWib.year, nowWib.month, nowWib.day, 9, 0),
            ),
            'end_at': DateWibFormatter.formatWibWallClockAsIso(
              DateTime(nowWib.year, nowWib.month, nowWib.day, 12, 0),
            ),
            'is_all_day': false,
            'remind_minutes_before': 30,
            'is_completed': false,
          },
          <String, dynamic>{
            'id': 'sch-catchup-1',
            'title': 'Demo Klien',
            'category': 'Sekolah / Kerja',
            'start_at': DateWibFormatter.formatWibWallClockAsIso(
              DateTime(nowWib.year, nowWib.month, nowWib.day, 10, 15),
            ),
            'end_at': DateWibFormatter.formatWibWallClockAsIso(
              DateTime(nowWib.year, nowWib.month, nowWib.day, 11, 15),
            ),
            'is_all_day': false,
            'remind_minutes_before': 30,
            'is_completed': false,
          },
        ];
        dashRepo.alertBillsPayload = <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'bill-catchup-1',
            'name': 'WiFi Rumah',
            'amount': 350000,
            'category': 'Tagihan & Pulsa',
            'billing_cycle': 'monthly',
            'next_due_date': DateWibFormatter.formatDateIso(nowWib),
            'remind_days_before': 3,
            'is_active': true,
            'days_until_due': 0,
          },
        ];

        // Internet returns -> offline banner disappears, API re-fetches, and both held notifications deliver once.
        connectivity.emitStatus(true);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();

        expect(dashRepo.fetchCalls, greaterThanOrEqualTo(2));
        expect(find.byKey(const Key('offline_status_banner')), findsNothing);
        expect(find.text('WiFi Rumah'), findsOneWidget);
        expect(
          notifService.deliveredCatchUpTitles,
          isNot(contains('Jadwal Sebelum Install')),
        );
        expect(
          notifService.deliveredCatchUpTitles,
          containsAll(<String>['Demo Klien', 'Pengingat Tagihan: WiFi Rumah']),
        );
        expect(notifService.deliveredCatchUpTitles.length, 2);
        expect(scheduler.periodicCalls, greaterThanOrEqualTo(1));

        // Re-emitting online status does NOT duplicate catch-up notifications for the same day.
        connectivity.emitStatus(false);
        await tester.pump();
        connectivity.emitStatus(true);
        await tester.pumpAndSettle();
        expect(notifService.deliveredCatchUpTitles.length, 2);

        // Schedule already armed locally via zonedSchedule (activeIds) must NOT re-fire catch-up on app open
        notifService.activeIds.add('sch-armed-bg');
        final armedOverview = DashboardOverviewModel.fromJson(<String, dynamic>{
          'today': DateWibFormatter.formatDateIso(nowWib),
          'period_month': DateWibFormatter.currentPeriodMonth(),
          'finance': <String, dynamic>{
            'real_balance': 500000,
            'total_transactions': 0,
            'month_income': 0,
            'month_expense': 0,
            'audit_status': 'completed',
            'needs_audit': false,
          },
          'today_schedules': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'sch-armed-bg',
              'title': 'Jadwal Sudah Berbunyi di Background',
              'category': 'Pribadi',
              'start_at': DateWibFormatter.formatWibWallClockAsIso(
                DateTime(nowWib.year, nowWib.month, nowWib.day, 10, 10),
              ),
              'end_at': DateWibFormatter.formatWibWallClockAsIso(
                DateTime(nowWib.year, nowWib.month, nowWib.day, 11, 30),
              ),
              'is_all_day': false,
              'remind_minutes_before': 30,
              'is_completed': false,
            },
          ],
          'today_todos': const <Map<String, dynamic>>[],
          'tomorrow_todos': const <Map<String, dynamic>>[],
          'upcoming_bills': const <Map<String, dynamic>>[],
          'alert_bills': const <Map<String, dynamic>>[],
        });
        final dupCount = await deliverOverviewNotifications(
          overview: armedOverview,
          notifications: notifService,
          strings: AppStrings(AppLanguage.indonesian),
          nowWib: fixedClock,
        );
        expect(dupCount, 0);
        expect(
          notifService.deliveredCatchUpTitles,
          isNot(contains('Jadwal Sudah Berbunyi di Background')),
        );

        // When today_todos has incomplete tasks and agendaNotificationsEnabled == true,
        // deliverOverviewNotifications delivers a daily summary notification.
        final todoNotifService = _FakeLocalNotificationService()
          ..silentPermissionAllowed = true
          ..activeIds.add('sch-stale');
        final todoOverview = DashboardOverviewModel.fromJson(<String, dynamic>{
          'today': DateWibFormatter.formatDateIso(nowWib),
          'period_month': DateWibFormatter.currentPeriodMonth(),
          'finance': <String, dynamic>{
            'real_balance': 500000,
            'total_transactions': 0,
            'month_income': 0,
            'month_expense': 0,
            'audit_status': 'completed',
            'needs_audit': false,
          },
          'today_schedules': const <Map<String, dynamic>>[],
          'today_todos': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'td-1',
              'task_title': 'Kirim Laporan',
              'target_date': DateWibFormatter.formatDateIso(nowWib),
              'priority': 'high',
              'is_done': false,
              'auto_rollover': true,
            },
            <String, dynamic>{
              'id': 'td-2',
              'task_title': 'Sudah Selesai',
              'target_date': DateWibFormatter.formatDateIso(nowWib),
              'priority': 'low',
              'is_done': true,
              'auto_rollover': true,
            },
          ],
          'tomorrow_todos': const <Map<String, dynamic>>[],
          'upcoming_bills': const <Map<String, dynamic>>[],
          'alert_bills': const <Map<String, dynamic>>[],
        });

        final todoCount = await deliverOverviewNotifications(
          overview: todoOverview,
          notifications: todoNotifService,
          strings: AppStrings(AppLanguage.indonesian),
          nowWib: fixedClock,
          agendaNotificationsEnabled: true,
        );
        expect(todoCount, 1);
        expect(
          todoNotifService.deliveredCatchUpTitles,
          contains('1 To-Do Hari Ini Belum Selesai'),
        );

        // When agendaNotificationsEnabled == false, cancels pending notifications and delivers 0.
        final disabledCount = await deliverOverviewNotifications(
          overview: todoOverview,
          notifications: todoNotifService,
          strings: AppStrings(AppLanguage.indonesian),
          nowWib: fixedClock,
          agendaNotificationsEnabled: false,
        );
        expect(disabledCount, 0);
        expect(todoNotifService.cancelAllCalls, 1);
        expect(todoNotifService.activeIds, isEmpty);
      },
    );

    test('UserSettingsModel parses agendaNotificationsEnabled with false default and schemaReady flag', () {
      final off = UserSettingsModel.fromJson(<String, dynamic>{
        'autoRolloverTodos': false,
        'defaultBillRemindDays': 5,
        'agendaNotificationsEnabled': false,
        'agendaNotificationsSchemaReady': false,
      });
      expect(off.autoRolloverTodos, isFalse);
      expect(off.defaultBillRemindDays, 5);
      expect(off.agendaNotificationsEnabled, isFalse);
      expect(off.agendaNotificationsSchemaReady, isFalse);

      final defaulted = UserSettingsModel.fromJson(<String, dynamic>{
        'autoRolloverTodos': true,
        'defaultBillRemindDays': 3,
      });
      expect(defaulted.agendaNotificationsEnabled, isFalse);
      expect(defaulted.agendaNotificationsSchemaReady, isTrue);
    });

    test('deliverOverviewNotifications schedules H-1 and all-day upcoming schedules from range', () async {
      final nowWib = DateTime(2026, 12, 25, 10, 0);
      final notifService = _FakeLocalNotificationService()
        ..silentPermissionAllowed = true;
      final overview = DashboardOverviewModel.fromJson(<String, dynamic>{
        'today': '2026-12-25',
        'period_month': '2026-12',
        'finance': <String, dynamic>{
          'real_balance': 500000,
          'total_transactions': 0,
          'month_income': 0,
          'month_expense': 0,
          'audit_status': 'completed',
          'needs_audit': false,
        },
        'today_schedules': const <Map<String, dynamic>>[],
        'today_todos': const <Map<String, dynamic>>[],
        'tomorrow_todos': const <Map<String, dynamic>>[],
        'upcoming_bills': const <Map<String, dynamic>>[],
        'alert_bills': const <Map<String, dynamic>>[],
      });
      final upcomingAllDayH1 = ScheduleModel(
        id: 'sch-allday-h1',
        title: 'Liburan Keluarga',
        category: 'Acara / Event',
        startAtWib: DateTime(2026, 12, 27, 0, 0),
        isAllDay: true,
        remindMinutesBefore: 1440,
        isCompleted: false,
      );

      final count = await deliverOverviewNotifications(
        overview: overview,
        notifications: notifService,
        strings: AppStrings(AppLanguage.indonesian),
        nowWib: nowWib,
        upcomingSchedules: <ScheduleModel>[upcomingAllDayH1],
        agendaNotificationsEnabled: true,
      );
      expect(count, 0);
      expect(notifService.activeIds, contains('sch-allday-h1'));
    });
  });
}
