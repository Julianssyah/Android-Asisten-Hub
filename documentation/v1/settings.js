import crypto from 'node:crypto';
import { authenticateRequest } from '../_lib/auth.js';
import { isSchemaMissingError } from '../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../_lib/response.js';
import {
  parseBoolean,
  parseSafeInteger,
  pickAllowedFields,
} from '../_lib/validation.js';

function getRequestOrigin(req) {
  const host =
    req.headers?.['x-forwarded-host'] || req.headers?.host || '';
  if (!host) return '';
  const protoHeader = req.headers?.['x-forwarded-proto'];
  const proto =
    typeof protoHeader === 'string' && protoHeader.trim()
      ? protoHeader.split(',')[0].trim()
      : String(host).startsWith('localhost') ||
          String(host).startsWith('127.0.0.1')
        ? 'http'
        : 'https';
  return `${proto}://${host}`;
}

export function formatSettingsPayload(req, row, userId) {
  const origin = getRequestOrigin(req);
  const feedPath = `/api/v1/calendar-feed.ics?token=${encodeURIComponent(
    row.calendar_feed_token
  )}`;
  return {
    userId,
    autoRolloverTodos: Boolean(row.auto_rollover_todos ?? true),
    defaultBillRemindDays: Math.trunc(
      Number(row.default_bill_remind_days ?? 3)
    ),
    calendarFeedToken: row.calendar_feed_token,
    calendarFeedPath: feedPath,
    calendarFeedUrl: origin ? `${origin}${feedPath}` : feedPath,
    hasMobileApiKey: Boolean(row.mobile_api_key_hash),
    mobileApiKeyPrefix: row.mobile_api_key_prefix || null,
    mobileApiKeyLastUsedAt: row.mobile_api_key_last_used_at || null,
    updatedAt: row.updated_at || null,
  };
}

export async function ensureUserSettingsRow(db, userId) {
  const { data: existing, error: selectErr } = await db
    .from('user_settings')
    .select(
      'user_id, calendar_feed_token, mobile_api_key_hash, mobile_api_key_prefix, mobile_api_key_last_used_at, auto_rollover_todos, default_bill_remind_days, updated_at'
    )
    .eq('user_id', userId)
    .maybeSingle();

  if (selectErr) {
    if (isSchemaMissingError(selectErr)) {
      throw new ApiError(
        503,
        'SCHEMA_NOT_READY',
        'Tabel user_settings belum tersedia di database.'
      );
    }
    throw selectErr;
  }

  if (existing) {
    if (!existing.calendar_feed_token) {
      const nextToken = crypto.randomUUID();
      const { data: updated, error: fixErr } = await db
        .from('user_settings')
        .update({ calendar_feed_token: nextToken })
        .eq('user_id', userId)
        .select(
          'user_id, calendar_feed_token, mobile_api_key_hash, mobile_api_key_prefix, mobile_api_key_last_used_at, auto_rollover_todos, default_bill_remind_days, updated_at'
        )
        .single();
      if (fixErr) throw fixErr;
      return updated;
    }
    return existing;
  }

  const { data: inserted, error: insertErr } = await db
    .from('user_settings')
    .insert({
      user_id: userId,
      calendar_feed_token: crypto.randomUUID(),
    })
    .select(
      'user_id, calendar_feed_token, mobile_api_key_hash, mobile_api_key_prefix, mobile_api_key_last_used_at, auto_rollover_todos, default_bill_remind_days, updated_at'
    )
    .single();

  if (insertErr) {
    if (isSchemaMissingError(insertErr)) {
      throw new ApiError(
        503,
        'SCHEMA_NOT_READY',
        'Tabel user_settings belum tersedia di database.'
      );
    }
    throw insertErr;
  }

  return inserted;
}

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET', 'PATCH'])) {
    return undefined;
  }

  try {
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    const currentRow = await ensureUserSettingsRow(auth.db, auth.userId);

    if (req.method === 'GET') {
      return sendSuccess(res, formatSettingsPayload(req, currentRow, auth.userId));
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 16 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'auto_rollover_todos',
      'default_bill_remind_days',
      'rotate_calendar_token',
    ]);

    const patch = {};

    if (body.auto_rollover_todos !== undefined) {
      patch.auto_rollover_todos = parseBoolean(
        body.auto_rollover_todos,
        'auto_rollover_todos',
        { required: true }
      );
    }

    if (body.default_bill_remind_days !== undefined) {
      patch.default_bill_remind_days = parseSafeInteger(
        body.default_bill_remind_days,
        'default_bill_remind_days',
        { nonNegative: true, max: 60 }
      );
    }

    if (body.rotate_calendar_token !== undefined) {
      const shouldRotate = parseBoolean(
        body.rotate_calendar_token,
        'rotate_calendar_token',
        { required: true }
      );
      if (shouldRotate) {
        patch.calendar_feed_token = crypto.randomUUID();
      }
    }

    if (Object.keys(patch).length === 0) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        'Tidak ada pengaturan yang diperbarui.'
      );
    }

    const { data: updated, error: updateErr } = await auth.db
      .from('user_settings')
      .update(patch)
      .eq('user_id', auth.userId)
      .select(
        'user_id, calendar_feed_token, mobile_api_key_hash, mobile_api_key_prefix, mobile_api_key_last_used_at, auto_rollover_todos, default_bill_remind_days, updated_at'
      )
      .single();

    if (updateErr) throw updateErr;

    return sendSuccess(res, formatSettingsPayload(req, updated, auth.userId));
  } catch (err) {
    return handleApiError(res, err);
  }
}
