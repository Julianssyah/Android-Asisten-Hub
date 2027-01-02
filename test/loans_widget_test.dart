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
import 'package:asisten_pribadi/data/models/loan_model.dart';
import 'package:asisten_pribadi/data/models/monthly_audit_model.dart';
import 'package:asisten_pribadi/data/models/transaction_model.dart';
import 'package:asisten_pribadi/data/repositories/dashboard_repository.dart';
import 'package:asisten_pribadi/data/repositories/finance_repository.dart';
import 'package:asisten_pribadi/data/repositories/loans_repository.dart';
import 'package:asisten_pribadi/data/services/auth_service.dart';
import 'package:asisten_pribadi/features/auth/providers/auth_provider.dart';
import 'package:asisten_pribadi/features/dashboard/providers/dashboard_provider.dart';
import 'package:asisten_pribadi/features/finance/providers/finance_providers.dart';
import 'package:asisten_pribadi/features/finance/providers/loans_providers.dart';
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

class _StubDashboardRepository implements DashboardRepository {
  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    return DashboardOverviewModel.fromJson(<String, dynamic>{
      'today': '2026-12-25',
      'period_month': '2026-12',
      'finance': <String, dynamic>{
        'real_balance': 1000000,
        'total_transactions': 1,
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

class _StubFinanceRepo implements FinanceRepository {
  @override
  Future<AccountsSnapshot> fetchAccounts() async {
    return const AccountsSnapshot(
      accounts: <AccountBalanceModel>[
        AccountBalanceModel(
          id: 'acc-1',
          kind: AccountKind.bank,
          name: 'BCA',
          balance: 1000000,
          movementCount: 1,
        ),
      ],
      totalBalance: 1000000,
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
    return LedgerPage(
      items: <TransactionModel>[
        TransactionModel(
          id: 'tx-loan-1',
          type: TransactionType.loanOut,
          title: 'Pinjaman ke Budi',
          category: 'Pinjaman Keluar',
          amount: 500000,
          items: const <TransactionItemModel>[],
          sourceMethod: 'manual',
          accountId: 'acc-1',
          loanId: 'loan-1',
          transactionDateWib: DateTime(2026, 12, 24, 10, 0),
        ),
      ],
      totalCount: 1,
      limit: limit,
      offset: offset,
      hasMore: false,
      summary: const PeriodSummary(income: 0, expense: 0, adjustment: 0),
      realBalance: 1000000,
      totalTransactions: 1,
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

class _FakeLoansRepository implements LoansRepository {
  final List<FinanceLoanModel> loans = <FinanceLoanModel>[
    FinanceLoanModel(
      id: 'loan-1',
      direction: LoanDirection.receivable,
      fundingMode: PayableFundingMode.account,
      borrowerName: 'Budi',
      principalAmount: 500000,
      paidAmount: 200000,
      remainingAmount: 300000,
      status: LoanStatus.hutang,
      loanDateWib: DateTime(2026, 12, 20, 10, 0),
      accountId: 'acc-1',
      mutations: <LoanMutationModel>[
        LoanMutationModel(
          id: 'tx-rep-1',
          type: TransactionType.loanRepayment,
          amount: 200000,
          accountId: 'acc-1',
          transactionDateWib: DateTime(2026, 12, 22, 12, 0),
        ),
        LoanMutationModel(
          id: 'tx-out-1',
          type: TransactionType.loanOut,
          amount: 500000,
          accountId: 'acc-1',
          transactionDateWib: DateTime(2026, 12, 20, 10, 0),
        ),
      ],
    ),
  ];

  bool simulateServerOverpayment = false;

  @override
  Future<LoansOverviewSnapshot> fetchLoans({LoanDirection? direction}) async {
    final filtered = direction == null
        ? loans
        : loans.where((l) => l.direction == direction).toList(growable: false);

    LoansSummary summarize(Iterable<FinanceLoanModel> rows) {
      var principal = 0;
      var paid = 0;
      var remaining = 0;
      var active = 0;
      var settled = 0;
      for (final r in rows) {
        principal += r.principalAmount;
        paid += r.paidAmount;
        remaining += r.remainingAmount;
        if (r.isSettled) {
          settled += 1;
        } else {
          active += 1;
        }
      }
      return LoansSummary(
        totalPrincipal: principal,
        totalPaid: paid,
        totalRemaining: remaining,
        activeCount: active,
        settledCount: settled,
      );
    }

    return LoansOverviewSnapshot(
      items: List<FinanceLoanModel>.unmodifiable(filtered),
      summary: summarize(filtered),
      receivableSummary: summarize(
        filtered.where((l) => l.direction == LoanDirection.receivable),
      ),
      payableSummary: summarize(
        filtered.where((l) => l.direction == LoanDirection.payable),
      ),
    );
  }

  @override
  Future<String> createLoan({
    required LoanDirection direction,
    required PayableFundingMode fundingMode,
    required String borrowerName,
    required int principalAmount,
    String? accountId,
    required String loanDateIso,
    String? dueDate,
    String? note,
  }) async {
    final id = 'loan-${loans.length + 1}';
    loans.insert(
      0,
      FinanceLoanModel(
        id: id,
        direction: direction,
        fundingMode: fundingMode,
        borrowerName: borrowerName.trim(),
        principalAmount: principalAmount,
        paidAmount: 0,
        remainingAmount: principalAmount,
        status: LoanStatus.hutang,
        loanDateWib:
            DateWibFormatter.parseTimestampToWib(loanDateIso) ??
            DateTime(2026, 12, 25, 10, 0),
        accountId: accountId,
        note: note,
        mutations: const <LoanMutationModel>[],
      ),
    );
    return id;
  }

  @override
  Future<void> updateLoan({
    required String id,
    required LoanDirection direction,
    required PayableFundingMode fundingMode,
    required String borrowerName,
    required int principalAmount,
    String? accountId,
    required String loanDateIso,
    String? dueDate,
    String? note,
  }) async {}

  @override
  Future<void> deleteLoan(String id) async {
    loans.removeWhere((l) => l.id == id);
  }

  @override
  Future<void> repayLoan({
    required String id,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    String? note,
  }) async {
    if (simulateServerOverpayment) {
      throw const AppApiException(
        statusCode: 400,
        errorCode: 'OVERPAYMENT',
        message: 'Nominal pembayaran melebihi sisa pinjaman.',
      );
    }
    final idx = loans.indexWhere((l) => l.id == id);
    if (idx >= 0) {
      final old = loans[idx];
      final nextPaid = old.paidAmount + amount;
      final nextRemaining = (old.principalAmount - nextPaid).clamp(
        0,
        old.principalAmount,
      );
      loans[idx] = FinanceLoanModel(
        id: old.id,
        direction: old.direction,
        fundingMode: old.fundingMode,
        borrowerName: old.borrowerName,
        principalAmount: old.principalAmount,
        paidAmount: nextPaid,
        remainingAmount: nextRemaining,
        status: nextRemaining == 0 ? LoanStatus.lunas : LoanStatus.hutang,
        loanDateWib: old.loanDateWib,
        accountId: old.accountId,
        mutations: old.mutations,
      );
    }
  }
}

void main() {
  setUpAll(() async {
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  testWidgets(
    'Loans screen opens from Finance & Ledger detail link, creates direct-cover payable, repays to Lunas, and deletes atomically',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final loansRepo = _FakeLoansRepository();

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
            dashboardRepositoryProvider.overrideWithValue(
              _StubDashboardRepository(),
            ),
            financeRepositoryProvider.overrideWithValue(_StubFinanceRepo()),
            loansRepositoryProvider.overrideWithValue(loansRepo),
          ],
          child: const AsistenHubApp(useGoogleFonts: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Keuangan'));
      await tester.pumpAndSettle();

      // Open via TransactionDetailSheet link on a loan_out ledger tile
      final mainScroll = find.descendant(
        of: find.byKey(const Key('finance_ledger_listview')),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      final txTile = find.byKey(const Key('ledger_tile_tx-loan-1'));
      await tester.scrollUntilVisible(txTile, 250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(txTile);
      await tester.pumpAndSettle();

      final openLoansFromDetail = find.byKey(
        const Key('tx_detail_open_loans_button'),
      );
      await tester.ensureVisible(openLoansFromDetail);
      await tester.tap(openLoansFromDetail);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('loan_card_loan-1')), findsOneWidget);
      expect(find.text('Budi'), findsOneWidget);
      expect(find.text('Rp 300.000'), findsWidgets);

      // Create direct_cover payable
      await tester.tap(find.byKey(const Key('loans_add_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hutang Saya').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Talangan Langsung'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('loan_form_borrower_field')),
        'Andi',
      );
      await tester.enterText(
        find.byKey(const Key('loan_form_principal_field')),
        '250000',
      );
      final submitLoanBtn = find.byKey(const Key('loan_form_submit_button'));
      await tester.ensureVisible(submitLoanBtn);
      await tester.tap(submitLoanBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('loan_card_loan-2')), findsOneWidget);
      expect(find.text('Andi'), findsOneWidget);

      // Repay Budi using "Lunasi Semua", verify backend OVERPAYMENT error stays inline first
      loansRepo.simulateServerOverpayment = true;
      await tester.tap(find.byKey(const Key('loan_repay_button_loan-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('repay_full_button')));
      await tester.pumpAndSettle();

      final repaySubmit = find.byKey(const Key('repay_submit_button'));
      await tester.ensureVisible(repaySubmit);
      await tester.tap(repaySubmit);
      await tester.pumpAndSettle();

      expect(
        find.text('Nominal pembayaran melebihi sisa pokok pinjaman.'),
        findsOneWidget,
      );

      loansRepo.simulateServerOverpayment = false;
      await tester.tap(repaySubmit);
      await tester.pumpAndSettle();

      expect(find.text('Lunas'), findsOneWidget);
      expect(find.byKey(const Key('loan_repay_button_loan-1')), findsNothing);

      // Delete Andi's loan via Detail sheet -> confirm
      await tester.tap(find.byKey(const Key('loan_card_loan-2')));
      await tester.pumpAndSettle();
      final delBtn = find.byKey(const Key('loan_detail_delete_button'));
      await tester.ensureVisible(delBtn);
      await tester.tap(delBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('loan_delete_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('loan_card_loan-2')), findsNothing);
    },
  );
}
