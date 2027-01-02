import 'package:asisten_pribadi/core/config/app_providers.dart';
import 'package:asisten_pribadi/core/config/env_config.dart';
import 'package:asisten_pribadi/core/config/supabase_config.dart';
import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/l10n/app_locale.dart';
import 'package:asisten_pribadi/core/network/api_client.dart';
import 'package:asisten_pribadi/core/utils/date_wib_formatter.dart';
import 'package:asisten_pribadi/data/models/account_balance_model.dart';
import 'package:asisten_pribadi/data/models/accounts_snapshot.dart';
import 'package:asisten_pribadi/data/models/dashboard_overview_model.dart';
import 'package:asisten_pribadi/data/models/ledger_page_model.dart';
import 'package:asisten_pribadi/data/models/monthly_audit_model.dart';
import 'package:asisten_pribadi/data/models/transaction_model.dart';
import 'package:asisten_pribadi/data/repositories/dashboard_repository.dart';
import 'package:asisten_pribadi/data/repositories/finance_repository.dart';
import 'package:asisten_pribadi/data/services/auth_service.dart';
import 'package:asisten_pribadi/features/auth/providers/auth_provider.dart';
import 'package:asisten_pribadi/features/dashboard/providers/dashboard_provider.dart';
import 'package:asisten_pribadi/features/finance/providers/finance_providers.dart';
import 'package:asisten_pribadi/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _FakeDashboardRepository implements DashboardRepository {
  bool shouldFailFetch = false;
  bool shouldFailInsufficientBalance = false;
  bool needsAudit = true;
  int realBalance = 1500000;
  int monthIncome = 2000000;
  int monthExpense = 500000;
  int? lastActualAuditBalance;
  bool? lastRecordToLastMonth;
  String? dismissedPeriod;
  String? lastPaidSubscriptionId;

  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    if (shouldFailFetch) {
      throw const AppApiException(
        errorCode: 'NETWORK_OFFLINE',
        message: 'Offline',
      );
    }
    return DashboardOverviewModel.fromJson(<String, dynamic>{
      'today': '2026-12-24',
      'period_month': '2026-12',
      'finance': <String, dynamic>{
        'real_balance': realBalance,
        'total_transactions': 5,
        'month_income': monthIncome,
        'month_expense': monthExpense,
        'audit_status': needsAudit ? 'pending' : 'dismissed',
        'needs_audit': needsAudit,
      },
      'today_schedules': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'sch-1',
          'title': 'Review Sprint',
          'category': 'Sekolah / Kerja',
          'start_at': '2026-12-24T03:00:00Z', // 10:00 WIB
          'is_all_day': false,
          'remind_minutes_before': 30,
          'is_completed': false,
        },
      ],
      'today_todos': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'td-1',
          'task_title': 'Catat belanja',
          'target_date': '2026-12-24',
          'priority': 'high',
          'is_done': true,
          'auto_rollover': true,
        },
        <String, dynamic>{
          'id': 'td-2',
          'task_title': 'Cek tagihan',
          'target_date': '2026-12-24',
          'priority': 'medium',
          'is_done': false,
          'auto_rollover': true,
          'rolled_over_from': '2026-12-23',
        },
      ],
      'tomorrow_todos': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'td-3',
          'task_title': 'Rencana besok',
          'target_date': '2026-12-25',
          'priority': 'low',
          'is_done': false,
          'auto_rollover': true,
        },
      ],
      'upcoming_bills': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'sub-1',
          'name': 'WiFi Rumah',
          'amount': 350000,
          'category': 'Tagihan & Pulsa',
          'default_account_id': 'acc-1',
          'billing_cycle': 'monthly',
          'next_due_date': '2026-12-25',
          'remind_days_before': 3,
          'is_active': true,
          'days_until_due': 1,
        },
      ],
      'alert_bills': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'sub-1',
          'name': 'WiFi Rumah',
          'amount': 350000,
          'category': 'Tagihan & Pulsa',
          'default_account_id': 'acc-1',
          'billing_cycle': 'monthly',
          'next_due_date': '2026-12-25',
          'remind_days_before': 3,
          'is_active': true,
          'days_until_due': 1,
        },
      ],
    });
  }

  @override
  Future<void> dismissMonthlyAudit({required String periodMonth}) async {
    dismissedPeriod = periodMonth;
    needsAudit = false;
  }

  @override
  Future<void> completeMonthlyAudit({
    required String periodMonth,
    required String accountId,
    required int actualBalance,
    required bool recordToLastMonth,
    String? note,
  }) async {
    lastActualAuditBalance = actualBalance;
    lastRecordToLastMonth = recordToLastMonth;
    needsAudit = false;
  }

  @override
  Future<void> paySubscription({
    required String subscriptionId,
    required String accountId,
    int? paidAmount,
  }) async {
    lastPaidSubscriptionId = subscriptionId;
    realBalance -= paidAmount ?? 350000;
  }

  @override
  Future<void> toggleTodoDone({
    required String todoId,
    required bool isDone,
  }) async {}
}

class _FakeFinanceRepository implements FinanceRepository {
  _FakeFinanceRepository(this.dashboardRepo);

  final _FakeDashboardRepository dashboardRepo;

  @override
  Future<AccountsSnapshot> fetchAccounts() async {
    return const AccountsSnapshot(
      accounts: <AccountBalanceModel>[
        AccountBalanceModel(
          id: 'acc-1',
          kind: AccountKind.bank,
          name: 'BCA',
          balance: 1000000,
          movementCount: 3,
        ),
        AccountBalanceModel(
          id: 'acc-2',
          kind: AccountKind.cash,
          name: 'Dompet',
          balance: 500000,
          movementCount: 2,
        ),
      ],
      totalBalance: 1500000,
    );
  }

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
  }) async {
    if (dashboardRepo.shouldFailInsufficientBalance) {
      throw const AppApiException(
        statusCode: 400,
        errorCode: 'INSUFFICIENT_BALANCE',
        message: 'Maaf, saldo di tempat ini tidak mencukupi.',
      );
    }
    dashboardRepo.realBalance = type == TransactionType.income
        ? dashboardRepo.realBalance + amount
        : dashboardRepo.realBalance - amount;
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

Future<void> _pumpDashboard(
  WidgetTester tester, {
  required SharedPreferences prefs,
  required _FakeDashboardRepository repo,
}) async {
  final financeRepo = _FakeFinanceRepository(repo);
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
        authServiceProvider.overrideWithValue(_FakeAuthService()),
        dashboardRepositoryProvider.overrideWithValue(repo),
        financeRepositoryProvider.overrideWithValue(financeRepo),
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
    'renders Dashboard summary, audit banner, alerts, schedules, todos, and bills',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeDashboardRepository();

      await _pumpDashboard(tester, prefs: prefs, repo: repo);

      expect(find.byKey(const Key('monthly_audit_banner')), findsOneWidget);
      expect(find.byKey(const Key('bill_alerts_banner')), findsOneWidget);
      expect(find.text('Rp 1.500.000'), findsOneWidget);
      expect(find.text('Rp 2.000.000'), findsOneWidget);
      expect(find.text('Rp 500.000'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Review Sprint'), 200);
      expect(find.text('Review Sprint'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('1 dari 2 selesai'), 200);
      expect(find.text('1 dari 2 selesai'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Rencana besok'), 200);
      expect(find.text('Rencana besok'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('pay_bill_button_sub-1')),
        200,
      );
      expect(find.byKey(const Key('pay_bill_button_sub-1')), findsOneWidget);

      // Scroll back to top and dismiss Monthly Audit Banner via "Nanti Saja"
      await tester.drag(find.byType(ListView), const Offset(0, 800));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('audit_later_button')));
      await tester.pumpAndSettle();
      expect(repo.dismissedPeriod, '2026-12');
      expect(find.byKey(const Key('monthly_audit_banner')), findsNothing);
    },
  );

  testWidgets(
    'handles error state with retry and quick transaction insufficient balance error',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeDashboardRepository()..shouldFailFetch = true;

      await _pumpDashboard(tester, prefs: prefs, repo: repo);

      expect(find.text('Gagal memuat Dashboard'), findsOneWidget);
      repo.shouldFailFetch = false;
      await tester.tap(find.byKey(const Key('dashboard_retry_button')));
      await tester.pumpAndSettle();
      expect(find.text('Rp 1.500.000'), findsOneWidget);

      // Open shared TransactionFormSheet
      final quickBtn = find.byKey(const Key('dashboard_quick_tx_button'));
      await tester.ensureVisible(quickBtn);
      await tester.pumpAndSettle();
      await tester.tap(quickBtn);
      await tester.pumpAndSettle();

      repo.shouldFailInsufficientBalance = true;
      await tester.enterText(
        find.byKey(const Key('tx_form_title_field')),
        'Beli Laptop',
      );
      await tester.enterText(
        find.byKey(const Key('tx_form_amount_field')),
        '9999999',
      );
      final submitBtn = find.byKey(const Key('tx_form_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Maaf, saldo pada akun yang dipilih tidak mencukupi.'),
        findsOneWidget,
      );
      expect(submitBtn, findsOneWidget);

      // Fix and submit successfully -> updates Dashboard real balance
      repo.shouldFailInsufficientBalance = false;
      await tester.enterText(
        find.byKey(const Key('tx_form_amount_field')),
        '100000',
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Rp 1.400.000'), findsOneWidget);
    },
  );

  testWidgets('supports Check Now audit sheet and 1-click Pay Bill sheet', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final repo = _FakeDashboardRepository();

    await _pumpDashboard(tester, prefs: prefs, repo: repo);

    // Open Audit Sheet
    await tester.tap(find.byKey(const Key('audit_check_now_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('audit_actual_balance_field')),
      '1000000',
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Selisih Rp 0 — audit selesai tanpa membuat transaksi adjustment.',
      ),
      findsOneWidget,
    );

    final auditSubmit = find.byKey(const Key('audit_submit_button'));
    await tester.ensureVisible(auditSubmit);
    await tester.pumpAndSettle();
    await tester.tap(auditSubmit);
    await tester.pumpAndSettle();

    expect(repo.lastActualAuditBalance, 1000000);
    expect(repo.lastRecordToLastMonth, isFalse);
    expect(find.byKey(const Key('monthly_audit_banner')), findsNothing);

    // Pay upcoming bill
    final payBtn = find.byKey(const Key('pay_bill_button_sub-1'));
    await tester.scrollUntilVisible(payBtn, 250);
    await tester.pumpAndSettle();
    await tester.tap(payBtn);
    await tester.pumpAndSettle();

    final paySubmit = find.byKey(const Key('pay_bill_submit_button'));
    await tester.ensureVisible(paySubmit);
    await tester.pumpAndSettle();
    await tester.tap(paySubmit);
    await tester.pumpAndSettle();

    expect(repo.lastPaidSubscriptionId, 'sub-1');
    await tester.scrollUntilVisible(find.text('Rp 1.150.000'), -250);
    expect(find.text('Rp 1.150.000'), findsOneWidget);
  });

  testWidgets(
    'renders billion-scale Dashboard amounts on narrow 360px phone without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeDashboardRepository()
        ..realBalance = 1500000000
        ..monthIncome = 25000000
        ..monthExpense = 12500000;

      await _pumpDashboard(tester, prefs: prefs, repo: repo);

      expect(find.text('Rp 1.500.000.000'), findsOneWidget);
      expect(find.text('Rp 25.000.000'), findsOneWidget);
      expect(find.text('Rp 12.500.000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
