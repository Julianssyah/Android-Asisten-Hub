export const WIB_TIMEZONE = 'Asia/Jakarta';
export const WIB_OFFSET = '+07:00';

export const TRANSACTION_TYPES = {
  INCOME: 'income',
  EXPENSE: 'expense',
  ADJUSTMENT: 'adjustment',
  INTERNAL_TRANSFER: 'internal_transfer',
  LOAN_OUT: 'loan_out',
  LOAN_REPAYMENT: 'loan_repayment',
  DEBT_IN: 'debt_in',
  DEBT_REPAYMENT: 'debt_repayment',
  OPENING_BALANCE: 'opening_balance',
};

export const INCOME_CATEGORIES = [
  'Uang Saku',
  'Transfer',
  'Gaji / Kerja',
  'Bonus / Hadiah',
  'Lainnya',
];

export const EXPENSE_CATEGORIES = [
  'Makanan & Minuman',
  'Transportasi',
  'Shopping',
  'Tagihan & Pulsa',
  'Hiburan',
  'Kesehatan',
  'Kebutuhan Harian',
  'Transfer',
  'Lainnya',
];

export const ADJUSTMENT_CATEGORY = 'Penyesuaian Kondisi Uang';
export const INTERNAL_TRANSFER_CATEGORY = 'Pindah Saldo';
export const LOAN_OUT_CATEGORY = 'Pinjaman Keluar';
export const LOAN_REPAYMENT_CATEGORY = 'Pembayaran Pinjaman';
export const DEBT_IN_CATEGORY = 'Pinjaman Masuk';
export const DEBT_REPAYMENT_CATEGORY = 'Pembayaran Hutang';
export const OPENING_BALANCE_CATEGORY = 'Saldo Awal';

export const CATEGORIES_BY_TYPE = {
  [TRANSACTION_TYPES.INCOME]: INCOME_CATEGORIES,
  [TRANSACTION_TYPES.EXPENSE]: EXPENSE_CATEGORIES,
  [TRANSACTION_TYPES.ADJUSTMENT]: [ADJUSTMENT_CATEGORY],
  [TRANSACTION_TYPES.INTERNAL_TRANSFER]: [INTERNAL_TRANSFER_CATEGORY],
  [TRANSACTION_TYPES.LOAN_OUT]: [LOAN_OUT_CATEGORY],
  [TRANSACTION_TYPES.LOAN_REPAYMENT]: [LOAN_REPAYMENT_CATEGORY],
  [TRANSACTION_TYPES.DEBT_IN]: [DEBT_IN_CATEGORY],
  [TRANSACTION_TYPES.DEBT_REPAYMENT]: [DEBT_REPAYMENT_CATEGORY],
  [TRANSACTION_TYPES.OPENING_BALANCE]: [OPENING_BALANCE_CATEGORY],
};

export const USER_EDITABLE_TYPES = [
  TRANSACTION_TYPES.INCOME,
  TRANSACTION_TYPES.EXPENSE,
  TRANSACTION_TYPES.ADJUSTMENT,
];

export const ACCOUNT_KINDS = {
  CASH: 'cash',
  BANK: 'bank',
  EWALLET: 'ewallet',
  INVESTMENT: 'investment',
};

export const ACCOUNT_KIND_ORDER = [
  ACCOUNT_KINDS.CASH,
  ACCOUNT_KINDS.BANK,
  ACCOUNT_KINDS.EWALLET,
  ACCOUNT_KINDS.INVESTMENT,
];

export const ACCOUNT_KIND_META = {
  [ACCOUNT_KINDS.CASH]: {
    label: 'Dompet',
    longLabel: 'Dompet (Tunai)',
    accountFieldLabel: 'Pilih Dompet',
    namePlaceholder: 'Contoh: Dompet Utama',
    slug: 'dompet',
  },
  [ACCOUNT_KINDS.BANK]: {
    label: 'Bank',
    longLabel: 'Rekening Bank',
    accountFieldLabel: 'Nama Bank',
    namePlaceholder: 'Contoh: BCA',
    slug: 'bank',
  },
  [ACCOUNT_KINDS.EWALLET]: {
    label: 'E-Wallet',
    longLabel: 'Dompet Digital',
    accountFieldLabel: 'Nama E-Wallet',
    namePlaceholder: 'Contoh: GoPay',
    slug: 'ewallet',
  },
  [ACCOUNT_KINDS.INVESTMENT]: {
    label: 'Investasi',
    longLabel: 'Investasi (nominal tercatat)',
    accountFieldLabel: 'Nama Investasi / Platform',
    namePlaceholder: 'Contoh: Bibit',
    slug: 'investasi',
  },
};

export const ACCOUNT_NAME_MAX_LENGTH = 60;

export const LOAN_STATUS = {
  HUTANG: 'hutang',
  LUNAS: 'lunas',
};

export const LOAN_DIRECTIONS = {
  RECEIVABLE: 'receivable',
  PAYABLE: 'payable',
};

export const PAYABLE_FUNDING_MODES = {
  ACCOUNT: 'account',
  DIRECT_COVER: 'direct_cover',
};

export const BILLING_CYCLES = {
  WEEKLY: 'weekly',
  MONTHLY: 'monthly',
  YEARLY: 'yearly',
};

export const BILLING_CYCLE_LABELS = {
  [BILLING_CYCLES.WEEKLY]: 'Mingguan',
  [BILLING_CYCLES.MONTHLY]: 'Bulanan',
  [BILLING_CYCLES.YEARLY]: 'Tahunan',
};

export const SCHEDULE_CATEGORIES = [
  'Pribadi',
  'Sekolah / Kerja',
  'Acara / Event',
  'Lainnya',
];

export const SCHEDULE_REMIND_OPTIONS = [
  { value: 15, label: '15 menit sebelumnya' },
  { value: 30, label: '30 menit sebelumnya' },
  { value: 60, label: '1 jam sebelumnya' },
  { value: 1440, label: '1 hari sebelumnya (H-1)' },
  { value: 0, label: 'Tanpa pengingat' },
];

export const TODO_PRIORITIES = {
  HIGH: 'high',
  MEDIUM: 'medium',
  LOW: 'low',
};

export const TODO_PRIORITY_LABELS = {
  [TODO_PRIORITIES.HIGH]: 'Tinggi',
  [TODO_PRIORITIES.MEDIUM]: 'Sedang',
  [TODO_PRIORITIES.LOW]: 'Rendah',
};

export const FILTER_PERIODS = {
  TODAY: 'today',
  WEEK: 'week',
  MONTH: 'month',
  YEAR: 'year',
  CUSTOM: 'custom',
};

export const DEFAULT_FILTER_PERIOD = FILTER_PERIODS.MONTH;

export const STORAGE_KEYS = {
  SCAN_UNLOCK_AT: 'finance_scan_unlock_at',
  AUDIT_DONE_PREFIX: 'finance_audit_done_',
  AUDIT_DISMISSED_PREFIX: 'finance_audit_dismissed_',
  LAST_ACCOUNT_PREFIX: 'finance_last_account_',
};

export const IMAGE_COMPRESSION = {
  MAX_WIDTH: 900,
  QUALITY: 0.75,
  OUTPUT_MIME: 'image/jpeg',
  ALLOWED_INPUT_MIME_TYPES: ['image/jpeg', 'image/png', 'image/webp'],
  HEIC_MIME_TYPES: ['image/heic', 'image/heif'],
  MAX_SERVER_PAYLOAD_BYTES: Math.floor(1.5 * 1024 * 1024),
};

export const REGEX_PATTERNS = {
  DATE_ONLY: /^\d{4}-\d{2}-\d{2}$/,
  DATETIME_LOCAL: /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/,
  YEAR_MONTH: /^\d{4}-\d{2}$/,
  DATA_URL_PREFIX: /^data:[^;]+;base64,/i,
};
