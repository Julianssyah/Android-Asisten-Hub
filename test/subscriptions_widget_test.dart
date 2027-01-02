import 'package:asisten_pribadi/core/config/app_providers.dart';
import 'package:asisten_pribadi/core/config/env_config.dart';
import 'package:asisten_pribadi/core/config/supabase_config.dart';
import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/l10n/app_locale.dart';
import 'package:asisten_pribadi/core/utils/date_wib_formatter.dart';
import 'package:asisten_pribadi/data/models/account_balance_model.dart';
import 'package:asisten_pribadi/data/models/accounts_snapshot.dart';
import 'package:asisten_pribadi/data/models/dashboard_overview_model.dart';
import 'package:asisten_pribadi/data/models/ledger_page_model.dart';
import 'package:asisten_pribadi/data/models/monthly_audit_model.dart';
import 'package:asisten_pribadi/data/models/subscription_model.dart';
import 'package:asisten_pribadi/data/models/subscription_payment_model.dart';
import 'package:asisten_pribadi/data/models/transaction_model.dart';
import 'package:asisten_pribadi/data/repositories/dashboard_repository.dart';
import 'package:asisten_pribadi/data/repositories/finance_repository.dart';
import 'package:asisten_pribadi/data/repositories/subscriptions_repository.dart';
import 'package:asisten_pribadi/data/services/auth_service.dart';
import 'package:asisten_pribadi/features/auth/providers/auth_provider.dart';
import 'package:asisten_pribadi/features/dashboard/providers/dashboard_provider.dart';
import 'package:asisten_pribadi/features/finance/providers/finance_providers.dart';
import 'package:asisten_pribadi/features/finance/providers/subscriptions_providers.dart';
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
  String? lastPaidSubId;
  int? lastPaidAmount;

  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    return DashboardOverviewModel.fromJson(<String, dynamic>{
      'today': '2026-12-25',
      'period_month': '2026-12',
      'finance': <String, dynamic>{
        'real_balance': 2000000,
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
  }) async {
    lastPaidSubId = subscriptionId;
    lastPaidAmount = paidAmount;
  }

  @override
  Future<void> toggleTodoDone({
    required String todoId,
    required bool isDone,
  }) async {}
}

class _StubFinanceRepo implements FinanceRepository {
  @override
  Future<AccountsSnapshot> fetchAccounts() async {
    return const AccountsSnapshot(
      accounts: <AccountBalanceModel>[
        AccountBalanceModel(
          id: 'acc-1',
          kind: AccountKind.bank,
          name: 'BCA',
          balance: 2000000,
          movementCount: 1,
        ),
      ],
      totalBalance: 2000000,
    );
  }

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
      realBalance: 2000000,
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
      status: MonthlyAuditStatus.completed,
      schemaReady: true,
    );
  }
}

class _FakeSubscriptionsRepository implements SubscriptionsRepository {
  final List<SubscriptionModel> subs = <SubscriptionModel>[
    const SubscriptionModel(
      id: 'sub-1',
      name: 'Netflix',
      amount: 186000,
      category: 'Hiburan',
      defaultAccountId: 'acc-1',
      billingCycle: BillingCycle.monthly,
      nextDueDate: '2026-12-27',
      remindDaysBefore: 3,
      isActive: true,
      daysUntilDue: 2,
    ),
  ];

  final List<SubscriptionPaymentModel> payments = <SubscriptionPaymentModel>[
    SubscriptionPaymentModel(
      id: 'pay-1',
      subscriptionId: 'sub-1',
      transactionId: 'tx-p1',
      dueDate: '2026-11-27',
      paidAmount: 186000,
      paidAtWib: DateTime(2026, 11, 27, 9, 0),
    ),
  ];

  @override
  Future<SubscriptionsSnapshot> fetchSubscriptions({
    String? todayWib,
    bool includePayments = true,
  }) async {
    return SubscriptionsSnapshot(
      today: todayWib ?? '2026-12-25',
      items: List<SubscriptionModel>.unmodifiable(subs),
      recentPayments: List<SubscriptionPaymentModel>.unmodifiable(payments),
    );
  }

  @override
  Future<void> createSubscription({
    required String name,
    required int amount,
    required String category,
    String? defaultAccountId,
    required BillingCycle billingCycle,
    required String nextDueDate,
    required int remindDaysBefore,
    required bool isActive,
    String? note,
  }) async {
    subs.add(
      SubscriptionModel(
        id: 'sub-${subs.length + 1}',
        name: name.trim(),
        amount: amount,
        category: category,
        defaultAccountId: defaultAccountId,
        billingCycle: billingCycle,
        nextDueDate: nextDueDate,
        remindDaysBefore: remindDaysBefore,
        isActive: isActive,
        note: note,
        daysUntilDue: 7,
      ),
    );
  }

  @override
  Future<void> updateSubscription({
    required String id,
    String? name,
    int? amount,
    String? category,
    String? defaultAccountId,
    bool clearDefaultAccount = false,
    BillingCycle? billingCycle,
    String? nextDueDate,
    int? remindDaysBefore,
    bool? isActive,
    String? note,
    bool clearNote = false,
  }) async {
    final idx = subs.indexWhere((s) => s.id == id);
    if (idx >= 0) {
      final old = subs[idx];
      subs[idx] = SubscriptionModel(
        id: old.id,
        name: name?.trim() ?? old.name,
        amount: amount ?? old.amount,
        category: category ?? old.category,
        defaultAccountId: clearDefaultAccount
            ? null
            : (defaultAccountId ?? old.defaultAccountId),
        billingCycle: billingCycle ?? old.billingCycle,
        nextDueDate: nextDueDate ?? old.nextDueDate,
        remindDaysBefore: remindDaysBefore ?? old.remindDaysBefore,
        isActive: isActive ?? old.isActive,
        note: clearNote ? null : (note ?? old.note),
        daysUntilDue: old.daysUntilDue,
      );
    }
  }

  @override
  Future<void> deleteSubscription(String id) async {
    subs.removeWhere((s) => s.id == id);
  }
}

void main() {
  setUpAll(() async {
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  testWidgets(
    'Subscriptions screen creates, toggles active, pays 1-click, and deletes recurring bills',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final dashRepo = _FakeDashboardRepository();
      final subsRepo = _FakeSubscriptionsRepository();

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
            dashboardRepositoryProvider.overrideWithValue(dashRepo),
            financeRepositoryProvider.overrideWithValue(_StubFinanceRepo()),
            subscriptionsRepositoryProvider.overrideWithValue(subsRepo),
          ],
          child: const AsistenHubApp(useGoogleFonts: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Keuangan'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('finance_open_subscriptions_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('subscription_card_sub-1')), findsOneWidget);
      expect(find.text('Netflix'), findsWidgets);

      // Add a new bill
      await tester.tap(find.byKey(const Key('subscriptions_add_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('sub_form_name_field')),
        'Spotify Duo',
      );
      await tester.enterText(
        find.byKey(const Key('sub_form_amount_field')),
        '79000',
      );
      final subSubmit = find.byKey(const Key('sub_form_submit_button'));
      await tester.ensureVisible(subSubmit);
      await tester.tap(subSubmit);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('subscription_card_sub-2')), findsOneWidget);
      expect(find.text('Spotify Duo'), findsOneWidget);

      // 1-click Pay Netflix
      await tester.tap(find.byKey(const Key('sub_pay_button_sub-1')));
      await tester.pumpAndSettle();
      final paySubmit = find.byKey(const Key('pay_bill_submit_button'));
      await tester.ensureVisible(paySubmit);
      await tester.tap(paySubmit);
      await tester.pumpAndSettle();

      expect(dashRepo.lastPaidSubId, 'sub-1');
      expect(dashRepo.lastPaidAmount, 186000);

      // Toggle Spotify inactive -> Pay button hides
      await tester.tap(find.byKey(const Key('sub_active_switch_sub-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sub_pay_button_sub-2')), findsNothing);

      // Delete Spotify
      await tester.tap(find.byKey(const Key('sub_delete_button_sub-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sub_delete_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('subscription_card_sub-2')), findsNothing);
    },
  );
}
