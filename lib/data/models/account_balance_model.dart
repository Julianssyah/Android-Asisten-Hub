import '../../core/constants/app_constants.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';

class AccountBalanceModel {
  const AccountBalanceModel({
    required this.id,
    required this.kind,
    required this.name,
    required this.balance,
    required this.movementCount,
    this.createdAtWib,
  });

  factory AccountBalanceModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final name = json['name'] as String?;
    if (id == null || id.isEmpty || name == null) {
      throw const FormatException('Invalid AccountBalanceModel payload');
    }
    return AccountBalanceModel(
      id: id,
      kind: AccountKind.fromValue(json['kind'] as String?) ?? AccountKind.cash,
      name: name,
      balance: CurrencyFormatter.tryParseBigIntFromJson(json['balance']) ?? 0,
      movementCount:
          CurrencyFormatter.tryParseBigIntFromJson(json['movement_count']) ?? 0,
      createdAtWib: DateWibFormatter.parseTimestampToWib(
        json['created_at'] as String?,
      ),
    );
  }

  final String id;
  final AccountKind kind;
  final String name;
  final int balance;
  final int movementCount;
  final DateTime? createdAtWib;
}
