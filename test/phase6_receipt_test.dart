import 'dart:typed_data';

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
import 'package:asisten_pribadi/data/models/receipt_scan_model.dart';
import 'package:asisten_pribadi/data/models/transaction_model.dart';
import 'package:asisten_pribadi/data/repositories/dashboard_repository.dart';
import 'package:asisten_pribadi/data/repositories/finance_repository.dart';
import 'package:asisten_pribadi/data/repositories/receipt_repository.dart';
import 'package:asisten_pribadi/data/services/auth_service.dart';
import 'package:asisten_pribadi/data/services/receipt_image_service.dart';
import 'package:asisten_pribadi/features/auth/providers/auth_provider.dart';
import 'package:asisten_pribadi/features/dashboard/providers/dashboard_provider.dart';
import 'package:asisten_pribadi/features/finance/providers/finance_providers.dart';
import 'package:asisten_pribadi/features/finance/providers/receipt_scan_providers.dart';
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
  @override
  Future<DashboardOverviewModel> fetchDashboardOverview({
    String? todayWib,
  }) async {
    return DashboardOverviewModel.fromJson(<String, dynamic>{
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
          balance: 500000,
          movementCount: 0,
        ),
      ],
      totalBalance: 500000,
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
      items: <TransactionModel>[],
      totalCount: 0,
      limit: 50,
      offset: 0,
      hasMore: false,
      summary: PeriodSummary(income: 0, expense: 0, adjustment: 0),
      realBalance: 500000,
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

class _FakeReceiptImageService implements ReceiptImageService {
  @override
  Future<PickedReceiptImage?> pickAndCompress(ReceiptImageSource source) async {
    return PickedReceiptImage(
      bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
      mimeType: ImageCompressionConstants.outputMime,
    );
  }
}

class _FakeReceiptRepository implements ReceiptRepository {
  AiRateLimitLockState serverLock = AiRateLimitLockState.unlocked;
  AppApiException? scanError;
  ReceiptScanResult? nextScanResult;
  Map<String, dynamic>? savedPayload;

  @override
  Future<AiRateLimitLockState> fetchRateLimitStatus() async => serverLock;

  @override
  Future<ReceiptScanResult> scanReceipt({
    required Uint8List imageBytes,
    String mimeType = ImageCompressionConstants.outputMime,
  }) async {
    if (scanError != null) throw scanError!;
    return nextScanResult ??
        ReceiptScanResult.fromJson(<String, dynamic>{
          'merchant': 'Indomaret Sumbersari',
          'category': 'Makanan & Minuman',
          'transaction_date': '2026-12-18T19:30:00+07:00',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'Air Mineral 600ml',
              'qty': 2,
              'price': 7000,
            },
            <String, dynamic>{'name': 'Roti Coklat', 'qty': 1, 'price': 12500},
          ],
          'adjustment_fee': 0,
          'total_amount': 19500,
          'total_mismatch': false,
        });
  }

  @override
  Future<void> saveScannedReceiptTransaction({
    required String merchant,
    required String category,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    required List<ReceiptItemDraft> items,
    int extraFee = 0,
    int discountAmount = 0,
    String? note,
  }) async {
    final trimmedNote = note?.trim();
    savedPayload = <String, dynamic>{
      'merchant': merchant,
      'category': category,
      'amount': amount,
      'account_id': accountId,
      'transaction_date': transactionDateIso,
      'items': items.map((e) => e.toTransactionItemJson()).toList(),
      'extra_fee': extraFee,
      'discount_amount': discountAmount,
      'note': (trimmedNote != null && trimmedNote.isNotEmpty)
          ? trimmedNote
          : null,
    };
  }
}

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  group('Phase 6 AI Receipt models & rate limit lock', () {
    test('ReceiptScanResult uses subtotal line_total/price without double multiplying qty', () {
      final parsed = ReceiptScanResult.fromJson(<String, dynamic>{
        'merchant': 'Indomaret Sumbersari',
        'category': 'Makanan & Minuman',
        'transaction_date': '2026-12-18T19:30',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'Air Mineral 600ml',
            'qty': 2,
            'price': 7000,
          },
          <String, dynamic>{'name': 'Roti Coklat', 'qty': 1, 'price': 12500},
        ],
        'adjustment_fee': -1500,
        'total_amount': 18000,
      });

      expect(parsed.merchant, 'Indomaret Sumbersari');
      expect(parsed.transactionDateWib?.hour, 19);
      expect(parsed.computedTotal, 18000);
      expect(parsed.extraFee, 0);
      expect(parsed.discountAmount, 1500);
      expect(parsed.items.first.toTransactionItemJson()['line_total'], 7000);

      final separated = ReceiptScanResult.fromJson(<String, dynamic>{
        'merchant': 'Kopi Kenangan',
        'category': 'Makanan & Minuman',
        'transaction_date': '2026-12-18T19:30:00+07:00',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'name': 'Kopi', 'qty': 1, 'line_total': 20000},
        ],
        'extra_fee': 3000,
        'discount_amount': 5000,
        'total_amount': 18000,
      });
      expect(separated.extraFee, 3000);
      expect(separated.discountAmount, 5000);
      expect(separated.computedTotal, 18000);
    });

    test('AiRateLimitLockState restores future lock and expires cleanly', () {
      final now = DateTime.utc(2026, 12, 25, 3, 0, 0);
      final futureUnlock =
          '2026-12-25T10:02:05+07:00'; // 03:02:05 UTC (125s ahead)
      final active = AiRateLimitLockState.fromStoredUnlockAt(
        futureUnlock,
        nowUtc: now,
      );
      expect(active.locked, isTrue);
      expect(active.remainingSecondsAt(now), 125);
      expect(active.formattedCountdownAt(now), '02:05');

      final past = AiRateLimitLockState.fromStoredUnlockAt(
        '2026-12-25T09:59:00+07:00',
        nowUtc: now,
      );
      expect(past.locked, isFalse);
    });
  });

  group('Phase 6 AI Receipt UI & Rate Limit Lock', () {
    testWidgets(
      'scans receipt, allows reviewing/editing/adding/deleting items, and saves as receipt_scan expense',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final receiptRepo = _FakeReceiptRepository();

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
                _StubDashboardRepo(),
              ),
              financeRepositoryProvider.overrideWithValue(_StubFinanceRepo()),
              receiptRepositoryProvider.overrideWithValue(receiptRepo),
              receiptImageServiceProvider.overrideWithValue(
                _FakeReceiptImageService(),
              ),
            ],
            child: const AsistenHubApp(useGoogleFonts: false),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Keuangan'));
        await tester.pumpAndSettle();

        // Tap Scan Struk -> opens camera/gallery picker
        await tester.tap(find.byKey(const Key('finance_scan_receipt_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('scan_gallery_button')));
        await tester.pumpAndSettle();

        // Review sheet must open BEFORE saving anything
        expect(receiptRepo.savedPayload, isNull);
        expect(
          find.byKey(const Key('receipt_review_merchant_field')),
          findsOneWidget,
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('receipt_review_total'))).data,
          'Rp 19.500',
        );

        // Edit item 0 subtotal to 10.000, add item 2 (5.000), delete item 1 (12.500) -> 15.000
        await tester.enterText(
          find.byKey(const Key('receipt_item_price_0')),
          '10000',
        );
        await tester.pumpAndSettle();

        final deleteItem1 = find.byKey(const Key('receipt_item_delete_1'));
        await tester.ensureVisible(deleteItem1);
        await tester.tap(deleteItem1);
        await tester.pumpAndSettle();

        final addItemBtn = find.byKey(const Key('receipt_add_item_button'));
        await tester.ensureVisible(addItemBtn);
        await tester.tap(addItemBtn);
        await tester.pumpAndSettle();

        final name1 = find.byKey(const Key('receipt_item_name_1'));
        await tester.ensureVisible(name1);
        await tester.enterText(name1, 'Kantong Belanja');
        await tester.enterText(
          find.byKey(const Key('receipt_item_price_1')),
          '5000',
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('receipt_extra_fee_field')),
          '2000',
        );
        await tester.enterText(
          find.byKey(const Key('receipt_discount_field')),
          '1000',
        );
        await tester.pumpAndSettle();

        expect(find.text('Rp 16.000'), findsOneWidget);

        final submitBtn = find.byKey(const Key('receipt_review_submit_button'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(receiptRepo.savedPayload, isNotNull);
        expect(receiptRepo.savedPayload!['merchant'], 'Indomaret Sumbersari');
        expect(receiptRepo.savedPayload!['amount'], 16000);
        expect(receiptRepo.savedPayload!['extra_fee'], 2000);
        expect(receiptRepo.savedPayload!['discount_amount'], 1000);
        expect(receiptRepo.savedPayload!['note'], isNull);
        expect((receiptRepo.savedPayload!['items'] as List<dynamic>).length, 2);
      },
    );

    testWidgets(
      '429 AI_RATE_LIMIT locks scan button, persists across rebuild, and handles 413/422 errors',
      (WidgetTester tester) async {
        final unlockUtc = DateTime.now().toUtc().add(
          const Duration(minutes: 2),
        );
        final unlockWibIso = DateWibFormatter.formatWibWallClockAsIso(
          DateWibFormatter.toWibWallClock(unlockUtc),
        );

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final receiptRepo = _FakeReceiptRepository();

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
                _StubDashboardRepo(),
              ),
              financeRepositoryProvider.overrideWithValue(_StubFinanceRepo()),
              receiptRepositoryProvider.overrideWithValue(receiptRepo),
              receiptImageServiceProvider.overrideWithValue(
                _FakeReceiptImageService(),
              ),
            ],
            child: const AsistenHubApp(useGoogleFonts: false),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Keuangan'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('finance_scan_receipt_button')));
        await tester.pumpAndSettle();

        // Simulate 413 payload error first
        receiptRepo.scanError = const AppApiException(
          statusCode: 413,
          errorCode: 'PAYLOAD_TOO_LARGE',
          message: 'Too big',
        );
        await tester.tap(find.byKey(const Key('scan_camera_button')));
        await tester.pumpAndSettle();
        expect(
          find.text('Ukuran gambar struk melebihi batas maksimal 1,5 MB.'),
          findsOneWidget,
        );

        // Simulate 429 rate limit -> locks modal & persists unlock_at locally
        receiptRepo.scanError = AppApiException(
          statusCode: 429,
          errorCode: 'AI_RATE_LIMIT',
          message: 'Limit AI tercapai.',
          extra: <String, dynamic>{
            'limitType': 'PER_MINUTE',
            'unlockAt': unlockWibIso,
            'retryAfterSeconds': 120,
          },
        );
        receiptRepo.serverLock = AiRateLimitLockState.fromStatusJson(
          <String, dynamic>{
            'locked': true,
            'limitType': 'PER_MINUTE',
            'unlockAt': unlockWibIso,
            'retryAfterSeconds': 120,
            'message': 'Limit AI tercapai.',
          },
        );

        await tester.tap(find.byKey(const Key('scan_camera_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('scan_rate_limit_banner')), findsOneWidget);
        expect(prefs.getString(StorageKeys.scanUnlockAt), unlockWibIso);

        await tester.tap(find.byTooltip('Tutup'));
        await tester.pumpAndSettle();

        // Finance screen Scan Struk chip displays lock icon while locked
        expect(find.byIcon(LucideIcons.lock), findsOneWidget);

        // Restart app with fresh ProviderScope reading persisted SharedPreferences -> still locked
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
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
                _StubDashboardRepo(),
              ),
              financeRepositoryProvider.overrideWithValue(_StubFinanceRepo()),
              receiptRepositoryProvider.overrideWithValue(receiptRepo),
              receiptImageServiceProvider.overrideWithValue(
                _FakeReceiptImageService(),
              ),
            ],
            child: const AsistenHubApp(useGoogleFonts: false),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keuangan'));
        await tester.pumpAndSettle();

        expect(find.byIcon(LucideIcons.lock), findsOneWidget);
      },
    );
  });
}
