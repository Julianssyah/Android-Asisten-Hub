import {
  createServiceRoleClient,
  getSupabaseServerConfig,
} from '../_lib/auth.js';
import { buildCalendarFeedIcs } from '../_lib/calendarFeed.js';
import { isSchemaMissingError } from '../_lib/finance.js';
import {
  applySecurityHeaders,
  assertMethod,
  getRequestQuery,
} from '../_lib/response.js';
import { parseUuid } from '../_lib/validation.js';

function sendPlainText(res, statusCode, message) {
  applySecurityHeaders(res);
  res.setHeader('Content-Type', 'text/plain; charset=utf-8');
  if (typeof res.status === 'function' && typeof res.end === 'function') {
    res.status(statusCode).end(message);
    return undefined;
  }
  res.statusCode = statusCode;
  res.end(message);
  return undefined;
}

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET'])) {
    return undefined;
  }

  try {
    const query = getRequestQuery(req);
    let token;
    try {
      token = parseUuid(query.token, 'token');
    } catch {
      return sendPlainText(res, 401, 'Token feed kalender tidak valid.');
    }

    const { url, serviceRoleKey } = getSupabaseServerConfig();
    if (!url || !serviceRoleKey) {
      return sendPlainText(
        res,
        503,
        'Konfigurasi server feed kalender belum lengkap.'
      );
    }

    const adminDb = createServiceRoleClient(url, serviceRoleKey);

    const { data: settingsRow, error: settingsErr } = await adminDb
      .from('user_settings')
      .select('user_id')
      .eq('calendar_feed_token', token)
      .maybeSingle();

    if (settingsErr) {
      if (isSchemaMissingError(settingsErr)) {
        return sendPlainText(res, 503, 'Skema database feed belum siap.');
      }
      throw settingsErr;
    }

    if (!settingsRow?.user_id) {
      return sendPlainText(
        res,
        404,
        'Feed kalender tidak ditemukan atau token telah dicabut.'
      );
    }

    const ownerUserId = settingsRow.user_id;

    const [schedulesRes, todosRes, subsRes] = await Promise.all([
      adminDb
        .from('schedules')
        .select('*')
        .eq('user_id', ownerUserId)
        .order('start_at', { ascending: true })
        .limit(500),
      adminDb
        .from('todos')
        .select('*')
        .eq('user_id', ownerUserId)
        .eq('is_done', false)
        .order('target_date', { ascending: true })
        .limit(300),
      adminDb
        .from('subscriptions')
        .select('*')
        .eq('user_id', ownerUserId)
        .eq('is_active', true)
        .order('next_due_date', { ascending: true })
        .limit(200),
    ]);

    for (const result of [schedulesRes, todosRes, subsRes]) {
      if (result.error && !isSchemaMissingError(result.error)) {
        throw result.error;
      }
    }

    const icsBody = buildCalendarFeedIcs({
      schedules: schedulesRes.data || [],
      todos: todosRes.data || [],
      subscriptions: subsRes.data || [],
      now: new Date(),
    });

    applySecurityHeaders(res);
    res.setHeader('Content-Type', 'text/calendar; charset=utf-8');
    res.setHeader(
      'Content-Disposition',
      'inline; filename="asisten-hub-agenda.ics"'
    );
    res.setHeader('Cache-Control', 'no-store, private, max-age=0');

    if (typeof res.status === 'function' && typeof res.end === 'function') {
      res.status(200).end(icsBody);
      return undefined;
    }

    res.statusCode = 200;
    res.end(icsBody);
    return undefined;
  } catch {
    return sendPlainText(
      res,
      500,
      'Terjadi kesalahan saat menyusun feed kalender.'
    );
  }
}
