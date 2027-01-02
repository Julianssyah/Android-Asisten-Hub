import 'dart:async';

import 'package:asisten_pribadi/core/config/app_providers.dart';
import 'package:asisten_pribadi/core/config/env_config.dart';
import 'package:asisten_pribadi/core/config/supabase_config.dart';
import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/l10n/app_locale.dart';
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
import 'package:asisten_pribadi/features/agenda/providers/agenda_providers.dart';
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

class _WidgetFakeAuthService implements AuthService {
  _WidgetFakeAuthService({AuthUserSnapshot? initialUser})
    : _currentUser = initialUser;

  final StreamController<AuthUserSnapshot?> _controller =
      StreamController<AuthUserSnapshot?>.broadcast();

  AuthUserSnapshot? _currentUser;
  bool shouldFailNextLogin = false;

  @override
  bool get isConfigured => true;

  @override
  AuthUserSnapshot? get currentUser => _currentUser;

  @override
  Stream<AuthUserSnapshot?> get authStateChanges => _controller.stream;

  @override
  Future<AuthUserSnapshot> signInWithPassword({
    required String email,
    required String password,
  }) async {
    if (shouldFailNextLogin) {
      throw const AuthFailure(AuthFailureCode.invalidCredentials);
    }
    final user = AuthUserSnapshot(id: 'user-1', email: email);
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}

class _StubDashboardRepository implements DashboardRepository {
  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    return DashboardOverviewModel.fromJson(<String, dynamic>{
      'today': '2026-12-24',
      'period_month': '2026-12',
      'finance': <String, dynamic>{
        'real_balance': 0,
        'total_transactions': 0,
        'month_income': 0,
        'month_expense': 0,
        'audit_status': 'pending',
        'needs_audit': false,
      },
      'today_schedules': const <Map<String, dynamic>>[],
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

class _StubFinanceRepository implements FinanceRepository {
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
  }) async {
    return const LedgerPage(
      items: [],
      totalCount: 0,
      limit: 50,
      offset: 0,
      hasMore: false,
      summary: PeriodSummary(income: 0, expense: 0, adjustment: 0),
      realBalance: 0,
      totalTransactions: 0,
    );
  }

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
      periodMonth: periodMonth ?? '2026-12',
      status: MonthlyAuditStatus.pending,
      schemaReady: true,
    );
  }
}

class _StubAgendaRepository implements AgendaRepository {
  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForMonth(
    String monthYYYYMM,
  ) async {
    return const AgendaSchedulesSnapshot(
      items: <ScheduleModel>[],
      rangeStart: '',
      rangeEnd: '',
      totalCount: 0,
    );
  }

  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForRange({
    required String startDate,
    required String endDate,
  }) async {
    return AgendaSchedulesSnapshot(
      items: const <ScheduleModel>[],
      rangeStart: startDate,
      rangeEnd: endDate,
      totalCount: 0,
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
    throw UnimplementedError();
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
    throw UnimplementedError();
  }

  @override
  Future<void> deleteSchedule(String id) async {}

  @override
  Future<AgendaTodosSnapshot> fetchTodos({String? todayWib}) async {
    return const AgendaTodosSnapshot(
      today: '2026-12-25',
      tomorrow: '2026-12-26',
      items: <TodoModel>[],
      todayTodos: <TodoModel>[],
      tomorrowTodos: <TodoModel>[],
      autoRolloverEnabled: true,
      rolledCount: 0,
    );
  }

  @override
  Future<TodoModel> createTodo({
    required String taskTitle,
    required String targetDate,
    required TodoPriority priority,
    required bool autoRollover,
  }) async {
    throw UnimplementedError();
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
    throw UnimplementedError();
  }

  @override
  Future<void> deleteTodo(String id) async {}

  @override
  Future<UserSettingsModel> fetchSettings() async {
    return const UserSettingsModel(
      autoRolloverTodos: true,
      defaultBillRemindDays: 3,
    );
  }

  @override
  Future<UserSettingsModel> updateSettings({
    bool? autoRolloverTodos,
    int? defaultBillRemindDays,
    bool? agendaNotificationsEnabled,
  }) => fetchSettings();
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required SharedPreferences prefs,
  required AuthService authService,
}) async {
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
        authServiceProvider.overrideWithValue(authService),
        dashboardRepositoryProvider.overrideWithValue(
          _StubDashboardRepository(),
        ),
        financeRepositoryProvider.overrideWithValue(_StubFinanceRepository()),
        agendaRepositoryProvider.overrideWithValue(_StubAgendaRepository()),
      ],
      child: const AsistenHubApp(useGoogleFonts: false),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  testWidgets(
    'Unauthenticated user lands on Login, logs in to Dashboard, navigates 3 tabs, switches language in Settings, and signs out',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final authService = _WidgetFakeAuthService();
      addTearDown(authService.dispose);

      await _pumpApp(tester, prefs: prefs, authService: authService);

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, ThemeMode.light);

      // Lands on Login screen with no public register action.
      expect(find.text('Masuk ke Akun'), findsOneWidget);
      expect(find.textContaining('Daftar'), findsNothing);
      expect(find.textContaining('Register'), findsNothing);

      // Empty form validation works.
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Email wajib diisi.'), findsOneWidget);

      // Wrong credentials shows safe localized error.
      authService.shouldFailNextLogin = true;
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'owner@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'wrongpass',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('login_status_banner')),
          matching: find.text('Email atau kata sandi salah.'),
        ),
        findsOneWidget,
      );

      // Successful login redirects to Dashboard with 3-tab Bottom Navigation.
      authService.shouldFailNextLogin = false;
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dashboard_real_balance')), findsOneWidget);
      expect(find.text('Dashboard'), findsWidgets);
      expect(find.text('Keuangan'), findsOneWidget);
      expect(find.text('Agenda'), findsOneWidget);

      // Tab navigation works across Keuangan and Agenda.
      await tester.tap(find.text('Keuangan'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('finance_real_balance')), findsOneWidget);

      await tester.tap(find.text('Agenda'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agenda_view_segment')), findsOneWidget);

      // Navigate to Settings via header icon.
      await tester.tap(find.byIcon(LucideIcons.settings));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('owner@example.com'), findsOneWidget);

      // Switch language to English -> updates reactively & persists locally.
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(prefs.getString(StorageKeys.appLocaleCode), 'en');

      // Sign out redirects back to Login in English.
      final signOutBtn = find.byKey(const Key('settings_sign_out_button'));
      await tester.scrollUntilVisible(signOutBtn, 200);
      await tester.pumpAndSettle();
      await tester.tap(signOutBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_sign_out_button')));
      await tester.pumpAndSettle();

      expect(find.text('Sign In'), findsWidgets);
    },
  );

  testWidgets('Restores existing authenticated session directly to Dashboard', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final authService = _WidgetFakeAuthService(
      initialUser: const AuthUserSnapshot(
        id: 'u-restored',
        email: 'restored@example.com',
      ),
    );
    addTearDown(authService.dispose);

    await _pumpApp(tester, prefs: prefs, authService: authService);

    expect(find.byKey(const Key('dashboard_real_balance')), findsOneWidget);
    expect(find.text('Masuk ke Akun'), findsNothing);
  });

  testWidgets(
    'Shows clear diagnostic message when --dart-define-from-file=env.json is missing',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final authService = _UnconfiguredFakeAuthService();
      addTearDown(authService.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            envConfigProvider.overrideWithValue(
              const EnvConfig(
                supabaseUrl: '',
                supabaseAnonKey: '',
                vercelApiUrl: '',
              ),
            ),
            supabaseBootstrapProvider.overrideWithValue(
              const SupabaseBootstrapState(
                initialized: false,
                errorMessage: 'ENV_NOT_PASSED',
              ),
            ),
            authServiceProvider.overrideWithValue(authService),
            dashboardRepositoryProvider.overrideWithValue(
              _StubDashboardRepository(),
            ),
            financeRepositoryProvider.overrideWithValue(
              _StubFinanceRepository(),
            ),
          ],
          child: const AsistenHubApp(useGoogleFonts: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('--dart-define-from-file=env.json'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'owner@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'secret123',
      );
      final submitBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('login_status_banner')),
          matching: find.textContaining('--dart-define-from-file=env.json'),
        ),
        findsOneWidget,
      );
    },
  );
}

class _UnconfiguredFakeAuthService implements AuthService {
  final StreamController<AuthUserSnapshot?> _controller =
      StreamController<AuthUserSnapshot?>.broadcast();

  @override
  bool get isConfigured => false;

  @override
  AuthUserSnapshot? get currentUser => null;

  @override
  Stream<AuthUserSnapshot?> get authStateChanges => _controller.stream;

  @override
  Future<AuthUserSnapshot> signInWithPassword({
    required String email,
    required String password,
  }) async {
    throw const AuthFailure(AuthFailureCode.notConfigured);
  }

  @override
  Future<void> signOut() async {}

  Future<void> dispose() => _controller.close();
}
