import { ApiError } from './response.js';

export const ACCOUNT_KINDS_LIST = ['cash', 'bank', 'ewallet', 'investment'];

export const LEDGER_TRANSACTION_TYPES = [
  'income',
  'expense',
  'adjustment',
  'internal_transfer',
  'loan_out',
  'loan_repayment',
  'debt_in',
  'debt_repayment',
  'opening_balance',
];

export const CLIENT_CREATABLE_TX_TYPES = [
  'income',
  'expense',
  'adjustment',
  'internal_transfer',
];

export const CLIENT_EDITABLE_TX_TYPES = ['income', 'expense', 'adjustment'];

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

export const CATEGORIES_BY_TYPE = {
  income: INCOME_CATEGORIES,
  expense: EXPENSE_CATEGORIES,
  adjustment: ['Penyesuaian Kondisi Uang'],
  internal_transfer: ['Pindah Saldo'],
  loan_out: ['Pinjaman Keluar'],
  loan_repayment: ['Pembayaran Pinjaman'],
  debt_in: ['Pinjaman Masuk'],
  debt_repayment: ['Pembayaran Hutang'],
  opening_balance: ['Saldo Awal'],
};

export const LOAN_DIRECTIONS_LIST = ['receivable', 'payable'];
export const PAYABLE_FUNDING_MODES_LIST = ['account', 'direct_cover'];
export const SOURCE_METHODS_LIST = [
  'manual',
  'receipt_scan',
  'monthly_audit',
  'subscription_auto',
];

export const TRANSACTION_SELECT_COLUMNS =
  'id, user_id, type, title, category, amount, note, items, source_method, real_balance_snapshot, account_id, to_account_id, loan_id, transaction_date, created_at, updated_at';

export function sanitizeTransactionItemsPayload(rawItems) {
  if (!Array.isArray(rawItems)) {
    throw new ApiError(400, 'INVALID_INPUT', 'Field "items" harus array.');
  }
  if (rawItems.length > 200) {
    throw new ApiError(
      400,
      'INVALID_INPUT',
      'Jumlah baris item maksimal 200 item.'
    );
  }

  return rawItems.map((entry, idx) => {
    if (!entry || typeof entry !== 'object' || Array.isArray(entry)) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Format item ke-${idx + 1} tidak valid.`
      );
    }

    const name = typeof entry.name === 'string' ? entry.name.trim() : '';
    if (!name || name.length > 200) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Nama item ke-${idx + 1} wajib diisi (maks 200 karakter).`
      );
    }

    const qty = Number(entry.qty ?? 1);
    if (!Number.isSafeInteger(qty) || qty < 1) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Kuantitas item ke-${idx + 1} harus bilangan bulat >= 1.`
      );
    }

    const rawPrice = entry.line_total ?? entry.price;
    const rawUnitPrice = entry.unit_price;

    if (
      rawUnitPrice !== undefined &&
      (!Number.isSafeInteger(rawUnitPrice) || rawUnitPrice < 0)
    ) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Harga satuan item ke-${idx + 1} harus bilangan bulat >= 0.`
      );
    }

    if (
      rawPrice !== undefined &&
      (!Number.isSafeInteger(rawPrice) || rawPrice < 0)
    ) {
      throw new ApiError(
        400,
        'INVALID_INPUT',
        `Subtotal item ke-${idx + 1} harus bilangan bulat >= 0.`
      );
    }

    const unitPrice =
      rawUnitPrice !== undefined
        ? rawUnitPrice
        : rawPrice !== undefined
          ? Math.round(rawPrice / qty)
          : 0;
    const lineTotal = rawPrice !== undefined ? rawPrice : qty * unitPrice;

    return {
      name,
      qty,
      unit_price: unitPrice,
      price: lineTotal,
      line_total: lineTotal,
    };
  });
}

export const LOAN_SELECT_COLUMNS =
  'id, direction, funding_mode, borrower_name, principal_amount, loan_date, due_date, note, created_at, transactions(id, type, amount, account_id, transaction_date, note)';

export function getTxAccountDelta(tx, accountId) {
  const amount = Math.trunc(Number(tx?.amount) || 0);
  if (tx?.account_id === accountId) {
    switch (tx?.type) {
      case 'income':
      case 'loan_repayment':
      case 'debt_in':
      case 'opening_balance':
      case 'adjustment':
        return amount;
      case 'expense':
      case 'internal_transfer':
      case 'loan_out':
      case 'debt_repayment':
        return -amount;
      default:
        return 0;
    }
  }
  if (tx?.type === 'internal_transfer' && tx?.to_account_id === accountId) {
    return amount;
  }
  return 0;
}

export function computeLedgerRealBalance(rows = []) {
  let realBalance = 0;
  for (const row of rows) {
    const amount = Math.trunc(Number(row?.amount) || 0);
    switch (row?.type) {
      case 'income':
      case 'loan_repayment':
      case 'debt_in':
      case 'opening_balance':
      case 'adjustment':
        realBalance += amount;
        break;
      case 'expense':
      case 'loan_out':
      case 'debt_repayment':
        realBalance -= amount;
        break;
      default:
        break;
    }
  }
  return realBalance;
}

export function computePeriodSummaryRows(rows = []) {
  let periodIncome = 0;
  let periodExpense = 0;
  let periodAdjustment = 0;

  for (const row of rows) {
    const amount = Math.trunc(Number(row?.amount) || 0);
    if (row?.type === 'income') periodIncome += amount;
    if (row?.type === 'expense') periodExpense += amount;
    if (row?.type === 'adjustment') periodAdjustment += amount;
  }

  return {
    periodIncome,
    periodExpense,
    periodAdjustment,
  };
}

export function computeAccountBalancesFromRows(
  accountRows = [],
  txRows = []
) {
  const balances = new Map();
  const movements = new Map();

  for (const acc of accountRows) {
    if (acc?.id) {
      balances.set(acc.id, 0);
      movements.set(acc.id, 0);
    }
  }

  for (const tx of txRows) {
    if (tx?.account_id && balances.has(tx.account_id)) {
      balances.set(
        tx.account_id,
        balances.get(tx.account_id) + getTxAccountDelta(tx, tx.account_id)
      );
      if (tx.type !== 'opening_balance') {
        movements.set(tx.account_id, movements.get(tx.account_id) + 1);
      }
    }
    if (
      tx?.type === 'internal_transfer' &&
      tx?.to_account_id &&
      balances.has(tx.to_account_id)
    ) {
      balances.set(
        tx.to_account_id,
        balances.get(tx.to_account_id) +
          getTxAccountDelta(tx, tx.to_account_id)
      );
      if (tx.type !== 'opening_balance') {
        movements.set(tx.to_account_id, movements.get(tx.to_account_id) + 1);
      }
    }
  }

  return [...accountRows]
    .map((acc) => ({
      id: acc.id,
      kind: acc.kind,
      name: acc.name,
      balance: balances.get(acc.id) || 0,
      movement_count: movements.get(acc.id) || 0,
      created_at: acc.created_at,
    }))
    .sort((a, b) => {
      if (a.kind !== b.kind) return String(a.kind).localeCompare(String(b.kind));
      return String(a.name).toLowerCase().localeCompare(String(b.name).toLowerCase());
    });
}

export async function assertAccountOwnedByUser(
  db,
  userId,
  accountId,
  fieldLabel = 'Tempat penyimpanan'
) {
  const { data, error } = await db
    .from('finance_accounts')
    .select('id, user_id, kind, name')
    .eq('id', accountId)
    .eq('user_id', userId)
    .maybeSingle();

  if (error) throw error;
  if (!data) {
    throw new ApiError(
      400,
      'INVALID_ACCOUNT',
      `${fieldLabel} tidak ditemukan atau bukan milik Anda.`
    );
  }
  return data;
}

export async function getAccountBalanceForUser(db, userId, accountId) {
  const { data, error } = await db
    .from('transactions')
    .select('type, amount, account_id, to_account_id')
    .eq('user_id', userId)
    .or(`account_id.eq.${accountId},to_account_id.eq.${accountId}`);

  if (error) throw error;
  let balance = 0;
  for (const row of data || []) {
    balance += getTxAccountDelta(row, accountId);
  }
  return balance;
}

export function normalizeDerivedLoanRow(loan) {
  const direction = loan?.direction === 'payable' ? 'payable' : 'receivable';
  const fundingMode =
    direction === 'payable' && loan?.funding_mode === 'direct_cover'
      ? 'direct_cover'
      : 'account';
  const principal = Math.max(0, Math.trunc(Number(loan?.principal_amount) || 0));
  const txs = Array.isArray(loan?.transactions) ? loan.transactions : [];
  const repaymentType =
    direction === 'payable' ? 'debt_repayment' : 'loan_repayment';

  let paid = 0;
  for (const row of txs) {
    if (row?.type === repaymentType) {
      paid += Math.max(0, Math.trunc(Number(row.amount) || 0));
    }
  }
  const remaining = Math.max(0, principal - paid);
  return {
    id: loan?.id,
    direction,
    fundingMode,
    principal,
    paid,
    remaining,
    status: remaining === 0 ? 'lunas' : 'hutang',
  };
}

export const BILLING_CYCLES_LIST = ['weekly', 'monthly', 'yearly'];

export function computeNextDueDate(currentDueDateStr, billingCycle) {
  const [year, month, day] = String(currentDueDateStr).split('-').map(Number);

  if (billingCycle === 'weekly') {
    const next = new Date(Date.UTC(year, month - 1, day + 7));
    const yy = String(next.getUTCFullYear()).padStart(4, '0');
    const mm = String(next.getUTCMonth() + 1).padStart(2, '0');
    const dd = String(next.getUTCDate()).padStart(2, '0');
    return `${yy}-${mm}-${dd}`;
  }

  if (billingCycle === 'yearly') {
    const targetYear = year + 1;
    const daysInTargetMonth = new Date(Date.UTC(targetYear, month, 0)).getUTCDate();
    const clampedDay = Math.min(day, daysInTargetMonth);
    return `${String(targetYear).padStart(4, '0')}-${String(month).padStart(2, '0')}-${String(clampedDay).padStart(2, '0')}`;
  }

  // Monthly (default): clamp to last day of next month (e.g. Jan 31 -> Feb 28/29)
  const targetZeroMonth = month; // 0-indexed next month = (month - 1) + 1
  const temp = new Date(Date.UTC(year, targetZeroMonth, 1));
  const targetYear = temp.getUTCFullYear();
  const targetMonth = temp.getUTCMonth() + 1;
  const daysInTargetMonth = new Date(
    Date.UTC(targetYear, targetMonth, 0)
  ).getUTCDate();
  const clampedDay = Math.min(day, daysInTargetMonth);
  return `${String(targetYear).padStart(4, '0')}-${String(targetMonth).padStart(2, '0')}-${String(clampedDay).padStart(2, '0')}`;
}

export function getLastDayOfPreviousMonthWibTimestamp(periodMonth) {
  const [y, m] = String(periodMonth).split('-').map(Number);
  const lastDayDate = new Date(Date.UTC(y, m - 1, 0));
  const yy = String(lastDayDate.getUTCFullYear()).padStart(4, '0');
  const mm = String(lastDayDate.getUTCMonth() + 1).padStart(2, '0');
  const dd = String(lastDayDate.getUTCDate()).padStart(2, '0');
  return `${yy}-${mm}-${dd}T23:59:59+07:00`;
}

export function isSchemaMissingError(err) {
  const code = String(err?.code || '');
  const msg = String(err?.message || '');
  return (
    code === 'PGRST202' ||
    code === '42P01' ||
    code === '42703' ||
    /monthly_audits|subscriptions|subscription_payments|save_monthly_audit|pay_subscription_bill|source_method/i.test(
      msg
    )
  );
}
