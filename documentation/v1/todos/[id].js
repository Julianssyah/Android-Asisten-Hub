import { assertOwnedRecord, authenticateRequest } from '../../_lib/auth.js';
import { getWibTodayFromNow, TODO_PRIORITIES } from '../../_lib/agenda.js';
import { isSchemaMissingError } from '../../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  getRequestQuery,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../../_lib/response.js';
import {
  formatInstantAsWibIso,
  parseBoolean,
  parseEnum,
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
    const todoId = parseUuid(req.params?.id || query.id, 'id');

    const { data: existing, error: fetchErr } = await auth.db
      .from('todos')
      .select('*')
      .eq('id', todoId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (fetchErr) {
      if (isSchemaMissingError(fetchErr)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel todos belum tersedia di database.'
        );
      }
      throw fetchErr;
    }

    assertOwnedRecord(existing, auth.userId, 'Tugas');

    if (req.method === 'DELETE') {
      const { error: deleteErr } = await auth.db
        .from('todos')
        .delete()
        .eq('id', todoId)
        .eq('user_id', auth.userId);
      if (deleteErr) throw deleteErr;

      return sendSuccess(res, { deleted: true, id: todoId });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'task_title',
      'target_date',
      'priority',
      'is_done',
      'auto_rollover',
    ]);

    const patch = {};

    if (body.task_title !== undefined) {
      patch.task_title = parseString(body.task_title, 'task_title', {
        minLength: 1,
        maxLength: 200,
      });
    }
    if (body.target_date !== undefined) {
      const nextTargetDate = parseWibDateString(
        body.target_date,
        'target_date'
      );
      patch.target_date = nextTargetDate;
      if (nextTargetDate > getWibTodayFromNow()) {
        patch.rolled_over_from = null;
      }
    }
    if (body.priority !== undefined) {
      patch.priority = parseEnum(body.priority, TODO_PRIORITIES, 'priority');
    }
    if (body.is_done !== undefined) {
      const isDone = parseBoolean(body.is_done, 'is_done', { required: true });
      patch.is_done = isDone;
      patch.completed_at = isDone ? formatInstantAsWibIso(new Date()) : null;
    }
    if (body.auto_rollover !== undefined) {
      patch.auto_rollover = parseBoolean(
        body.auto_rollover,
        'auto_rollover',
        { required: true }
      );
    }

    if (Object.keys(patch).length === 0) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        'Tidak ada field tugas yang diperbarui.'
      );
    }

    const { data: updated, error: updateErr } = await auth.db
      .from('todos')
      .update(patch)
      .eq('id', todoId)
      .eq('user_id', auth.userId)
      .select('*')
      .single();

    if (updateErr) throw updateErr;

    return sendSuccess(res, updated);
  } catch (err) {
    return handleApiError(res, err);
  }
}
