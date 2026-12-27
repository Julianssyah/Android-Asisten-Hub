import { assertOwnedRecord, authenticateRequest } from '../../_lib/auth.js';
import { SCHEDULE_CATEGORIES } from '../../_lib/agenda.js';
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
  parseBoolean,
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
    const scheduleId = parseUuid(req.params?.id || query.id, 'id');

    const { data: existing, error: fetchErr } = await auth.db
      .from('schedules')
      .select('*')
      .eq('id', scheduleId)
      .eq('user_id', auth.userId)
      .maybeSingle();

    if (fetchErr) {
      if (isSchemaMissingError(fetchErr)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel schedules belum tersedia di database.'
        );
      }
      throw fetchErr;
    }

    assertOwnedRecord(existing, auth.userId, 'Jadwal');

    if (req.method === 'DELETE') {
      const { error: deleteErr } = await auth.db
        .from('schedules')
        .delete()
        .eq('id', scheduleId)
        .eq('user_id', auth.userId);
      if (deleteErr) throw deleteErr;

      return sendSuccess(res, { deleted: true, id: scheduleId });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'title',
      'description',
      'category',
      'start_at',
      'end_at',
      'is_all_day',
      'remind_minutes_before',
      'is_completed',
    ]);

    const patch = {};

    if (body.title !== undefined) {
      patch.title = parseString(body.title, 'title', {
        minLength: 1,
        maxLength: 160,
      });
    }
    if (body.description !== undefined) {
      patch.description = parseString(body.description, 'description', {
        required: false,
        nullable: true,
        maxLength: 1000,
      });
    }
    if (body.category !== undefined) {
      patch.category = parseEnum(
        body.category,
        SCHEDULE_CATEGORIES,
        'category'
      );
    }
    if (body.is_all_day !== undefined) {
      patch.is_all_day = parseBoolean(body.is_all_day, 'is_all_day', {
        required: true,
      });
    }
    if (body.start_at !== undefined) {
      patch.start_at = parseWibTimestamp(body.start_at, 'start_at');
    }
    if (body.end_at !== undefined) {
      patch.end_at =
        body.end_at === null || body.end_at === ''
          ? null
          : parseWibTimestamp(body.end_at, 'end_at');
    }
    if (body.remind_minutes_before !== undefined) {
      patch.remind_minutes_before = parseSafeInteger(
        body.remind_minutes_before,
        'remind_minutes_before',
        { nonNegative: true, max: 10080 }
      );
    }
    if (body.is_completed !== undefined) {
      patch.is_completed = parseBoolean(body.is_completed, 'is_completed', {
        required: true,
      });
    }

    if (Object.keys(patch).length === 0) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        'Tidak ada field jadwal yang diperbarui.'
      );
    }

    const effectiveStart = patch.start_at ?? existing.start_at;
    const effectiveEnd =
      patch.end_at !== undefined ? patch.end_at : existing.end_at;

    if (
      effectiveEnd &&
      new Date(effectiveEnd).getTime() < new Date(effectiveStart).getTime()
    ) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        'Waktu selesai tidak boleh lebih awal dari waktu mulai.'
      );
    }

    const { data: updated, error: updateErr } = await auth.db
      .from('schedules')
      .update(patch)
      .eq('id', scheduleId)
      .eq('user_id', auth.userId)
      .select('*')
      .single();

    if (updateErr) throw updateErr;

    return sendSuccess(res, updated);
  } catch (err) {
    return handleApiError(res, err);
  }
}
