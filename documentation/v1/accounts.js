import { authenticateRequest } from '../_lib/auth.js';
import {
  ACCOUNT_KINDS_LIST,
  computeAccountBalancesFromRows,
} from '../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../_lib/response.js';
import {
  parseEnum,
  parseSafeInteger,
  parseString,
  pickAllowedFields,
} from '../_lib/validation.js';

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
      let rows = [];

      if (auth.authMode === 'jwt') {
        const { data, error } = await auth.db.rpc('get_account_balances');
        if (error) throw error;
        rows = Array.isArray(data) ? data : [];
      } else {
        const [accRes, txRes] = await Promise.all([
          auth.db
            .from('finance_accounts')
            .select('id, kind, name, created_at')
            .eq('user_id', auth.userId),
          auth.db
            .from('transactions')
            .select('type, amount, account_id, to_account_id')
            .eq('user_id', auth.userId),
        ]);
        if (accRes.error) throw accRes.error;
        if (txRes.error) throw txRes.error;
        rows = computeAccountBalancesFromRows(accRes.data || [], txRes.data || []);
      }

      const totalBalance = rows.reduce(
        (sum, acc) => sum + Math.trunc(Number(acc?.balance) || 0),
        0
      );

      return sendSuccess(res, {
        accounts: rows,
        totalBalance,
      });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 16 * 1024 });
    const body = pickAllowedFields(rawBody, ['kind', 'name', 'opening_balance']);

    const kind = parseEnum(body.kind, ACCOUNT_KINDS_LIST, 'kind');
    const name = parseString(body.name, 'name', { minLength: 1, maxLength: 60 });
    const openingBalance = parseSafeInteger(
      body.opening_balance ?? 0,
      'opening_balance',
      { required: false, nonNegative: true }
    );

    if (auth.authMode === 'jwt') {
      const { data: createdId, error } = await auth.db.rpc(
        'finance_create_account',
        {
          p_kind: kind,
          p_name: name,
          p_opening_balance: openingBalance,
        }
      );
      if (error) throw error;

      return sendSuccess(
        res,
        {
          id: createdId,
          kind,
          name,
          opening_balance: openingBalance,
        },
        201
      );
    }

    const { data: accRow, error: accErr } = await auth.db
      .from('finance_accounts')
      .insert({
        user_id: auth.userId,
        kind,
        name,
      })
      .select('id, kind, name, created_at')
      .single();

    if (accErr) throw accErr;

    if (openingBalance > 0) {
      const { error: openErr } = await auth.db.from('transactions').insert({
        user_id: auth.userId,
        type: 'opening_balance',
        title: `Saldo Awal ${name}`,
        category: 'Saldo Awal',
        amount: openingBalance,
        account_id: accRow.id,
        transaction_date: new Date().toISOString(),
      });

      if (openErr) {
        await auth.db
          .from('finance_accounts')
          .delete()
          .eq('id', accRow.id)
          .eq('user_id', auth.userId);
        throw openErr;
      }
    }

    if (!accRow?.id) {
      throw new ApiError(500, 'INTERNAL_SERVER_ERROR', 'Gagal membuat akun.');
    }

    return sendSuccess(
      res,
      {
        id: accRow.id,
        kind: accRow.kind,
        name: accRow.name,
        opening_balance: openingBalance,
      },
      201
    );
  } catch (err) {
    return handleApiError(res, err);
  }
}
