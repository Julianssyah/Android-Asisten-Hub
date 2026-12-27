import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/loan_model.dart';
import '../../../data/repositories/loans_repository.dart';
import 'finance_providers.dart';

final loansRepositoryProvider = Provider<LoansRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiLoansRepository(apiClient);
});

final loansOverviewProvider = FutureProvider<LoansOverviewSnapshot>((
  ref,
) async {
  ref.watch(ledgerRevisionProvider);
  final repo = ref.watch(loansRepositoryProvider);
  return repo.fetchLoans();
});

class LoansActions {
  const LoansActions(this._ref);

  final Ref _ref;

  LoansRepository get _repo => _ref.read(loansRepositoryProvider);

  Future<void> createLoan({
    required LoanDirection direction,
    required PayableFundingMode fundingMode,
    required String borrowerName,
    required int principalAmount,
    String? accountId,
    required String loanDateIso,
    String? dueDate,
    String? note,
  }) async {
    await _repo.createLoan(
      direction: direction,
      fundingMode: fundingMode,
      borrowerName: borrowerName,
      principalAmount: principalAmount,
      accountId: accountId,
      loanDateIso: loanDateIso,
      dueDate: dueDate,
      note: note,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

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
    await _repo.updateLoan(
      id: id,
      direction: direction,
      fundingMode: fundingMode,
      borrowerName: borrowerName,
      principalAmount: principalAmount,
      accountId: accountId,
      loanDateIso: loanDateIso,
      dueDate: dueDate,
      note: note,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> deleteLoan(String id) async {
    await _repo.deleteLoan(id);
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> repayLoan({
    required String id,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    String? note,
  }) async {
    await _repo.repayLoan(
      id: id,
      amount: amount,
      accountId: accountId,
      transactionDateIso: transactionDateIso,
      note: note,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }
}

final loansActionsProvider = Provider<LoansActions>(LoansActions.new);
