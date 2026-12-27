import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConstants alignment with backend schema & constants.js', () {
    test('contains all 9 transaction types', () {
      expect(TransactionType.values, hasLength(9));
      expect(
        TransactionType.values.map((e) => e.value),
        containsAll(<String>[
          'income',
          'expense',
          'adjustment',
          'internal_transfer',
          'loan_out',
          'loan_repayment',
          'debt_in',
          'debt_repayment',
          'opening_balance',
        ]),
      );
    });

    test('expenseCategories includes Transfer matching schema.sql', () {
      expect(AppConstants.expenseCategories, hasLength(9));
      expect(AppConstants.expenseCategories, contains('Transfer'));
      expect(AppConstants.expenseCategories, contains('Makanan & Minuman'));
    });

    test('incomeCategories matches schema.sql', () {
      expect(AppConstants.incomeCategories, hasLength(5));
      expect(AppConstants.incomeCategories, contains('Uang Saku'));
    });
  });
}
