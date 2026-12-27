import { authenticateRequest } from '../_lib/auth.js';
import { computeLedgerRealBalance } from '../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  getRequestQuery,
  handleApiError,
  sendSuccess,
} from '../_lib/response.js';
import {
  formatInstantAsWibIso,
  parseWibDateString,
} from '../_lib/validation.js';

export function getTodayWibDateString(now = new Date()) {
  return formatInstantAsWibIso(now).slice(0, 10);
}

export function addDaysWibDateString(dateStr, days) {
  const [y, m, d] = dateStr.split('-').map(Number);
  const next = new Date(Date.UTC(y, m - 1, d + days));
  const yy = String(next.getUTCFullYear()).padStart(4, '0');
  const mm = String(next.getUTCMonth() + 1).padStart(2, '0');
  const dd = String(next.getUTCDate()).padStart(2, '0');
  return `${yy}-${mm}-${dd}`;
}

export function getNextMonthDateString(dateStr) {
  const [y, m] = dateStr.split('-').map(Number);
  const next = new Date(Date.UTC(y, m, 1));
  const yy = String(next.getUTCFullYear()).padStart(4, '0');
  const mm = String(next.getUTCMonth() + 1).padStart(2, '0');
  return `${yy}-${mm}-01`;
}

export function diffDaysDateStrings(targetDateStr, baseDateStr) {
  const [ty, tm, td] = String(targetDateStr).split('-').map(Number);
  const [by, bm, bd] = String(baseDateStr).split('-').map(Number);
  const targetUtc = Date.UTC(ty, tm - 1, td);
  const baseUtc = Date.UTC(by, bm - 1, bd);
  return Math.round((targetUtc - baseUtc) / 86400000);
}

function normalizeOverviewPayload(raw, todayWib) {
  const finance = raw?.finance || {};
  return {
    today: raw?.today || todayWib,
    period_month: raw?.period_month || todayWib.slice(0, 7),
    finance: {
      real_balance: Math.trunc(Number(finance.real_balance ?? 0) || 0),
      total_transactions: Math.trunc(
        Number(finance.total_transactions ?? 0) || 0
      ),
      month_income: Math.trunc(Number(finance.month_income ?? 0) || 0),
      month_expense: Math.trunc(Number(finance.month_expense ?? 0) || 0),
      audit_status: finance.audit_status || 'pending',
      needs_audit: Boolean(finance.needs_audit),
    },
    today_schedules: Array.isArray(raw?.today_schedules)
      ? raw.today_schedules
      : [],
    today_todos: Array.isArray(raw?.today_todos) ? raw.today_todos : [],
    tomorrow_todos: Array.isArray(raw?.tomorrow_todos)
      ? raw.tomorrow_todos
      : [],
    upcoming_bills: Array.isArray(raw?.upcoming_bills)
      ? raw.upcoming_bills
      : [],
    alert_bills: Array.isArray(raw?.alert_bills) ? raw.alert_bills : [],
  };
}

function sortTodos(rows = []) {
  const weight = { high: 0, medium: 1, low: 2 };
  return [...rows].sort((a, b) => {
    if (Boolean(a.is_done) !== Boolean(b.is_done)) {
      return a.is_done ? 1 : -1;
    }
    const wa = weight[a.priority] ?? 1;
    const wb = weight[b.priority] ?? 1;
    if (wa !== wb) return wa - wb;
    return String(a.created_at || '').localeCompare(String(b.created_at || ''));
  });
}

async function fetchDashboardForApiKey(auth, todayWib) {
  const { db, userId } = auth;
  const tomorrowWib = addDaysWibDateString(todayWib, 1);
  const periodMonth = todayWib.slice(0, 7);
  const monthStartIso = `${periodMonth}-01T00:00:00+07:00`;
  const monthEndIso = `${getNextMonthDateString(todayWib)}T00:00:00+07:00`;
  const dayStartIso = `${todayWib}T00:00:00+07:00`;
  const dayEndIso = `${tomorrowWib}T00:00:00+07:00`;

  const settingsRes = await db
    .from('user_settings')
    .select('auto_rollover_todos')
    .eq('user_id', userId)
    .maybeSingle();

  if (settingsRes.error) {
    throw settingsRes.error;
  }

  const autoRolloverEnabled = settingsRes.data?.auto_rollover_todos ?? true;

  if (autoRolloverEnabled) {
    const overdueRes = await db
      .from('todos')
      .select('id, target_date, rolled_over_from')
      .eq('user_id', userId)
      .eq('is_done', false)
      .eq('auto_rollover', true)
      .lt('target_date', todayWib);

    if (overdueRes.error) {
      throw overdueRes.error;
    }

    for (const todo of overdueRes.data || []) {
      const { error: updateErr } = await db
        .from('todos')
        .update({
          target_date: todayWib,
          rolled_over_from: todo.rolled_over_from || todo.target_date,
        })
        .eq('id', todo.id)
        .eq('user_id', userId);

      if (updateErr) {
        throw updateErr;
      }
    }
  }

  const [
    allTxRes,
    monthTxRes,
    auditRes,
    schedulesRes,
    todosRes,
    subscriptionsRes,
  ] = await Promise.all([
    db.from('transactions').select('type, amount').eq('user_id', userId),
    db
      .from('transactions')
      .select('type, amount')
      .eq('user_id', userId)
      .gte('transaction_date', monthStartIso)
      .lt('transaction_date', monthEndIso),
    db
      .from('monthly_audits')
      .select('status')
      .eq('user_id', userId)
      .eq('period_month', periodMonth)
      .maybeSingle(),
    db
      .from('schedules')
      .select('*')
      .eq('user_id', userId)
      .lt('start_at', dayEndIso)
      .order('is_all_day', { ascending: false })
      .order('start_at', { ascending: true }),
    db
      .from('todos')
      .select('*')
      .eq('user_id', userId)
      .in('target_date', [todayWib, tomorrowWib]),
    db
      .from('subscriptions')
      .select('*')
      .eq('user_id', userId)
      .eq('is_active', true)
      .order('next_due_date', { ascending: true })
      .order('created_at', { ascending: true }),
  ]);

  for (const res of [
    allTxRes,
    monthTxRes,
    auditRes,
    schedulesRes,
    todosRes,
    subscriptionsRes,
  ]) {
    if (res.error) throw res.error;
  }

  const allTx = allTxRes.data || [];
  const monthTx = monthTxRes.data || [];
  let monthIncome = 0;
  let monthExpense = 0;
  for (const tx of monthTx) {
    const amount = Math.trunc(Number(tx?.amount) || 0);
    if (tx?.type === 'income') monthIncome += amount;
    if (tx?.type === 'expense') monthExpense += amount;
  }

  const auditStatus = auditRes.data?.status || 'pending';
  const totalTransactions = allTx.length;
  const needsAudit = totalTransactions > 0 && auditStatus === 'pending';

  const todaySchedules = (schedulesRes.data || []).filter((s) => {
    const startMs = new Date(s.start_at).getTime();
    const endMs = s.end_at ? new Date(s.end_at).getTime() : startMs;
    const dayStartMs = new Date(dayStartIso).getTime();
    const dayEndMs = new Date(dayEndIso).getTime();
    return (
      (startMs >= dayStartMs && startMs < dayEndMs) ||
      (s.end_at && startMs < dayEndMs && endMs >= dayStartMs)
    );
  });

  const allTodos = todosRes.data || [];
  const todayTodos = sortTodos(allTodos.filter((t) => t.target_date === todayWib));
  const tomorrowTodos = sortTodos(
    allTodos.filter((t) => t.target_date === tomorrowWib)
  );

  const activeSubs = (subscriptionsRes.data || []).map((sb) => ({
    ...sb,
    days_until_due: diffDaysDateStrings(sb.next_due_date, todayWib),
  }));

  const upcomingBills = activeSubs.slice(0, 3);
  const alertBills = activeSubs.filter(
    (sb) => sb.days_until_due <= Number(sb.remind_days_before ?? 3)
  );

  return normalizeOverviewPayload(
    {
      today: todayWib,
      period_month: periodMonth,
      finance: {
        real_balance: computeLedgerRealBalance(allTx),
        total_transactions: totalTransactions,
        month_income: monthIncome,
        month_expense: monthExpense,
        audit_status: auditStatus,
        needs_audit: needsAudit,
      },
      today_schedules: todaySchedules,
      today_todos: todayTodos,
      tomorrow_todos: tomorrowTodos,
      upcoming_bills: upcomingBills,
      alert_bills: alertBills,
    },
    todayWib
  );
}

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET'])) {
    return undefined;
  }

  try {
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    const query = getRequestQuery(req);
    const todayWib = query.today
      ? parseWibDateString(query.today, 'today')
      : getTodayWibDateString();

    if (auth.authMode === 'jwt') {
      const { data, error } = await auth.db.rpc('get_dashboard_overview', {
        p_today: todayWib,
      });

      if (error) {
        const msg = String(error.message || '');
        if (
          error.code === 'PGRST202' ||
          error.code === '42P01' ||
          /get_dashboard_overview|monthly_audits|schedules|todos|subscriptions/i.test(
            msg
          )
        ) {
          throw new ApiError(
            503,
            'SCHEMA_NOT_READY',
            'Skema atau RPC dashboard (get_dashboard_overview) belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
          );
        }
        throw error;
      }

      return sendSuccess(res, normalizeOverviewPayload(data, todayWib));
    }

    const overview = await fetchDashboardForApiKey(auth, todayWib);
    return sendSuccess(res, overview);
  } catch (err) {
    return handleApiError(res, err);
  }
}
