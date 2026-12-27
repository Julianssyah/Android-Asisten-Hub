import crypto from 'node:crypto';
import { createClient } from '@supabase/supabase-js';
import { ApiError } from './response.js';

export const MOBILE_API_KEY_PREFIX = 'ah_live_';

const API_KEY_BRUTEFORCE_WINDOW_MS = 5 * 60 * 1000;
const API_KEY_MAX_FAILED_ATTEMPTS = 10;
const failedApiKeyAttempts = new Map();

export function getSupabaseServerConfig() {
  const url = process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL || '';
  const anonKey =
    process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY || '';
  const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY || '';

  return { url, anonKey, serviceRoleKey };
}

export function hashMobileApiKey(rawKey) {
  return crypto.createHash('sha256').update(String(rawKey)).digest('hex');
}

export function generateMobileApiKey() {
  const randomSecret = crypto.randomBytes(24).toString('hex');
  const rawKey = `${MOBILE_API_KEY_PREFIX}${randomSecret}`;
  const hash = hashMobileApiKey(rawKey);
  const prefix = `${rawKey.slice(0, 14)}...`;

  return { rawKey, hash, prefix };
}

export function safeTimingEqualHex(hexA, hexB) {
  if (
    typeof hexA !== 'string' ||
    typeof hexB !== 'string' ||
    hexA.length === 0 ||
    hexA.length !== hexB.length ||
    !/^[0-9a-f]+$/i.test(hexA) ||
    !/^[0-9a-f]+$/i.test(hexB)
  ) {
    return false;
  }

  const bufA = Buffer.from(hexA.toLowerCase(), 'hex');
  const bufB = Buffer.from(hexB.toLowerCase(), 'hex');
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

function getClientIp(req) {
  const forwarded = req.headers?.['x-forwarded-for'];
  if (typeof forwarded === 'string' && forwarded.trim()) {
    return forwarded.split(',')[0].trim();
  }
  return req.socket?.remoteAddress || 'unknown';
}

export function checkApiKeyRateLimit(clientKey, nowMs = Date.now()) {
  const entry = failedApiKeyAttempts.get(clientKey);
  if (!entry) return;
  if (nowMs - entry.firstAttemptAt > API_KEY_BRUTEFORCE_WINDOW_MS) {
    failedApiKeyAttempts.delete(clientKey);
    return;
  }
  if (entry.count >= API_KEY_MAX_FAILED_ATTEMPTS) {
    throw new ApiError(
      429,
      'API_KEY_RATE_LIMITED',
      'Terlalu banyak percobaan API key gagal. Silakan tunggu beberapa menit.'
    );
  }
}

export function recordFailedApiKeyAttempt(clientKey, nowMs = Date.now()) {
  const existing = failedApiKeyAttempts.get(clientKey);
  if (!existing || nowMs - existing.firstAttemptAt > API_KEY_BRUTEFORCE_WINDOW_MS) {
    failedApiKeyAttempts.set(clientKey, { count: 1, firstAttemptAt: nowMs });
    return;
  }
  existing.count += 1;
}

export function clearFailedApiKeyAttempts(clientKey) {
  failedApiKeyAttempts.delete(clientKey);
}

export function createJwtScopedClient(url, anonKey, accessToken) {
  return createClient(url, anonKey, {
    global: {
      headers: {
        Authorization: `Bearer ${accessToken}`,
      },
    },
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });
}

export function createServiceRoleClient(url, serviceRoleKey) {
  return createClient(url, serviceRoleKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });
}

export async function authenticateRequest(
  req,
  { allowJwt = true, allowApiKey = true } = {}
) {
  const { url, anonKey, serviceRoleKey } = getSupabaseServerConfig();

  const authHeader =
    req.headers?.authorization || req.headers?.Authorization || '';
  const bearerMatch = String(authHeader).match(/^Bearer\s+(.+)$/i);
  const accessToken = bearerMatch?.[1]?.trim() || '';

  const rawApiKeyHeader = req.headers?.['x-api-key'] || '';
  const rawApiKey =
    typeof rawApiKeyHeader === 'string' ? rawApiKeyHeader.trim() : '';

  if (!accessToken && !rawApiKey) {
    throw new ApiError(
      401,
      'UNAUTHORIZED',
      'Kredensial autentikasi tidak ditemukan. Kirim Bearer JWT atau X-API-Key.'
    );
  }

  // Prefer explicit JWT when Authorization header is provided.
  if (accessToken) {
    if (!allowJwt) {
      throw new ApiError(
        403,
        'AUTH_METHOD_NOT_ALLOWED',
        'Endpoint ini tidak mengizinkan autentikasi Bearer JWT.'
      );
    }

    if (!url || !anonKey) {
      throw new ApiError(
        500,
        'SERVER_CONFIG_ERROR',
        'Konfigurasi autentikasi Supabase di server belum lengkap.'
      );
    }

    const authClient = createClient(url, anonKey, {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
      },
    });

    const { data: userData, error: authError } =
      await authClient.auth.getUser(accessToken);

    if (authError || !userData?.user?.id) {
      throw new ApiError(
        401,
        'UNAUTHORIZED',
        'Sesi login tidak valid atau kedaluwarsa. Silakan login ulang.'
      );
    }

    const userId = userData.user.id;
    const db = createJwtScopedClient(url, anonKey, accessToken);

    return {
      userId,
      user: userData.user,
      authMode: 'jwt',
      db,
      scopeUserQuery(queryBuilder) {
        return queryBuilder.eq('user_id', userId);
      },
    };
  }

  // Path 2: Mobile API Key via X-API-Key
  if (!allowApiKey) {
    throw new ApiError(
      403,
      'AUTH_METHOD_NOT_ALLOWED',
      'Endpoint ini hanya dapat diakses dengan sesi login web (JWT).'
    );
  }

  const clientIp = getClientIp(req);
  checkApiKeyRateLimit(clientIp);

  if (
    !rawApiKey.startsWith(MOBILE_API_KEY_PREFIX) ||
    rawApiKey.length < MOBILE_API_KEY_PREFIX.length + 16
  ) {
    recordFailedApiKeyAttempt(clientIp);
    throw new ApiError(401, 'UNAUTHORIZED', 'Mobile API Key tidak valid.');
  }

  if (!url || !serviceRoleKey) {
    throw new ApiError(
      500,
      'SERVER_CONFIG_ERROR',
      'Server belum dikonfigurasi untuk autentikasi Mobile API Key.'
    );
  }

  const adminClient = createServiceRoleClient(url, serviceRoleKey);
  const incomingHash = hashMobileApiKey(rawApiKey);

  const { data: settingRow, error: lookupError } = await adminClient
    .from('user_settings')
    .select('user_id, mobile_api_key_hash, mobile_api_key_prefix')
    .eq('mobile_api_key_hash', incomingHash)
    .maybeSingle();

  if (
    lookupError ||
    !settingRow?.user_id ||
    !safeTimingEqualHex(settingRow.mobile_api_key_hash, incomingHash)
  ) {
    recordFailedApiKeyAttempt(clientIp);
    throw new ApiError(401, 'UNAUTHORIZED', 'Mobile API Key tidak valid.');
  }

  clearFailedApiKeyAttempts(clientIp);

  // Best-effort tracking of last used time without exposing raw key.
  adminClient
    .from('user_settings')
    .update({ mobile_api_key_last_used_at: new Date().toISOString() })
    .eq('user_id', settingRow.user_id)
    .then(() => {})
    .catch(() => {});

  const userId = settingRow.user_id;

  return {
    userId,
    user: { id: userId },
    authMode: 'api_key',
    db: adminClient,
    scopeUserQuery(queryBuilder) {
      return queryBuilder.eq('user_id', userId);
    },
  };
}

export function assertOwnedRecord(record, userId, resourceLabel = 'Data') {
  if (!record || record.user_id !== userId) {
    throw new ApiError(
      404,
      'NOT_FOUND',
      `${resourceLabel} tidak ditemukan.`
    );
  }
  return record;
}
