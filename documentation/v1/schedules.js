import { authenticateRequest } from '../_lib/auth.js';
import {
  addDaysWibDateString,
  getMonthWibDateBounds,
  getWibTodayFromNow,
  SCHEDULE_CATEGORIES,
  scheduleOverlapsRange,
  sortSchedules,
} from '../_lib/agenda.js';
import { isSchemaMissingError } from '../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  getRequestQuery,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../_lib/response.js';
import {
  parseBoolean,
  parseEnum,
  parsePeriodMonth,
  parseSafeInteger,
  parseString,
  parseWibDateString,
  parseWibTimestamp,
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
      const query = getRequestQuery(req);

      let startDate;
      let endDate;

      if (query.start || query.end) {
        const defaultMonth = getWibTodayFromNow().slice(0, 7);
        const fallbackBounds = getMonthWibDateBounds(defaultMonth);
        startDate = query.start
          ? parseWibDateString(query.start, 'start')
          : fallbackBounds.startDate;
        endDate = query.end
          ? parseWibDateString(query.end, 'end')
          : addDaysWibDateString(startDate, 1);
      } else if (query.month) {
        const periodMonth = parsePeriodMonth(query.month, 'month');
        const bounds = getMonthWibDateBounds(periodMonth);
        startDate = bounds.startDate;
        endDate = bounds.endDate;
      } else {
        const currentMonth = getWibTodayFromNow().slice(0, 7);
        const bounds = getMonthWibDateBounds(currentMonth);
        startDate = bounds.startDate;
        endDate = bounds.endDate;
      }

      if (endDate <= startDate) {
        throw new ApiError(
          400,
          'INVALID_INPUT',
          'Tanggal "end" harus lebih besar dari tanggal "start".'
        );
      }

      const startIso = `${startDate}T00:00:00+07:00`;
      const endIso = `${endDate}T00:00:00+07:00`;
      const rangeStartMs = new Date(startIso).getTime();
      const rangeEndMs = new Date(endIso).getTime();

      const { data, error } = await auth.db
        .from('schedules')
        .select('*')
        .eq('user_id', auth.userId)
        .lt('start_at', endIso)
        .order('is_all_day', { ascending: false })
        .order('start_at', { ascending: true });

      if (error) {
        if (isSchemaMissingError(error)) {
          throw new ApiError(
            503,
            'SCHEMA_NOT_READY',
            'Tabel schedules belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
          );
        }
        throw error;
      }

      const filtered = sortSchedules(
        (data || []).filter((item) =>
          scheduleOverlapsRange(item, rangeStartMs, rangeEndMs)
        )
      );

      return sendSuccess(res, {
        items: filtered,
        range: {
          start: startDate,
          end: endDate,
        },
        totalCount: filtered.length,
      });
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

    const title = parseString(body.title, 'title', {
      minLength: 1,
      maxLength: 160,
    });
    const description = parseString(body.description, 'description', {
      required: false,
      nullable: true,
      maxLength: 1000,
    });
    const category = parseEnum(body.category, SCHEDULE_CATEGORIES, 'category', {
      required: false,
      defaultValue: 'Pribadi',
    });
    const isAllDay = parseBoolean(body.is_all_day, 'is_all_day', {
      defaultValue: false,
    });
    const startAt = parseWibTimestamp(body.start_at, 'start_at');
    const endAt =
      body.end_at !== undefined && body.end_at !== null && body.end_at !== ''
        ? parseWibTimestamp(body.end_at, 'end_at')
        : null;

    if (endAt && new Date(endAt).getTime() < new Date(startAt).getTime()) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        'Waktu selesai tidak boleh lebih awal dari waktu mulai.'
      );
    }

    const remindMinutesBefore =
      body.remind_minutes_before === undefined
        ? 30
        : parseSafeInteger(body.remind_minutes_before, 'remind_minutes_before', {
            nonNegative: true,
            max: 10080,
          });
    const isCompleted = parseBoolean(body.is_completed, 'is_completed', {
      defaultValue: false,
    });

    const { data: inserted, error: insertErr } = await auth.db
      .from('schedules')
      .insert({
        user_id: auth.userId,
        title,
        description: description ?? null,
        category,
        start_at: startAt,
        end_at: endAt,
        is_all_day: isAllDay,
        remind_minutes_before: remindMinutesBefore,
        is_completed: isCompleted,
      })
      .select('*')
      .single();

    if (insertErr) {
      if (isSchemaMissingError(insertErr)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel schedules belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
        );
      }
      throw insertErr;
    }

    return sendSuccess(res, inserted, 201);
  } catch (err) {
    return handleApiError(res, err);
  }
}
