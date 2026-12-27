import { authenticateRequest } from '../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  getAccountBalanceForUser,
  LOAN_DIRECTIONS_LIST,
  LOAN_SELECT_COLUMNS,
  normalizeDerivedLoanRow,
  PAYABLE_FUNDING_MODES_LIST,
} from '../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  getRequestQuery,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../_lib/response.js';
import {
  parseEnum,
  parseSafeInteger,
  parseString,
  parseUuid,
  parseWibDateString,
  parseWibTimestamp,
  pickAllowedFields,
} from '../_lib/validation.js';

function summarizeDerived(items = []) {
  let totalPrincipal = 0;
  let totalPaid = 0;
  let totalRemaining = 0;
  let activeCount = 0;
  let settledCount = 0;

  for (const row of items) {
    totalPrincipal += row.principal;
    totalPaid += row.paid;
    totalRemaining += row.remaining;
    if (row.status === 'lunas') {
      settledCount += 1;
    } else {
      activeCount += 1;
    }
  }

  return {
    totalPrincipal,
    totalPaid,
    totalRemaining,
    activeCount,
    settledCount,
  };
}

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET', 'POST'])) {
    return undefined;
  }

  try {
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    if (req.method === 'GET') {
      const query = getRequestQuery(req);
      const directionFilter = query.direction
        ? parseEnum(query.direction, LOAN_DIRECTIONS_LIST, 'direction')
        : null;

      let dbQuery = auth.db
        .from('finance_loans')
        .select(LOAN_SELECT_COLUMNS)
        .eq('user_id', auth.userId)
        .order('loan_date', { ascending: false });

      if (directionFilter) {
        dbQuery = dbQuery.eq('direction', directionFilter);
      }

      const { data, error } = await dbQuery;
      if (error) throw error;

      const items = Array.isArray(data) ? data : [];
      const derived = items.map(normalizeDerivedLoanRow);
      const receivables = derived.filter((l) => l.direction === 'receivable');
      const payables = derived.filter((l) => l.direction === 'payable');

      return sendSuccess(res, {
        items,
        derived,
        summary: summarizeDerived(derived),
        receivableSummary: summarizeDerived(receivables),
        payableSummary: summarizeDerived(payables),
      });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'borrower_name',
      'principal_amount',
      'account_id',
      'loan_date',
      'due_date',
      'note',
      'direction',
      'funding_mode',
    ]);

    const direction = parseEnum(body.direction, LOAN_DIRECTIONS_LIST, 'direction', {
      required: false,
      defaultValue: 'receivable',
    });
    const fundingMode =
      direction === 'receivable'
        ? 'account'
        : parseEnum(body.funding_mode, PAYABLE_FUNDING_MODES_LIST, 'funding_mode', {
            required: false,
            defaultValue: 'account',
          });

    const borrowerName = parseString(body.borrower_name, 'borrower_name', {
      minLength: 1,
      maxLength: 120,
    });
    const principalAmount = parseSafeInteger(
      body.principal_amount,
      'principal_amount',
      { positive: true }
    );
    const accountId =
      fundingMode === 'account'
        ? parseUuid(body.account_id, 'account_id')
        : null;
    const loanDate = parseWibTimestamp(body.loan_date, 'loan_date', {
      required: false,
      defaultNow: true,
    });
    const dueDate = parseWibDateString(body.due_date, 'due_date', {
      required: false,
    });
    const note = parseString(body.note, 'note', {
      required: false,
      nullable: true,
      maxLength: 500,
    });

    if (accountId) {
      await assertAccountOwnedByUser(auth.db, auth.userId, accountId);
    }

    if (auth.authMode === 'jwt') {
      const { data: loanId, error } = await auth.db.rpc('finance_create_loan', {
        p_borrower_name: borrowerName,
        p_principal: principalAmount,
        p_account_id: accountId,
        p_loan_date: loanDate,
        p_due_date: dueDate,
        p_note: note ?? null,
        p_direction: direction,
        p_funding_mode: fundingMode,
      });

      if (error) throw error;
      return sendSuccess(res, { id: loanId }, 201);
    }

    // API Key path
    if (direction === 'receivable' && accountId) {
      const currentBalance = await getAccountBalanceForUser(
        auth.db,
        auth.userId,
        accountId
      );
      if (currentBalance < principalAmount) {
        throw new ApiError(
          400,
          'INSUFFICIENT_BALANCE',
          'Maaf, saldo di tempat ini tidak mencukupi.'
        );
      }
    }

    const { data: loanRow, error: loanErr } = await auth.db
      .from('finance_loans')
      .insert({
        user_id: auth.userId,
        direction,
        funding_mode: fundingMode,
        borrower_name: borrowerName,
        principal_amount: principalAmount,
        loan_date: loanDate,
        due_date: dueDate,
        note: note ?? null,
      })
      .select('id')
      .single();

    if (loanErr) throw loanErr;

    if (direction === 'receivable' || fundingMode === 'account') {
      const txRecord =
        direction === 'receivable'
          ? {
              user_id: auth.userId,
              type: 'loan_out',
              title: `Pinjaman ke ${borrowerName}`,
              category: 'Pinjaman Keluar',
              amount: principalAmount,
              account_id: accountId,
              loan_id: loanRow.id,
              transaction_date: loanDate,
              note: note ?? null,
            }
          : {
              user_id: auth.userId,
              type: 'debt_in',
              title: `Hutang dari ${borrowerName}`,
              category: 'Pinjaman Masuk',
              amount: principalAmount,
              account_id: accountId,
              loan_id: loanRow.id,
              transaction_date: loanDate,
              note: note ?? null,
            };

      const { error: txErr } = await auth.db.from('transactions').insert(txRecord);
      if (txErr) {
        await auth.db
          .from('finance_loans')
          .delete()
          .eq('id', loanRow.id)
          .eq('user_id', auth.userId);
        throw txErr;
      }
    }

    return sendSuccess(res, { id: loanRow.id }, 201);
  } catch (err) {
    return handleApiError(res, err);
  }
}
