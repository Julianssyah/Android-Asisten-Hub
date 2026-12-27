import { assertOwnedRecord, authenticateRequest } from '../../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  CATEGORIES_BY_TYPE,
  CLIENT_EDITABLE_TX_TYPES,
  TRANSACTION_SELECT_COLUMNS,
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
    const txId = parseUuid(req.params?.id || query.id, 'id');

    const { data: existing, error: fetchError } = await auth.db
      .from('transactions')
      .select(TRANSACTION_SELECT_COLUMNS)
      .eq('id', txId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (fetchError) throw fetchError;
    assertOwnedRecord(existing, auth.userId, 'Transaksi');

    if (req.method === 'PATCH') {
      if (!CLIENT_EDITABLE_TX_TYPES.includes(existing.type)) {
        throw new ApiError(
          400,
          'TYPE_NOT_EDITABLE',
          `Transaksi bertipe "${existing.type}" tidak dapat diedit.`
        );
      }

      const rawBody = await parseJsonBody(req, { maxBytes: 64 * 1024 });
      const body = pickAllowedFields(rawBody, [
        'title',
        'category',
        'amount',
        'note',
        'account_id',
        'transaction_date',
      ]);

      const patch = {};

      if (body.title !== undefined) {
        patch.title = parseString(body.title, 'title', {
          minLength: 1,
          maxLength: 200,
        });
      }

      if (body.category !== undefined) {
        const allowedCategories = CATEGORIES_BY_TYPE[existing.type] || [];
        patch.category = parseEnum(body.category, allowedCategories, 'category');
      }

      if (body.amount !== undefined) {
        patch.amount = parseSafeInteger(body.amount, 'amount', {
          positive: existing.type !== 'adjustment',
          nonZero: existing.type === 'adjustment',
        });
      }

      if (body.note !== undefined) {
        patch.note = parseString(body.note, 'note', {
          required: false,
          nullable: true,
          maxLength: 2000,
        });
      }

      if (body.account_id !== undefined) {
        const nextAccountId = parseUuid(body.account_id, 'account_id');
        await assertAccountOwnedByUser(auth.db, auth.userId, nextAccountId);
        patch.account_id = nextAccountId;
      }

      if (body.transaction_date !== undefined) {
        patch.transaction_date = parseWibTimestamp(
          body.transaction_date,
          'transaction_date'
        );
      }

      if (Object.keys(patch).length === 0) {
        throw new ApiError(
          400,
          'EMPTY_PATCH',
          'Tidak ada field perubahan yang dikirim.'
        );
      }

      const { data: updated, error: updateError } = await auth.db
        .from('transactions')
        .update(patch)
        .eq('id', txId)
        .eq('user_id', auth.userId)
        .select(TRANSACTION_SELECT_COLUMNS)
        .single();

      if (updateError) throw updateError;
      return sendSuccess(res, updated);
    }

    // DELETE
    if (existing.type === 'loan_out' || existing.type === 'debt_in') {
      throw new ApiError(
        400,
        'USE_LOAN_DELETE_ENDPOINT',
        'Mutasi pokok pinjaman hanya dapat dihapus melalui endpoint pinjaman.'
      );
    }

    const { error: deleteError } = await auth.db
      .from('transactions')
      .delete()
      .eq('id', txId)
      .eq('user_id', auth.userId);

    if (deleteError) throw deleteError;

    return sendSuccess(res, { deleted: true, id: txId });
  } catch (err) {
    return handleApiError(res, err);
  }
}
