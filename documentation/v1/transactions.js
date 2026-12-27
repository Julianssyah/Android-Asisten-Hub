import { authenticateRequest } from '../_lib/auth.js';
import {
  assertAccountOwnedByUser,
  CATEGORIES_BY_TYPE,
  CLIENT_CREATABLE_TX_TYPES,
  computeLedgerRealBalance,
  computePeriodSummaryRows,
  LEDGER_TRANSACTION_TYPES,
  sanitizeTransactionItemsPayload,
  SOURCE_METHODS_LIST,
  TRANSACTION_SELECT_COLUMNS,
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
  parseEnum,
  parsePagination,
  parseSafeInteger,
  parseString,
  parseUuid,
  parseWibTimestamp,
  pickAllowedFields,
} from '../_lib/validation.js';

function getCurrentWibMonthBounds() {
  const todayWib = formatInstantAsWibIso(new Date()).slice(0, 10);
  const [y, m] = todayWib.split('-').map(Number);
  const startMonth = `${String(y).padStart(4, '0')}-${String(m).padStart(2, '0')}-01`;
  const nextMonthDate = new Date(Date.UTC(y, m, 1));
  const nextY = String(nextMonthDate.getUTCFullYear()).padStart(4, '0');
  const nextM = String(nextMonthDate.getUTCMonth() + 1).padStart(2, '0');
  return {
    startInclusive: `${startMonth}T00:00:00+07:00`,
    endExclusive: `${nextY}-${nextM}-01T00:00:00+07:00`,
  };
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
      const { limit, offset } = parsePagination(query, {
        defaultLimit: 50,
        maxLimit: 100,
      });

      const startAt = query.start
        ? parseWibTimestamp(query.start, 'start')
        : null;
      const endAt = query.end ? parseWibTimestamp(query.end, 'end') : null;
      const filterType = query.type
        ? parseEnum(query.type, LEDGER_TRANSACTION_TYPES, 'type')
        : null;
      const filterAccountId = query.account_id
        ? parseUuid(query.account_id, 'account_id')
        : null;

      function applyListFilters(q) {
        let filtered = q.eq('user_id', auth.userId);
        if (startAt) filtered = filtered.gte('transaction_date', startAt);
        if (endAt) filtered = filtered.lt('transaction_date', endAt);
        if (filterType) filtered = filtered.eq('type', filterType);
        if (filterAccountId) {
          filtered = filtered.or(
            `account_id.eq.${filterAccountId},to_account_id.eq.${filterAccountId}`
          );
        }
        return filtered;
      }

      const listPromise = applyListFilters(
        auth.db.from('transactions').select(TRANSACTION_SELECT_COLUMNS, {
          count: 'exact',
        })
      )
        .order('transaction_date', { ascending: false })
        .order('created_at', { ascending: false })
        .range(offset, offset + limit - 1);

      const summaryPromise = applyListFilters(
        auth.db.from('transactions').select('type, amount')
      );

      const currentMonthBounds = getCurrentWibMonthBounds();
      const currentPeriodMonth = currentMonthBounds.startInclusive.slice(0, 7);
      const adjustmentCheckPromise = auth.db
        .from('transactions')
        .select('id', { count: 'exact', head: true })
        .eq('user_id', auth.userId)
        .eq('type', 'adjustment')
        .gte('created_at', currentMonthBounds.startInclusive)
        .lt('created_at', currentMonthBounds.endExclusive);

      const monthlyAuditPromise = auth.db
        .from('monthly_audits')
        .select('status')
        .eq('user_id', auth.userId)
        .eq('period_month', currentPeriodMonth)
        .maybeSingle();

      const overviewPromise =
        auth.authMode === 'jwt'
          ? auth.db.rpc('get_finance_overview')
          : auth.db
              .from('transactions')
              .select('type, amount')
              .eq('user_id', auth.userId);

      const [listRes, summaryRes, adjRes, auditRes, overviewRes] =
        await Promise.all([
          listPromise,
          summaryPromise,
          adjustmentCheckPromise,
          monthlyAuditPromise,
          overviewPromise,
        ]);

      if (listRes.error) throw listRes.error;
      if (summaryRes.error) throw summaryRes.error;
      if (overviewRes.error) throw overviewRes.error;

      let realBalance = 0;
      let totalTransactions = 0;
      if (auth.authMode === 'jwt') {
        const row = Array.isArray(overviewRes.data)
          ? overviewRes.data[0]
          : overviewRes.data;
        realBalance = Math.trunc(Number(row?.real_balance ?? 0) || 0);
        totalTransactions = Math.trunc(
          Number(row?.total_transactions ?? 0) || 0
        );
      } else {
        const allTx = overviewRes.data || [];
        realBalance = computeLedgerRealBalance(allTx);
        totalTransactions = allTx.length;
      }

      const items = Array.isArray(listRes.data) ? listRes.data : [];
      const totalCount =
        typeof listRes.count === 'number' ? listRes.count : items.length;
      const periodSummary = computePeriodSummaryRows(summaryRes.data || []);

      const monthlyAuditStatus =
        !auditRes.error && auditRes.data?.status
          ? auditRes.data.status
          : 'pending';

      return sendSuccess(res, {
        items,
        totalCount,
        limit,
        offset,
        hasMore: offset + items.length < totalCount,
        periodSummary,
        overview: {
          realBalance,
          totalTransactions,
        },
        monthlyAuditStatus,
        hasAdjustmentThisMonth: adjRes.error
          ? false
          : (adjRes.count ?? 0) > 0,
      });
    }

    const rawBody = await parseJsonBody(req, { maxBytes: 128 * 1024 });
    const body = pickAllowedFields(rawBody, [
      'type',
      'title',
      'category',
      'amount',
      'note',
      'account_id',
      'to_account_id',
      'transaction_date',
      'items',
      'source_method',
      'real_balance_snapshot',
    ]);

    const type = parseEnum(body.type, CLIENT_CREATABLE_TX_TYPES, 'type');
    const title = parseString(body.title, 'title', {
      minLength: 1,
      maxLength: 200,
    });
    const allowedCategories = CATEGORIES_BY_TYPE[type] || [];
    const category = parseEnum(body.category, allowedCategories, 'category');
    const amount = parseSafeInteger(body.amount, 'amount', {
      positive: type !== 'adjustment',
      nonZero: type === 'adjustment',
    });
    const accountId = parseUuid(body.account_id, 'account_id');
    const toAccountId =
      type === 'internal_transfer'
        ? parseUuid(body.to_account_id, 'to_account_id')
        : null;

    if (type === 'internal_transfer' && toAccountId === accountId) {
      throw new ApiError(
        400,
        'INVALID_TRANSFER_TARGET',
        'Tempat tujuan harus berbeda dengan tempat asal.'
      );
    }

    const note = parseString(body.note, 'note', {
      required: false,
      nullable: true,
      maxLength: 2000,
    });
    const transactionDate = parseWibTimestamp(
      body.transaction_date,
      'transaction_date',
      { required: false, defaultNow: true }
    );

    await assertAccountOwnedByUser(dbOrThrow(auth), auth.userId, accountId, 'Tempat asal');
    if (toAccountId) {
      await assertAccountOwnedByUser(
        auth.db,
        auth.userId,
        toAccountId,
        'Tempat tujuan'
      );
    }

    const record = {
      user_id: auth.userId,
      type,
      title,
      category,
      amount,
      note: note ?? null,
      account_id: accountId,
      to_account_id: toAccountId,
      transaction_date: transactionDate,
    };

    if (body.source_method !== undefined) {
      record.source_method = parseEnum(
        body.source_method,
        SOURCE_METHODS_LIST,
        'source_method'
      );
    }

    if (body.items !== undefined) {
      record.items = sanitizeTransactionItemsPayload(body.items);
    }

    if (body.real_balance_snapshot !== undefined && body.real_balance_snapshot !== null) {
      record.real_balance_snapshot = parseSafeInteger(
        body.real_balance_snapshot,
        'real_balance_snapshot',
        { nonNegative: true }
      );
    }

    const { data: created, error: insertError } = await auth.db
      .from('transactions')
      .insert(record)
      .select(TRANSACTION_SELECT_COLUMNS)
      .single();

    if (insertError) throw insertError;

    return sendSuccess(res, created, 201);
  } catch (err) {
    return handleApiError(res, err);
  }
}

function dbOrThrow(auth) {
  return auth.db;
}
