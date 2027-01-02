import 'package:asisten_pribadi/core/config/app_providers.dart';
import 'package:asisten_pribadi/core/config/env_config.dart';
import 'package:asisten_pribadi/core/config/supabase_config.dart';
import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/l10n/app_locale.dart';
import 'package:asisten_pribadi/core/network/api_client.dart';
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

class _StableAuthService implements AuthService {
  @override
  bool get isConfigured => true;

  @override
  AuthUserSnapshot? get currentUser =>
      const AuthUserSnapshot(id: 'u-p9', email: 'owner@example.com');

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

class _StableDashboardRepo implements DashboardRepository {
  bool failNext = false;

  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    if (failNext) {
      throw const AppApiException(
        errorCode: 'NETWORK_OFFLINE',
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    }
    return DashboardOverviewModel.fromJson(<String, dynamic>{
      'today': DateWibFormatter.todayDateString(),
      'period_month': DateWibFormatter.currentPeriodMonth(),
      'finance': <String, dynamic>{
        'real_balance': 250000000,
        'total_transactions': 12,
        'month_income': 50000000,
        'month_expense': 12500000,
        'audit_status': 'pending',
        'needs_audit': true,
      },
      'today_schedules': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 's-p9',
          'title': 'Evaluasi Sprint Panjang Dengan Judul Ekstra Lebar',
          'category': 'Sekolah / Kerja',
          'start_at': '2026-12-25T15:00:00+07:00',
          'end_at': '2026-12-25T16:30:00+07:00',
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

class _StableFinanceRepo implements FinanceRepository {
  bool failLedgerOnce = false;

  @override
  Future<AccountsSnapshot> fetchAccounts() async => const AccountsSnapshot(
    accounts: <AccountBalanceModel>[
      AccountBalanceModel(
        id: 'acc-1',
        name: 'Rekening Utama Bisnis',
        kind: AccountKind.bank,
        balance: 250000000,
        movementCount: 12,
      ),
    ],
    totalBalance: 250000000,
  );

  @override
  Future<LedgerPage> fetchLedger({
    required String startIso,
    required String endIso,
    TransactionType? type,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    if (failLedgerOnce) {
      throw const AppApiException(
        errorCode: 'NETWORK_TIMEOUT',
        message: 'Koneksi ke server habis waktu.',
      );
    }
    return LedgerPage(
      items: <TransactionModel>[
        TransactionModel(
          id: 'tx-big',
          type: TransactionType.income,
          title: 'Pembayaran Proyek Besar Perusahaan',
          category: 'Gaji',
          amount: 50000000,
          note: 'Transfer masuk WIB',
          items: const <TransactionItemModel>[],
          sourceMethod: 'manual',
          accountId: 'acc-1',
          transactionDateWib: DateTime(2026, 12, 25, 10, 0),
        ),
      ],
      totalCount: 1,
      limit: limit,
      offset: offset,
      hasMore: false,
      summary: const PeriodSummary(
        income: 50000000,
        expense: 12500000,
        adjustment: 0,
      ),
      realBalance: 250000000,
      totalTransactions: 1,
    );
  }

  @override
  Future<MonthlyAuditModel> fetchMonthlyAudit({String? periodMonth}) async =>
      MonthlyAuditModel(
        periodMonth: periodMonth ?? DateWibFormatter.currentPeriodMonth(),
        status: MonthlyAuditStatus.pending,
        schemaReady: true,
      );

  @override
  Future<void> createAccount({
    required AccountKind kind,
    required String name,
    required int openingBalance,
  }) async {}

  @override
  Future<void> deleteAccount(String id) async {}

  @override
  Future<void> renameAccount({
    required String id,
    required String name,
  }) async {}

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
}

class _StableAgendaRepo implements AgendaRepository {
  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForMonth(
    String monthYYYYMM,
  ) async => AgendaSchedulesSnapshot(
    items: const <ScheduleModel>[],
    rangeStart: '$monthYYYYMM-01',
    rangeEnd: '$monthYYYYMM-31',
    totalCount: 0,
  );

  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForRange({
    required String startDate,
    required String endDate,
  }) async => AgendaSchedulesSnapshot(
    items: const <ScheduleModel>[],
    rangeStart: startDate,
    rangeEnd: endDate,
    totalCount: 0,
  );

  @override
  Future<ScheduleModel> createSchedule({
    required String title,
    String? description,
    required String category,
    required String startAtIso,
    String? endAtIso,
    required bool isAllDay,
    required int remindMinutesBefore,
  }) async => throw UnimplementedError();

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
  }) async => throw UnimplementedError();

  @override
  Future<void> deleteSchedule(String id) async {}

  @override
  Future<AgendaTodosSnapshot> fetchTodos({String? todayWib}) async =>
      const AgendaTodosSnapshot(
        today: '2026-12-25',
        tomorrow: '2026-12-26',
        items: <TodoModel>[],
        todayTodos: <TodoModel>[],
        tomorrowTodos: <TodoModel>[],
        autoRolloverEnabled: true,
        rolledCount: 0,
      );

  @override
  Future<TodoModel> createTodo({
    required String taskTitle,
    required String targetDate,
    required TodoPriority priority,
    required bool autoRollover,
  }) async => throw UnimplementedError();

  @override
  Future<TodoModel> updateTodo({
    required String id,
    String? taskTitle,
    String? targetDate,
    TodoPriority? priority,
    bool? isDone,
    bool? autoRollover,
  }) async => throw UnimplementedError();

  @override
  Future<void> deleteTodo(String id) async {}

  @override
  Future<UserSettingsModel> fetchSettings() async => const UserSettingsModel(
    autoRolloverTodos: true,
    defaultBillRemindDays: 3,
  );

  @override
  Future<UserSettingsModel> updateSettings({
    bool? autoRolloverTodos,
    int? defaultBillRemindDays,
    bool? agendaNotificationsEnabled,
  }) async => fetchSettings();
}

class _NoopNotifService implements LocalNotificationService {
  @override
  Future<bool> areNotificationsAllowedSilently() async => false;

  @override
  Future<void> reloadPreferencesCache() async {}

  @override
  Future<void> cancelForSchedule(String scheduleId) async {}

  @override
  Future<bool> deliverCatchUpNotification({
    required String dedupKey,
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  }) async => false;

  @override
  Future<DateTime> getOrInitInstallBaselineWib() async =>
      DateWibFormatter.nowWib();

  @override
  Future<
    ({bool notificationsEnabled, bool exactAlarmsEnabled, String? lastBgSync})
  >
  getPermissionDiagnostics() async => (
    notificationsEnabled: false,
    exactAlarmsEnabled: false,
    lastBgSync: null,
  );

  @override
  bool hasScheduledReminder(String scheduleId) => false;

  @override
  bool isReminderSuppressed(String scheduleId) => false;

  @override
  Set<String> loadScheduledReminderIds() => const <String>{};

  @override
  Future<bool> requestNotificationsPermissionOnDemand() async => false;

  @override
  Future<bool> requestExactAlarmPermissionOnly() async => false;

  @override
  Future<void> cancelAllPendingNotifications() async {}

  @override
  Future<LocalNotificationResult> scheduleForSchedule(
    ScheduleModel schedule, {
    bool promptPermissions = true,
  }) async => const LocalNotificationResult(
    status: LocalNotificationSyncStatus.permissionDenied,
  );

  @override
  Future<LocalNotificationResult> sendTestNotification({
    required String title,
    required String body,
  }) async => const LocalNotificationResult(
    status: LocalNotificationSyncStatus.permissionDenied,
  );

  @override
  Future<void> setReminderSuppressed(
    String scheduleId,
    bool suppressed,
  ) async {}
}

class _NoopConnectivity implements ConnectivityService {
  @override
  Future<bool> isOnline() async => true;

  @override
  Stream<bool> get onlineStatusStream => const Stream<bool>.empty();
}

class _NoopScheduler implements BackgroundWorkScheduler {
  @override
  Future<void> enqueueReconnectCatchUpSync() async {}

  @override
  Future<void> ensurePeriodicSyncRegistered() async {}

  @override
  Future<void> initialize() async {}
}

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  group('Phase 9 Regression, Layout & Stability Validation', () {
    Future<void> pumpAppAtSize(
      WidgetTester tester, {
      required Size size,
      required SharedPreferences prefs,
      required _StableDashboardRepo dashRepo,
      required _StableFinanceRepo finRepo,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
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
            authServiceProvider.overrideWithValue(_StableAuthService()),
            dashboardRepositoryProvider.overrideWithValue(dashRepo),
            financeRepositoryProvider.overrideWithValue(finRepo),
            agendaRepositoryProvider.overrideWithValue(_StableAgendaRepo()),
            localNotificationServiceProvider.overrideWithValue(
              _NoopNotifService(),
            ),
            connectivityServiceProvider.overrideWithValue(_NoopConnectivity()),
            backgroundWorkSchedulerProvider.overrideWithValue(_NoopScheduler()),
          ],
          child: const AsistenHubApp(useGoogleFonts: false),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'renders without overflow on compact 320x568 phone with large BIGINT balances and recovers cleanly from network errors',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final dashRepo = _StableDashboardRepo()..failNext = true;
        final finRepo = _StableFinanceRepo()..failLedgerOnce = true;

        await pumpAppAtSize(
          tester,
          size: const Size(320, 568),
          prefs: prefs,
          dashRepo: dashRepo,
          finRepo: finRepo,
        );

        // Initial offline failure on Dashboard shows Retry cleanly
        final dashRetry = find.byKey(const Key('dashboard_retry_button'));
        expect(dashRetry, findsOneWidget);
        dashRepo.failNext = false;
        await tester.ensureVisible(dashRetry);
        await tester.tap(dashRetry);
        await tester.pumpAndSettle();
        expect(dashRetry, findsNothing);
        final realBal = find.byKey(const Key('dashboard_real_balance'));
        await tester.scrollUntilVisible(realBal, 120);
        expect(realBal, findsOneWidget);
        expect(find.textContaining('250.000.000'), findsWidgets);

        // Switch to Keuangan (initial error -> retry -> large amounts without overflow)
        await tester.tap(find.text('Keuangan'));
        await tester.pumpAndSettle();
        final finRetry = find.byKey(const Key('finance_retry_button'));
        expect(finRetry, findsOneWidget);
        finRepo.failLedgerOnce = false;
        await tester.ensureVisible(finRetry);
        await tester.tap(finRetry);
        await tester.pumpAndSettle();
        expect(finRetry, findsNothing);
        expect(find.textContaining('50.000.000'), findsWidgets);

        // Switch to Agenda & Settings on narrow viewport
        await tester.tap(find.text('Agenda'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(LucideIcons.settings));
        await tester.pumpAndSettle();
        final rolloverSwitch = find.byKey(
          const Key('settings_auto_rollover_switch'),
        );
        await tester.scrollUntilVisible(rolloverSwitch, 150);
        await tester.pumpAndSettle();
        expect(rolloverSwitch, findsOneWidget);
      },
    );

    testWidgets(
      'renders on tablet 840x1024, survives repeated tab switches and pause/resume lifecycle',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final dashRepo = _StableDashboardRepo();
        final finRepo = _StableFinanceRepo();

        await pumpAppAtSize(
          tester,
          size: const Size(840, 1024),
          prefs: prefs,
          dashRepo: dashRepo,
          finRepo: finRepo,
        );

        // Repeatedly cycle tabs to check controller/listener lifecycle stability
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text('Keuangan'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Agenda'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Dashboard'));
          await tester.pumpAndSettle();
        }

        // Simulate background pause -> foreground resume
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Evaluasi Sprint Panjang Dengan Judul Ekstra Lebar'),
          findsOneWidget,
        );
      },
    );
  });
}
