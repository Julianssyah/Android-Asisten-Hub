import { assertOwnedRecord, authenticateRequest } from '../../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  PAYABLE_FUNDING_MODES_LIST,
} from '../../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  getRequestQuery,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../../_lib/response.js';
import {
  parseEnum,
  parseSafeInteger,
  parseString,
  parseUuid,
  parseWibDateString,
  parseWibTimestamp,
  pickAllowedFields,
} from '../../_lib/validation.js';

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['PATCH', 'DELETE'])) {
    return undefined;
  }

  try {
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    const query = getRequestQuery(req);
    const loanId = parseUuid(req.params?.id || query.id, 'id');

    const { data: existing, error: fetchError } = await auth.db
      .from('finance_loans')
      .select('id, user_id, direction, funding_mode, borrower_name, principal_amount, loan_date, due_date, note')
      .eq('id', loanId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (fetchError) throw fetchError;
    assertOwnedRecord(existing, auth.userId, 'Data pinjaman');

    if (req.method === 'DELETE') {
      if (auth.authMode === 'jwt') {
        const { error: delErr } = await auth.db.rpc('finance_delete_loan', {
          p_loan_id: loanId,
        });
        if (delErr) throw delErr;
      } else {
        if (existing.direction === 'receivable') {
          const { error: e1 } = await auth.db
            .from('transactions')
            .delete()
            .eq('loan_id', loanId)
            .eq('user_id', auth.userId)
            .eq('type', 'loan_out');
          if (e1) throw e1;

          const { error: e2 } = await auth.db
            .from('transactions')
            .delete()
            .eq('loan_id', loanId)
            .eq('user_id', auth.userId)
            .eq('type', 'loan_repayment');
          if (e2) throw e2;
        } else {
          const { error: e1 } = await auth.db
            .from('transactions')
            .delete()
            .eq('loan_id', loanId)
            .eq('user_id', auth.userId)
            .eq('type', 'debt_repayment');
          if (e1) throw e1;

          const { error: e2 } = await auth.db
            .from('transactions')
            .delete()
            .eq('loan_id', loanId)
            .eq('user_id', auth.userId)
            .eq('type', 'debt_in');
          if (e2) throw e2;
        }

        const { error: delLoanErr } = await auth.db
          .from('finance_loans')
          .delete()
          .eq('id', loanId)
          .eq('user_id', auth.userId);
        if (delLoanErr) throw delLoanErr;
      }

      return sendSuccess(res, { deleted: true, id: loanId });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'borrower_name',
      'principal_amount',
      'account_id',
      'loan_date',
      'due_date',
      'note',
      'funding_mode',
    ]);

    const borrowerName =
      body.borrower_name !== undefined
        ? parseString(body.borrower_name, 'borrower_name', {
            minLength: 1,
            maxLength: 120,
          })
        : existing.borrower_name;

    const principalAmount =
      body.principal_amount !== undefined
        ? parseSafeInteger(body.principal_amount, 'principal_amount', {
            positive: true,
          })
        : existing.principal_amount;

    const nextFundingMode =
      existing.direction === 'receivable'
        ? 'account'
        : body.funding_mode !== undefined && body.funding_mode !== null
          ? parseEnum(body.funding_mode, PAYABLE_FUNDING_MODES_LIST, 'funding_mode')
          : existing.funding_mode;

    const accountId =
      nextFundingMode === 'account'
        ? parseUuid(body.account_id, 'account_id')
        : null;

    const loanDate =
      body.loan_date !== undefined
        ? parseWibTimestamp(body.loan_date, 'loan_date')
        : existing.loan_date;

    const dueDate =
      body.due_date !== undefined
        ? parseWibDateString(body.due_date, 'due_date', { required: false })
        : existing.due_date;

    const note =
      body.note !== undefined
        ? parseString(body.note, 'note', {
            required: false,
            nullable: true,
            maxLength: 500,
          })
        : existing.note;

    if (accountId) {
      await assertAccountOwnedByUser(auth.db, auth.userId, accountId);
    }

    if (auth.authMode === 'jwt') {
      const { error: updErr } = await auth.db.rpc('finance_update_loan', {
        p_loan_id: loanId,
        p_borrower_name: borrowerName,
        p_principal: principalAmount,
        p_account_id: accountId,
        p_loan_date: loanDate,
        p_due_date: dueDate,
        p_note: note ?? null,
        p_funding_mode: existing.direction === 'payable' ? nextFundingMode : null,
      });
      if (updErr) throw updErr;

      return sendSuccess(res, { id: loanId, updated: true });
    }

    // API Key path
    const repaymentType =
      existing.direction === 'payable' ? 'debt_repayment' : 'loan_repayment';
    const { data: repayRows, error: repayErr } = await auth.db
      .from('transactions')
      .select('amount')
      .eq('loan_id', loanId)
      .eq('user_id', auth.userId)
      .eq('type', repaymentType);
    if (repayErr) throw repayErr;

    const paid = (repayRows || []).reduce(
      (sum, row) => sum + Math.trunc(Number(row?.amount) || 0),
      0
    );
    if (principalAmount < paid) {
      throw new ApiError(
        400,
        'INVALID_PRINCIPAL',
        'Pokok pinjaman tidak boleh lebih kecil dari total yang sudah dibayar.'
      );
    }

    const { error: updLoanErr } = await auth.db
      .from('finance_loans')
      .update({
        borrower_name: borrowerName,
        principal_amount: principalAmount,
        funding_mode: nextFundingMode,
        loan_date: loanDate,
        due_date: dueDate,
        note: note ?? null,
      })
      .eq('id', loanId)
      .eq('user_id', auth.userId);
    if (updLoanErr) throw updLoanErr;

    if (existing.direction === 'receivable') {
      await auth.db
        .from('transactions')
        .update({
          amount: principalAmount,
          account_id: accountId,
          title: `Pinjaman ke ${borrowerName}`,
          transaction_date: loanDate,
          note: note ?? null,
        })
        .eq('loan_id', loanId)
        .eq('user_id', auth.userId)
        .eq('type', 'loan_out');

      await auth.db
        .from('transactions')
        .update({ title: `Pembayaran pinjaman ${borrowerName}` })
        .eq('loan_id', loanId)
        .eq('user_id', auth.userId)
        .eq('type', 'loan_repayment');
    } else {
      if (nextFundingMode === 'account') {
        const { data: existingDebtIn } = await auth.db
          .from('transactions')
          .select('id')
          .eq('loan_id', loanId)
          .eq('user_id', auth.userId)
          .eq('type', 'debt_in')
          .maybeSingle();

        if (existingDebtIn?.id) {
          await auth.db
            .from('transactions')
            .update({
              amount: principalAmount,
              account_id: accountId,
              title: `Hutang dari ${borrowerName}`,
              transaction_date: loanDate,
              note: note ?? null,
            })
            .eq('id', existingDebtIn.id)
            .eq('user_id', auth.userId);
        } else {
          await auth.db.from('transactions').insert({
            user_id: auth.userId,
            type: 'debt_in',
            title: `Hutang dari ${borrowerName}`,
            category: 'Pinjaman Masuk',
            amount: principalAmount,
            account_id: accountId,
            loan_id: loanId,
            transaction_date: loanDate,
            note: note ?? null,
          });
        }
      } else {
        await auth.db
          .from('transactions')
          .delete()
          .eq('loan_id', loanId)
          .eq('user_id', auth.userId)
          .eq('type', 'debt_in');
      }

      await auth.db
        .from('transactions')
        .update({ title: `Pembayaran hutang ke ${borrowerName}` })
        .eq('loan_id', loanId)
        .eq('user_id', auth.userId)
        .eq('type', 'debt_repayment');
    }

    return sendSuccess(res, { id: loanId, updated: true });
  } catch (err) {
    return handleApiError(res, err);
  }
}
