import { ApiError } from './response.js';

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const DATE_YYYY_MM_DD_REGEX = /^(\d{4})-(\d{2})-(\d{2})$/;
const MONTH_YYYY_MM_REGEX = /^\d{4}-(0[1-9]|1[0-2])$/;

export function assertPlainObject(value, message = 'Payload harus berupa objek JSON.') {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new ApiError(400, 'INVALID_INPUT', message);
  }
  return value;
}

export function rejectDisallowedFields(
  body,
  forbiddenFields = ['user_id', 'userId']
) {
  assertPlainObject(body);
  for (const key of forbiddenFields) {
    if (Object.prototype.hasOwnProperty.call(body, key)) {
      throw new ApiError(
        400,
        'FORBIDDEN_FIELD',
        `Field "${key}" tidak diizinkan dikirim oleh klien.`
      );
    }
  }
}

export function pickAllowedFields(
  body,
  allowedFields = [],
  { rejectUnknown = true, forbiddenFields = ['user_id', 'userId'] } = {}
) {
  assertPlainObject(body);
  rejectDisallowedFields(body, forbiddenFields);

  const allowedSet = new Set(allowedFields);
  const picked = {};

  for (const key of Object.keys(body)) {
    if (!allowedSet.has(key)) {
      if (rejectUnknown) {
        throw new ApiError(
          400,
          'UNKNOWN_FIELD',
          `Field "${key}" tidak dikenali oleh endpoint ini.`
        );
      }
      continue;
    }
    picked[key] = body[key];
  }

  return picked;
}

export function parseUuid(value, fieldName, { required = true } = {}) {
  if (value === undefined || value === null || value === '') {
    if (!required) return null;
    throw new ApiError(400, 'INVALID_INPUT', `Field "${fieldName}" wajib diisi.`);
  }

  const trimmed = String(value).trim();
  if (!UUID_REGEX.test(trimmed)) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" harus berupa UUID yang valid.`
    );
  }

  return trimmed.toLowerCase();
}

export function parseString(
  value,
  fieldName,
  { required = true, minLength = 1, maxLength = 255, nullable = false } = {}
) {
  if (value === undefined || value === null) {
    if (!required && nullable) return null;
    if (!required) return undefined;
    throw new ApiError(400, 'INVALID_INPUT', `Field "${fieldName}" wajib diisi.`);
  }

  if (typeof value !== 'string') {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" harus berupa teks.`
    );
  }

  const trimmed = value.trim();
  if (trimmed.length === 0) {
    if (!required && nullable) return null;
    if (required) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Field "${fieldName}" tidak boleh kosong.`
      );
    }
    return '';
  }

  if (trimmed.length < minLength) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" minimal ${minLength} karakter.`
    );
  }

  if (trimmed.length > maxLength) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" maksimal ${maxLength} karakter.`
    );
  }

  return trimmed;
}

export function parseSafeInteger(
  value,
  fieldName,
  {
    required = true,
    positive = false,
    nonZero = false,
    nonNegative = false,
    min,
    max,
  } = {}
) {
  if (value === undefined || value === null || value === '') {
    if (!required) return undefined;
    throw new ApiError(400, 'INVALID_INPUT', `Field "${fieldName}" wajib diisi.`);
  }

  if (typeof value === 'boolean' || !Number.isSafeInteger(value)) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" harus berupa bilangan bulat aman (integer).`
    );
  }

  if (positive && value <= 0) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" harus lebih besar dari 0.`
    );
  }

  if (nonZero && value === 0) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" tidak boleh bernilai 0.`
    );
  }

  if (nonNegative && value < 0) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" tidak boleh bernilai negatif.`
    );
  }

  if (typeof min === 'number' && value < min) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" minimal bernilai ${min}.`
    );
  }

  if (typeof max === 'number' && value > max) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" maksimal bernilai ${max}.`
    );
  }

  return value;
}

export function parseBoolean(
  value,
  fieldName,
  { required = false, defaultValue } = {}
) {
  if (value === undefined) {
    if (required) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Field "${fieldName}" wajib diisi.`
      );
    }
    return defaultValue;
  }

  if (typeof value !== 'boolean') {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" harus bernilai boolean (true/false).`
    );
  }

  return value;
}

export function parseEnum(
  value,
  allowedValues,
  fieldName,
  { required = true, defaultValue } = {}
) {
  if (value === undefined || value === null || value === '') {
    if (!required) return defaultValue;
    throw new ApiError(400, 'INVALID_INPUT', `Field "${fieldName}" wajib diisi.`);
  }

  if (!allowedValues.includes(value)) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Nilai "${fieldName}" tidak valid. Pilihan: ${allowedValues.join(', ')}.`
    );
  }

  return value;
}

export function parseWibDateString(value, fieldName, { required = true } = {}) {
  if (value === undefined || value === null || value === '') {
    if (!required) return null;
    throw new ApiError(400, 'INVALID_INPUT', `Field "${fieldName}" wajib diisi.`);
  }

  const trimmed = String(value).trim();
  const match = DATE_YYYY_MM_DD_REGEX.exec(trimmed);
  if (!match) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" harus berformat tanggal YYYY-MM-DD.`
    );
  }

  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const testDate = new Date(Date.UTC(year, month - 1, day));

  if (
    testDate.getUTCFullYear() !== year ||
    testDate.getUTCMonth() + 1 !== month ||
    testDate.getUTCDate() !== day
  ) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Tanggal pada field "${fieldName}" tidak valid di kalender.`
    );
  }

  return trimmed;
}

export function parsePeriodMonth(value, fieldName = 'period_month') {
  const trimmed = parseString(value, fieldName, { maxLength: 7 });
  if (!MONTH_YYYY_MM_REGEX.test(trimmed)) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Field "${fieldName}" harus berformat YYYY-MM.`
    );
  }
  return trimmed;
}

export function formatInstantAsWibIso(date) {
  const formatter = new Intl.DateTimeFormat('en-US', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hourCycle: 'h23',
  });
  const map = {};
  for (const part of formatter.formatToParts(date)) {
    if (part.type !== 'literal') {
      map[part.type] = part.value;
    }
  }
  return `${map.year}-${map.month}-${map.day}T${map.hour}:${map.minute}:${map.second}+07:00`;
}

export function parseWibTimestamp(
  value,
  fieldName,
  { required = true, defaultNow = false } = {}
) {
  if (value === undefined || value === null || value === '') {
    if (defaultNow) return formatInstantAsWibIso(new Date());
    if (!required) return null;
    throw new ApiError(400, 'INVALID_INPUT', `Field "${fieldName}" wajib diisi.`);
  }

  const trimmed = String(value).trim();
  // Local datetime string without offset is interpreted explicitly as Asia/Jakarta (+07:00).
  if (/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d{1,3})?)?$/.test(trimmed)) {
    const withSeconds = trimmed.length === 16 ? `${trimmed}:00` : trimmed;
    const candidate = `${withSeconds}+07:00`;
    const parsed = new Date(candidate);
    if (Number.isNaN(parsed.getTime())) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Timestamp pada field "${fieldName}" tidak valid.`
      );
    }
    return formatInstantAsWibIso(parsed);
  }

  const parsed = new Date(trimmed);
  if (Number.isNaN(parsed.getTime())) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      `Timestamp pada field "${fieldName}" tidak valid.`
    );
  }

  return formatInstantAsWibIso(parsed);
}

export function parsePagination(
  query = {},
  { defaultLimit = 50, maxLimit = 100 } = {}
) {
  let limit = defaultLimit;
  let offset = 0;

  if (query.limit !== undefined && query.limit !== '') {
    const parsed = Number(query.limit);
    if (!Number.isSafeInteger(parsed) || parsed < 1 || parsed > maxLimit) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Parameter query "limit" harus antara 1 dan ${maxLimit}.`
      );
    }
    limit = parsed;
  }

  if (query.offset !== undefined && query.offset !== '') {
    const parsed = Number(query.offset);
    if (!Number.isSafeInteger(parsed) || parsed < 0) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        'Parameter query "offset" harus bilangan bulat >= 0.'
      );
    }
    offset = parsed;
  }

  return { limit, offset };
}
