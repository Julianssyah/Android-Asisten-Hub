import { authenticateRequest } from '../_lib/auth.js';
import {
  buildRateLimitPayload,
  checkActiveAiLock,
  isRateLimitError,
  MAX_SCAN_DECODED_BYTES,
  recordAiScanLog,
  scanReceiptWithGemini,
  validateAndDecodeReceiptPayload,
} from '../_lib/receipt.js';
import {
  ApiError,
  assertMethod,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../_lib/response.js';
import { pickAllowedFields } from '../_lib/validation.js';

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET', 'POST'])) {
    return undefined;
  }

  let auth = null;

  try {
    auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    if (req.method === 'GET') {
      const lockState = await checkActiveAiLock(auth.db, auth.userId);
      return sendSuccess(res, lockState);
    }

    // 1. Check authoritative server-side AI rate-limit lock BEFORE reading/calling Gemini.
    const activeLock = await checkActiveAiLock(auth.db, auth.userId);
    if (activeLock.locked) {
      res.setHeader('Retry-After', String(activeLock.retryAfterSeconds));
      throw new ApiError(429, 'AI_RATE_LIMIT', activeLock.message, {
        limitType: activeLock.limitType,
        unlockAt: activeLock.unlockAt,
        retryAfterSeconds: activeLock.retryAfterSeconds,
      });
    }

    // 2. Parse & validate payload size (~2.3 MB JSON wraps <= 1.5 MB binary base64).
    const rawBody = await parseJsonBody(req, {
      maxBytes: Math.ceil(MAX_SCAN_DECODED_BYTES * 1.5),
    });
    const body = pickAllowedFields(rawBody, ['imageBase64', 'mimeType']);
    const { mimeType, cleanedBase64 } = validateAndDecodeReceiptPayload(body, {
      maxDecodedBytes: MAX_SCAN_DECODED_BYTES,
    });

    const geminiApiKey = process.env.GEMINI_API_KEY || '';
    if (!geminiApiKey) {
      throw new ApiError(
        500,
        'AI_SERVICE_ERROR',
        'Konfigurasi server AI atau autentikasi belum lengkap.'
      );
    }

    // 3. Call Gemini vision OCR with structured JSON schema.
    const normalized = await scanReceiptWithGemini({
      apiKey: geminiApiKey,
      cleanedBase64,
      mimeType,
    });

    await recordAiScanLog(auth.db, auth.userId, { status: 'success' });

    return sendSuccess(res, normalized);
  } catch (err) {
    if (err instanceof ApiError) {
      if (err.errorCode === 'UNREADABLE_RECEIPT' && auth) {
        await recordAiScanLog(auth.db, auth.userId, { status: 'error' });
      }
      return handleApiError(res, err);
    }

    if (isRateLimitError(err)) {
      const rateLimitBody = buildRateLimitPayload(err, new Date());
      if (auth) {
        await recordAiScanLog(auth.db, auth.userId, {
          status: 'rate_limited',
          limitType: rateLimitBody.limitType,
          unlockAt: rateLimitBody.unlockAt,
        });
      }
      res.setHeader('Retry-After', String(rateLimitBody.retryAfterSeconds));
      return handleApiError(
        res,
        new ApiError(429, 'AI_RATE_LIMIT', rateLimitBody.message, {
          limitType: rateLimitBody.limitType,
          unlockAt: rateLimitBody.unlockAt,
          retryAfterSeconds: rateLimitBody.retryAfterSeconds,
        })
      );
    }

    if (auth) {
      await recordAiScanLog(auth.db, auth.userId, { status: 'error' });
    }

    const errStatus = Number(err?.status ?? err?.statusCode);
    const rawMsg = String(err?.message || '').toUpperCase();

    if (
      errStatus === 401 ||
      errStatus === 403 ||
      rawMsg.includes('API_KEY_INVALID') ||
      rawMsg.includes('PERMISSION_DENIED')
    ) {
      return handleApiError(
        res,
        new ApiError(
          500,
          'AI_AUTH_ERROR',
          'API key Gemini tidak valid atau tidak memiliki izin akses model.'
        )
      );
    }

    if (errStatus === 404 || rawMsg.includes('NOT_FOUND')) {
      return handleApiError(
        res,
        new ApiError(
          500,
          'AI_MODEL_ERROR',
          'Model AI Gemini tidak tersedia. Periksa konfigurasi model pada server.'
        )
      );
    }

    if (errStatus === 503) {
      return handleApiError(
        res,
        new ApiError(
          503,
          'AI_SERVICE_ERROR',
          'Layanan AI Gemini sedang sibuk sementara. Silakan coba lagi sebentar lagi.'
        )
      );
    }

    console.error(
      '[api/v1/scan-receipt] Gemini API error:',
      err?.status ?? err?.statusCode ?? '',
      err?.name || 'Error'
    );
    return handleApiError(
      res,
      new ApiError(
        500,
        'AI_SERVICE_ERROR',
        'Terjadi gangguan saat memproses struk dengan layanan AI. Silakan coba lagi.'
      )
    );
  }
}
