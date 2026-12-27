import { authenticateRequest } from '../_lib/auth.js';
import {
  addDaysWibDateString,
  getWibTodayFromNow,
  performIdempotentTodoRollover,
  sortTodos,
  TODO_PRIORITIES,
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
  parseString,
  parseWibDateString,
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
      const todayWib = query.today
        ? parseWibDateString(query.today, 'today')
        : getWibTodayFromNow();
      const tomorrowWib = addDaysWibDateString(todayWib, 1);

      let rolloverSummary;
      try {
        rolloverSummary = await performIdempotentTodoRollover(
          auth.db,
          auth.userId,
          todayWib
        );
      } catch (err) {
        if (isSchemaMissingError(err)) {
          throw new ApiError(
            503,
            'SCHEMA_NOT_READY',
            'Tabel todos belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
          );
        }
        throw err;
      }

      let dbQuery = auth.db
        .from('todos')
        .select('*')
        .eq('user_id', auth.userId);

      if (query.target_date) {
        const targetDate = parseWibDateString(query.target_date, 'target_date');
        dbQuery = dbQuery.eq('target_date', targetDate);
      } else if (query.start || query.end) {
        const startDate = query.start
          ? parseWibDateString(query.start, 'start')
          : todayWib;
        const endDate = query.end
          ? parseWibDateString(query.end, 'end')
          : addDaysWibDateString(startDate, 31);
        if (endDate <= startDate) {
          throw new ApiError(
            400,
            'INVALID_INPUT',
            'Tanggal "end" harus lebih besar dari tanggal "start".'
          );
        }
        dbQuery = dbQuery
          .gte('target_date', startDate)
          .lt('target_date', endDate);
      } else {
        dbQuery = dbQuery.in('target_date', [todayWib, tomorrowWib]);
      }

      const { data, error } = await dbQuery;
      if (error) {
        if (isSchemaMissingError(error)) {
          throw new ApiError(
            503,
            'SCHEMA_NOT_READY',
            'Tabel todos belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
          );
        }
        throw error;
      }

      const items = sortTodos(data || []);
      const todayTodos = items.filter((item) => item.target_date === todayWib);
      const tomorrowTodos = items.filter(
        (item) => item.target_date === tomorrowWib
      );

      return sendSuccess(res, {
        items,
        today: todayWib,
        tomorrow: tomorrowWib,
        todayTodos,
        tomorrowTodos,
        autoRolloverEnabled: rolloverSummary.autoRolloverEnabled,
        rolloverSummary,
      });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'task_title',
      'target_date',
      'priority',
      'auto_rollover',
    ]);

    const taskTitle = parseString(body.task_title, 'task_title', {
      minLength: 1,
      maxLength: 200,
    });
    const targetDate = body.target_date
      ? parseWibDateString(body.target_date, 'target_date')
      : getWibTodayFromNow();
    const priority = parseEnum(body.priority, TODO_PRIORITIES, 'priority', {
      required: false,
      defaultValue: 'medium',
    });
    const autoRollover = parseBoolean(body.auto_rollover, 'auto_rollover', {
      defaultValue: true,
    });

    const { data: inserted, error: insertErr } = await auth.db
      .from('todos')
      .insert({
        user_id: auth.userId,
        task_title: taskTitle,
        target_date: targetDate,
        priority,
        auto_rollover: autoRollover,
      })
      .select('*')
      .single();

    if (insertErr) {
      if (isSchemaMissingError(insertErr)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel todos belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
        );
      }
      throw insertErr;
    }

    return sendSuccess(res, inserted, 201);
  } catch (err) {
    return handleApiError(res, err);
  }
}
