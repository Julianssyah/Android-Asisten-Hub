import { assertOwnedRecord, authenticateRequest } from '../../../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  computeNextDueDate,
  getAccountBalanceForUser,
  isSchemaMissingError,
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
  formatInstantAsWibIso,
  parseSafeInteger,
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
    const subscriptionId = parseUuid(req.params?.id || query.id, 'id');

    const rawBody = await parseJsonBody(req, { maxBytes: 16 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'account_id',
      'paid_amount',
      'paid_at',
    ]);

    const accountId = parseUuid(body.account_id, 'account_id');
    await assertAccountOwnedByUser(auth.db, auth.userId, accountId);

    const paidAmount =
      body.paid_amount !== undefined && body.paid_amount !== null
        ? parseSafeInteger(body.paid_amount, 'paid_amount', { positive: true })
        : null;
    const paidAtIso = parseWibTimestamp(body.paid_at, 'paid_at', {
      required: false,
      defaultNow: true,
    });

    if (auth.authMode === 'jwt') {
      const { data, error } = await auth.db.rpc('pay_subscription_bill', {
        p_subscription_id: subscriptionId,
        p_account_id: accountId,
        p_paid_amount: paidAmount,
        p_paid_at: paidAtIso || formatInstantAsWibIso(new Date()),
      });

      if (error) {
        if (isSchemaMissingError(error)) {
          throw new ApiError(
            503,
            'SCHEMA_NOT_READY',
            'RPC pay_subscription_bill belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
          );
        }
        throw error;
      }

      const row = Array.isArray(data) ? data[0] : data;
      return sendSuccess(res, row, 201);
    }

    // API Key path
    const { data: sub, error: subErr } = await auth.db
      .from('subscriptions')
      .select('*')
      .eq('id', subscriptionId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (subErr) {
      if (isSchemaMissingError(subErr)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel subscriptions belum tersedia di database.'
        );
      }
      throw subErr;
    }

    assertOwnedRecord(sub, auth.userId, 'Tagihan rutin');
    if (!sub.is_active) {
      throw new ApiError(
        404,
        'SUBSCRIPTION_NOT_FOUND',
        'Tagihan rutin tidak aktif.'
      );
    }

    const effectiveAmount = paidAmount ?? Math.trunc(Number(sub.amount) || 0);
    if (effectiveAmount <= 0) {
      throw new ApiError(400, 'INVALID_AMOUNT', 'Nominal tidak valid.');
    }

    const currentBalance = await getAccountBalanceForUser(
      auth.db,
      auth.userId,
      accountId
    );
    if (currentBalance < effectiveAmount) {
      throw new ApiError(
        400,
        'INSUFFICIENT_BALANCE',
        'Maaf, saldo di tempat ini tidak mencukupi.'
      );
    }

    const { data: createdTx, error: txErr } = await auth.db
      .from('transactions')
      .insert({
        user_id: auth.userId,
        type: 'expense',
        title: `Tagihan: ${sub.name}`,
        category: sub.category || 'Tagihan & Pulsa',
        amount: effectiveAmount,
        note: sub.note || null,
        account_id: accountId,
        source_method: 'subscription_auto',
        transaction_date: paidAtIso,
      })
      .select('id')
      .single();

    if (txErr) throw txErr;

    const { data: createdPay, error: payErr } = await auth.db
      .from('subscription_payments')
      .insert({
        user_id: auth.userId,
        subscription_id: sub.id,
        transaction_id: createdTx.id,
        due_date: sub.next_due_date,
        paid_amount: effectiveAmount,
        paid_at: paidAtIso,
      })
      .select('id')
      .single();

    if (payErr) {
      await auth.db
        .from('transactions')
        .delete()
        .eq('id', createdTx.id)
        .eq('user_id', auth.userId);
      throw payErr;
    }

    const nextDueDate = computeNextDueDate(sub.next_due_date, sub.billing_cycle);

    const { error: updErr } = await auth.db
      .from('subscriptions')
      .update({ next_due_date: nextDueDate })
      .eq('id', sub.id)
      .eq('user_id', auth.userId);

    if (updErr) throw updErr;

    return sendSuccess(
      res,
      {
        transaction_id: createdTx.id,
        payment_id: createdPay.id,
        next_due_date: nextDueDate,
      },
      201
    );
  } catch (err) {
    return handleApiError(res, err);
  }
}
