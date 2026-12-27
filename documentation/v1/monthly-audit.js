import { authenticateRequest } from '../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  getAccountBalanceForUser,
  getLastDayOfPreviousMonthWibTimestamp,
  isSchemaMissingError,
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
  formatInstantAsWibIso,
  parseBoolean,
  parseEnum,
  parsePeriodMonth,
  parseSafeInteger,
  parseString,
  parseUuid,
  parseWibTimestamp,
  pickAllowedFields,
} from '../_lib/validation.js';

function getCurrentWibPeriodMonth(now = new Date()) {
  return formatInstantAsWibIso(now).slice(0, 7);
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
      const periodMonth = query.period_month
        ? parsePeriodMonth(query.period_month, 'period_month')
        : getCurrentWibPeriodMonth();

      const { data, error } = await auth.db
        .from('monthly_audits')
        .select('*')
        .eq('user_id', auth.userId)
        .eq('period_month', periodMonth)
        .maybeSingle();

      if (error) {
        if (isSchemaMissingError(error)) {
          return sendSuccess(res, {
            period_month: periodMonth,
            status: 'pending',
            audit: null,
            schemaReady: false,
          });
        }
        throw error;
      }

      return sendSuccess(res, {
        period_month: periodMonth,
        status: data?.status || 'pending',
        audit: data || null,
        schemaReady: true,
      });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'period_month',
      'status',
      'account_id',
      'actual_balance',
      'record_to_last_month',
      'transaction_date',
      'note',
    ]);

    const periodMonth = parsePeriodMonth(
      body.period_month || getCurrentWibPeriodMonth(),
      'period_month'
    );
    const status = parseEnum(body.status, ['completed', 'dismissed'], 'status');
    const recordToLastMonth = parseBoolean(
      body.record_to_last_month,
      'record_to_last_month',
      { defaultValue: false }
    );
    const note = parseString(body.note, 'note', {
      required: false,
      nullable: true,
      maxLength: 500,
    });

    let accountId = null;
    let actualBalance = null;
    let transactionDateIso = null;

    if (status === 'completed') {
      accountId = parseUuid(body.account_id, 'account_id');
      actualBalance = parseSafeInteger(body.actual_balance, 'actual_balance', {
        nonNegative: true,
      });
      await assertAccountOwnedByUser(auth.db, auth.userId, accountId);

      transactionDateIso = recordToLastMonth
        ? getLastDayOfPreviousMonthWibTimestamp(periodMonth)
        : body.transaction_date
          ? parseWibTimestamp(body.transaction_date, 'transaction_date')
          : formatInstantAsWibIso(new Date());
    }

    if (auth.authMode === 'jwt') {
      const { data, error } = await auth.db.rpc('save_monthly_audit', {
        p_period_month: periodMonth,
        p_status: status,
        p_account_id: accountId,
        p_actual_balance: actualBalance,
        p_transaction_date: transactionDateIso,
        p_note: note ?? null,
      });

      if (error) {
        if (isSchemaMissingError(error)) {
          throw new ApiError(
            503,
            'SCHEMA_NOT_READY',
            'Tabel monthly_audits atau RPC save_monthly_audit belum tersedia. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
          );
        }
        throw error;
      }

      return sendSuccess(res, data, 200);
    }

    // API Key path
    const { data: existing, error: existingErr } = await auth.db
      .from('monthly_audits')
      .select('*')
      .eq('user_id', auth.userId)
      .eq('period_month', periodMonth)
      .maybeSingle();

    if (existingErr) {
      if (isSchemaMissingError(existingErr)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel monthly_audits belum tersedia. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
        );
      }
      throw existingErr;
    }

    if (status === 'dismissed') {
      if (existing?.status === 'completed') {
        return sendSuccess(res, existing, 200);
      }

      const { data: upserted, error: upsertErr } = await auth.db
        .from('monthly_audits')
        .upsert(
          {
            user_id: auth.userId,
            period_month: periodMonth,
            status: 'dismissed',
            difference: 0,
            audited_at: new Date().toISOString(),
          },
          { onConflict: 'user_id,period_month' }
        )
        .select('*')
        .single();

      if (upsertErr) throw upsertErr;
      return sendSuccess(res, upserted, 200);
    }

    const systemBalance = await getAccountBalanceForUser(
      auth.db,
      auth.userId,
      accountId
    );
    const difference = actualBalance - systemBalance;
    let txId = null;

    if (difference !== 0) {
      const { data: createdTx, error: txErr } = await auth.db
        .from('transactions')
        .insert({
          user_id: auth.userId,
          type: 'adjustment',
          title: 'Penyesuaian Saldo Riil',
          category: 'Penyesuaian Kondisi Uang',
          amount: difference,
          note: note ?? null,
          account_id: accountId,
          source_method: 'monthly_audit',
          real_balance_snapshot: actualBalance,
          transaction_date: transactionDateIso,
        })
        .select('id')
        .single();

      if (txErr) throw txErr;
      txId = createdTx.id;
    }

    const { data: savedAudit, error: saveErr } = await auth.db
      .from('monthly_audits')
      .upsert(
        {
          user_id: auth.userId,
          period_month: periodMonth,
          status: 'completed',
          system_balance: systemBalance,
          actual_balance: actualBalance,
          difference,
          transaction_id: txId || existing?.transaction_id || null,
          account_id: accountId,
          audited_at: new Date().toISOString(),
        },
        { onConflict: 'user_id,period_month' }
      )
      .select('*')
      .single();

    if (saveErr) throw saveErr;
    return sendSuccess(res, savedAudit, 200);
  } catch (err) {
    return handleApiError(res, err);
  }
}
