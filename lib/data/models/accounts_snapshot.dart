import '../../core/utils/currency_formatter.dart';
import 'account_balance_model.dart';

class AccountsSnapshot {
  const AccountsSnapshot({required this.accounts, required this.totalBalance});

  factory AccountsSnapshot.fromJson(Map<String, dynamic> json) {
    final rawAccounts = json['accounts'];
    final parsedAccounts = <AccountBalanceModel>[];
    if (rawAccounts is List) {
      for (final entry in rawAccounts) {
        if (entry is Map<String, dynamic>) {
          try {
            parsedAccounts.add(AccountBalanceModel.fromJson(entry));
          } on FormatException {
            // Skip malformed account entries.
          }
        }
      }
    }

    return AccountsSnapshot(
      accounts: parsedAccounts,
      totalBalance:
          CurrencyFormatter.tryParseBigIntFromJson(json['totalBalance']) ?? 0,
    );
  }

  final List<AccountBalanceModel> accounts;
  final int totalBalance;
}
