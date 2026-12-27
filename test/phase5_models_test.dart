import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/data/models/dashboard_overview_model.dart';
import 'package:asisten_pribadi/data/models/loan_model.dart';
import 'package:asisten_pribadi/data/models/monthly_audit_model.dart';
import 'package:asisten_pribadi/data/models/subscription_payment_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_10y.dart' as tz;

void main() {
  setUpAll(() {
    tz.initializeTimeZones();
  });

  group('Phase 5 models', () {
    test('LoansOverviewSnapshot parses items, derived remaining, mutations, and summaries', () {
      final snapshot = LoansOverviewSnapshot.fromJson(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'loan-1',
            'direction': 'receivable',
            'funding_mode': 'account',
            'borrower_name': 'Budi Santoso',
            'principal_amount': '5000000',
            'loan_date': '2026-12-20T03:00:00Z', // 10:00 WIB
            'due_date': '2026-12-30',
            'note': 'Modal usaha',
            'transactions': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'tx-out',
                'type': 'loan_out',
                'amount': 5000000,
                'account_id': 'acc-1',
                'transaction_date': '2026-12-20T03:00:00Z',
              },
              <String, dynamic>{
                'id': 'tx-rep',
                'type': 'loan_repayment',
                'amount': 1500000,
                'account_id': 'acc-1',
                'transaction_date': '2026-12-22T05:00:00Z',
              },
            ],
          },
          <String, dynamic>{
            'id': 'loan-2',
            'direction': 'payable',
            'funding_mode': 'direct_cover',
            'borrower_name': 'Andi',
            'principal_amount': 200000,
            'loan_date': '2026-12-21T07:00:00Z',
            'due_date': null,
            'transactions': const <Map<String, dynamic>>[],
          },
        ],
        'derived': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'loan-1',
            'direction': 'receivable',
            'fundingMode': 'account',
            'principal': 5000000,
            'paid': 1500000,
            'remaining': 3500000,
            'status': 'hutang',
          },
          <String, dynamic>{
            'id': 'loan-2',
            'direction': 'payable',
            'fundingMode': 'direct_cover',
            'principal': 200000,
            'paid': 0,
            'remaining': 200000,
            'status': 'hutang',
          },
        ],
        'summary': <String, dynamic>{
          'totalPrincipal': 5200000,
          'totalPaid': 1500000,
          'totalRemaining': 3700000,
          'activeCount': 2,
          'settledCount': 0,
        },
        'receivableSummary': <String, dynamic>{
          'totalPrincipal': 5000000,
          'totalPaid': 1500000,
          'totalRemaining': 3500000,
          'activeCount': 1,
          'settledCount': 0,
        },
        'payableSummary': <String, dynamic>{
          'totalPrincipal': 200000,
          'totalPaid': 0,
          'totalRemaining': 200000,
          'activeCount': 1,
          'settledCount': 0,
        },
      });

      expect(snapshot.items.length, 2);
      final receivable = snapshot.items[0];
      expect(receivable.direction, LoanDirection.receivable);
      expect(receivable.principalAmount, 5000000);
      expect(receivable.paidAmount, 1500000);
      expect(receivable.remainingAmount, 3500000);
      expect(receivable.accountId, 'acc-1');
      expect(receivable.loanDateWib.hour, 10);
      expect(receivable.mutations.first.id, 'tx-rep'); // sorted newest first

      final payable = snapshot.items[1];
      expect(payable.direction, LoanDirection.payable);
      expect(payable.fundingMode, PayableFundingMode.directCover);
      expect(payable.accountId, isNull);
      expect(snapshot.receivableSummary.totalRemaining, 3500000);
      expect(snapshot.payableSummary.totalRemaining, 200000);
    });

    test('MonthlyAuditModel parses pending and completed audit statuses', () {
      final pending = MonthlyAuditModel.fromJson(<String, dynamic>{
        'period_month': '2026-12',
        'status': 'pending',
        'audit': null,
        'schemaReady': true,
      });
      expect(pending.status, MonthlyAuditStatus.pending);
      expect(pending.schemaReady, isTrue);

      final completed = MonthlyAuditModel.fromJson(<String, dynamic>{
        'period_month': '2026-12',
        'status': 'completed',
        'audit': <String, dynamic>{
          'period_month': '2026-12',
          'status': 'completed',
          'account_id': 'acc-1',
          'system_balance': 1000000,
          'actual_balance': 950000,
          'difference': -50000,
          'audited_at': '2026-12-25T01:00:00Z',
        },
        'schemaReady': true,
      });
      expect(completed.status, MonthlyAuditStatus.completed);
      expect(completed.difference, -50000);
      expect(completed.auditedAtWib?.hour, 8);
    });

    test('SubscriptionsSnapshot parses items and recentPayments cleanly', () {
      final snapshot = SubscriptionsSnapshot.fromJson(<String, dynamic>{
        'today': '2026-12-25',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sub-1',
            'name': 'Listrik PLN',
            'amount': 450000,
            'category': 'Tagihan & Pulsa',
            'default_account_id': 'acc-1',
            'billing_cycle': 'monthly',
            'next_due_date': '2026-12-26',
            'remind_days_before': 3,
            'is_active': true,
            'days_until_due': 1,
          },
        ],
        'recentPayments': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'pay-1',
            'subscription_id': 'sub-1',
            'transaction_id': 'tx-pay-1',
            'due_date': '2026-11-26',
            'paid_amount': '450000',
            'paid_at': '2026-11-26T04:00:00Z',
          },
        ],
      });

      expect(snapshot.items.single.isDueSoon, isTrue);
      expect(snapshot.recentPayments.single.paidAmount, 450000);
      expect(snapshot.recentPayments.single.paidAtWib.hour, 11);
    });
  });
}
