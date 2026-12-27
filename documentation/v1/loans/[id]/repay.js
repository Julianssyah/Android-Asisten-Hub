import { assertOwnedRecord, authenticateRequest } from '../../../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  TRANSACTION_SELECT_COLUMNS,
} from '../../../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  getRequestQuery,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../../../_lib/response.js';
import {
  parseSafeInteger,
  parseString,
  parseUuid,
  parseWibTimestamp,
  pickAllowedFields,
} from '../../../_lib/validation.js';

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['POST'])) {
    return undefined;
  }

  try {
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    const query = getRequestQuery(req);
    const loanId = parseUuid(req.params?.id || query.id, 'id');

    const { data: loan, error: loanErr } = await auth.db
      .from('finance_loans')
      .select('id, user_id, direction, borrower_name, principal_amount')
      .eq('id', loanId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (loanErr) throw loanErr;
    assertOwnedRecord(loan, auth.userId, 'Data pinjaman');

    const rawBody = await parseJsonBody(req, { maxBytes: 16 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'amount',
      'account_id',
      'transaction_date',
      'note',
    ]);

    const amount = parseSafeInteger(body.amount, 'amount', { positive: true });
    const accountId = parseUuid(body.account_id, 'account_id');
    const transactionDate = parseWibTimestamp(
      body.transaction_date,
      'transaction_date',
      { required: false, defaultNow: true }
    );
    const note = parseString(body.note, 'note', {
      required: false,
      nullable: true,
      maxLength: 500,
    });

    await assertAccountOwnedByUser(auth.db, auth.userId, accountId);

    const isPayable = loan.direction === 'payable';
    const repaymentType = isPayable ? 'debt_repayment' : 'loan_repayment';

    const { data: existingPayments, error: paidErr } = await auth.db
      .from('transactions')
      .select('amount')
      .eq('loan_id', loanId)
      .eq('user_id', auth.userId)
      .eq('type', repaymentType);

    if (paidErr) throw paidErr;

    const alreadyPaid = (existingPayments || []).reduce(
      (sum, row) => sum + Math.trunc(Number(row?.amount) || 0),
      0
    );
    const remaining = Math.max(0, Number(loan.principal_amount) - alreadyPaid);

    if (amount > remaining) {
      throw new ApiError(
        400,
        'OVERPAYMENT',
        'Nominal pembayaran melebihi sisa pinjaman.'
      );
    }

    const { data: createdPayment, error: insertErr } = await auth.db
      .from('transactions')
      .insert({
        user_id: auth.userId,
        type: repaymentType,
        title: isPayable
          ? `Pembayaran hutang ke ${loan.borrower_name}`
          : `Pembayaran pinjaman ${loan.borrower_name}`,
        category: isPayable ? 'Pembayaran Hutang' : 'Pembayaran Pinjaman',
        amount,
        account_id: accountId,
        loan_id: loanId,
        transaction_date: transactionDate,
        note: note ?? null,
      })
      .select(TRANSACTION_SELECT_COLUMNS)
      .single();

    if (insertErr) throw insertErr;

    const nextRemaining = Math.max(0, remaining - amount);

    return sendSuccess(
      res,
      {
        payment: createdPayment,
        remaining: nextRemaining,
        status: nextRemaining === 0 ? 'lunas' : 'hutang',
      },
      201
    );
  } catch (err) {
    return handleApiError(res, err);
  }
}
