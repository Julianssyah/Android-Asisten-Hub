const BASE_SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Cache-Control': 'no-store',
  Pragma: 'no-cache',
  'Referrer-Policy': 'no-referrer',
};

const KNOWN_BUSINESS_ERRORS = {
  SALDO_TIDAK_CUKUP: {
    statusCode: 400,
    errorCode: 'INSUFFICIENT_BALANCE',
    message: 'Maaf, saldo di tempat ini tidak mencukupi.',
  },
  PEMBAYARAN_MELEBIHI_SISA: {
    statusCode: 400,
    errorCode: 'OVERPAYMENT',
    message: 'Nominal pembayaran melebihi sisa pinjaman.',
  },
  POKOK_KURANG_DARI_DIBAYAR: {
    statusCode: 400,
    errorCode: 'INVALID_PRINCIPAL',
    message: 'Pokok pinjaman tidak boleh lebih kecil dari total yang sudah dibayar.',
  },
  POKOK_TIDAK_SESUAI: {
    statusCode: 400,
    errorCode: 'INVALID_PRINCIPAL',
    message: 'Nominal pinjaman tidak sesuai dengan pokok pinjaman.',
  },
  AKUN_TIDAK_VALID: {
    statusCode: 400,
    errorCode: 'INVALID_ACCOUNT',
    message: 'Tempat penyimpanan tidak ditemukan atau bukan milik Anda.',
  },
  AKUN_MASIH_DIPAKAI: {
    statusCode: 409,
    errorCode: 'ACCOUNT_IN_USE',
    message: 'Tempat ini masih memiliki riwayat transaksi sehingga tidak dapat dihapus.',
  },
  PINJAMAN_TIDAK_VALID: {
    statusCode: 404,
    errorCode: 'LOAN_NOT_FOUND',
    message: 'Data pinjaman tidak ditemukan.',
  },
  PINJAMAN_MASIH_PUNYA_MUTASI: {
    statusCode: 409,
    errorCode: 'LOAN_HAS_MUTATIONS',
    message: 'Gunakan penghapusan pinjaman agar mutasi terkait dihitung ulang.',
  },
  SUBSCRIPTION_TIDAK_VALID: {
    statusCode: 404,
    errorCode: 'SUBSCRIPTION_NOT_FOUND',
    message: 'Tagihan rutin tidak ditemukan atau tidak aktif.',
  },
  TRANSAKSI_TIDAK_VALID: {
    statusCode: 404,
    errorCode: 'TRANSACTION_NOT_FOUND',
    message: 'Transaksi terkait tidak ditemukan.',
  },
  PERIODE_AUDIT_TIDAK_VALID: {
    statusCode: 400,
    errorCode: 'INVALID_AUDIT_PERIOD',
    message: 'Format periode audit harus YYYY-MM.',
  },
  STATUS_AUDIT_TIDAK_VALID: {
    statusCode: 400,
    errorCode: 'INVALID_AUDIT_STATUS',
    message: 'Status audit harus completed atau dismissed.',
  },
  SALDO_AWAL_TIDAK_VALID: {
    statusCode: 400,
    errorCode: 'INVALID_OPENING_BALANCE',
    message: 'Saldo awal tidak boleh negatif.',
  },
  SALDO_RIIL_TIDAK_VALID: {
    statusCode: 400,
    errorCode: 'INVALID_ACTUAL_BALANCE',
    message: 'Nominal uang riil tidak boleh negatif.',
  },
  NOMINAL_TIDAK_VALID: {
    statusCode: 400,
    errorCode: 'INVALID_AMOUNT',
    message: 'Nominal harus berupa bilangan bulat lebih dari nol.',
  },
  TIDAK_TERAUTENTIKASI: {
    statusCode: 401,
    errorCode: 'UNAUTHORIZED',
    message: 'Sesi login berakhir atau tidak terautentikasi.',
  },
};

export class ApiError extends Error {
  constructor(statusCode, errorCode, message, extra = {}) {
    super(message);
    this.name = 'ApiError';
    this.statusCode = statusCode;
    this.errorCode = errorCode;
    this.extra = extra;
  }
}

export function getAllowedOrigins() {
  const origins = new Set();
  const rawList = process.env.CORS_ALLOWED_ORIGINS || '';
  for (const item of rawList.split(',')) {
    const trimmed = item.trim().replace(/\/+$/, '');
    if (trimmed) origins.add(trimmed);
  }

  if (process.env.VERCEL_URL) {
    origins.add(`https://${process.env.VERCEL_URL.trim()}`);
  }
  if (process.env.VERCEL_PROJECT_PRODUCTION_URL) {
    origins.add(`https://${process.env.VERCEL_PROJECT_PRODUCTION_URL.trim()}`);
  }

  return origins;
}

export function isOriginAllowed(origin) {
  if (!origin) return false;
  const normalized = String(origin).trim().replace(/\/+$/, '');

  if (getAllowedOrigins().has(normalized)) {
    return true;
  }

  // Allow localhost origins only outside strict production Vercel runtime unless listed explicitly.
  const isLocalDev = !process.env.VERCEL || process.env.VERCEL_ENV === 'development';
  if (
    isLocalDev &&
    /^https?:\/\/(localhost|127\.0\.0\.1)(:\d{1,5})?$/i.test(normalized)
  ) {
    return true;
  }

  return false;
}

export function applySecurityHeaders(res) {
  for (const [key, value] of Object.entries(BASE_SECURITY_HEADERS)) {
    res.setHeader(key, value);
  }
}

export function applyCors(req, res) {
  applySecurityHeaders(res);
  const origin = req.headers?.origin;

  if (origin && isOriginAllowed(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Vary', 'Origin');
    res.setHeader('Access-Control-Allow-Credentials', 'true');
    res.setHeader(
      'Access-Control-Allow-Methods',
      'GET, POST, PATCH, DELETE, OPTIONS'
    );
    res.setHeader(
      'Access-Control-Allow-Headers',
      'Content-Type, Authorization, X-API-Key'
    );
    res.setHeader('Access-Control-Max-Age', '600');
  } else if (origin) {
    res.setHeader('Vary', 'Origin');
  }

  if (req.method === 'OPTIONS') {
    if (origin && !isOriginAllowed(origin)) {
      sendError(res, 403, 'CORS_FORBIDDEN', 'Origin tidak diizinkan.');
      return true;
    }
    if (typeof res.status === 'function' && typeof res.end === 'function') {
      res.status(204).end();
    } else {
      res.statusCode = 204;
      res.end();
    }
    return true;
  }

  return false;
}

export function sendJson(res, statusCode, body) {
  applySecurityHeaders(res);
  res.setHeader('Content-Type', 'application/json; charset=utf-8');

  if (typeof res.status === 'function' && typeof res.json === 'function') {
    return res.status(statusCode).json(body);
  }

  res.statusCode = statusCode;
  res.end(JSON.stringify(body));
  return undefined;
}

export function sendSuccess(res, data, statusCode = 200) {
  return sendJson(res, statusCode, {
    ok: true,
    data,
  });
}

export function sendError(res, statusCode, errorCode, message, extra = {}) {
  return sendJson(res, statusCode, {
    ok: false,
    error: errorCode,
    message,
    ...extra,
  });
}

export function assertMethod(req, res, allowedMethods = ['GET']) {
  if (applyCors(req, res)) {
    return false;
  }

  if (!allowedMethods.includes(req.method)) {
    res.setHeader('Allow', [...allowedMethods, 'OPTIONS'].join(', '));
    sendError(
      res,
      405,
      'METHOD_NOT_ALLOWED',
      `Metode ${req.method} tidak diizinkan. Gunakan: ${allowedMethods.join(', ')}.`
    );
    return false;
  }

  return true;
}

export function handleApiError(res, err) {
  if (err instanceof ApiError) {
    return sendError(res, err.statusCode, err.errorCode, err.message, err.extra);
  }

  const rawMessage = String(err?.message || '');
  for (const [token, mapped] of Object.entries(KNOWN_BUSINESS_ERRORS)) {
    if (rawMessage.includes(token)) {
      return sendError(res, mapped.statusCode, mapped.errorCode, mapped.message);
    }
  }

  const pgCode = err?.code ? String(err.code) : '';
  if (pgCode === '23505') {
    return sendError(
      res,
      409,
      'CONFLICT',
      'Data duplikat terdeteksi dan melanggar batasan unik.'
    );
  }
  if (pgCode === '23503' || pgCode === '23514' || pgCode === '22P02') {
    return sendError(
      res,
      400,
      'INVALID_INPUT',
      'Input data tidak sesuai format atau referensi tidak valid.'
    );
  }
  if (pgCode === '42501') {
    return sendError(
      res,
      403,
      'FORBIDDEN',
      'Anda tidak memiliki izin akses untuk operasi ini.'
    );
  }
  if (pgCode === 'PGRST116') {
    return sendError(res, 404, 'NOT_FOUND', 'Data tidak ditemukan.');
  }

  console.error('[api/v1] Unexpected error:', err?.code || err?.name || 'Error');
  return sendError(
    res,
    500,
    'INTERNAL_SERVER_ERROR',
    'Terjadi kesalahan internal pada server. Silakan coba lagi.'
  );
}

export async function parseJsonBody(
  req,
  { maxBytes = 1024 * 1024, requireContentType = true } = {}
) {
  if (requireContentType) {
    const contentType = String(req.headers?.['content-type'] || '').toLowerCase();
    if (!contentType.includes('application/json')) {
      throw new ApiError(
        400,
        'INVALID_CONTENT_TYPE',
        'Header Content-Type wajib berupa application/json.'
      );
    }
  }

  if (req.body !== undefined && req.body !== null) {
    if (typeof req.body === 'object' && !Buffer.isBuffer(req.body)) {
      const approxBytes = Buffer.byteLength(JSON.stringify(req.body), 'utf8');
      if (approxBytes > maxBytes) {
        throw new ApiError(
          413,
          'PAYLOAD_TOO_LARGE',
          'Ukuran payload melebihi batas yang diizinkan.'
        );
      }
      return req.body;
    }

    if (typeof req.body === 'string') {
      if (Buffer.byteLength(req.body, 'utf8') > maxBytes) {
        throw new ApiError(
          413,
          'PAYLOAD_TOO_LARGE',
          'Ukuran payload melebihi batas yang diizinkan.'
        );
      }
      try {
        return JSON.parse(req.body);
      } catch {
        throw new ApiError(400, 'INVALID_JSON', 'Body JSON tidak valid.');
      }
    }
  }

  const chunks = [];
  let totalBytes = 0;

  for await (const chunk of req) {
    const buf = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    totalBytes += buf.length;
    if (totalBytes > maxBytes) {
      throw new ApiError(
        413,
        'PAYLOAD_TOO_LARGE',
        'Ukuran payload melebihi batas yang diizinkan.'
      );
    }
    chunks.push(buf);
  }

  if (chunks.length === 0) {
    throw new ApiError(400, 'INVALID_JSON', 'Body JSON tidak boleh kosong.');
  }

  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8'));
  } catch {
    throw new ApiError(400, 'INVALID_JSON', 'Body JSON tidak valid.');
  }
}

export function getRequestQuery(req) {
  if (req.query && typeof req.query === 'object') {
    return req.query;
  }

  try {
    const parsedUrl = new URL(req.url || '/', 'http://localhost');
    const queryObj = {};
    for (const [key, value] of parsedUrl.searchParams.entries()) {
      queryObj[key] = value;
    }
    return queryObj;
  } catch {
    return {};
  }
}
