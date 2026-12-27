-- =====================================================================
-- Fase 1: Migrasi Kompatibilitas Non-Destruktif (Personal Modular Hub / Asisten Hub)
-- Target: Menambahkan tabel pendamping, kolom tambahan ledger, RLS, trigger,
--         dan RPC baru secara aditif tanpa menghapus atau meriset data existing.
-- Acuan schema lama: supabase/schema.sql (TIDAK DIUBAH)
-- CATATAN: File ini disiapkan untuk ditinjau & dijalankan pada database target.
-- =====================================================================

BEGIN;

-- ---------- 1. Fungsi trigger updated_at terisolasi untuk objek baru ----------
CREATE OR REPLACE FUNCTION public.hub_set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ---------- 2. ALTER TABLE additive untuk tabel inti existing ----------
-- DILARANG DROP/TRUNCATE public.finance_accounts, public.finance_loans, public.transactions.

ALTER TABLE public.transactions
  ADD COLUMN IF NOT EXISTS items JSONB NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS source_method TEXT NOT NULL DEFAULT 'manual',
  ADD COLUMN IF NOT EXISTS real_balance_snapshot BIGINT,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'transactions'
      AND c.conname = 'chk_transactions_source_method_valid'
  ) THEN
    ALTER TABLE public.transactions
      ADD CONSTRAINT chk_transactions_source_method_valid
      CHECK (source_method IN ('manual', 'receipt_scan', 'monthly_audit', 'subscription_auto'))
      NOT VALID;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'transactions'
      AND c.conname = 'chk_transactions_source_method_valid'
      AND NOT c.convalidated
  ) AND NOT EXISTS (
    SELECT 1
    FROM public.transactions
    WHERE source_method IS NULL
       OR source_method NOT IN ('manual', 'receipt_scan', 'monthly_audit', 'subscription_auto')
  ) THEN
    ALTER TABLE public.transactions
      VALIDATE CONSTRAINT chk_transactions_source_method_valid;
  END IF;
END;
$$;

CREATE INDEX IF NOT EXISTS idx_transactions_user_source_method
  ON public.transactions (user_id, source_method);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'transactions'
      AND action_timing = 'BEFORE'
      AND event_manipulation = 'UPDATE'
  ) THEN
    CREATE TRIGGER trg_transactions_updated_at
      BEFORE UPDATE ON public.transactions
      FOR EACH ROW EXECUTE FUNCTION public.hub_set_updated_at();
  END IF;
END;
$$;

-- ---------- 3. Tabel Pendamping: public.user_settings ----------
CREATE TABLE IF NOT EXISTS public.user_settings (
  user_id UUID PRIMARY KEY DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  calendar_feed_token UUID DEFAULT gen_random_uuid(),
  mobile_api_key_hash TEXT,
  mobile_api_key_prefix TEXT,
  mobile_api_key_last_used_at TIMESTAMPTZ,
  auto_rollover_todos BOOLEAN NOT NULL DEFAULT true,
  default_bill_remind_days INT NOT NULL DEFAULT 3,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.user_settings
  ADD COLUMN IF NOT EXISTS calendar_feed_token UUID DEFAULT gen_random_uuid(),
  ADD COLUMN IF NOT EXISTS mobile_api_key_hash TEXT,
  ADD COLUMN IF NOT EXISTS mobile_api_key_prefix TEXT,
  ADD COLUMN IF NOT EXISTS mobile_api_key_last_used_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS auto_rollover_todos BOOLEAN NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS default_bill_remind_days INT NOT NULL DEFAULT 3,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT now();

-- Backfill token kalender hanya untuk row existing yang masih NULL (jangan timpa token aktif).
UPDATE public.user_settings
SET calendar_feed_token = gen_random_uuid()
WHERE calendar_feed_token IS NULL;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'user_settings'
      AND column_name = 'calendar_feed_token'
      AND is_nullable = 'YES'
  ) AND NOT EXISTS (
    SELECT 1 FROM public.user_settings WHERE calendar_feed_token IS NULL
  ) THEN
    ALTER TABLE public.user_settings
      ALTER COLUMN calendar_feed_token SET NOT NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'user_settings'
      AND c.conname = 'chk_user_settings_bill_remind_days'
  ) THEN
    ALTER TABLE public.user_settings
      ADD CONSTRAINT chk_user_settings_bill_remind_days
      CHECK (default_bill_remind_days >= 0) NOT VALID;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'user_settings'
      AND c.conname = 'chk_user_settings_bill_remind_days'
      AND NOT c.convalidated
  ) AND NOT EXISTS (
    SELECT 1
    FROM public.user_settings
    WHERE default_bill_remind_days < 0
  ) THEN
    ALTER TABLE public.user_settings
      VALIDATE CONSTRAINT chk_user_settings_bill_remind_days;
  END IF;
END;
$$;

CREATE UNIQUE INDEX IF NOT EXISTS uq_user_settings_calendar_feed_token
  ON public.user_settings (calendar_feed_token);

CREATE UNIQUE INDEX IF NOT EXISTS uq_user_settings_mobile_api_key_hash
  ON public.user_settings (mobile_api_key_hash)
  WHERE mobile_api_key_hash IS NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'user_settings'
      AND trigger_name = 'trg_user_settings_updated_at'
  ) THEN
    CREATE TRIGGER trg_user_settings_updated_at
      BEFORE UPDATE ON public.user_settings
      FOR EACH ROW EXECUTE FUNCTION public.hub_set_updated_at();
  END IF;
END;
$$;

-- ---------- 4. Tabel Pendamping: public.monthly_audits ----------
CREATE TABLE IF NOT EXISTS public.monthly_audits (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  period_month TEXT NOT NULL,
  status TEXT NOT NULL,
  system_balance BIGINT,
  actual_balance BIGINT,
  difference BIGINT NOT NULL DEFAULT 0,
  transaction_id UUID REFERENCES public.transactions(id) ON DELETE SET NULL,
  account_id UUID REFERENCES public.finance_accounts(id) ON DELETE SET NULL,
  audited_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_monthly_audits_period_format CHECK (period_month ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  CONSTRAINT chk_monthly_audits_status_valid CHECK (status IN ('completed', 'dismissed')),
  CONSTRAINT uq_monthly_audits_user_period UNIQUE (user_id, period_month)
);

ALTER TABLE public.monthly_audits
  ADD COLUMN IF NOT EXISTS account_id UUID REFERENCES public.finance_accounts(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS difference BIGINT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS transaction_id UUID REFERENCES public.transactions(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS audited_at TIMESTAMPTZ NOT NULL DEFAULT now();

CREATE INDEX IF NOT EXISTS idx_monthly_audits_user_period
  ON public.monthly_audits (user_id, period_month DESC);

-- ---------- 5. Tabel Pendamping: public.ai_scan_logs ----------
CREATE TABLE IF NOT EXISTS public.ai_scan_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  status TEXT NOT NULL,
  limit_type TEXT,
  unlock_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_ai_scan_logs_status_valid CHECK (status IN ('success', 'rate_limited', 'error')),
  CONSTRAINT chk_ai_scan_logs_limit_type_valid CHECK (
    limit_type IS NULL OR limit_type IN ('PER_MINUTE', 'DAILY')
  )
);

CREATE INDEX IF NOT EXISTS idx_ai_scan_logs_user_created
  ON public.ai_scan_logs (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_ai_scan_logs_user_unlock
  ON public.ai_scan_logs (user_id, unlock_at DESC)
  WHERE unlock_at IS NOT NULL;

-- ---------- 6. Tabel Pendamping: public.schedules ----------
CREATE TABLE IF NOT EXISTS public.schedules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  category TEXT NOT NULL DEFAULT 'Pribadi',
  start_at TIMESTAMPTZ NOT NULL,
  end_at TIMESTAMPTZ,
  is_all_day BOOLEAN NOT NULL DEFAULT false,
  remind_minutes_before INT NOT NULL DEFAULT 30,
  is_completed BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_schedules_title_not_empty CHECK (char_length(btrim(title)) > 0),
  CONSTRAINT chk_schedules_category_valid CHECK (
    category IN ('Pribadi', 'Sekolah / Kerja', 'Acara / Event', 'Lainnya')
  ),
  CONSTRAINT chk_schedules_remind_non_negative CHECK (remind_minutes_before >= 0),
  CONSTRAINT chk_schedules_end_after_start CHECK (end_at IS NULL OR end_at >= start_at)
);

CREATE INDEX IF NOT EXISTS idx_schedules_user_start
  ON public.schedules (user_id, start_at ASC);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'schedules'
      AND trigger_name = 'trg_schedules_updated_at'
  ) THEN
    CREATE TRIGGER trg_schedules_updated_at
      BEFORE UPDATE ON public.schedules
      FOR EACH ROW EXECUTE FUNCTION public.hub_set_updated_at();
  END IF;
END;
$$;

-- ---------- 7. Tabel Pendamping: public.todos ----------
CREATE TABLE IF NOT EXISTS public.todos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  task_title TEXT NOT NULL,
  target_date DATE NOT NULL DEFAULT ((now() AT TIME ZONE 'Asia/Jakarta')::date),
  priority TEXT NOT NULL DEFAULT 'medium',
  is_done BOOLEAN NOT NULL DEFAULT false,
  completed_at TIMESTAMPTZ,
  auto_rollover BOOLEAN NOT NULL DEFAULT true,
  rolled_over_from DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_todos_title_not_empty CHECK (char_length(btrim(task_title)) > 0),
  CONSTRAINT chk_todos_priority_valid CHECK (priority IN ('low', 'medium', 'high'))
);

CREATE INDEX IF NOT EXISTS idx_todos_user_target_done
  ON public.todos (user_id, target_date ASC, is_done);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'todos'
      AND trigger_name = 'trg_todos_updated_at'
  ) THEN
    CREATE TRIGGER trg_todos_updated_at
      BEFORE UPDATE ON public.todos
      FOR EACH ROW EXECUTE FUNCTION public.hub_set_updated_at();
  END IF;
END;
$$;

-- ---------- 8. Tabel Pendamping: public.subscriptions & public.subscription_payments ----------
CREATE TABLE IF NOT EXISTS public.subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  amount BIGINT NOT NULL,
  category TEXT NOT NULL DEFAULT 'Tagihan & Pulsa',
  default_account_id UUID REFERENCES public.finance_accounts(id) ON DELETE SET NULL,
  billing_cycle TEXT NOT NULL DEFAULT 'monthly',
  next_due_date DATE NOT NULL,
  remind_days_before INT NOT NULL DEFAULT 3,
  is_active BOOLEAN NOT NULL DEFAULT true,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_subscriptions_name_not_empty CHECK (char_length(btrim(name)) > 0),
  CONSTRAINT chk_subscriptions_amount_positive CHECK (amount > 0),
  CONSTRAINT chk_subscriptions_category_valid CHECK (
    category IN (
      'Makanan & Minuman', 'Transportasi', 'Shopping', 'Tagihan & Pulsa',
      'Hiburan', 'Kesehatan', 'Kebutuhan Harian', 'Transfer', 'Lainnya'
    )
  ),
  CONSTRAINT chk_subscriptions_cycle_valid CHECK (billing_cycle IN ('weekly', 'monthly', 'yearly')),
  CONSTRAINT chk_subscriptions_remind_non_negative CHECK (remind_days_before >= 0)
);

CREATE INDEX IF NOT EXISTS idx_subscriptions_user_active_due
  ON public.subscriptions (user_id, is_active, next_due_date ASC);

CREATE OR REPLACE FUNCTION public.hub_subscriptions_validate_owner()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF NEW.default_account_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.finance_accounts a
    WHERE a.id = NEW.default_account_id
      AND a.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;
  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'subscriptions'
      AND trigger_name = 'trg_subscriptions_validate_owner'
  ) THEN
    CREATE TRIGGER trg_subscriptions_validate_owner
      BEFORE INSERT OR UPDATE ON public.subscriptions
      FOR EACH ROW EXECUTE FUNCTION public.hub_subscriptions_validate_owner();
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'subscriptions'
      AND trigger_name = 'trg_subscriptions_updated_at'
  ) THEN
    CREATE TRIGGER trg_subscriptions_updated_at
      BEFORE UPDATE ON public.subscriptions
      FOR EACH ROW EXECUTE FUNCTION public.hub_set_updated_at();
  END IF;
END;
$$;

CREATE TABLE IF NOT EXISTS public.subscription_payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  subscription_id UUID NOT NULL REFERENCES public.subscriptions(id) ON DELETE CASCADE,
  transaction_id UUID REFERENCES public.transactions(id) ON DELETE SET NULL,
  due_date DATE NOT NULL,
  paid_amount BIGINT NOT NULL,
  paid_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_subscription_payments_amount_positive CHECK (paid_amount > 0)
);

CREATE INDEX IF NOT EXISTS idx_subscription_payments_user_sub
  ON public.subscription_payments (user_id, subscription_id, paid_at DESC);

CREATE OR REPLACE FUNCTION public.hub_subscription_payments_validate_owner()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.subscriptions s
    WHERE s.id = NEW.subscription_id
      AND s.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'SUBSCRIPTION_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF NEW.transaction_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.id = NEW.transaction_id
      AND t.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'TRANSAKSI_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'subscription_payments'
      AND trigger_name = 'trg_subscription_payments_validate_owner'
  ) THEN
    CREATE TRIGGER trg_subscription_payments_validate_owner
      BEFORE INSERT OR UPDATE ON public.subscription_payments
      FOR EACH ROW EXECUTE FUNCTION public.hub_subscription_payments_validate_owner();
  END IF;
END;
$$;

-- ---------- 9. Trigger validasi akun opsional pada monthly_audits ----------
CREATE OR REPLACE FUNCTION public.hub_monthly_audits_validate_owner()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF NEW.account_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.finance_accounts a
    WHERE a.id = NEW.account_id
      AND a.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF NEW.transaction_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.id = NEW.transaction_id
      AND t.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'TRANSAKSI_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.triggers
    WHERE trigger_schema = 'public'
      AND event_object_table = 'monthly_audits'
      AND trigger_name = 'trg_monthly_audits_validate_owner'
  ) THEN
    CREATE TRIGGER trg_monthly_audits_validate_owner
      BEFORE INSERT OR UPDATE ON public.monthly_audits
      FOR EACH ROW EXECUTE FUNCTION public.hub_monthly_audits_validate_owner();
  END IF;
END;
$$;

-- ---------- 10. RLS & Policy aman untuk 7 tabel baru ----------
ALTER TABLE public.user_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.monthly_audits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_scan_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.todos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscription_payments ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.user_settings FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.monthly_audits FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.ai_scan_logs FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.schedules FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.todos FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.subscriptions FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.subscription_payments FROM PUBLIC, anon;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.user_settings TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.monthly_audits TO authenticated;
GRANT SELECT, INSERT ON TABLE public.ai_scan_logs TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.schedules TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.todos TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.subscriptions TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.subscription_payments TO authenticated;

DO $$
DECLARE
  v_tbl TEXT;
  v_policy TEXT;
  v_tables TEXT[] := ARRAY[
    'user_settings',
    'monthly_audits',
    'ai_scan_logs',
    'schedules',
    'todos',
    'subscriptions',
    'subscription_payments'
  ];
BEGIN
  FOREACH v_tbl IN ARRAY v_tables LOOP
    v_policy := 'Single user full access to own ' || v_tbl;
    IF NOT EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename = v_tbl
        AND policyname = v_policy
    ) THEN
      EXECUTE format(
        'CREATE POLICY %I ON public.%I FOR ALL TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id)',
        v_policy,
        v_tbl
      );
    END IF;
  END LOOP;
END;
$$;

-- ---------- 11. RPC Baru (SECURITY INVOKER, terpisah dari RPC existing) ----------

-- A. Simpan / Tunda Monthly Audit secara atomik
CREATE OR REPLACE FUNCTION public.save_monthly_audit(
  p_period_month TEXT,
  p_status TEXT,
  p_account_id UUID DEFAULT NULL,
  p_actual_balance BIGINT DEFAULT NULL,
  p_transaction_date TIMESTAMPTZ DEFAULT NULL,
  p_note TEXT DEFAULT NULL
)
RETURNS public.monthly_audits
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_existing public.monthly_audits;
  v_system_balance BIGINT;
  v_diff BIGINT;
  v_tx_id UUID;
  v_result public.monthly_audits;
  v_clean_note TEXT := NULLIF(btrim(COALESCE(p_note, '')), '');
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'TIDAK_TERAUTENTIKASI' USING ERRCODE = 'P0001';
  END IF;

  IF p_period_month IS NULL OR p_period_month !~ '^\d{4}-(0[1-9]|1[0-2])$' THEN
    RAISE EXCEPTION 'PERIODE_AUDIT_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF p_status NOT IN ('completed', 'dismissed') THEN
    RAISE EXCEPTION 'STATUS_AUDIT_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  SELECT *
  INTO v_existing
  FROM public.monthly_audits ma
  WHERE ma.user_id = v_user_id
    AND ma.period_month = p_period_month
  FOR UPDATE;

  IF p_status = 'dismissed' THEN
    IF FOUND AND v_existing.status = 'completed' THEN
      RETURN v_existing;
    END IF;

    INSERT INTO public.monthly_audits (
      user_id, period_month, status, difference, audited_at
    )
    VALUES (
      v_user_id, p_period_month, 'dismissed', 0, now()
    )
    ON CONFLICT (user_id, period_month) DO UPDATE
      SET status = 'dismissed',
          audited_at = now()
    RETURNING * INTO v_result;

    RETURN v_result;
  END IF;

  IF p_account_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.finance_accounts a
    WHERE a.id = p_account_id AND a.user_id = v_user_id
  ) THEN
    RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF p_actual_balance IS NULL OR p_actual_balance < 0 THEN
    RAISE EXCEPTION 'SALDO_RIIL_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  v_system_balance := public.finance_account_balance(p_account_id);
  v_diff := p_actual_balance - v_system_balance;
  v_tx_id := NULL;

  IF v_diff <> 0 THEN
    INSERT INTO public.transactions (
      user_id,
      type,
      title,
      category,
      amount,
      note,
      account_id,
      source_method,
      real_balance_snapshot,
      transaction_date
    )
    VALUES (
      v_user_id,
      'adjustment',
      'Penyesuaian Saldo Riil',
      'Penyesuaian Kondisi Uang',
      v_diff,
      v_clean_note,
      p_account_id,
      'monthly_audit',
      p_actual_balance,
      COALESCE(p_transaction_date, now())
    )
    RETURNING id INTO v_tx_id;
  END IF;

  INSERT INTO public.monthly_audits (
    user_id,
    period_month,
    status,
    system_balance,
    actual_balance,
    difference,
    transaction_id,
    account_id,
    audited_at
  )
  VALUES (
    v_user_id,
    p_period_month,
    'completed',
    v_system_balance,
    p_actual_balance,
    v_diff,
    v_tx_id,
    p_account_id,
    now()
  )
  ON CONFLICT (user_id, period_month) DO UPDATE
    SET status = 'completed',
        system_balance = EXCLUDED.system_balance,
        actual_balance = EXCLUDED.actual_balance,
        difference = EXCLUDED.difference,
        transaction_id = COALESCE(EXCLUDED.transaction_id, public.monthly_audits.transaction_id),
        account_id = EXCLUDED.account_id,
        audited_at = now()
  RETURNING * INTO v_result;

  RETURN v_result;
END;
$$;

-- B. Pelunasan Tagihan 1-Klik Atomik (Expense + Payment Log + Majukan next_due_date)
CREATE OR REPLACE FUNCTION public.pay_subscription_bill(
  p_subscription_id UUID,
  p_account_id UUID,
  p_paid_amount BIGINT DEFAULT NULL,
  p_paid_at TIMESTAMPTZ DEFAULT now()
)
RETURNS TABLE (
  transaction_id UUID,
  payment_id UUID,
  next_due_date DATE
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_sub public.subscriptions;
  v_amount BIGINT;
  v_paid_at TIMESTAMPTZ := COALESCE(p_paid_at, now());
  v_tx_id UUID;
  v_payment_id UUID;
  v_next_due DATE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'TIDAK_TERAUTENTIKASI' USING ERRCODE = 'P0001';
  END IF;

  SELECT *
  INTO v_sub
  FROM public.subscriptions s
  WHERE s.id = p_subscription_id
    AND s.user_id = v_user_id
    AND s.is_active = true
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'SUBSCRIPTION_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF p_account_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.finance_accounts a
    WHERE a.id = p_account_id AND a.user_id = v_user_id
  ) THEN
    RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  v_amount := COALESCE(p_paid_amount, v_sub.amount);
  IF v_amount <= 0 THEN
    RAISE EXCEPTION 'NOMINAL_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO public.transactions (
    user_id,
    type,
    title,
    category,
    amount,
    note,
    account_id,
    source_method,
    transaction_date
  )
  VALUES (
    v_user_id,
    'expense',
    'Tagihan: ' || v_sub.name,
    v_sub.category,
    v_amount,
    v_sub.note,
    p_account_id,
    'subscription_auto',
    v_paid_at
  )
  RETURNING id INTO v_tx_id;

  INSERT INTO public.subscription_payments (
    user_id,
    subscription_id,
    transaction_id,
    due_date,
    paid_amount,
    paid_at
  )
  VALUES (
    v_user_id,
    v_sub.id,
    v_tx_id,
    v_sub.next_due_date,
    v_amount,
    v_paid_at
  )
  RETURNING id INTO v_payment_id;

  v_next_due := CASE v_sub.billing_cycle
    WHEN 'weekly' THEN (v_sub.next_due_date + INTERVAL '7 days')::date
    WHEN 'monthly' THEN (v_sub.next_due_date + INTERVAL '1 month')::date
    WHEN 'yearly' THEN (v_sub.next_due_date + INTERVAL '1 year')::date
    ELSE (v_sub.next_due_date + INTERVAL '1 month')::date
  END;

  UPDATE public.subscriptions
  SET next_due_date = v_next_due
  WHERE id = v_sub.id;

  RETURN QUERY SELECT v_tx_id, v_payment_id, v_next_due;
END;
$$;

-- C. Ringkasan Dashboard Utama + Auto-Rollover To-Do (Single RPC)
CREATE OR REPLACE FUNCTION public.get_dashboard_overview(
  p_today DATE DEFAULT ((now() AT TIME ZONE 'Asia/Jakarta')::date)
)
RETURNS JSONB
LANGUAGE plpgsql
VOLATILE
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_today DATE := COALESCE(p_today, (now() AT TIME ZONE 'Asia/Jakarta')::date);
  v_tomorrow DATE := v_today + 1;
  v_period_month TEXT := to_char(v_today, 'YYYY-MM');
  v_month_start TIMESTAMPTZ := (date_trunc('month', v_today)::timestamp AT TIME ZONE 'Asia/Jakarta');
  v_month_end TIMESTAMPTZ := ((date_trunc('month', v_today) + INTERVAL '1 month')::timestamp AT TIME ZONE 'Asia/Jakarta');
  v_day_start TIMESTAMPTZ := (v_today::timestamp AT TIME ZONE 'Asia/Jakarta');
  v_day_end TIMESTAMPTZ := ((v_today + 1)::timestamp AT TIME ZONE 'Asia/Jakarta');
  v_auto_rollover BOOLEAN := true;
  v_real_balance BIGINT := 0;
  v_total_transactions BIGINT := 0;
  v_month_income BIGINT := 0;
  v_month_expense BIGINT := 0;
  v_audit_status TEXT := 'pending';
  v_needs_audit BOOLEAN := true;
  v_today_schedules JSONB := '[]'::jsonb;
  v_today_todos JSONB := '[]'::jsonb;
  v_tomorrow_todos JSONB := '[]'::jsonb;
  v_upcoming_bills JSONB := '[]'::jsonb;
  v_alert_bills JSONB := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'TIDAK_TERAUTENTIKASI' USING ERRCODE = 'P0001';
  END IF;

  SELECT COALESCE(us.auto_rollover_todos, true)
  INTO v_auto_rollover
  FROM public.user_settings us
  WHERE us.user_id = v_user_id;

  IF NOT FOUND THEN
    v_auto_rollover := true;
  END IF;

  IF v_auto_rollover THEN
    UPDATE public.todos t
    SET rolled_over_from = COALESCE(t.rolled_over_from, t.target_date),
        target_date = v_today
    WHERE t.user_id = v_user_id
      AND t.is_done = false
      AND t.auto_rollover = true
      AND t.target_date < v_today;
  END IF;

  SELECT COALESCE(ov.real_balance, 0), COALESCE(ov.total_transactions, 0)
  INTO v_real_balance, v_total_transactions
  FROM public.get_finance_overview() ov
  LIMIT 1;

  SELECT
    COALESCE(SUM(CASE WHEN t.type = 'income' THEN t.amount ELSE 0 END), 0)::BIGINT,
    COALESCE(SUM(CASE WHEN t.type = 'expense' THEN t.amount ELSE 0 END), 0)::BIGINT
  INTO v_month_income, v_month_expense
  FROM public.transactions t
  WHERE t.user_id = v_user_id
    AND t.transaction_date >= v_month_start
    AND t.transaction_date < v_month_end;

  SELECT ma.status
  INTO v_audit_status
  FROM public.monthly_audits ma
  WHERE ma.user_id = v_user_id
    AND ma.period_month = v_period_month
  LIMIT 1;

  IF NOT FOUND THEN
    v_audit_status := 'pending';
  END IF;

  v_needs_audit := (v_total_transactions > 0 AND v_audit_status = 'pending');

  SELECT COALESCE(jsonb_agg(to_jsonb(s) ORDER BY s.is_all_day DESC, s.start_at ASC), '[]'::jsonb)
  INTO v_today_schedules
  FROM public.schedules s
  WHERE s.user_id = v_user_id
    AND (
      (s.start_at >= v_day_start AND s.start_at < v_day_end)
      OR (s.end_at IS NOT NULL AND s.start_at < v_day_end AND s.end_at >= v_day_start)
    );

  SELECT COALESCE(
    jsonb_agg(
      to_jsonb(td)
      ORDER BY
        td.is_done ASC,
        CASE td.priority WHEN 'high' THEN 0 WHEN 'medium' THEN 1 ELSE 2 END ASC,
        td.created_at ASC
    ),
    '[]'::jsonb
  )
  INTO v_today_todos
  FROM public.todos td
  WHERE td.user_id = v_user_id
    AND td.target_date = v_today;

  SELECT COALESCE(
    jsonb_agg(
      to_jsonb(td)
      ORDER BY
        td.is_done ASC,
        CASE td.priority WHEN 'high' THEN 0 WHEN 'medium' THEN 1 ELSE 2 END ASC,
        td.created_at ASC
    ),
    '[]'::jsonb
  )
  INTO v_tomorrow_todos
  FROM public.todos td
  WHERE td.user_id = v_user_id
    AND td.target_date = v_tomorrow;

  SELECT COALESCE(jsonb_agg(sub_row), '[]'::jsonb)
  INTO v_upcoming_bills
  FROM (
    SELECT
      sb.*,
      (sb.next_due_date - v_today) AS days_until_due
    FROM public.subscriptions sb
    WHERE sb.user_id = v_user_id
      AND sb.is_active = true
    ORDER BY sb.next_due_date ASC, sb.created_at ASC
    LIMIT 3
  ) sub_row;

  SELECT COALESCE(jsonb_agg(alert_row), '[]'::jsonb)
  INTO v_alert_bills
  FROM (
    SELECT
      sb.*,
      (sb.next_due_date - v_today) AS days_until_due
    FROM public.subscriptions sb
    WHERE sb.user_id = v_user_id
      AND sb.is_active = true
      AND sb.next_due_date <= (v_today + sb.remind_days_before)
    ORDER BY sb.next_due_date ASC
  ) alert_row;

  RETURN jsonb_build_object(
    'today', v_today,
    'period_month', v_period_month,
    'finance', jsonb_build_object(
      'real_balance', v_real_balance,
      'total_transactions', v_total_transactions,
      'month_income', v_month_income,
      'month_expense', v_month_expense,
      'audit_status', v_audit_status,
      'needs_audit', v_needs_audit
    ),
    'today_schedules', v_today_schedules,
    'today_todos', v_today_todos,
    'tomorrow_todos', v_tomorrow_todos,
    'upcoming_bills', v_upcoming_bills,
    'alert_bills', v_alert_bills
  );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.save_monthly_audit(TEXT, TEXT, UUID, BIGINT, TIMESTAMPTZ, TEXT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.pay_subscription_bill(UUID, UUID, BIGINT, TIMESTAMPTZ) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.get_dashboard_overview(DATE) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.save_monthly_audit(TEXT, TEXT, UUID, BIGINT, TIMESTAMPTZ, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.pay_subscription_bill(UUID, UUID, BIGINT, TIMESTAMPTZ) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_dashboard_overview(DATE) TO authenticated;

COMMIT;
