export const SCHEDULE_CATEGORIES = [
  'Pribadi',
  'Sekolah / Kerja',
  'Acara / Event',
  'Lainnya',
];

export const TODO_PRIORITIES = ['low', 'medium', 'high'];

const PRIORITY_WEIGHT = {
  high: 0,
  medium: 1,
  low: 2,
};

export function addDaysWibDateString(dateStr, days) {
  const [y, m, d] = String(dateStr).split('-').map(Number);
  const next = new Date(Date.UTC(y, m - 1, d + days));
  const yy = String(next.getUTCFullYear()).padStart(4, '0');
  const mm = String(next.getUTCMonth() + 1).padStart(2, '0');
  const dd = String(next.getUTCDate()).padStart(2, '0');
  return `${yy}-${mm}-${dd}`;
}

export function getWibTodayFromNow(now = new Date()) {
  const formatter = new Intl.DateTimeFormat('en-US', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  });
  const map = {};
  for (const part of formatter.formatToParts(now)) {
    if (part.type !== 'literal') {
      map[part.type] = part.value;
    }
  }
  return `${map.year}-${map.month}-${map.day}`;
}

export function getWibDateKeyFromTimestamp(input) {
  if (!input) return '';
  const date = new Date(input);
  if (Number.isNaN(date.getTime())) return '';
  const formatter = new Intl.DateTimeFormat('en-US', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  });
  const map = {};
  for (const part of formatter.formatToParts(date)) {
    if (part.type !== 'literal') {
      map[part.type] = part.value;
    }
  }
  return `${map.year}-${map.month}-${map.day}`;
}

export function getMonthWibDateBounds(yearMonth) {
  const [y, m] = String(yearMonth).split('-').map(Number);
  const startDate = `${String(y).padStart(4, '0')}-${String(m).padStart(2, '0')}-01`;
  const nextMonth = new Date(Date.UTC(y, m, 1));
  const endDate = `${String(nextMonth.getUTCFullYear()).padStart(4, '0')}-${String(nextMonth.getUTCMonth() + 1).padStart(2, '0')}-01`;
  return { startDate, endDate };
}

export function scheduleOverlapsRange(schedule, rangeStartMs, rangeEndMs) {
  if (!schedule?.start_at) return false;
  const startMs = new Date(schedule.start_at).getTime();
  if (Number.isNaN(startMs)) return false;

  if (!schedule.end_at) {
    return startMs >= rangeStartMs && startMs < rangeEndMs;
  }

  const endMs = new Date(schedule.end_at).getTime();
  if (Number.isNaN(endMs)) {
    return startMs >= rangeStartMs && startMs < rangeEndMs;
  }

  return startMs < rangeEndMs && endMs >= rangeStartMs;
}

export function sortSchedules(rows = []) {
  return [...rows].sort((a, b) => {
    if (Boolean(a?.is_all_day) !== Boolean(b?.is_all_day)) {
      return a?.is_all_day ? -1 : 1;
    }
    const startDiff =
      new Date(a?.start_at || 0).getTime() - new Date(b?.start_at || 0).getTime();
    if (startDiff !== 0) return startDiff;
    return String(a?.created_at || '').localeCompare(String(b?.created_at || ''));
  });
}

export function sortTodos(rows = []) {
  return [...rows].sort((a, b) => {
    if (Boolean(a?.is_done) !== Boolean(b?.is_done)) {
      return a?.is_done ? 1 : -1;
    }
    const wa = PRIORITY_WEIGHT[a?.priority] ?? 1;
    const wb = PRIORITY_WEIGHT[b?.priority] ?? 1;
    if (wa !== wb) return wa - wb;
    return String(a?.created_at || '').localeCompare(String(b?.created_at || ''));
  });
}

export async function performIdempotentTodoRollover(db, userId, todayWib) {
  let autoRolloverEnabled = true;

  const settingsRes = await db
    .from('user_settings')
    .select('auto_rollover_todos')
    .eq('user_id', userId)
    .maybeSingle();

  if (settingsRes.error) {
    const code = String(settingsRes.error?.code || '');
    const msg = String(settingsRes.error?.message || '');
    const missingSettings =
      code === '42P01' ||
      code === 'PGRST205' ||
      msg.includes('Could not find the table') ||
      msg.includes('does not exist');
    if (!missingSettings) {
      throw settingsRes.error;
    }
  } else if (settingsRes.data && typeof settingsRes.data.auto_rollover_todos === 'boolean') {
    autoRolloverEnabled = settingsRes.data.auto_rollover_todos;
  }

  if (!autoRolloverEnabled) {
    return {
      autoRolloverEnabled: false,
      rolledCount: 0,
    };
  }

  const overdueRes = await db
    .from('todos')
    .select('id, target_date, rolled_over_from, is_done, auto_rollover')
    .eq('user_id', userId)
    .eq('is_done', false)
    .eq('auto_rollover', true)
    .lt('target_date', todayWib);

  if (overdueRes.error) {
    throw overdueRes.error;
  }

  let rolledCount = 0;
  for (const todo of overdueRes.data || []) {
    if (todo.is_done || !todo.auto_rollover || !(todo.target_date < todayWib)) {
      continue;
    }
    const nextRolledFrom = todo.rolled_over_from || todo.target_date;
    const { error: updateErr } = await db
      .from('todos')
      .update({
        target_date: todayWib,
        rolled_over_from: nextRolledFrom,
      })
      .eq('id', todo.id)
      .eq('user_id', userId);

    if (updateErr) {
      throw updateErr;
    }
    rolledCount += 1;
  }

  return {
    autoRolloverEnabled: true,
    rolledCount,
  };
}
