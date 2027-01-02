import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/utils/date_wib_formatter.dart';
import 'package:asisten_pribadi/data/models/accounts_snapshot.dart';
import 'package:asisten_pribadi/data/models/ledger_page_model.dart';
import 'package:asisten_pribadi/data/models/transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    DateWibFormatter.ensureInitialized();
  });

  group('TransactionModel', () {
    test('parses BIGINT string, UTC timestamp to WIB, items, and negative adjustment', () {
      final tx = TransactionModel.fromJson(<String, dynamic>{
        'id': 'tx-1',
        'type': 'adjustment',
        'title': 'Penyesuaian Kas',
        'category': 'Penyesuaian Kondisi Uang',
        'amount': '-25000',
        'note': 'Selisih kas',
        'source_method': 'monthly_audit',
        'real_balance_snapshot': '475000',
        'account_id': 'acc-1',
        'transaction_date': '2026-12-24T12:30:00Z', // 19:30 WIB
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'name': 'Air Mineral', 'qty': 2, 'price': 7000},
        ],
      });

      expect(tx.type, TransactionType.adjustment);
      expect(tx.amount, -25000);
      expect(tx.realBalanceSnapshot, 475000);
      expect(tx.transactionDateWib.hour, 19);
      expect(tx.transactionDateWib.minute, 30);
      expect(tx.isEditable, isTrue);
      expect(tx.isDeletableHere, isTrue);
      expect(tx.items.single.lineTotal, 7000);
      expect(tx.items.single.unitPrice, 3500);
    });

    test('parses extra_fee, discount_amount, and strips legacy combined note without duplication', () {
      final structured = TransactionModel.fromJson(<String, dynamic>{
        'id': 'tx-struct',
        'type': 'expense',
        'title': 'Belanja Online',
        'category': 'Shopping',
        'amount': 53000,
        'extra_fee': 5000,
        'discount_amount': 2000,
        'note': 'Beli kebutuhan kantor',
        'source_method': 'receipt_scan',
        'account_id': 'acc-1',
        'transaction_date': '2026-12-24T12:00:00+07:00',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'name': 'Kertas A4', 'qty': 1, 'line_total': 50000},
        ],
      });
      expect(structured.extraFee, 5000);
      expect(structured.discountAmount, 2000);
      expect(structured.effectiveItemsSubtotal, 50000);
      expect(structured.cleanUserNote, 'Beli kebutuhan kantor');

      // Legacy combined note with item/fee/discount + Catatan:
      final legacyCombined = TransactionModel.fromJson(<String, dynamic>{
        'id': 'tx-legacy',
        'type': 'expense',
        'title': 'Warung Kopi',
        'category': 'Makanan & Minuman',
        'amount': 11000,
        'note':
            'Es Teh (2x Rp 5.000 = Rp 10.000), Biaya/Pajak: Rp 2.000, Diskon: Rp 1.000, Catatan: Pakai gelas sendiri',
        'source_method': 'manual',
        'account_id': 'acc-1',
        'transaction_date': '2026-12-24T12:00:00+07:00',
        'items': const <Map<String, dynamic>>[],
      });
      expect(legacyCombined.effectiveItems.single.name, 'Es Teh');
      expect(legacyCombined.effectiveItems.single.qty, 2);
      expect(legacyCombined.effectiveItems.single.lineTotal, 10000);
      expect(legacyCombined.effectiveExtraFee, 2000);
      expect(legacyCombined.effectiveDiscountAmount, 1000);
      expect(legacyCombined.cleanUserNote, 'Pakai gelas sendiri');

      // Legacy combined note without Catatan: returns null cleanUserNote
      final legacyNoUserNote = TransactionModel.fromJson(<String, dynamic>{
        'id': 'tx-legacy-2',
        'type': 'expense',
        'title': 'Minimarket',
        'category': 'Kebutuhan Harian',
        'amount': 12000,
        'note': 'Roti (1x Rp 10.000 = Rp 10.000), Biaya/Pajak: Rp 2.000',
        'source_method': 'manual',
        'account_id': 'acc-1',
        'transaction_date': '2026-12-24T12:00:00+07:00',
      });
      expect(legacyNoUserNote.effectiveItems.single.name, 'Roti');
      expect(legacyNoUserNote.effectiveExtraFee, 2000);
      expect(legacyNoUserNote.cleanUserNote, isNull);

      // Legacy receipt_scan note matching auto-generated item summary is stripped
      final legacyScanSummary = TransactionModel.fromJson(<String, dynamic>{
        'id': 'tx-legacy-3',
        'type': 'expense',
        'title': 'Indomaret',
        'category': 'Makanan & Minuman',
        'amount': 19500,
        'note': 'Air Mineral 600ml x2, Roti Coklat x1',
        'source_method': 'receipt_scan',
        'account_id': 'acc-1',
        'transaction_date': '2026-12-24T12:00:00+07:00',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'name': 'Air Mineral 600ml', 'qty': 2, 'line_total': 7000},
          <String, dynamic>{'name': 'Roti Coklat', 'qty': 1, 'line_total': 12500},
        ],
      });
      expect(legacyScanSummary.cleanUserNote, isNull);
    });

    test('computes signedDeltaFor across all 9 transaction types including filtered transfer', () {
      TransactionModel buildTx(
        TransactionType type,
        int amount, {
        String? toAccountId,
      }) {
        return TransactionModel(
          id: 't-${type.value}',
          type: type,
          title: 'Test',
          category: 'Lainnya',
          amount: amount,
          items: const <TransactionItemModel>[],
          sourceMethod: 'manual',
          accountId: 'acc-1',
          toAccountId: toAccountId,
          transactionDateWib: DateTime(2026, 12, 24, 10, 0),
        );
      }

      expect(buildTx(TransactionType.income, 1000).signedDeltaFor(null), 1000);
      expect(
        buildTx(TransactionType.loanRepayment, 1000).signedDeltaFor(null),
        1000,
      );
      expect(buildTx(TransactionType.debtIn, 1000).signedDeltaFor(null), 1000);
      expect(
        buildTx(TransactionType.openingBalance, 1000).signedDeltaFor(null),
        1000,
      );

      expect(
        buildTx(TransactionType.expense, 1000).signedDeltaFor(null),
        -1000,
      );
      expect(
        buildTx(TransactionType.loanOut, 1000).signedDeltaFor(null),
        -1000,
      );
      expect(
        buildTx(TransactionType.debtRepayment, 1000).signedDeltaFor(null),
        -1000,
      );

      expect(
        buildTx(TransactionType.adjustment, -450).signedDeltaFor(null),
        -450,
      );
      expect(
        buildTx(TransactionType.adjustment, 450).signedDeltaFor(null),
        450,
      );

      final transfer = buildTx(
        TransactionType.internalTransfer,
        50000,
        toAccountId: 'acc-2',
      );
      expect(transfer.signedDeltaFor(null), 0);
      expect(transfer.signedDeltaFor('acc-1'), -50000);
      expect(transfer.signedDeltaFor('acc-2'), 50000);
      expect(transfer.signedDeltaFor('acc-3'), 0);

      expect(buildTx(TransactionType.loanOut, 1000).isDeletableHere, isFalse);
      expect(buildTx(TransactionType.debtIn, 1000).isDeletableHere, isFalse);
      expect(
        buildTx(TransactionType.internalTransfer, 1000).isEditable,
        isFalse,
      );
    });
  });

  group('LedgerPage & AccountsSnapshot', () {
    test('parses LedgerPage and skips malformed items safely', () {
      final page = LedgerPage.fromJson(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'tx-ok',
            'type': 'expense',
            'title': 'Kopi',
            'category': 'Makanan & Minuman',
            'amount': 20000,
            'account_id': 'acc-1',
            'transaction_date': '2026-12-24T10:00:00+07:00',
          },
          <String, dynamic>{'id': '', 'type': 'bad_type'},
        ],
        'totalCount': 60,
        'limit': 50,
        'offset': 0,
        'hasMore': true,
        'periodSummary': <String, dynamic>{
          'periodIncome': 500000,
          'periodExpense': 20000,
          'periodAdjustment': -5000,
        },
        'overview': <String, dynamic>{
          'realBalance': '1480000',
          'totalTransactions': 60,
        },
      });

      expect(page.items, hasLength(1));
      expect(page.items.single.id, 'tx-ok');
      expect(page.hasMore, isTrue);
      expect(page.summary.income, 500000);
      expect(page.summary.expense, 20000);
      expect(page.summary.adjustment, -5000);
      expect(page.realBalance, 1480000);
    });

    test('parses AccountsSnapshot safely', () {
      final snapshot = AccountsSnapshot.fromJson(<String, dynamic>{
        'accounts': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'acc-1',
            'kind': 'bank',
            'name': 'BCA',
            'balance': '1000000',
            'movement_count': 4,
          },
        ],
        'totalBalance': '1000000',
      });

      expect(snapshot.accounts, hasLength(1));
      expect(snapshot.totalBalance, 1000000);
    });
  });
}
