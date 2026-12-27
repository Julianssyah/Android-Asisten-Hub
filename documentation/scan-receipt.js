import { createClient } from '@supabase/supabase-js';
import {
  buildRateLimitPayload,
  formatDateAsWibIso,
  getNextLosAngelesMidnightWibIso,
  isRateLimitError,
  MAX_SCAN_DECODED_BYTES,
  normalizeReceiptResponse,
  scanReceiptWithGemini,
  validateAndDecodeReceiptPayload,
} from './_lib/receipt.js';
import { ApiError } from './_lib/response.js';

export {
  buildRateLimitPayload,
  formatDateAsWibIso,
  getNextLosAngelesMidnightWibIso,
  isRateLimitError,
  normalizeReceiptResponse,
};

function sendJson(res, statusCode, body) {
  res.status(statusCode).json(body);
}

function parseRequestBody(rawBody) {
  if (!rawBody) return null;
  if (typeof rawBody === 'string') {
    try {
      return JSON.parse(rawBody);
    } catch {
      return null;
    }
  }
  if (typeof rawBody === 'object') {
    return rawBody;
  }
  return null;
}

export default async function handler(req, res) {
  if (req.method !== 'POST') {
    res.setHeader('Allow', 'POST');
    return sendJson(res, 405, {
      error: 'METHOD_NOT_ALLOWED',
      message: 'Metode tidak diizinkan. Gunakan HTTP POST.',
    });
  }

  const supabaseUrl =
    process.env.SUPABASE_URL || process.env.VITE_SUPABASE_URL || '';
  const supabaseAnonKey =
    process.env.SUPABASE_ANON_KEY || process.env.VITE_SUPABASE_ANON_KEY || '';
  const geminiApiKey = process.env.GEMINI_API_KEY || '';

  if (!supabaseUrl || !supabaseAnonKey || !geminiApiKey) {
    return sendJson(res, 500, {
      error: 'AI_SERVICE_ERROR',
      message: 'Konfigurasi server AI atau autentikasi belum lengkap.',
    });
  }

  const authHeader =
    req.headers?.authorization || req.headers?.Authorization || '';
  const bearerMatch = String(authHeader).match(/^Bearer\s+(.+)$/i);
  const accessToken = bearerMatch?.[1]?.trim();

  if (!accessToken) {
    return sendJson(res, 401, {
      error: 'UNAUTHORIZED',
      message: 'Token autentikasi tidak ditemukan. Silakan login ulang.',
    });
  }

  const supabase = createClient(supabaseUrl, supabaseAnonKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });

  const { data: userData, error: authError } =
    await supabase.auth.getUser(accessToken);

  if (authError || !userData?.user) {
    return sendJson(res, 401, {
      error: 'UNAUTHORIZED',
      message: 'Sesi login tidak valid atau kedaluwarsa. Silakan login ulang.',
    });
  }

  const body = parseRequestBody(req.body);
  if (!body) {
    return sendJson(res, 400, {
      error: 'INVALID_INPUT',
      message: 'Payload JSON tidak valid.',
    });
  }

  let validated;
  try {
    validated = validateAndDecodeReceiptPayload(body, {
      maxDecodedBytes: MAX_SCAN_DECODED_BYTES,
    });
  } catch (err) {
    if (err instanceof ApiError) {
      return sendJson(res, err.statusCode, {
        error: err.errorCode,
        message: err.message,
      });
    }
    return sendJson(res, 400, {
      error: 'INVALID_INPUT',
      message: 'Data gambar tidak valid.',
    });
  }

  try {
    const normalized = await scanReceiptWithGemini({
      apiKey: geminiApiKey,
      cleanedBase64: validated.cleanedBase64,
      mimeType: validated.mimeType,
    });

    return sendJson(res, 200, normalized);
  } catch (err) {
    if (err instanceof ApiError) {
      return sendJson(res, err.statusCode, {
        error: err.errorCode,
        message: err.message,
      });
    }

    if (isRateLimitError(err)) {
      const rateLimitBody = buildRateLimitPayload(err, new Date());
      res.setHeader('Retry-After', String(rateLimitBody.retryAfterSeconds));
      return sendJson(res, 429, rateLimitBody);
    }

    console.error(
      '[scan-receipt] Gemini API error:',
      err?.status ?? err?.statusCode ?? '',
      err?.name || 'Error'
    );

    const errStatus = Number(err?.status ?? err?.statusCode);
    const rawMsg = String(err?.message || '').toUpperCase();

    if (
      errStatus === 401 ||
      errStatus === 403 ||
      rawMsg.includes('API_KEY_INVALID') ||
      rawMsg.includes('PERMISSION_DENIED')
    ) {
      return sendJson(res, 500, {
        error: 'AI_AUTH_ERROR',
        message:
          'API key Gemini tidak valid atau tidak memiliki izin akses model.',
      });
    }

    if (errStatus === 404 || rawMsg.includes('NOT_FOUND')) {
      return sendJson(res, 500, {
        error: 'AI_MODEL_ERROR',
        message:
          'Model AI Gemini tidak tersedia. Periksa konfigurasi model pada server.',
      });
    }

    if (errStatus === 503) {
      return sendJson(res, 503, {
        error: 'AI_SERVICE_ERROR',
        message:
          'Layanan AI Gemini sedang sibuk sementara. Silakan coba lagi sebentar lagi.',
      });
    }

    return sendJson(res, 500, {
      error: 'AI_SERVICE_ERROR',
      message:
        'Terjadi gangguan saat memproses struk dengan layanan AI. Silakan coba lagi.',
    });
  }
}
