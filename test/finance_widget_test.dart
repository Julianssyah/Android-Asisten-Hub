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

class _StubDashboardRepository implements DashboardRepository {
  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    return DashboardOverviewModel.fromJson(<String, dynamic>{
      'today': '2026-12-25',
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

class _FetchLedgerCall {
  const _FetchLedgerCall({
    required this.startIso,
    required this.endIso,
    required this.offset,
    this.type,
    this.accountId,
  });

  final String startIso;
  final String endIso;
  final int offset;
  final TransactionType? type;
  final String? accountId;
}

class _FakeFinanceRepository implements FinanceRepository {
  _FakeFinanceRepository({
    List<AccountBalanceModel>? initialAccounts,
    List<TransactionModel>? initialTransactions,
  }) : accounts =
           initialAccounts ??
           <AccountBalanceModel>[
             const AccountBalanceModel(
               id: 'acc-1',
               kind: AccountKind.bank,
               name: 'BCA',
               balance: 1000000,
               movementCount: 3,
             ),
             const AccountBalanceModel(
               id: 'acc-2',
               kind: AccountKind.cash,
               name: 'Dompet',
               balance: 500000,
               movementCount: 2,
             ),
           ],
       transactions =
           initialTransactions ??
           <TransactionModel>[
             TransactionModel(
               id: 'tx-1',
               type: TransactionType.income,
               title: 'Gaji Bulanan',
               category: 'Gaji / Kerja',
               amount: 2000000,
               items: const <TransactionItemModel>[],
               sourceMethod: 'manual',
               accountId: 'acc-1',
               transactionDateWib: DateTime(2026, 12, 24, 9, 0),
             ),
             TransactionModel(
               id: 'tx-2',
               type: TransactionType.expense,
               title: 'Makan Siang',
               category: 'Makanan & Minuman',
               amount: 50000,
               items: const <TransactionItemModel>[],
               sourceMethod: 'manual',
               accountId: 'acc-2',
               transactionDateWib: DateTime(2026, 12, 24, 12, 30),
             ),
           ];

  final List<AccountBalanceModel> accounts;
  final List<TransactionModel> transactions;
  final List<_FetchLedgerCall> fetchLedgerCalls = <_FetchLedgerCall>[];

  bool shouldThrowInsufficientBalance = false;
  Map<String, dynamic>? lastCreatedTx;
  Map<String, dynamic>? lastUpdatedTx;

  int get _totalBalance =>
      accounts.fold<int>(0, (sum, acc) => sum + acc.balance);

  @override
  Future<AccountsSnapshot> fetchAccounts() async {
    return AccountsSnapshot(
      accounts: List<AccountBalanceModel>.from(accounts),
      totalBalance: _totalBalance,
    );
  }

  @override
  Future<void> createAccount({
    required AccountKind kind,
    required String name,
    required int openingBalance,
  }) async {
    final newAcc = AccountBalanceModel(
      id: 'acc-${accounts.length + 1}',
      kind: kind,
      name: name,
      balance: openingBalance,
      movementCount: 0,
    );
    accounts.add(newAcc);
  }

  @override
  Future<void> renameAccount({required String id, required String name}) async {
    final idx = accounts.indexWhere((a) => a.id == id);
    if (idx >= 0) {
      final old = accounts[idx];
      accounts[idx] = AccountBalanceModel(
        id: old.id,
        kind: old.kind,
        name: name,
        balance: old.balance,
        movementCount: old.movementCount,
      );
    }
  }

  @override
  Future<void> deleteAccount(String id) async {
    accounts.removeWhere((a) => a.id == id);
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
    fetchLedgerCalls.add(
      _FetchLedgerCall(
        startIso: startIso,
        endIso: endIso,
        offset: offset,
        type: type,
        accountId: accountId,
      ),
    );

    final filtered = transactions
        .where((tx) {
          if (type != null && tx.type != type) return false;
          if (accountId != null &&
              tx.accountId != accountId &&
              tx.toAccountId != accountId) {
            return false;
          }
          return true;
        })
        .toList(growable: false);

    final endIdx = (offset + limit) > filtered.length
        ? filtered.length
        : offset + limit;
    final slice = offset >= filtered.length
        ? const <TransactionModel>[]
        : filtered.sublist(offset, endIdx);

    var periodIncome = 0;
    var periodExpense = 0;
    var periodAdjustment = 0;
    for (final tx in filtered) {
      if (tx.type == TransactionType.income) periodIncome += tx.amount;
      if (tx.type == TransactionType.expense) periodExpense += tx.amount;
      if (tx.type == TransactionType.adjustment) periodAdjustment += tx.amount;
    }

    return LedgerPage(
      items: slice,
      totalCount: filtered.length,
      limit: limit,
      offset: offset,
      hasMore: endIdx < filtered.length,
      summary: PeriodSummary(
        income: periodIncome,
        expense: periodExpense,
        adjustment: periodAdjustment,
      ),
      realBalance: _totalBalance,
      totalTransactions: transactions.length,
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
    if (shouldThrowInsufficientBalance) {
      throw const AppApiException(
        statusCode: 400,
        errorCode: 'INSUFFICIENT_BALANCE',
        message: 'Maaf, saldo di tempat ini tidak mencukupi.',
      );
    }

    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;

    lastCreatedTx = <String, dynamic>{
      'type': type.value,
      'title': title,
      'category': category,
      'amount': amount,
      'account_id': accountId,
      'to_account_id': toAccountId,
      'transaction_date': transactionDateIso,
      'real_balance_snapshot': realBalanceSnapshot,
      'items': items?.map((e) => e.toJson()).toList(growable: false),
      'extra_fee': extraFee ?? 0,
      'discount_amount': discountAmount ?? 0,
      'source_method': sourceMethod,
      'note': effectiveNote,
    };

    transactions.insert(
      0,
      TransactionModel(
        id: 'tx-${transactions.length + 1}',
        type: type,
        title: title,
        category: category,
        amount: amount,
        note: effectiveNote,
        items: items ?? const <TransactionItemModel>[],
        extraFee: extraFee ?? 0,
        discountAmount: discountAmount ?? 0,
        sourceMethod: sourceMethod,
        realBalanceSnapshot: realBalanceSnapshot,
        accountId: accountId,
        toAccountId: toAccountId,
        transactionDateWib:
            DateWibFormatter.parseTimestampToWib(transactionDateIso) ??
            DateTime(2026, 12, 25, 8, 0),
      ),
    );

    final idx = accounts.indexWhere((a) => a.id == accountId);
    if (idx >= 0) {
      final acc = accounts[idx];
      final delta = type == TransactionType.income
          ? amount
          : type == TransactionType.expense
          ? -amount
          : type == TransactionType.adjustment
          ? amount
          : 0;
      accounts[idx] = AccountBalanceModel(
        id: acc.id,
        kind: acc.kind,
        name: acc.name,
        balance: acc.balance + delta,
        movementCount: acc.movementCount + 1,
      );
    }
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
  }) async {
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;
    lastUpdatedTx = <String, dynamic>{
      'id': id,
      'title': title,
      'category': category,
      'amount': amount,
      'account_id': accountId,
      'transaction_date': transactionDateIso,
      'items': items?.map((e) => e.toJson()).toList(growable: false),
      'extra_fee': extraFee,
      'discount_amount': discountAmount,
      'note': effectiveNote,
    };
  }

  @override
  Future<void> deleteTransaction(String id) async {
    transactions.removeWhere((t) => t.id == id);
  }

  @override
  Future<MonthlyAuditModel> fetchMonthlyAudit({String? periodMonth}) async {
    return MonthlyAuditModel(
      periodMonth: periodMonth ?? '2026-12',
      status: MonthlyAuditStatus.completed,
      schemaReady: true,
    );
  }
}

Future<void> _pumpFinanceTab(
  WidgetTester tester, {
  required SharedPreferences prefs,
  required _FakeFinanceRepository repo,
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
        authServiceProvider.overrideWithValue(_FakeAuthService()),
        dashboardRepositoryProvider.overrideWithValue(
          _StubDashboardRepository(),
        ),
        financeRepositoryProvider.overrideWithValue(repo),
      ],
      child: const AsistenHubApp(useGoogleFonts: false),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Keuangan'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  testWidgets(
    'Finance renders overview, period filters, accounts, ledger, creates income, handles transfer/insufficient errors, deletes tx, and adds account',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeFinanceRepository();

      await _pumpFinanceTab(tester, prefs: prefs, repo: repo);

      // (a) Real balance, period metrics, account cards, ledger tiles
      expect(
        tester.widget<Text>(find.byKey(const Key('finance_real_balance'))).data,
        'Rp 1.500.000',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('finance_period_income')))
            .data,
        'Rp 2.000.000',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('finance_period_expense')))
            .data,
        'Rp 50.000',
      );
      expect(find.byKey(const Key('account_card_acc-1')), findsOneWidget);
      expect(find.byKey(const Key('account_card_acc-2')), findsOneWidget);

      final mainScroll = find.descendant(
        of: find.byKey(const Key('finance_ledger_listview')),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('ledger_tile_tx-1')),
        200,
        scrollable: mainScroll,
      );
      expect(find.byKey(const Key('ledger_tile_tx-1')), findsOneWidget);

      // (b) Tapping period_chip_today re-fetches with today's bounds
      final todayChip = find.byKey(const Key('period_chip_today'));
      await tester.scrollUntilVisible(todayChip, -250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(todayChip);
      await tester.pumpAndSettle();

      final todayStr = DateWibFormatter.todayDateString();
      expect(repo.fetchLedgerCalls.last.startIso, '${todayStr}T00:00:00+07:00');

      // (c) Create an income transaction via form
      final addTxBtn = find.byKey(const Key('finance_add_tx_button'));
      await tester.scrollUntilVisible(addTxBtn, -250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(addTxBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pemasukan').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('tx_form_title_field')),
        'Bonus Proyek',
      );
      await tester.enterText(
        find.byKey(const Key('tx_form_amount_field')),
        '250000',
      );

      final submitBtn = find.byKey(const Key('tx_form_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(repo.lastCreatedTx?['type'], 'income');
      expect(repo.lastCreatedTx?['amount'], 250000);
      expect(
        tester.widget<Text>(find.byKey(const Key('finance_real_balance'))).data,
        'Rp 1.750.000',
      );

      // (d) & (e) Transfer error & INSUFFICIENT_BALANCE keep sheet open with message
      await tester.tap(addTxBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pengeluaran').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('tx_form_title_field')),
        'Belanja Besar',
      );
      await tester.enterText(
        find.byKey(const Key('tx_form_amount_field')),
        '9999999',
      );
      repo.shouldThrowInsufficientBalance = true;
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Maaf, saldo pada akun yang dipilih tidak mencukupi.'),
        findsOneWidget,
      );
      expect(submitBtn, findsOneWidget);

      // Also verify same-account transfer inline validation
      repo.shouldThrowInsufficientBalance = false;
      await tester.ensureVisible(find.text('Transfer').last);
      await tester.tap(find.text('Transfer').last);
      await tester.pumpAndSettle();

      // Switch target account to match source account (acc-1)
      final targetDropdown = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String?> &&
            (w.key! as ValueKey<String?>).value.toString().startsWith(
              'account_dropdown_Akun Tujuan_',
            ),
      );
      await tester.ensureVisible(targetDropdown);
      await tester.tap(targetDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('BCA (Bank)').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Akun tujuan harus berbeda dengan akun sumber.'),
        findsOneWidget,
      );

      // Close form sheet (scroll back up inside the modal sheet so the close icon hits)
      final closeBtn = find.byTooltip('Tutup');
      await tester.ensureVisible(closeBtn);
      await tester.pumpAndSettle();
      await tester.tap(closeBtn);
      await tester.pumpAndSettle();

      // (f) Delete a transaction via detail sheet -> confirm
      final tx2Tile = find.byKey(const Key('ledger_tile_tx-2'));
      await tester.scrollUntilVisible(tx2Tile, 250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(tx2Tile);
      await tester.pumpAndSettle();

      final deleteBtn = find.byKey(const Key('tx_detail_delete_button'));
      await tester.ensureVisible(deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tx_delete_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ledger_tile_tx-2')), findsNothing);

      // (g) Create an account via add_account_card
      final addAccCard = find.byKey(const Key('add_account_card'));
      await tester.scrollUntilVisible(addAccCard, -250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(addAccCard);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('account_form_name_field')),
        'GoPay',
      );
      await tester.enterText(
        find.byKey(const Key('account_form_opening_field')),
        '150000',
      );
      final accSubmit = find.byKey(const Key('account_form_submit_button'));
      await tester.ensureVisible(accSubmit);
      await tester.tap(accSubmit);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('account_card_acc-3')), findsOneWidget);
    },
  );

  testWidgets(
    'supports ledger pagination with 60 transactions (load more at offset 50)',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final manyTxs = List<TransactionModel>.generate(
        60,
        (i) => TransactionModel(
          id: 'tx-p-$i',
          type: TransactionType.expense,
          title: 'Transaksi #$i',
          category: 'Makanan & Minuman',
          amount: 10000,
          items: const <TransactionItemModel>[],
          sourceMethod: 'manual',
          accountId: 'acc-1',
          transactionDateWib: DateTime(
            2026,
            12,
            24,
            10,
            0,
          ).subtract(Duration(minutes: i)),
        ),
      );
      final repo = _FakeFinanceRepository(initialTransactions: manyTxs);

      await _pumpFinanceTab(tester, prefs: prefs, repo: repo);

      expect(repo.fetchLedgerCalls.first.offset, 0);

      final mainScroll = find.descendant(
        of: find.byKey(const Key('finance_ledger_listview')),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      final loadMoreBtn = find.byKey(const Key('ledger_load_more_button'));
      final lastTx = find.byKey(const Key('ledger_tile_tx-p-59'));
      for (var i = 0; i < 30; i++) {
        if (loadMoreBtn.evaluate().isNotEmpty ||
            repo.fetchLedgerCalls.any((c) => c.offset == 50)) {
          break;
        }
        await tester.drag(mainScroll, const Offset(0, -500));
        await tester.pumpAndSettle();
      }

      // Auto-scroll listener may have already triggered loadMore() when reaching bottom,
      // or tapping loadMoreBtn triggers offset 50.
      if (loadMoreBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(loadMoreBtn);
        await tester.tap(loadMoreBtn);
        await tester.pumpAndSettle();
      }

      expect(repo.fetchLedgerCalls.any((c) => c.offset == 50), isTrue);
      await tester.scrollUntilVisible(lastTx, 500, scrollable: mainScroll);
      expect(lastTx, findsOneWidget);
    },
  );

  testWidgets(
    'renders million/billion Finance figures on narrow 360px phone, supports compact toggle, and formats thousand dots on input',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final bigAccounts = <AccountBalanceModel>[
        const AccountBalanceModel(
          id: 'acc-1',
          kind: AccountKind.bank,
          name: 'BCA Prioritas Utama',
          balance: 1500000000,
          movementCount: 10,
        ),
        const AccountBalanceModel(
          id: 'acc-2',
          kind: AccountKind.ewallet,
          name: 'GoPay',
          balance: 15000000,
          movementCount: 4,
        ),
      ];
      final bigTxs = <TransactionModel>[
        TransactionModel(
          id: 'tx-big-1',
          type: TransactionType.income,
          title: 'Pembayaran Proyek Besar Perusahaan',
          category: 'Gaji / Kerja',
          amount: 25000000,
          items: const <TransactionItemModel>[],
          sourceMethod: 'manual',
          accountId: 'acc-1',
          transactionDateWib: DateTime(2026, 12, 24, 9, 0),
        ),
        TransactionModel(
          id: 'tx-big-2',
          type: TransactionType.expense,
          title: 'Pembelian Peralatan Kerja',
          category: 'Shopping',
          amount: 12500000,
          items: const <TransactionItemModel>[],
          sourceMethod: 'manual',
          accountId: 'acc-2',
          transactionDateWib: DateTime(2026, 12, 24, 14, 0),
        ),
      ];

      final repo = _FakeFinanceRepository(
        initialAccounts: bigAccounts,
        initialTransactions: bigTxs,
      );

      await _pumpFinanceTab(tester, prefs: prefs, repo: repo);

      // Full figures render without overflow on 360px viewport
      expect(find.text('Rp 1.515.000.000'), findsOneWidget);
      expect(find.text('Rp 25.000.000'), findsOneWidget);
      expect(find.text('Rp 12.500.000'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Compact mode (`Penuh` -> `Ringkas (jt)`)
      await tester.tap(find.byKey(const Key('compact_currency_toggle')));
      await tester.pumpAndSettle();

      expect(find.text('Rp 1,52 M'), findsOneWidget);
      expect(find.text('Rp 25 jt'), findsOneWidget);
      expect(find.text('Rp 12,5 jt'), findsOneWidget);

      // Detail sheet always preserves exact precision
      final mainScroll = find.descendant(
        of: find.byKey(const Key('finance_ledger_listview')),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      final txTile = find.byKey(const Key('ledger_tile_tx-big-1'));
      await tester.scrollUntilVisible(txTile, 250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      expect(find.text('+Rp 25 jt'), findsOneWidget);
      await tester.tap(txTile);
      await tester.pumpAndSettle();

      expect(find.text('+Rp 25.000.000'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();

      // Form input formats live with thousand dots (`10000000` -> `10.000.000`)
      await tester.scrollUntilVisible(
        find.byKey(const Key('finance_add_tx_button')),
        -300,
        scrollable: mainScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('finance_add_tx_button')));
      await tester.pumpAndSettle();

      final amountField = find.byKey(const Key('tx_form_amount_field'));
      await tester.enterText(amountField, '10000000');
      await tester.pumpAndSettle();
      expect(find.text('10.000.000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'adjustment in TransactionFormSheet & AccountActionsSheet accepts real balance directly, computes difference, and supports recording to last month',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FakeFinanceRepository();

      await _pumpFinanceTab(tester, prefs: prefs, repo: repo);

      // 1. Open TransactionFormSheet -> switch to Penyesuaian
      await tester.tap(find.byKey(const Key('finance_add_tx_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Penyesuaian').last);
      await tester.pumpAndSettle();

      // Shows system balance of default account (acc-1 BCA = Rp 1.000.000)
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_system_balance'))).data,
        'Rp 1.000.000',
      );

      // Zero difference rejects submission cleanly
      final actualField = find.byKey(const Key('tx_form_actual_balance_field'));
      await tester.enterText(actualField, '1000000');
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_adjustment_diff'))).data,
        'Rp 0',
      );

      final submitBtn = find.byKey(const Key('tx_form_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();
      expect(repo.lastCreatedTx, isNull);
      expect(
        find.text('Selisih Rp 0 — saldo riil sudah sama dengan saldo sistem.'),
        findsOneWidget,
      );

      // Type actual balance 920.000 -> difference -Rp 80.000 + check "Catat ke akhir bulan lalu"
      await tester.enterText(actualField, '920000');
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_adjustment_diff'))).data,
        '-Rp 80.000',
      );

      final lastMonthCheckbox = find.byKey(
        const Key('tx_form_record_last_month_checkbox'),
      );
      await tester.ensureVisible(lastMonthCheckbox);
      await tester.tap(lastMonthCheckbox);
      await tester.pumpAndSettle();

      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(repo.lastCreatedTx?['type'], 'adjustment');
      expect(repo.lastCreatedTx?['amount'], -80000);
      expect(repo.lastCreatedTx?['real_balance_snapshot'], 920000);
      expect(
        repo.lastCreatedTx?['transaction_date'],
        DateWibFormatter.lastDayOfPreviousMonthWibIso(
          DateWibFormatter.currentPeriodMonth(),
        ),
      );
      expect(repo.lastCreatedTx?['category'], 'Penyesuaian Kondisi Uang');

      // 2. Open AccountActionsSheet for Dompet (acc-2 = Rp 500.000) -> Sesuaikan Saldo
      final mainScroll = find.descendant(
        of: find.byKey(const Key('finance_ledger_listview')),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      final acc2Card = find.byKey(const Key('account_card_acc-2'));
      await tester.scrollUntilVisible(acc2Card, 200, scrollable: mainScroll);
      await tester.ensureVisible(acc2Card);
      await tester.pumpAndSettle();
      await tester.tap(acc2Card);
      await tester.pumpAndSettle();

      final adjustAction = find.byKey(const Key('account_action_adjust'));
      await tester.ensureVisible(adjustAction);
      await tester.tap(adjustAction);
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_system_balance'))).data,
        'Rp 500.000',
      );
      await tester.enterText(
        find.byKey(const Key('tx_form_actual_balance_field')),
        '550000',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_adjustment_diff'))).data,
        '+Rp 50.000',
      );

      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(repo.lastCreatedTx?['account_id'], 'acc-2');
      expect(repo.lastCreatedTx?['amount'], 50000);
      expect(repo.lastCreatedTx?['real_balance_snapshot'], 550000);

      // 3. Edit the newly created adjustment transaction (acc-2 is now 550.000, old adjustment was +50.000,
      //    so pre-adjustment system balance is 500.000). Changing real balance to 530.000 yields +30.000.
      final latestAdjTile = find.byKey(const Key('ledger_tile_tx-4'));
      await tester.scrollUntilVisible(latestAdjTile, 250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(latestAdjTile);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tx_detail_edit_button')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_system_balance'))).data,
        'Rp 500.000',
      );
      await tester.enterText(
        find.byKey(const Key('tx_form_actual_balance_field')),
        '530000',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_adjustment_diff'))).data,
        '+Rp 30.000',
      );

      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(repo.lastUpdatedTx?['id'], 'tx-4');
      expect(repo.lastUpdatedTx?['amount'], 30000);
    },
  );

  testWidgets(
    'manual TransactionFormSheet supports items, extra_fee, discount_amount without duplicating note, and TransactionDetailSheet renders single clean breakdown',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final legacyTx = TransactionModel(
        id: 'tx-legacy-ui',
        type: TransactionType.expense,
        title: 'Ngopi Sore',
        category: 'Makanan & Minuman',
        amount: 21000,
        note:
            'Kopi Susu (2x Rp 10.000 = Rp 20.000), Biaya/Pajak: Rp 3.000, Diskon: Rp 2.000, Catatan: Meja pojok',
        items: const <TransactionItemModel>[],
        sourceMethod: 'manual',
        accountId: 'acc-1',
        transactionDateWib: DateTime(2026, 12, 24, 15, 0),
      );
      final repo = _FakeFinanceRepository(
        initialTransactions: <TransactionModel>[legacyTx],
      );

      await _pumpFinanceTab(tester, prefs: prefs, repo: repo);

      // 1. Inspect legacy combined note transaction in Detail Sheet -> shows structured card + clean pure note once
      final mainScroll = find.descendant(
        of: find.byKey(const Key('finance_ledger_listview')),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      final legacyTile = find.byKey(const Key('ledger_tile_tx-legacy-ui'));
      await tester.scrollUntilVisible(legacyTile, 250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(legacyTile);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tx_detail_breakdown_card')), findsOneWidget);
      expect(find.text('Kopi Susu ×2'), findsOneWidget);
      expect(find.text('Meja pojok'), findsOneWidget);
      expect(find.textContaining('Biaya/Pajak:'), findsNothing);
      expect(find.text('+Rp 3.000'), findsOneWidget);
      expect(find.text('-Rp 2.000'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Tutup'));
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();

      // 2. Create a manual expense with item + extra_fee + discount_amount + pure note
      final addBtn = find.byKey(const Key('finance_add_tx_button'));
      await tester.scrollUntilVisible(addBtn, -250, scrollable: mainScroll);
      await tester.pumpAndSettle();
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('tx_form_title_field')),
        'Belanja Alat',
      );
      final toggleBreakdown = find.byKey(
        const Key('tx_toggle_breakdown_button'),
      );
      await tester.ensureVisible(toggleBreakdown);
      await tester.tap(toggleBreakdown);
      await tester.pumpAndSettle();

      final addItemBtn = find.byKey(const Key('tx_add_item_button'));
      await tester.ensureVisible(addItemBtn);
      await tester.tap(addItemBtn);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('tx_item_name_0')), 'Pulpen');
      await tester.enterText(find.byKey(const Key('tx_item_qty_0')), '2');
      await tester.enterText(find.byKey(const Key('tx_item_price_0')), '10000');
      await tester.enterText(
        find.byKey(const Key('tx_extra_fee_field')),
        '2000',
      );
      await tester.enterText(
        find.byKey(const Key('tx_discount_field')),
        '1000',
      );
      await tester.enterText(
        find.byKey(const Key('tx_form_note_field')),
        'Untuk kantor',
      );
      await tester.pumpAndSettle();

      // Computed total = 10.000 + 2.000 - 1.000 = 11.000
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_form_computed_total'))).data,
        'Rp 11.000',
      );

      final submitBtn = find.byKey(const Key('tx_form_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(repo.lastCreatedTx?['source_method'], 'manual');
      expect(repo.lastCreatedTx?['amount'], 11000);
      expect(repo.lastCreatedTx?['extra_fee'], 2000);
      expect(repo.lastCreatedTx?['discount_amount'], 1000);
      expect(repo.lastCreatedTx?['note'], 'Untuk kantor');
      expect((repo.lastCreatedTx?['items'] as List<dynamic>).length, 1);
    },
  );
}
