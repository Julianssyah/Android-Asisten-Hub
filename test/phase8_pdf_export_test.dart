import 'dart:convert';
import 'dart:typed_data';

import 'package:asisten_pribadi/core/config/app_providers.dart';
import 'package:asisten_pribadi/core/config/env_config.dart';
import 'package:asisten_pribadi/core/config/supabase_config.dart';
import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/l10n/app_locale.dart';
import 'package:asisten_pribadi/core/l10n/app_strings.dart';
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
import 'package:asisten_pribadi/data/services/finance_pdf_export_service.dart';
import 'package:asisten_pribadi/features/auth/providers/auth_provider.dart';
import 'package:asisten_pribadi/features/dashboard/providers/dashboard_provider.dart';
import 'package:asisten_pribadi/features/finance/presentation/sheets/pdf_export_preview_sheet.dart';
import 'package:asisten_pribadi/features/finance/providers/finance_providers.dart';
import 'package:asisten_pribadi/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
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
      'today': DateWibFormatter.todayDateString(),
      'period_month': DateWibFormatter.currentPeriodMonth(),
      'finance': <String, dynamic>{
        'real_balance': 3500000,
        'total_transactions': 2,
        'month_income': 5000000,
        'month_expense': 1500000,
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

class _PaginatedFinanceRepo implements FinanceRepository {
  _PaginatedFinanceRepo({
    required this.allTransactions,
    this.declaredTotalOverride,
  });

  final List<TransactionModel> allTransactions;
  final int? declaredTotalOverride;
  final List<int> requestedOffsets = <int>[];

  final AccountsSnapshot accountsSnapshot = const AccountsSnapshot(
    accounts: <AccountBalanceModel>[
      AccountBalanceModel(
        id: 'acc-cash',
        name: 'Dompet Tunai',
        kind: AccountKind.cash,
        movementCount: 3,
        balance: 500000,
      ),
      AccountBalanceModel(
        id: 'acc-bca',
        name: 'Bank BCA',
        kind: AccountKind.bank,
        movementCount: 1,
        balance: 3000000,
      ),
    ],
    totalBalance: 3500000,
  );

  @override
  Future<AccountsSnapshot> fetchAccounts() async => accountsSnapshot;

  @override
  Future<LedgerPage> fetchLedger({
    required String startIso,
    required String endIso,
    TransactionType? type,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    requestedOffsets.add(offset);
    final effectiveTotal = declaredTotalOverride ?? allTransactions.length;
    final slice = offset >= allTransactions.length
        ? const <TransactionModel>[]
        : allTransactions.sublist(
            offset,
            (offset + limit).clamp(0, allTransactions.length),
          );
    final hasMore = offset + slice.length < effectiveTotal;
    return LedgerPage(
      items: slice,
      totalCount: effectiveTotal,
      limit: limit,
      offset: offset,
      hasMore: hasMore,
      summary: const PeriodSummary(
        income: 5000000,
        expense: 1500000,
        adjustment: 0,
      ),
      realBalance: 3500000,
      totalTransactions: effectiveTotal,
    );
  }

  @override
  Future<MonthlyAuditModel> fetchMonthlyAudit({String? periodMonth}) async {
    return MonthlyAuditModel(
      periodMonth: periodMonth ?? DateWibFormatter.currentPeriodMonth(),
      status: MonthlyAuditStatus.completed,
      schemaReady: true,
    );
  }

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

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    DateWibFormatter.ensureInitialized();
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  });

  List<TransactionModel> makeSampleTransactions(int count) {
    return List<TransactionModel>.generate(count, (i) {
      final isIncome = i == 0;
      return TransactionModel(
        id: 'tx-$i',
        type: isIncome ? TransactionType.income : TransactionType.expense,
        title: isIncome ? 'Gaji Bulanan' : 'Makan Siang #$i',
        category: isIncome ? 'Gaji' : 'Makan & Minum',
        amount: isIncome ? 5000000 : 25000,
        note: i == 0 ? 'Payroll masuk' : null,
        items: const <TransactionItemModel>[],
        sourceMethod: 'manual',
        accountId: isIncome ? 'acc-bca' : 'acc-cash',
        transactionDateWib: DateTime(2026, 12, 1 + (i % 20), 12, 0),
      );
    });
  }

  group('Phase 8 Finance PDF Export Service', () {
    test('generates valid multi-page A4 PDF with baseline filename and rejects incomplete pagination', () async {
      final strings = AppStrings(AppLanguage.indonesian);
      final txList = makeSampleTransactions(45);
      final completeRepo = _PaginatedFinanceRepo(allTransactions: txList);
      final service = PluginFinancePdfExportService();

      final bundle = await service.generateReport(
        repo: completeRepo,
        filter: const FinanceFilterState(period: FilterPeriod.month),
        strings: strings,
        nowWib: DateTime(2026, 12, 25, 12, 30),
      );

      expect(bundle.fileName, startsWith('Laporan-Keuangan-'));
      expect(bundle.fileName, endsWith('.pdf'));
      expect(bundle.accountsCount, 2);
      expect(bundle.transactionsCount, 45);
      // Valid PDF header bytes "%PDF-"
      expect(utf8.decode(bundle.bytes.sublist(0, 5)), '%PDF-');

      // Incomplete server dataset must fail instead of returning a truncated PDF
      final incompleteRepo = _PaginatedFinanceRepo(
        allTransactions: makeSampleTransactions(10),
        declaredTotalOverride: 50,
      );
      await expectLater(
        () => service.generateReport(
          repo: incompleteRepo,
          filter: const FinanceFilterState(period: FilterPeriod.month),
          strings: strings,
          nowWib: DateTime(2026, 12, 25, 12, 30),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('handles storage permission, custom folder picker, and share params cleanly', () async {
      final deniedService = PluginFinancePdfExportService(
        storagePermissionRequester: () async => false,
        fileSaver: ({
          required fileName,
          required bytes,
          required dialogTitle,
        }) async => Uri.parse('content://ignored'),
      );
      final deniedRes = await deniedService.savePdfToUserFolder(
        fileName: 'Laporan-Keuangan-Test.pdf',
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        dialogTitle: 'Pilih Folder',
      );
      expect(deniedRes.status, PdfSaveStatus.permissionDenied);

      String? capturedFileName;
      ShareParams? capturedShare;
      final readyService = PluginFinancePdfExportService(
        storagePermissionRequester: () async => true,
        fileSaver:
            ({required fileName, required bytes, required dialogTitle}) async {
              capturedFileName = fileName;
              return Uri.parse(
                'content://com.android.externalstorage/Download/$fileName',
              );
            },
        sharer: (params) async {
          capturedShare = params;
        },
      );

      final savedRes = await readyService.savePdfToUserFolder(
        fileName: 'Laporan-Keuangan-Des.pdf',
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        dialogTitle: 'Pilih Folder',
      );
      expect(savedRes.status, PdfSaveStatus.saved);
      expect(capturedFileName, 'Laporan-Keuangan-Des.pdf');

      await readyService.sharePdf(
        fileName: 'Laporan-Keuangan-Des.pdf',
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        subject: 'Laporan',
        text: 'Laporan',
      );
      expect(capturedShare?.fileNameOverrides, <String>[
        'Laporan-Keuangan-Des.pdf',
      ]);
    });
  });

  group('Phase 8 Finance PDF Export UI Flow', () {
    testWidgets(
      'opens PDF preview from Finance, lets user save to folder or share (no Print button)',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final repo = _PaginatedFinanceRepo(
          allTransactions: makeSampleTransactions(4),
        );
        var saveCalls = 0;
        var shareCalls = 0;
        final service = PluginFinancePdfExportService(
          storagePermissionRequester: () async => true,
          fileSaver:
              ({
                required fileName,
                required bytes,
                required dialogTitle,
              }) async {
                saveCalls += 1;
                return Uri.parse(
                  'file:///storage/emulated/0/Documents/$fileName',
                );
              },
          sharer: (params) async {
            shareCalls += 1;
          },
        );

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
              financeRepositoryProvider.overrideWithValue(repo),
              financePdfExportServiceProvider.overrideWithValue(service),
              pdfPreviewBuilderProvider.overrideWithValue(
                (context, bytes, fileName) => Center(
                  child: Text('Preview OK ($fileName, ${bytes.length} B)'),
                ),
              ),
            ],
            child: const AsistenHubApp(useGoogleFonts: false),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Keuangan'));
        await tester.pumpAndSettle();

        final exportBtn = find.byKey(const Key('finance_export_pdf_button'));
        await tester.ensureVisible(exportBtn);
        await tester.tap(exportBtn);
        await tester.pumpAndSettle();

        expect(find.text('Pratinjau Laporan PDF'), findsOneWidget);
        expect(
          find.textContaining('Preview OK (Laporan-Keuangan-'),
          findsOneWidget,
        );
        expect(find.text('Print'), findsNothing);

        await tester.tap(find.byKey(const Key('pdf_save_to_folder_button')));
        await tester.pumpAndSettle();
        expect(saveCalls, 1);
        expect(
          find.text('Laporan PDF tersimpan ke lokasi pilihan Anda.'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('pdf_share_button')));
        await tester.pumpAndSettle();
        expect(shareCalls, 1);
      },
    );
  });
}
