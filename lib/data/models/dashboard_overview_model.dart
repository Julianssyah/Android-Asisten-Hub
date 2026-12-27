import '../../core/utils/currency_formatter.dart';
import 'schedule_model.dart';
import 'subscription_model.dart';
import 'todo_model.dart';

enum MonthlyAuditStatus {
  pending('pending'),
  completed('completed'),
  dismissed('dismissed');

  const MonthlyAuditStatus(this.value);
  final String value;

  static MonthlyAuditStatus fromValue(String? raw) {
    for (final status in MonthlyAuditStatus.values) {
      if (status.value == raw) return status;
    }
    return MonthlyAuditStatus.pending;
  }
}

class DashboardFinanceSummary {
  const DashboardFinanceSummary({
    required this.realBalance,
    required this.totalTransactions,
    required this.monthIncome,
    required this.monthExpense,
    required this.auditStatus,
    required this.needsAudit,
  });

  factory DashboardFinanceSummary.fromJson(Map<String, dynamic> json) {
    return DashboardFinanceSummary(
      realBalance:
          CurrencyFormatter.tryParseBigIntFromJson(json['real_balance']) ?? 0,
      totalTransactions:
          CurrencyFormatter.tryParseBigIntFromJson(
            json['total_transactions'],
          ) ??
          0,
      monthIncome:
          CurrencyFormatter.tryParseBigIntFromJson(json['month_income']) ?? 0,
      monthExpense:
          CurrencyFormatter.tryParseBigIntFromJson(json['month_expense']) ?? 0,
      auditStatus: MonthlyAuditStatus.fromValue(
        json['audit_status'] as String?,
      ),
      needsAudit: json['needs_audit'] == true,
    );
  }

  final int realBalance;
  final int totalTransactions;
  final int monthIncome;
  final int monthExpense;
  final MonthlyAuditStatus auditStatus;
  final bool needsAudit;
}

class DashboardOverviewModel {
  const DashboardOverviewModel({
    required this.today,
    required this.periodMonth,
    required this.finance,
    required this.todaySchedules,
    required this.todayTodos,
    required this.tomorrowTodos,
    required this.upcomingBills,
    required this.alertBills,
  });

  factory DashboardOverviewModel.fromJson(Map<String, dynamic> json) {
    final financeMap =
        (json['finance'] as Map<String, dynamic>?) ?? const <String, dynamic>{};

    return DashboardOverviewModel(
      today: (json['today'] as String?) ?? '',
      periodMonth: (json['period_month'] as String?) ?? '',
      finance: DashboardFinanceSummary.fromJson(financeMap),
      todaySchedules: _parseList(
        json['today_schedules'],
        ScheduleModel.fromJson,
      ),
      todayTodos: _parseList(json['today_todos'], TodoModel.fromJson),
      tomorrowTodos: _parseList(json['tomorrow_todos'], TodoModel.fromJson),
      upcomingBills: _parseList(
        json['upcoming_bills'],
        SubscriptionModel.fromJson,
      ),
      alertBills: _parseList(json['alert_bills'], SubscriptionModel.fromJson),
    );
  }

  static List<T> _parseList<T>(
    Object? raw,
    T Function(Map<String, dynamic>) mapper,
  ) {
    if (raw is! List) return <T>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(mapper)
        .toList(growable: false);
  }

  final String today;
  final String periodMonth;
  final DashboardFinanceSummary finance;
  final List<ScheduleModel> todaySchedules;
  final List<TodoModel> todayTodos;
  final List<TodoModel> tomorrowTodos;
  final List<SubscriptionModel> upcomingBills;
  final List<SubscriptionModel> alertBills;
}
