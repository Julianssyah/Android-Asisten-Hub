import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/utils/date_wib_formatter.dart';
import 'package:asisten_pribadi/data/models/account_balance_model.dart';
import 'package:asisten_pribadi/data/models/dashboard_overview_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    DateWibFormatter.ensureInitialized();
  });

  group('DashboardOverviewModel', () {
    test('parses complete /api/v1/dashboard payload into typed models with WIB times', () {
      final overview = DashboardOverviewModel.fromJson(<String, dynamic>{
        'today': '2026-12-24',
        'period_month': '2026-12',
        'finance': <String, dynamic>{
          'real_balance': 1500000,
          'total_transactions': 8,
          'month_income': 2000000,
          'month_expense': 500000,
          'audit_status': 'pending',
          'needs_audit': true,
        },
        'today_schedules': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sch-1',
            'title': 'Daily Standup',
            'category': 'Sekolah / Kerja',
            'start_at': '2026-12-24T02:00:00Z', // 09:00 WIB
            'is_all_day': false,
            'remind_minutes_before': 15,
            'is_completed': false,
          },
        ],
        'today_todos': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'td-1',
            'task_title': 'Bayar listrik',
            'target_date': '2026-12-24',
            'priority': 'high',
            'is_done': false,
            'auto_rollover': true,
            'rolled_over_from': '2026-12-23',
          },
        ],
        'tomorrow_todos': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'td-2',
            'task_title': 'Review anggaran',
            'target_date': '2026-12-25',
            'priority': 'low',
            'is_done': false,
            'auto_rollover': true,
          },
        ],
        'upcoming_bills': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sub-1',
            'name': 'Internet',
            'amount': 350000,
            'category': 'Tagihan & Pulsa',
            'billing_cycle': 'monthly',
            'next_due_date': '2026-12-26',
            'remind_days_before': 3,
            'is_active': true,
            'days_until_due': 2,
          },
        ],
        'alert_bills': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sub-1',
            'name': 'Internet',
            'amount': 350000,
            'category': 'Tagihan & Pulsa',
            'billing_cycle': 'monthly',
            'next_due_date': '2026-12-26',
            'remind_days_before': 3,
            'is_active': true,
            'days_until_due': 2,
          },
        ],
      });

      expect(overview.today, '2026-12-24');
      expect(overview.periodMonth, '2026-12');
      expect(overview.finance.realBalance, 1500000);
      expect(overview.finance.needsAudit, isTrue);
      expect(overview.finance.auditStatus, MonthlyAuditStatus.pending);
      expect(overview.todaySchedules.single.startAtWib.hour, 9);
      expect(overview.todayTodos.single.priority, TodoPriority.high);
      expect(overview.todayTodos.single.rolledOverFrom, '2026-12-23');
      expect(overview.tomorrowTodos.single.targetDate, '2026-12-25');
      expect(overview.upcomingBills.single.isDueSoon, isTrue);
      expect(overview.upcomingBills.single.isOverdue, isFalse);
    });

    test('parses AccountBalanceModel BIGINT string safely', () {
      final account = AccountBalanceModel.fromJson(<String, dynamic>{
        'id': 'acc-1',
        'kind': 'bank',
        'name': 'BCA',
        'balance': '9500000',
        'movement_count': 12,
      });

      expect(account.kind, AccountKind.bank);
      expect(account.balance, 9500000);
      expect(account.movementCount, 12);
    });
  });
}
