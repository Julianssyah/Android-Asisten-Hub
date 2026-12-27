import { assertOwnedRecord, authenticateRequest } from '../../_lib/auth.js';
import {
  assertMethod,
  getRequestQuery,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../../_lib/response.js';
import {
  parseString,
  parseUuid,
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
    const accountId = parseUuid(req.params?.id || query.id, 'id');

    const { data: existing, error: fetchError } = await auth.db
      .from('finance_accounts')
      .select('id, user_id, kind, name')
      .eq('id', accountId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (fetchError) throw fetchError;
    assertOwnedRecord(existing, auth.userId, 'Tempat penyimpanan');

    if (req.method === 'PATCH') {
      const rawBody = await parseJsonBody(req, { maxBytes: 16 * 1024 });
      const body = pickAllowedFields(rawBody, ['name']);
      const nextName = parseString(body.name, 'name', {
        minLength: 1,
        maxLength: 60,
      });

      const { data: updated, error: updateError } = await auth.db
        .from('finance_accounts')
        .update({ name: nextName })
        .eq('id', accountId)
        .eq('user_id', auth.userId)
        .select('id, kind, name, created_at, updated_at')
        .single();

      if (updateError) throw updateError;
      return sendSuccess(res, updated);
    }

    const { error: deleteError } = await auth.db
      .from('finance_accounts')
      .delete()
      .eq('id', accountId)
      .eq('user_id', auth.userId);

    if (deleteError) throw deleteError;

    return sendSuccess(res, { deleted: true, id: accountId });
  } catch (err) {
    return handleApiError(res, err);
  }
}
