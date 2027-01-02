import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/period_range.dart';
import '../../../data/models/account_balance_model.dart';
import '../../../data/models/accounts_snapshot.dart';
import '../../../data/models/ledger_page_model.dart';
import '../../../data/models/monthly_audit_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/finance_repository.dart';
import '../../../data/services/finance_pdf_export_service.dart';

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiFinanceRepository(apiClient);
});

final financePdfExportServiceProvider = Provider<FinancePdfExportService>(
  (ref) => PluginFinancePdfExportService(),
);

class LedgerRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() {
    state = state + 1;
  }
}

final ledgerRevisionProvider = NotifierProvider<LedgerRevisionNotifier, int>(
  LedgerRevisionNotifier.new,
);

final accountsSnapshotProvider = FutureProvider<AccountsSnapshot>((ref) async {
  ref.watch(ledgerRevisionProvider);
  final repo = ref.watch(financeRepositoryProvider);
  return repo.fetchAccounts();
});

final accountBalancesProvider = FutureProvider<List<AccountBalanceModel>>((
  ref,
) async {
  final snapshot = await ref.watch(accountsSnapshotProvider.future);
  return snapshot.accounts;
});

final financeMonthlyAuditProvider = FutureProvider<MonthlyAuditModel>((
  ref,
) async {
  ref.watch(ledgerRevisionProvider);
  final repo = ref.watch(financeRepositoryProvider);
  return repo.fetchMonthlyAudit();
});

class FinanceFilterState {
  const FinanceFilterState({
    this.period = FilterPeriod.month,
    this.customStart,
    this.customEnd,
    this.accountId,
    this.type,
  });

  final FilterPeriod period;
  final DateTime? customStart;
  final DateTime? customEnd;
  final String? accountId;
  final TransactionType? type;

  FinanceFilterState copyWith({
    FilterPeriod? period,
    DateTime? customStart,
    DateTime? customEnd,
    bool clearCustomRange = false,
    String? accountId,
    bool clearAccountId = false,
    TransactionType? type,
    bool clearType = false,
  }) {
    return FinanceFilterState(
      period: period ?? this.period,
      customStart: clearCustomRange ? null : (customStart ?? this.customStart),
      customEnd: clearCustomRange ? null : (customEnd ?? this.customEnd),
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      type: clearType ? null : (type ?? this.type),
    );
  }
}

class FinanceFilterNotifier extends Notifier<FinanceFilterState> {
  @override
  FinanceFilterState build() => const FinanceFilterState();

  void setPeriod(FilterPeriod period) {
    state = state.copyWith(
      period: period,
      clearCustomRange: period != FilterPeriod.custom,
    );
  }

  void setCustomRange(DateTime start, DateTime end) {
    state = state.copyWith(
      period: FilterPeriod.custom,
      customStart: DateTime(start.year, start.month, start.day),
      customEnd: DateTime(end.year, end.month, end.day),
    );
  }

  void setAccount(String? accountId) {
    state = state.copyWith(
      accountId: accountId,
      clearAccountId: accountId == null,
    );
  }

  void setType(TransactionType? type) {
    state = state.copyWith(type: type, clearType: type == null);
  }
}

final financeFilterProvider =
    NotifierProvider<FinanceFilterNotifier, FinanceFilterState>(
      FinanceFilterNotifier.new,
    );

class FinanceLedgerState {
  const FinanceLedgerState({
    required this.items,
    required this.totalCount,
    required this.hasMore,
    required this.summary,
    required this.realBalance,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  final List<TransactionModel> items;
  final int totalCount;
  final bool hasMore;
  final PeriodSummary summary;
  final int realBalance;
  final bool isLoadingMore;
  final Object? loadMoreError;

  FinanceLedgerState copyWith({
    List<TransactionModel>? items,
    int? totalCount,
    bool? hasMore,
    PeriodSummary? summary,
    int? realBalance,
    bool? isLoadingMore,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return FinanceLedgerState(
      items: items ?? this.items,
      totalCount: totalCount ?? this.totalCount,
      hasMore: hasMore ?? this.hasMore,
      summary: summary ?? this.summary,
      realBalance: realBalance ?? this.realBalance,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreError: clearLoadMoreError
          ? null
          : (loadMoreError ?? this.loadMoreError),
    );
  }
}

class FinanceLedgerNotifier extends AsyncNotifier<FinanceLedgerState> {
  static const int _pageSize = 50;
  int _generation = 0;

  @override
  Future<FinanceLedgerState> build() async {
    _generation += 1;
    final filter = ref.watch(financeFilterProvider);
    ref.watch(ledgerRevisionProvider);
    final repo = ref.watch(financeRepositoryProvider);
    final range = resolvePeriodRange(
      filter.period,
      customStart: filter.customStart,
      customEndInclusive: filter.customEnd,
    );

    final page = await repo.fetchLedger(
      startIso: range.startInclusiveIso,
      endIso: range.endExclusiveIso,
      type: filter.type,
      accountId: filter.accountId,
      limit: _pageSize,
      offset: 0,
    );

    return FinanceLedgerState(
      items: page.items,
      totalCount: page.totalCount,
      hasMore: page.hasMore,
      summary: page.summary,
      realBalance: page.realBalance,
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) {
      return;
    }

    final capturedGeneration = _generation;
    final filter = ref.read(financeFilterProvider);
    final repo = ref.read(financeRepositoryProvider);

    state = AsyncValue.data(
      current.copyWith(isLoadingMore: true, clearLoadMoreError: true),
    );

    try {
      final range = resolvePeriodRange(
        filter.period,
        customStart: filter.customStart,
        customEndInclusive: filter.customEnd,
      );
      final nextPage = await repo.fetchLedger(
        startIso: range.startInclusiveIso,
        endIso: range.endExclusiveIso,
        type: filter.type,
        accountId: filter.accountId,
        limit: _pageSize,
        offset: current.items.length,
      );

      if (!ref.mounted || capturedGeneration != _generation) return;

      state = AsyncValue.data(
        FinanceLedgerState(
          items: <TransactionModel>[...current.items, ...nextPage.items],
          totalCount: nextPage.totalCount,
          hasMore: nextPage.hasMore,
          summary: nextPage.summary,
          realBalance: nextPage.realBalance,
          isLoadingMore: false,
        ),
      );
    } catch (err) {
      if (!ref.mounted || capturedGeneration != _generation) return;
      state = AsyncValue.data(
        current.copyWith(isLoadingMore: false, loadMoreError: err),
      );
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

final financeLedgerProvider =
    AsyncNotifierProvider<FinanceLedgerNotifier, FinanceLedgerState>(
      FinanceLedgerNotifier.new,
    );

/// Mutations that modify accounts or transactions and bump [ledgerRevisionProvider].
class FinanceActions {
  const FinanceActions(this._ref);

  final Ref _ref;

  FinanceRepository get _repo => _ref.read(financeRepositoryProvider);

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
    await _repo.createTransaction(
      type: type,
      title: title,
      category: category,
      amount: amount,
      accountId: accountId,
      toAccountId: toAccountId,
      transactionDateIso: transactionDateIso,
      realBalanceSnapshot: realBalanceSnapshot,
      items: items,
      extraFee: extraFee,
      discountAmount: discountAmount,
      sourceMethod: sourceMethod,
      note: note,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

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
    await _repo.updateTransaction(
      id: id,
      title: title,
      category: category,
      amount: amount,
      accountId: accountId,
      transactionDateIso: transactionDateIso,
      items: items,
      extraFee: extraFee,
      discountAmount: discountAmount,
      note: note,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> deleteTransaction(String id) async {
    await _repo.deleteTransaction(id);
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> createAccount({
    required AccountKind kind,
    required String name,
    required int openingBalance,
  }) async {
    await _repo.createAccount(
      kind: kind,
      name: name,
      openingBalance: openingBalance,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> renameAccount({required String id, required String name}) async {
    await _repo.renameAccount(id: id, name: name);
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> deleteAccount(String id) async {
    await _repo.deleteAccount(id);
    final filter = _ref.read(financeFilterProvider);
    if (filter.accountId == id) {
      _ref.read(financeFilterProvider.notifier).setAccount(null);
    }
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }
}

final financeActionsProvider = Provider<FinanceActions>(FinanceActions.new);
