import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';
import 'dashboard_overview_model.dart';

/// Represents the monthly audit status response from `GET /api/v1/monthly-audit`.
class MonthlyAuditModel {
  const MonthlyAuditModel({
    required this.periodMonth,
    required this.status,
    required this.schemaReady,
    this.accountId,
    this.systemBalance,
    this.actualBalance,
    this.difference,
    this.auditedAtWib,
  });

  factory MonthlyAuditModel.fromJson(Map<String, dynamic> json) {
    final auditMap = json['audit'] as Map<String, dynamic>?;
    return MonthlyAuditModel(
      periodMonth:
          (json['period_month'] as String?) ??
          (auditMap?['period_month'] as String?) ??
          '',
      status: MonthlyAuditStatus.fromValue(
        (json['status'] as String?) ?? (auditMap?['status'] as String?),
      ),
      schemaReady: json['schemaReady'] != false,
      accountId: auditMap?['account_id'] as String?,
      systemBalance: CurrencyFormatter.tryParseBigIntFromJson(
        auditMap?['system_balance'],
      ),
      actualBalance: CurrencyFormatter.tryParseBigIntFromJson(
        auditMap?['actual_balance'],
      ),
      difference: CurrencyFormatter.tryParseBigIntFromJson(
        auditMap?['difference'],
      ),
      auditedAtWib: DateWibFormatter.parseTimestampToWib(
        auditMap?['audited_at'] as String?,
      ),
    );
  }

  final String periodMonth;
  final MonthlyAuditStatus status;
  final bool schemaReady;
  final String? accountId;
  final int? systemBalance;
  final int? actualBalance;
  final int? difference;
  final DateTime? auditedAtWib;
}
