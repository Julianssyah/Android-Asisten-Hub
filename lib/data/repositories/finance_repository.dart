import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../models/accounts_snapshot.dart';
import '../models/ledger_page_model.dart';
import '../models/monthly_audit_model.dart';
import '../models/transaction_model.dart';

/// Data boundary for multi-account management and ledger operations via `/api/v1/*`.
abstract class FinanceRepository {
  Future<AccountsSnapshot> fetchAccounts();

  Future<void> createAccount({
    required AccountKind kind,
    required String name,
    required int openingBalance,
  });

  Future<void> renameAccount({required String id, required String name});

  Future<void> deleteAccount(String id);

  Future<LedgerPage> fetchLedger({
    required String startIso,
    required String endIso,
    TransactionType? type,
    String? accountId,
    int limit = 50,
    int offset = 0,
  });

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
  });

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
  });

  Future<void> deleteTransaction(String id);

  Future<MonthlyAuditModel> fetchMonthlyAudit({String? periodMonth});
}

class ApiFinanceRepository implements FinanceRepository {
  const ApiFinanceRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<AccountsSnapshot> fetchAccounts() async {
    final data = await _apiClient.get(ApiEndpoints.accounts);
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons daftar akun tidak valid.',
      );
    }
    return AccountsSnapshot.fromJson(data);
  }

  @override
  Future<void> createAccount({
    required AccountKind kind,
    required String name,
    required int openingBalance,
  }) async {
    await _apiClient.post(
      ApiEndpoints.accounts,
      data: <String, dynamic>{
        'kind': kind.value,
        'name': name.trim(),
        'opening_balance': openingBalance,
      },
    );
  }

  @override
  Future<void> renameAccount({required String id, required String name}) async {
    await _apiClient.patch(
      ApiEndpoints.accountById(id),
      data: <String, dynamic>{'name': name.trim()},
    );
  }

  @override
  Future<void> deleteAccount(String id) async {
    await _apiClient.delete(ApiEndpoints.accountById(id));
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
    final data = await _apiClient.get(
      ApiEndpoints.transactions,
      queryParameters: <String, dynamic>{
        'start': startIso,
        'end': endIso,
        'limit': limit,
        'offset': offset,
        'type': ?type?.value,
        'account_id': ?accountId,
      },
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons ledger transaksi tidak valid.',
      );
    }
    return LedgerPage.fromJson(data);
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
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;
    final effectiveToAccount = type == TransactionType.internalTransfer
        ? toAccountId
        : null;
    final effectiveItems = items
        ?.map((item) => item.toJson())
        .toList(growable: false);

    await _apiClient.post(
      ApiEndpoints.transactions,
      data: <String, dynamic>{
        'type': type.value,
        'title': title.trim(),
        'category': category,
        'amount': amount,
        'account_id': accountId,
        'to_account_id': ?effectiveToAccount,
        'transaction_date': transactionDateIso,
        'source_method': sourceMethod,
        'real_balance_snapshot': ?realBalanceSnapshot,
        if (effectiveItems != null && effectiveItems.isNotEmpty)
          'items': effectiveItems,
        if (extraFee != null && extraFee > 0) 'extra_fee': extraFee,
        if (discountAmount != null && discountAmount > 0)
          'discount_amount': discountAmount,
        'note': ?effectiveNote,
      },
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
  }) async {
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;
    final effectiveItems = items
        ?.map((item) => item.toJson())
        .toList(growable: false);

    await _apiClient.patch(
      ApiEndpoints.transactionById(id),
      data: <String, dynamic>{
        'title': title.trim(),
        'category': category,
        'amount': amount,
        'account_id': accountId,
        'transaction_date': transactionDateIso,
        'items': ?effectiveItems,
        'extra_fee': ?extraFee,
        'discount_amount': ?discountAmount,
        'note': effectiveNote,
      },
    );
  }

  @override
  Future<void> deleteTransaction(String id) async {
    await _apiClient.delete(ApiEndpoints.transactionById(id));
  }

  @override
  Future<MonthlyAuditModel> fetchMonthlyAudit({String? periodMonth}) async {
    final data = await _apiClient.get(
      ApiEndpoints.monthlyAudit,
      queryParameters: periodMonth != null
          ? <String, dynamic>{'period_month': periodMonth}
          : null,
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons status audit bulanan tidak valid.',
      );
    }
    return MonthlyAuditModel.fromJson(data);
  }
}
