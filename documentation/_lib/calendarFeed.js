import { addDaysWibDateString, getWibDateKeyFromTimestamp } from './agenda.js';

function pad2(n) {
  return String(n).padStart(2, '0');
}

export function formatUtcIcsTimestamp(input = new Date()) {
  const date = input instanceof Date ? input : new Date(input);
  if (Number.isNaN(date.getTime())) {
    return formatUtcIcsTimestamp(new Date());
  }
  return (
    `${String(date.getUTCFullYear()).padStart(4, '0')}` +
    `${pad2(date.getUTCMonth() + 1)}` +
    `${pad2(date.getUTCDate())}T` +
    `${pad2(date.getUTCHours())}` +
    `${pad2(date.getUTCMinutes())}` +
    `${pad2(date.getUTCSeconds())}Z`
  );
}

export function formatIcsDateValue(ymd) {
  return String(ymd || '').replaceAll('-', '');
}

export function escapeIcsText(value) {
  if (value === null || value === undefined) return '';
  return String(value)
    .replaceAll('\\', '\\\\')
    .replaceAll('\r\n', '\\n')
    .replaceAll('\n', '\\n')
    .replaceAll('\r', '')
    .replaceAll(';', '\\;')
    .replaceAll(',', '\\,');
}

export function foldIcsLine(line) {
  const str = String(line || '');
  if (str.length <= 74) return str;
  const chunks = [];
  let offset = 0;
  chunks.push(str.slice(0, 74));
  offset = 74;
  while (offset < str.length) {
    chunks.push(` ${str.slice(offset, offset + 73)}`);
    offset += 73;
  }
  return chunks.join('\r\n');
}

function pushEventLines(lines, eventFields) {
  lines.push('BEGIN:VEVENT');
  for (const field of eventFields) {
    if (field) {
      lines.push(foldIcsLine(field));
    }
  }
  lines.push('END:VEVENT');
}

export function buildCalendarFeedIcs({
  schedules = [],
  todos = [],
  subscriptions = [],
  now = new Date(),
}) {
  const dtstamp = formatUtcIcsTimestamp(now);
  const lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Personal Modular Hub//Asisten Hub//ID',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'X-WR-CALNAME:Asisten Hub Agenda',
    'X-WR-TIMEZONE:Asia/Jakarta',
  ];

  for (const sc of schedules) {
    if (!sc?.id || !sc?.start_at) continue;
    const summaryPrefix = sc.is_completed ? '[Selesai] ' : '';
    const summary = escapeIcsText(`${summaryPrefix}${sc.title || 'Jadwal'}`);
    const descriptionParts = [];
    if (sc.category) descriptionParts.push(`Kategori: ${sc.category}`);
    if (sc.description) descriptionParts.push(sc.description);

    const fields = [
      `UID:schedule-${sc.id}@asistenhub.local`,
      `DTSTAMP:${dtstamp}`,
      `SUMMARY:${summary}`,
      descriptionParts.length > 0
        ? `DESCRIPTION:${escapeIcsText(descriptionParts.join('\n'))}`
        : null,
      sc.category ? `CATEGORIES:${escapeIcsText(sc.category)}` : null,
      sc.is_completed ? 'STATUS:COMPLETED' : 'STATUS:CONFIRMED',
    ];

    if (sc.is_all_day) {
      const startYmd = getWibDateKeyFromTimestamp(sc.start_at);
      const rawEndYmd = sc.end_at
        ? getWibDateKeyFromTimestamp(sc.end_at)
        : startYmd;
      const exclusiveEndYmd = addDaysWibDateString(
        rawEndYmd >= startYmd ? rawEndYmd : startYmd,
        1
      );
      fields.push(`DTSTART;VALUE=DATE:${formatIcsDateValue(startYmd)}`);
      fields.push(`DTEND;VALUE=DATE:${formatIcsDateValue(exclusiveEndYmd)}`);
    } else {
      const startDate = new Date(sc.start_at);
      const endDate = sc.end_at
        ? new Date(sc.end_at)
        : new Date(startDate.getTime() + 60 * 60 * 1000);
      fields.push(`DTSTART:${formatUtcIcsTimestamp(startDate)}`);
      fields.push(`DTEND:${formatUtcIcsTimestamp(endDate)}`);
    }

    const remindMin = Number(sc.remind_minutes_before);
    const eventLines = [...fields.filter(Boolean)];
    if (!sc.is_completed && Number.isFinite(remindMin) && remindMin > 0) {
      eventLines.push(
        'BEGIN:VALARM',
        'ACTION:DISPLAY',
        `DESCRIPTION:${escapeIcsText(`Pengingat: ${sc.title || 'Jadwal'}`)}`,
        `TRIGGER:-PT${Math.trunc(remindMin)}M`,
        'END:VALARM'
      );
    }

    lines.push('BEGIN:VEVENT');
    for (const row of eventLines) {
      lines.push(foldIcsLine(row));
    }
    lines.push('END:VEVENT');
  }

  for (const td of todos) {
    if (!td?.id || !td?.target_date) continue;
    const statusTag = td.is_done ? '[Selesai] ' : '[To-Do] ';
    const nextDay = addDaysWibDateString(td.target_date, 1);
    const descLines = [`Prioritas: ${td.priority || 'medium'}`];
    if (td.rolled_over_from) {
      descLines.push(`Tertunda dari: ${td.rolled_over_from}`);
    }

    pushEventLines(lines, [
      `UID:todo-${td.id}@asistenhub.local`,
      `DTSTAMP:${dtstamp}`,
      `DTSTART;VALUE=DATE:${formatIcsDateValue(td.target_date)}`,
      `DTEND;VALUE=DATE:${formatIcsDateValue(nextDay)}`,
      `SUMMARY:${escapeIcsText(`${statusTag}${td.task_title || 'Tugas'}`)}`,
      `DESCRIPTION:${escapeIcsText(descLines.join('\n'))}`,
      'CATEGORIES:To-Do',
      td.is_done ? 'STATUS:COMPLETED' : 'STATUS:CONFIRMED',
    ]);
  }

  for (const sub of subscriptions) {
    if (!sub?.id || !sub?.next_due_date || !sub?.is_active) continue;
    const nextDay = addDaysWibDateString(sub.next_due_date, 1);
    const amountNum = Math.trunc(Number(sub.amount) || 0);
    const descParts = [
      `Tagihan rutin (${sub.billing_cycle || 'monthly'})`,
      `Nominal estimasi: Rp ${amountNum.toLocaleString('id-ID')}`,
      sub.category ? `Kategori: ${sub.category}` : null,
      sub.note ? `Catatan: ${sub.note}` : null,
    ].filter(Boolean);

    const eventLines = [
      `UID:subscription-${sub.id}@asistenhub.local`,
      `DTSTAMP:${dtstamp}`,
      `DTSTART;VALUE=DATE:${formatIcsDateValue(sub.next_due_date)}`,
      `DTEND;VALUE=DATE:${formatIcsDateValue(nextDay)}`,
      `SUMMARY:${escapeIcsText(`[Tagihan] ${sub.name || 'Tagihan Rutin'}`)}`,
      `DESCRIPTION:${escapeIcsText(descParts.join('\n'))}`,
      'CATEGORIES:Tagihan',
      'STATUS:CONFIRMED',
    ];

    const remindDays = Number(sub.remind_days_before ?? 3);
    if (Number.isFinite(remindDays) && remindDays > 0) {
      eventLines.push(
        'BEGIN:VALARM',
        'ACTION:DISPLAY',
        `DESCRIPTION:${escapeIcsText(`Pengingat Tagihan: ${sub.name || 'Tagihan'}`)}`,
        `TRIGGER:-P${Math.trunc(remindDays)}D`,
        'END:VALARM'
      );
    }

    lines.push('BEGIN:VEVENT');
    for (const row of eventLines) {
      lines.push(foldIcsLine(row));
    }
    lines.push('END:VEVENT');
  }

  lines.push('END:VCALENDAR');
  return `${lines.join('\r\n')}\r\n`;
}
