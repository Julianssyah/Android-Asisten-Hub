import { authenticateRequest } from '../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  BILLING_CYCLES_LIST,
  EXPENSE_CATEGORIES,
  isSchemaMissingError,
} from '../_lib/finance.js';
import {
  ApiError,
  assertMethod,
  getRequestQuery,
  handleApiError,
  parseJsonBody,
  sendSuccess,
} from '../_lib/response.js';
import {
  formatInstantAsWibIso,
  parseBoolean,
  parseEnum,
  parseSafeInteger,
  parseString,
  parseUuid,
  parseWibDateString,
  pickAllowedFields,
} from '../_lib/validation.js';

function diffDaysDateStrings(targetDateStr, baseDateStr) {
  const [ty, tm, td] = String(targetDateStr).split('-').map(Number);
  const [by, bm, bd] = String(baseDateStr).split('-').map(Number);
  const targetUtc = Date.UTC(ty, tm - 1, td);
  const baseUtc = Date.UTC(by, bm - 1, bd);
  return Math.round((targetUtc - baseUtc) / 86400000);
}

export default async function handler(req, res) {
  if (!assertMethod(req, res, ['GET', 'POST'])) {
    return undefined;
  }

  try {
    const auth = await authenticateRequest(req, {
      allowJwt: true,
      allowApiKey: true,
    });

    if (req.method === 'GET') {
      const query = getRequestQuery(req);
      const todayWib = query.today
        ? parseWibDateString(query.today, 'today')
        : formatInstantAsWibIso(new Date()).slice(0, 10);
      const includePayments = query.include_payments === 'true';

      const subPromise = auth.db
        .from('subscriptions')
        .select('*')
        .eq('user_id', auth.userId)
        .order('is_active', { ascending: false })
        .order('next_due_date', { ascending: true })
        .order('created_at', { ascending: true });

      const paymentsPromise = includePayments
        ? auth.db
            .from('subscription_payments')
            .select('id, subscription_id, transaction_id, due_date, paid_amount, paid_at')
            .eq('user_id', auth.userId)
            .order('paid_at', { ascending: false })
            .limit(20)
        : Promise.resolve({ data: [], error: null });

      const [subRes, payRes] = await Promise.all([subPromise, paymentsPromise]);

      if (subRes.error) {
        if (isSchemaMissingError(subRes.error)) {
          throw new ApiError(
            503,
            'SCHEMA_NOT_READY',
            'Tabel subscriptions belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
          );
        }
        throw subRes.error;
      }

      if (payRes.error && !isSchemaMissingError(payRes.error)) {
        throw payRes.error;
      }

      const items = (subRes.data || []).map((row) => ({
        ...row,
        days_until_due: diffDaysDateStrings(row.next_due_date, todayWib),
      }));

      return sendSuccess(res, {
        today: todayWib,
        items,
        recentPayments: Array.isArray(payRes.data) ? payRes.data : [],
      });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 32 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'name',
      'amount',
      'category',
      'default_account_id',
      'billing_cycle',
      'next_due_date',
      'remind_days_before',
      'is_active',
      'note',
    ]);

    const name = parseString(body.name, 'name', {
      minLength: 1,
      maxLength: 120,
    });
    const amount = parseSafeInteger(body.amount, 'amount', { positive: true });
    const category = parseEnum(body.category, EXPENSE_CATEGORIES, 'category', {
      required: false,
      defaultValue: 'Tagihan & Pulsa',
    });
    const defaultAccountId = parseUuid(
      body.default_account_id,
      'default_account_id',
      { required: false }
    );
    const billingCycle = parseEnum(
      body.billing_cycle,
      BILLING_CYCLES_LIST,
      'billing_cycle',
      { required: false, defaultValue: 'monthly' }
    );
    const nextDueDate = parseWibDateString(body.next_due_date, 'next_due_date');
    const remindDaysBefore = parseSafeInteger(
      body.remind_days_before ?? 3,
      'remind_days_before',
      { required: false, nonNegative: true, max: 365 }
    );
    const isActive = parseBoolean(body.is_active, 'is_active', {
      defaultValue: true,
    });
    const note = parseString(body.note, 'note', {
      required: false,
      nullable: true,
      maxLength: 500,
    });

    if (defaultAccountId) {
      await assertAccountOwnedByUser(
        auth.db,
        auth.userId,
        defaultAccountId,
        'Akun default pembayaran'
      );
    }

    const { data: created, error: insertError } = await auth.db
      .from('subscriptions')
      .insert({
        user_id: auth.userId,
        name,
        amount,
        category,
        default_account_id: defaultAccountId,
        billing_cycle: billingCycle,
        next_due_date: nextDueDate,
        remind_days_before: remindDaysBefore,
        is_active: isActive,
        note: note ?? null,
      })
      .select('*')
      .single();

    if (insertError) {
      if (isSchemaMissingError(insertError)) {
        throw new ApiError(
          503,
          'SCHEMA_NOT_READY',
          'Tabel subscriptions belum tersedia di database. Jalankan migrasi supabase/schema2.sql terlebih dahulu.'
        );
      }
      throw insertError;
    }

    return sendSuccess(res, created, 201);
  } catch (err) {
    return handleApiError(res, err);
  }
}
