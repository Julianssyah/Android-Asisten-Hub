import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../models/loan_model.dart';

/// Data boundary for receivables and payables (`finance_loans`) via `/api/v1/loans*`.
abstract class LoansRepository {
  Future<LoansOverviewSnapshot> fetchLoans({LoanDirection? direction});

  Future<String> createLoan({
    required LoanDirection direction,
    required PayableFundingMode fundingMode,
    required String borrowerName,
    required int principalAmount,
    String? accountId,
    required String loanDateIso,
    String? dueDate,
    String? note,
  });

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
  });

  Future<void> deleteLoan(String id);

  Future<void> repayLoan({
    required String id,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    String? note,
  });
}

class ApiLoansRepository implements LoansRepository {
  const ApiLoansRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<LoansOverviewSnapshot> fetchLoans({LoanDirection? direction}) async {
    final data = await _apiClient.get(
      ApiEndpoints.loans,
      queryParameters: direction != null
          ? <String, dynamic>{'direction': direction.value}
          : null,
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons data pinjaman tidak valid.',
      );
    }
    return LoansOverviewSnapshot.fromJson(data);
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
    final effectiveFundingMode = direction == LoanDirection.receivable
        ? PayableFundingMode.account
        : fundingMode;
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;
    final effectiveAccountId =
        effectiveFundingMode == PayableFundingMode.account ? accountId : null;

    final data = await _apiClient.post(
      ApiEndpoints.loans,
      data: <String, dynamic>{
        'direction': direction.value,
        'funding_mode': effectiveFundingMode.value,
        'borrower_name': borrowerName.trim(),
        'principal_amount': principalAmount,
        'account_id': ?effectiveAccountId,
        'loan_date': loanDateIso,
        'due_date': ?dueDate,
        'note': ?effectiveNote,
      },
    );

    if (data is Map<String, dynamic> && data['id'] is String) {
      return data['id'] as String;
    }
    return '';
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
  }) async {
    final effectiveFundingMode = direction == LoanDirection.receivable
        ? PayableFundingMode.account
        : fundingMode;
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;
    final effectiveAccountId =
        effectiveFundingMode == PayableFundingMode.account ? accountId : null;

    await _apiClient.patch(
      ApiEndpoints.loanById(id),
      data: <String, dynamic>{
        'borrower_name': borrowerName.trim(),
        'principal_amount': principalAmount,
        if (direction == LoanDirection.payable)
          'funding_mode': effectiveFundingMode.value,
        'account_id': effectiveAccountId,
        'loan_date': loanDateIso,
        'due_date': dueDate,
        'note': effectiveNote,
      },
    );
  }

  @override
  Future<void> deleteLoan(String id) async {
    await _apiClient.delete(ApiEndpoints.loanById(id));
  }

  @override
  Future<void> repayLoan({
    required String id,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    String? note,
  }) async {
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;

    await _apiClient.post(
      ApiEndpoints.loanRepay(id),
      data: <String, dynamic>{
        'amount': amount,
        'account_id': accountId,
        'transaction_date': transactionDateIso,
        'note': ?effectiveNote,
      },
    );
  }
}
