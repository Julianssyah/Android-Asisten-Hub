import { assertOwnedRecord, authenticateRequest } from '../../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  BILLING_CYCLES_LIST,
  EXPENSE_CATEGORIES,
  isSchemaMissingError,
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
  parseBoolean,
  parseEnum,
  parseSafeInteger,
  parseString,
  parseUuid,
  parseWibDateString,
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
    const subId = parseUuid(req.params?.id || query.id, 'id');

    const { data: existing, error: fetchError } = await auth.db
      .from('subscriptions')
      .select('*')
      .eq('id', subId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (fetchError) {
      if (isSchemaMissingError(fetchError)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel subscriptions belum tersedia di database.'
        );
      }
      throw fetchError;
    }
    assertOwnedRecord(existing, auth.userId, 'Tagihan rutin');

    if (req.method === 'DELETE') {
      const { error: deleteErr } = await auth.db
        .from('subscriptions')
        .delete()
        .eq('id', subId)
        .eq('user_id', auth.userId);
      if (deleteErr) throw deleteErr;

      return sendSuccess(res, { deleted: true, id: subId });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'name',
      'amount',
      'category',
      'default_account_id',
      'billing_cycle',
      'next_due_date',
      'remind_days_before',
      'is_active',
      'note',
    ]);

    const patch = {};

    if (body.name !== undefined) {
      patch.name = parseString(body.name, 'name', {
        minLength: 1,
        maxLength: 120,
      });
    }
    if (body.amount !== undefined) {
      patch.amount = parseSafeInteger(body.amount, 'amount', { positive: true });
    }
    if (body.category !== undefined) {
      patch.category = parseEnum(body.category, EXPENSE_CATEGORIES, 'category');
    }
    if (body.default_account_id !== undefined) {
      const nextAccId = parseUuid(
        body.default_account_id,
        'default_account_id',
        { required: false }
      );
      if (nextAccId) {
        await assertAccountOwnedByUser(
          auth.db,
          auth.userId,
          nextAccId,
          'Akun default pembayaran'
        );
      }
      patch.default_account_id = nextAccId;
    }
    if (body.billing_cycle !== undefined) {
      patch.billing_cycle = parseEnum(
        body.billing_cycle,
        BILLING_CYCLES_LIST,
        'billing_cycle'
      );
    }
    if (body.next_due_date !== undefined) {
      patch.next_due_date = parseWibDateString(
        body.next_due_date,
        'next_due_date'
      );
    }
    if (body.remind_days_before !== undefined) {
      patch.remind_days_before = parseSafeInteger(
        body.remind_days_before,
        'remind_days_before',
        { nonNegative: true, max: 365 }
      );
    }
    if (body.is_active !== undefined) {
      patch.is_active = parseBoolean(body.is_active, 'is_active', {
        required: true,
      });
    }
    if (body.note !== undefined) {
      patch.note = parseString(body.note, 'note', {
        required: false,
        nullable: true,
        maxLength: 500,
      });
    }

    if (Object.keys(patch).length === 0) {
      throw new ApiError(
        400,
        'EMPTY_PATCH',
        'Tidak ada field perubahan yang dikirim.'
      );
    }

    const { data: updated, error: updateErr } = await auth.db
      .from('subscriptions')
      .update(patch)
      .eq('id', subId)
      .eq('user_id', auth.userId)
      .select('*')
      .single();

    if (updateErr) throw updateErr;
    return sendSuccess(res, updated);
  } catch (err) {
    return handleApiError(res, err);
  }
}
