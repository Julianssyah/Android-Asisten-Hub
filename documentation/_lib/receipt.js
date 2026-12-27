import { GoogleGenAI, Type } from '@google/genai';
import { EXPENSE_CATEGORIES, isSchemaMissingError } from './finance.js';
import { ApiError } from './response.js';

export const ALLOWED_RECEIPT_MIME_TYPES = new Set([
  'image/jpeg',
  'image/png',
  'image/webp',
]);

// 1.5 MB decoded image binary budget (matches AGENT.md §14.2 & §19.4)
export const MAX_SCAN_DECODED_BYTES = Math.floor(1.5 * 1024 * 1024);

export const DEFAULT_GEMINI_MODEL = 'gemini-2.5-flash-lite';
const FALLBACK_GEMINI_MODELS = [
  'gemini-2.5-flash-lite',
  'gemini-2.5-flash',
  'gemini-flash-lite-latest',
];

const RECEIPT_SYSTEM_INSTRUCTION = `Kamu adalah parser OCR struk belanja Indonesia yang sangat teliti.
Aturan wajib:
1. Seluruh angka mata uang adalah integer Rupiah penuh tanpa desimal. Di Indonesia, tanda titik pada harga seperti "12.500" atau "12.500,00" berarti integer 12500 (BUKAN float 12.5).
2. Untuk setiap item pada struk:
   - "name": nama barang/menu yang jelas.
   - "qty": jumlah kuantitas bilangan bulat >= 1.
   - "unit_price": harga satuan dalam integer Rupiah.
   - "line_total": hasil perkalian qty * unit_price (atau subtotal baris pada struk) dalam integer Rupiah.
3. "adjustment_fee": selisih biaya tambahan di luar item, seperti pajak/PPN, biaya layanan, kantong plastik, ongkir, atau pembulatan naik (bernilai positif), maupun diskon/voucher/promo/pembulatan turun (bernilai negatif). Jika tidak ada, isi 0.
4. "total_amount": total akhir yang tertera pada struk dalam integer Rupiah.
5. "category": pilih tepat satu kategori yang paling sesuai dari daftar baku.
6. "transaction_date": format ISO-8601 dengan offset WIB "+07:00" (contoh: "2026-12-18T19:30:00+07:00"). Jika tanggal tidak terlihat atau tidak jelas pada struk, WAJIB kembalikan null (jangan mengarang tanggal).
7. Jika foto bukan struk belanja, kosong, atau terlalu buram untuk dibaca, kembalikan merchant "", items [], adjustment_fee 0, dan total_amount 0.`;

const RECEIPT_RESPONSE_SCHEMA = {
  type: Type.OBJECT,
  properties: {
    merchant: {
      type: Type.STRING,
      description: 'Nama toko, restoran, atau merchant pada struk.',
    },
    category: {
      type: Type.STRING,
      enum: EXPENSE_CATEGORIES,
      description: 'Kategori pengeluaran baku yang paling sesuai.',
    },
    transaction_date: {
      type: Type.STRING,
      nullable: true,
      description:
        'Tanggal transaksi format ISO-8601 WIB (+07:00), atau null jika tidak terbaca.',
    },
    items: {
      type: Type.ARRAY,
      items: {
        type: Type.OBJECT,
        properties: {
          name: { type: Type.STRING },
          qty: { type: Type.INTEGER },
          unit_price: { type: Type.INTEGER },
          line_total: { type: Type.INTEGER },
        },
        required: ['name', 'qty', 'unit_price', 'line_total'],
      },
    },
    adjustment_fee: {
      type: Type.INTEGER,
      description:
        'Total pajak/biaya tambahan (positif) atau diskon/promo (negatif). 0 jika tidak ada.',
    },
    total_amount: {
      type: Type.INTEGER,
      description: 'Total akhir yang dibayar pada struk dalam integer Rupiah.',
    },
  },
  required: [
    'merchant',
    'category',
    'transaction_date',
    'items',
    'adjustment_fee',
    'total_amount',
  ],
};

function pad2(value) {
  return String(value).padStart(2, '0');
}

function getTimeZoneParts(date, timeZone) {
  const formatter = new Intl.DateTimeFormat('en-US', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hourCycle: 'h23',
  });
  const parts = formatter.formatToParts(date);
  const map = {};
  for (const part of parts) {
    if (part.type !== 'literal') {
      map[part.type] = Number(part.value);
    }
  }
  return map;
}

export function formatDateAsWibIso(date) {
  const { year, month, day, hour, minute, second } = getTimeZoneParts(
    date,
    'Asia/Jakarta'
  );
  return `${year}-${pad2(month)}-${pad2(day)}T${pad2(hour)}:${pad2(minute)}:${pad2(second)}+07:00`;
}

export function getNextLosAngelesMidnightWibIso(now = new Date()) {
  const laNow = getTimeZoneParts(now, 'America/Los_Angeles');
  const nextDateUtc = new Date(
    Date.UTC(laNow.year, laNow.month - 1, laNow.day + 1)
  );
  const targetYear = nextDateUtc.getUTCFullYear();
  const targetMonth = nextDateUtc.getUTCMonth() + 1;
  const targetDay = nextDateUtc.getUTCDate();

  let midnightInstant = new Date(
    Date.UTC(targetYear, targetMonth - 1, targetDay, 8, 0, 0)
  );

  for (const utcHour of [7, 8]) {
    const candidate = new Date(
      Date.UTC(targetYear, targetMonth - 1, targetDay, utcHour, 0, 0)
    );
    const laParts = getTimeZoneParts(candidate, 'America/Los_Angeles');
    if (
      laParts.year === targetYear &&
      laParts.month === targetMonth &&
      laParts.day === targetDay &&
      laParts.hour === 0
    ) {
      midnightInstant = candidate;
      break;
    }
  }

  return {
    unlockAt: formatDateAsWibIso(midnightInstant),
    unlockTimestampMs: midnightInstant.getTime(),
  };
}

function parseRetryDelaySeconds(error) {
  const rawText = [
    error?.message,
    typeof error?.details === 'string'
      ? error.details
      : JSON.stringify(error?.details || ''),
  ]
    .filter(Boolean)
    .join(' ');

  const retryDelayMatch = rawText.match(
    /retryDelay["']?\s*[:=]\s*["']?(\d+(?:\.\d+)?)s/i
  );
  if (retryDelayMatch) {
    return Math.max(1, Math.ceil(Number(retryDelayMatch[1])));
  }

  const retryInMatch = rawText.match(/retry\s+in\s+(\d+(?:\.\d+)?)\s*s/i);
  if (retryInMatch) {
    return Math.max(1, Math.ceil(Number(retryInMatch[1])));
  }

  return 60;
}

function isDailyQuotaError(error) {
  const serialized = [
    error?.message,
    typeof error?.details === 'string'
      ? error.details
      : JSON.stringify(error?.details || ''),
  ]
    .filter(Boolean)
    .join(' ')
    .toLowerCase();

  return (
    serialized.includes('perday') ||
    serialized.includes('per_day') ||
    serialized.includes('requestsperday') ||
    serialized.includes('daily') ||
    serialized.includes('rpd')
  );
}

export function isRateLimitError(error) {
  const status = error?.status ?? error?.statusCode ?? error?.code;
  if (status === 429) return true;

  const text = [
    error?.message,
    error?.statusText,
    JSON.stringify(error?.details || ''),
  ]
    .filter(Boolean)
    .join(' ')
    .toUpperCase();

  return (
    text.includes('RESOURCE_EXHAUSTED') ||
    text.includes('429') ||
    text.includes('TOO_MANY_REQUESTS') ||
    text.includes('RATE LIMIT')
  );
}

export function buildRateLimitPayload(error, now = new Date()) {
  if (isDailyQuotaError(error)) {
    const { unlockAt, unlockTimestampMs } = getNextLosAngelesMidnightWibIso(now);
    const retryAfterSeconds = Math.max(
      1,
      Math.ceil((unlockTimestampMs - now.getTime()) / 1000)
    );
    return {
      error: 'AI_RATE_LIMIT',
      limitType: 'DAILY',
      unlockAt,
      retryAfterSeconds,
      message:
        'Limit harian AI tercapai. Silakan coba lagi setelah kuota di-reset.',
    };
  }

  const retryAfterSeconds = parseRetryDelaySeconds(error);
  const unlockDate = new Date(now.getTime() + retryAfterSeconds * 1000);

  return {
    error: 'AI_RATE_LIMIT',
    limitType: 'PER_MINUTE',
    unlockAt: formatDateAsWibIso(unlockDate),
    retryAfterSeconds,
    message:
      'Limit AI tercapai. Silakan coba lagi setelah waktu tunggu berakhir.',
  };
}

function normalizeReceiptDate(rawDate) {
  if (!rawDate || typeof rawDate !== 'string') return null;
  const trimmed = rawDate.trim();
  if (!trimmed) return null;

  if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2})?$/.test(trimmed)) {
    const withSeconds = trimmed.length === 16 ? `${trimmed}:00` : trimmed;
    const wibIso = `${withSeconds}+07:00`;
    return Number.isNaN(new Date(wibIso).getTime()) ? null : wibIso;
  }

  const parsed = new Date(trimmed);
  if (Number.isNaN(parsed.getTime())) return null;
  return formatDateAsWibIso(parsed);
}

export function normalizeReceiptResponse(rawPayload) {
  const merchant =
    typeof rawPayload?.merchant === 'string' ? rawPayload.merchant.trim() : '';
  const category = EXPENSE_CATEGORIES.includes(rawPayload?.category)
    ? rawPayload.category
    : 'Lainnya';

  const rawItems = Array.isArray(rawPayload?.items) ? rawPayload.items : [];
  const items = rawItems
    .map((item) => {
      const name = typeof item?.name === 'string' ? item.name.trim() : '';
      const qty = Math.max(1, Math.trunc(Number(item?.qty) || 1));
      const rawLineTotal = Number(item?.line_total ?? item?.price);
      const rawUnitPrice = Number(item?.unit_price);
      const unitPrice = Number.isFinite(rawUnitPrice)
        ? Math.max(0, Math.trunc(rawUnitPrice))
        : Number.isFinite(rawLineTotal)
          ? Math.max(0, Math.round(rawLineTotal / qty))
          : 0;
      const lineTotal = Number.isFinite(rawLineTotal)
        ? Math.max(0, Math.trunc(rawLineTotal))
        : qty * unitPrice;

      if (!name && unitPrice === 0 && lineTotal === 0) {
        return null;
      }

      return {
        name: name || 'Item Struk',
        qty,
        unit_price: unitPrice,
        price: lineTotal,
        line_total: lineTotal,
      };
    })
    .filter(Boolean);

  const adjustmentFee = Math.trunc(Number(rawPayload?.adjustment_fee) || 0);
  const totalAmount = Math.trunc(Number(rawPayload?.total_amount) || 0);
  const computedTotal =
    items.reduce((sum, item) => sum + item.line_total, 0) + adjustmentFee;

  return {
    merchant: merchant || 'Struk Belanja',
    category,
    transaction_date: normalizeReceiptDate(rawPayload?.transaction_date),
    items,
    adjustment_fee: adjustmentFee,
    total_amount: totalAmount,
    total_mismatch: computedTotal !== totalAmount,
  };
}

export function validateAndDecodeReceiptPayload(
  body,
  { maxDecodedBytes = MAX_SCAN_DECODED_BYTES } = {}
) {
  const mimeType =
    typeof body?.mimeType === 'string' ? body.mimeType.trim().toLowerCase() : '';
  if (!ALLOWED_RECEIPT_MIME_TYPES.has(mimeType)) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      'Format MIME tidak didukung. Gunakan JPEG, PNG, atau WebP.'
    );
  }

  const rawBase64 =
    typeof body?.imageBase64 === 'string' ? body.imageBase64 : '';
  const cleanedBase64 = rawBase64
    .replace(/^data:[^;]+;base64,/i, '')
    .replace(/\s+/g, '');

  if (!cleanedBase64 || !/^[A-Za-z0-9+/]+={0,2}$/.test(cleanedBase64)) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      'Data gambar base64 tidak valid atau kosong.'
    );
  }

  const decodedBuffer = Buffer.from(cleanedBase64, 'base64');
  if (decodedBuffer.length === 0) {
    throw new ApiError(400, 'INVALID_INPUT', 'Data gambar kosong.');
  }

  if (decodedBuffer.length > maxDecodedBytes) {
    const maxMbLabel = (maxDecodedBytes / (1024 * 1024)).toFixed(1).replace('.0', '');
    throw new ApiError(
      413,
      'PAYLOAD_TOO_LARGE',
      `Ukuran gambar melebihi batas maksimal ${maxMbLabel} MB.`
    );
  }

  return {
    mimeType,
    cleanedBase64,
    byteLength: decodedBuffer.length,
  };
}

function isRetryableModelError(err) {
  const errStatus = Number(err?.status ?? err?.statusCode);
  const rawMsg = String(err?.message || '').toUpperCase();
  return (
    errStatus === 503 ||
    errStatus === 404 ||
    rawMsg.includes('UNAVAILABLE') ||
    rawMsg.includes('HIGH DEMAND') ||
    rawMsg.includes('NOT_FOUND')
  );
}

export async function generateReceiptWithFallback({
  ai,
  primaryModel = DEFAULT_GEMINI_MODEL,
  cleanedBase64,
  mimeType,
}) {
  const candidates = [
    ...new Set([primaryModel, ...FALLBACK_GEMINI_MODELS].filter(Boolean)),
  ];

  let lastError = null;
  for (let i = 0; i < candidates.length; i += 1) {
    const model = candidates[i];
    try {
      return await ai.models.generateContent({
        model,
        contents: [
          {
            inlineData: {
              data: cleanedBase64,
              mimeType,
            },
          },
          'Ekstrak seluruh informasi struk belanja pada gambar ini ke dalam JSON sesuai skema.',
        ],
        config: {
          systemInstruction: RECEIPT_SYSTEM_INSTRUCTION,
          responseMimeType: 'application/json',
          responseSchema: RECEIPT_RESPONSE_SCHEMA,
          temperature: 0.1,
        },
      });
    } catch (err) {
      lastError = err;
      if (isRateLimitError(err)) {
        throw err;
      }
      const hasNext = i < candidates.length - 1;
      if (hasNext && isRetryableModelError(err)) {
        console.warn(
          `[scan-receipt] Model ${model} sibuk/tidak tersedia (${err?.status ?? ''}), mencoba fallback berikutnya...`
        );
        continue;
      }
      throw err;
    }
  }

  throw lastError;
}

export async function scanReceiptWithGemini({
  apiKey,
  modelName = process.env.GEMINI_MODEL || DEFAULT_GEMINI_MODEL,
  cleanedBase64,
  mimeType,
}) {
  const ai = new GoogleGenAI({ apiKey });
  const response = await generateReceiptWithFallback({
    ai,
    primaryModel: modelName,
    cleanedBase64,
    mimeType,
  });

  const text = response?.text;
  if (!text) {
    throw new ApiError(
      422,
      'UNREADABLE_RECEIPT',
      'Struk tidak dapat dibaca oleh AI. Pastikan foto cukup terang dan jelas.'
    );
  }

  let parsedJson;
  try {
    parsedJson = JSON.parse(text);
  } catch {
    throw new ApiError(
      422,
      'UNREADABLE_RECEIPT',
      'Hasil pembacaan struk tidak valid. Coba ambil ulang foto struk lebih jelas.'
    );
  }

  const normalized = normalizeReceiptResponse(parsedJson);
  if (normalized.items.length === 0 && normalized.total_amount <= 0) {
    throw new ApiError(
      422,
      'UNREADABLE_RECEIPT',
      'Foto bukan struk belanja atau terlalu buram sehingga item tidak terdeteksi.'
    );
  }

  return normalized;
}

export async function checkActiveAiLock(db, userId, now = new Date()) {
  if (!db || !userId) {
    return {
      locked: false,
      limitType: null,
      unlockAt: null,
      retryAfterSeconds: 0,
    };
  }

  const nowIso = now.toISOString();
  const { data, error } = await db
    .from('ai_scan_logs')
    .select('limit_type, unlock_at')
    .eq('user_id', userId)
    .eq('status', 'rate_limited')
    .gt('unlock_at', nowIso)
    .order('unlock_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  if (error) {
    if (isSchemaMissingError(error)) {
      return {
        locked: false,
        limitType: null,
        unlockAt: null,
        retryAfterSeconds: 0,
      };
    }
    throw error;
  }

  if (!data?.unlock_at) {
    return {
      locked: false,
      limitType: null,
      unlockAt: null,
      retryAfterSeconds: 0,
    };
  }

  const unlockMs = new Date(data.unlock_at).getTime();
  if (!Number.isFinite(unlockMs) || unlockMs <= now.getTime()) {
    return {
      locked: false,
      limitType: null,
      unlockAt: null,
      retryAfterSeconds: 0,
    };
  }

  const retryAfterSeconds = Math.max(
    1,
    Math.ceil((unlockMs - now.getTime()) / 1000)
  );
  const limitType = data.limit_type === 'DAILY' ? 'DAILY' : 'PER_MINUTE';

  return {
    locked: true,
    limitType,
    unlockAt: formatDateAsWibIso(new Date(unlockMs)),
    retryAfterSeconds,
    message:
      limitType === 'DAILY'
        ? 'Limit harian AI masih aktif. Silakan coba lagi setelah kuota di-reset.'
        : 'Limit AI masih aktif. Silakan coba lagi setelah waktu tunggu berakhir.',
  };
}

export async function recordAiScanLog(
  db,
  userId,
  { status, limitType = null, unlockAt = null }
) {
  if (!db || !userId) return;
  try {
    await db.from('ai_scan_logs').insert({
      user_id: userId,
      status,
      limit_type: limitType,
      unlock_at: unlockAt,
    });
  } catch {
    // Non-blocking audit log write; avoid masking original response.
  }
}
