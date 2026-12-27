-- =====================================================================
-- Personal Modular Hub - Modul Finance (Supabase / PostgreSQL)
-- PERINGATAN: Blok RESET di bawah MENGHAPUS SELURUH data modul finance.
-- Aman untuk database demo. Jangan jalankan pada database produksi berisi data.
-- =====================================================================

-- ---------- RESET (demo) ----------
DROP TABLE IF EXISTS public.transactions CASCADE;
DROP TABLE IF EXISTS public.finance_loans CASCADE;
DROP TABLE IF EXISTS public.finance_accounts CASCADE;

DROP FUNCTION IF EXISTS public.get_finance_overview() CASCADE;
DROP FUNCTION IF EXISTS public.get_account_balances() CASCADE;
DROP FUNCTION IF EXISTS public.finance_account_balance(UUID) CASCADE;
DROP FUNCTION IF EXISTS public.finance_create_account(TEXT, TEXT, BIGINT) CASCADE;
DROP FUNCTION IF EXISTS public.finance_create_loan(TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.finance_create_loan(TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.finance_update_loan(UUID, TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.finance_update_loan(UUID, TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.finance_delete_loan(UUID) CASCADE;
DROP FUNCTION IF EXISTS public.finance_transactions_validate() CASCADE;
DROP FUNCTION IF EXISTS public.finance_transactions_check_balance() CASCADE;
DROP FUNCTION IF EXISTS public.finance_accounts_guard_delete() CASCADE;
DROP FUNCTION IF EXISTS public.finance_loans_guard_delete() CASCADE;
DROP FUNCTION IF EXISTS public.set_updated_at() CASCADE;

-- ---------- Util ----------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ---------- Akun penyimpanan (Dompet / Bank / E-Wallet / Investasi) ----------
CREATE TABLE public.finance_accounts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  kind TEXT NOT NULL CHECK (kind IN ('cash', 'bank', 'ewallet', 'investment')),
  name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_finance_accounts_name_not_empty CHECK (char_length(btrim(name)) > 0),
  CONSTRAINT chk_finance_accounts_name_length CHECK (char_length(name) <= 60)
);

CREATE UNIQUE INDEX uq_finance_accounts_user_kind_name
  ON public.finance_accounts (user_id, kind, lower(btrim(name)));

CREATE TRIGGER trg_finance_accounts_updated_at
  BEFORE UPDATE ON public.finance_accounts
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ---------- Peminjaman & Hutang (Piutang vs Hutang Saya) ----------
CREATE TABLE public.finance_loans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  direction TEXT NOT NULL DEFAULT 'receivable' CHECK (direction IN ('receivable', 'payable')),
  funding_mode TEXT NOT NULL DEFAULT 'account' CHECK (funding_mode IN ('account', 'direct_cover')),
  borrower_name TEXT NOT NULL,
  principal_amount BIGINT NOT NULL,
  loan_date TIMESTAMPTZ NOT NULL DEFAULT now(),
  due_date DATE,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT chk_finance_loans_borrower_not_empty CHECK (char_length(btrim(borrower_name)) > 0),
  CONSTRAINT chk_finance_loans_principal_positive CHECK (principal_amount > 0),
  CONSTRAINT chk_finance_loans_direction_funding CHECK (
    (direction = 'receivable' AND funding_mode = 'account') OR
    (direction = 'payable')
  )
);

CREATE INDEX idx_finance_loans_user_date
  ON public.finance_loans (user_id, loan_date DESC);

CREATE TRIGGER trg_finance_loans_updated_at
  BEFORE UPDATE ON public.finance_loans
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ---------- Ledger transaksi (satu-satunya sumber perhitungan saldo) ----------
CREATE TABLE public.transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  type TEXT NOT NULL CHECK (type IN (
    'income', 'expense', 'adjustment', 'internal_transfer',
    'loan_out', 'loan_repayment', 'debt_in', 'debt_repayment', 'opening_balance'
  )),
  title TEXT NOT NULL,
  category TEXT NOT NULL,
  amount BIGINT NOT NULL,
  note TEXT,
  account_id UUID NOT NULL REFERENCES public.finance_accounts(id) ON DELETE CASCADE,
  to_account_id UUID REFERENCES public.finance_accounts(id) ON DELETE CASCADE,
  loan_id UUID REFERENCES public.finance_loans(id) ON DELETE CASCADE,
  transaction_date TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT chk_transactions_title_not_empty
    CHECK (char_length(btrim(title)) > 0),

  CONSTRAINT chk_transactions_amount_sign CHECK (
    (type = 'adjustment' AND amount <> 0) OR
    (type <> 'adjustment' AND amount > 0)
  ),

  CONSTRAINT chk_transactions_category_valid CHECK (
    (type = 'income' AND category IN (
      'Uang Saku', 'Transfer', 'Gaji / Kerja', 'Bonus / Hadiah', 'Lainnya'
    )) OR
    (type = 'expense' AND category IN (
      'Makanan & Minuman', 'Transportasi', 'Shopping', 'Tagihan & Pulsa',
      'Hiburan', 'Kesehatan', 'Kebutuhan Harian', 'Transfer', 'Lainnya'
    )) OR
    (type = 'adjustment' AND category = 'Penyesuaian Kondisi Uang') OR
    (type = 'internal_transfer' AND category = 'Pindah Saldo') OR
    (type = 'loan_out' AND category = 'Pinjaman Keluar') OR
    (type = 'loan_repayment' AND category = 'Pembayaran Pinjaman') OR
    (type = 'debt_in' AND category = 'Pinjaman Masuk') OR
    (type = 'debt_repayment' AND category = 'Pembayaran Hutang') OR
    (type = 'opening_balance' AND category = 'Saldo Awal')
  ),

  CONSTRAINT chk_transactions_transfer_target CHECK (
    (type = 'internal_transfer' AND to_account_id IS NOT NULL AND to_account_id <> account_id) OR
    (type <> 'internal_transfer' AND to_account_id IS NULL)
  ),

  CONSTRAINT chk_transactions_loan_link CHECK (
    (type IN ('loan_out', 'loan_repayment', 'debt_in', 'debt_repayment') AND loan_id IS NOT NULL) OR
    (type NOT IN ('loan_out', 'loan_repayment', 'debt_in', 'debt_repayment') AND loan_id IS NULL)
  )
);

CREATE INDEX idx_transactions_user_date ON public.transactions (user_id, transaction_date DESC);
CREATE INDEX idx_transactions_account ON public.transactions (account_id);
CREATE INDEX idx_transactions_to_account ON public.transactions (to_account_id);
CREATE INDEX idx_transactions_loan ON public.transactions (loan_id);
CREATE UNIQUE INDEX uq_transactions_single_loan_out
  ON public.transactions (loan_id) WHERE type = 'loan_out';
CREATE UNIQUE INDEX uq_transactions_single_debt_in
  ON public.transactions (loan_id) WHERE type = 'debt_in';

CREATE TRIGGER trg_transactions_updated_at
  BEFORE UPDATE ON public.transactions
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ---------- Saldo per akun (dihitung dari ledger, tidak disimpan statis) ----------
CREATE OR REPLACE FUNCTION public.finance_account_balance(p_account_id UUID)
RETURNS BIGINT
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
  SELECT COALESCE(SUM(
    CASE
      WHEN t.account_id = p_account_id THEN
        CASE t.type
          WHEN 'income' THEN t.amount
          WHEN 'expense' THEN -t.amount
          WHEN 'adjustment' THEN t.amount
          WHEN 'internal_transfer' THEN -t.amount
          WHEN 'loan_out' THEN -t.amount
          WHEN 'loan_repayment' THEN t.amount
          WHEN 'debt_in' THEN t.amount
          WHEN 'debt_repayment' THEN -t.amount
          WHEN 'opening_balance' THEN t.amount
          ELSE 0
        END
      ELSE t.amount -- internal_transfer yang masuk (to_account_id = akun ini)
    END
  ), 0)::BIGINT
  FROM public.transactions t
  WHERE t.account_id = p_account_id
     OR (t.type = 'internal_transfer' AND t.to_account_id = p_account_id);
$$;

-- ---------- Validasi kepemilikan akun & pinjaman (BEFORE) ----------
CREATE OR REPLACE FUNCTION public.finance_transactions_validate()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_principal BIGINT;
  v_direction TEXT;
  v_funding_mode TEXT;
  v_paid BIGINT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.finance_accounts a
    WHERE a.id = NEW.account_id AND a.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF NEW.to_account_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.finance_accounts a
    WHERE a.id = NEW.to_account_id AND a.user_id = NEW.user_id
  ) THEN
    RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF NEW.loan_id IS NOT NULL THEN
    SELECT l.principal_amount, l.direction, l.funding_mode
    INTO v_principal, v_direction, v_funding_mode
    FROM public.finance_loans l
    WHERE l.id = NEW.loan_id AND l.user_id = NEW.user_id
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'PINJAMAN_TIDAK_VALID' USING ERRCODE = 'P0001';
    END IF;

    IF NEW.type IN ('loan_out', 'loan_repayment') AND v_direction <> 'receivable' THEN
      RAISE EXCEPTION 'PINJAMAN_TIDAK_VALID' USING ERRCODE = 'P0001';
    END IF;

    IF NEW.type IN ('debt_in', 'debt_repayment') AND v_direction <> 'payable' THEN
      RAISE EXCEPTION 'PINJAMAN_TIDAK_VALID' USING ERRCODE = 'P0001';
    END IF;

    IF NEW.type IN ('loan_repayment', 'debt_repayment') THEN
      SELECT COALESCE(SUM(t.amount), 0) INTO v_paid
      FROM public.transactions t
      WHERE t.loan_id = NEW.loan_id
        AND t.type = NEW.type
        AND t.id <> NEW.id;

      IF v_paid + NEW.amount > v_principal THEN
        RAISE EXCEPTION 'PEMBAYARAN_MELEBIHI_SISA' USING ERRCODE = 'P0001';
      END IF;
    ELSIF NEW.type = 'loan_out' AND NEW.amount <> v_principal THEN
      RAISE EXCEPTION 'POKOK_TIDAK_SESUAI' USING ERRCODE = 'P0001';
    ELSIF NEW.type = 'debt_in' THEN
      IF v_funding_mode <> 'account' THEN
        RAISE EXCEPTION 'PINJAMAN_TIDAK_VALID' USING ERRCODE = 'P0001';
      END IF;
      IF NEW.amount <> v_principal THEN
        RAISE EXCEPTION 'POKOK_TIDAK_SESUAI' USING ERRCODE = 'P0001';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_transactions_validate
  BEFORE INSERT OR UPDATE ON public.transactions
  FOR EACH ROW EXECUTE FUNCTION public.finance_transactions_validate();

-- ---------- Saldo akun tidak boleh minus (AFTER, termasuk edit & hapus) ----------
CREATE OR REPLACE FUNCTION public.finance_transactions_check_balance()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
  v_account_ids UUID[] := '{}';
  v_account_id UUID;
BEGIN
  -- Hapus berantai dari penghapusan user auth tidak perlu dicek.
  IF TG_OP = 'DELETE' AND pg_trigger_depth() > 1 THEN
    RETURN NULL;
  END IF;

  IF TG_OP IN ('UPDATE', 'DELETE') THEN
    v_account_ids := v_account_ids || array_remove(ARRAY[OLD.account_id, OLD.to_account_id], NULL);
  END IF;
  IF TG_OP IN ('INSERT', 'UPDATE') THEN
    v_account_ids := v_account_ids || array_remove(ARRAY[NEW.account_id, NEW.to_account_id], NULL);
  END IF;

  PERFORM 1 FROM public.finance_accounts a
  WHERE a.id = ANY(v_account_ids)
  ORDER BY a.id
  FOR UPDATE;

  FOR v_account_id IN SELECT DISTINCT unnest(v_account_ids) LOOP
    IF public.finance_account_balance(v_account_id) < 0 THEN
      RAISE EXCEPTION 'SALDO_TIDAK_CUKUP' USING ERRCODE = 'P0001';
    END IF;
  END LOOP;

  RETURN NULL;
END;
$$;

CREATE TRIGGER trg_transactions_check_balance
  AFTER INSERT OR UPDATE OR DELETE ON public.transactions
  FOR EACH ROW EXECUTE FUNCTION public.finance_transactions_check_balance();

-- ---------- Guard hapus akun & pinjaman ----------
CREATE OR REPLACE FUNCTION public.finance_accounts_guard_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF pg_trigger_depth() = 1 AND EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE (t.account_id = OLD.id OR t.to_account_id = OLD.id)
      AND t.type <> 'opening_balance'
  ) THEN
    RAISE EXCEPTION 'AKUN_MASIH_DIPAKAI' USING ERRCODE = 'P0001';
  END IF;
  RETURN OLD;
END;
$$;

CREATE TRIGGER trg_finance_accounts_guard_delete
  BEFORE DELETE ON public.finance_accounts
  FOR EACH ROW EXECUTE FUNCTION public.finance_accounts_guard_delete();

CREATE OR REPLACE FUNCTION public.finance_loans_guard_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF pg_trigger_depth() = 1 AND EXISTS (
    SELECT 1 FROM public.transactions t WHERE t.loan_id = OLD.id
  ) THEN
    RAISE EXCEPTION 'PINJAMAN_MASIH_PUNYA_MUTASI' USING ERRCODE = 'P0001';
  END IF;
  RETURN OLD;
END;
$$;

CREATE TRIGGER trg_finance_loans_guard_delete
  BEFORE DELETE ON public.finance_loans
  FOR EACH ROW EXECUTE FUNCTION public.finance_loans_guard_delete();

-- ---------- RLS & hak akses tabel ----------
ALTER TABLE public.finance_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.finance_loans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;

GRANT USAGE ON SCHEMA public TO authenticated;

REVOKE ALL ON TABLE public.finance_accounts FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.finance_loans FROM PUBLIC, anon;
REVOKE ALL ON TABLE public.transactions FROM PUBLIC, anon;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.finance_accounts TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.finance_loans TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.transactions TO authenticated;

CREATE POLICY "Single user full access to own accounts"
  ON public.finance_accounts FOR ALL TO authenticated
  USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Single user full access to own loans"
  ON public.finance_loans FOR ALL TO authenticated
  USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Single user full access to own transactions"
  ON public.transactions FOR ALL TO authenticated
  USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- ---------- RPC: ringkasan Saldo Riil (sepanjang waktu) ----------
CREATE OR REPLACE FUNCTION public.get_finance_overview()
RETURNS TABLE (real_balance BIGINT, total_transactions BIGINT)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
  SELECT
    COALESCE(SUM(
      CASE t.type
        WHEN 'income' THEN t.amount
        WHEN 'expense' THEN -t.amount
        WHEN 'adjustment' THEN t.amount
        WHEN 'internal_transfer' THEN 0
        WHEN 'loan_out' THEN -t.amount
        WHEN 'loan_repayment' THEN t.amount
        WHEN 'debt_in' THEN t.amount
        WHEN 'debt_repayment' THEN -t.amount
        WHEN 'opening_balance' THEN t.amount
        ELSE 0
      END
    ), 0)::BIGINT AS real_balance,
    COUNT(*)::BIGINT AS total_transactions
  FROM public.transactions t
  WHERE t.user_id = auth.uid();
$$;

-- ---------- RPC: saldo per akun ----------
CREATE OR REPLACE FUNCTION public.get_account_balances()
RETURNS TABLE (
  id UUID,
  kind TEXT,
  name TEXT,
  balance BIGINT,
  movement_count BIGINT,
  created_at TIMESTAMPTZ
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
  SELECT
    a.id,
    a.kind,
    a.name,
    public.finance_account_balance(a.id) AS balance,
    (
      SELECT COUNT(*) FROM public.transactions t
      WHERE (t.account_id = a.id OR t.to_account_id = a.id)
        AND t.type <> 'opening_balance'
    )::BIGINT AS movement_count,
    a.created_at
  FROM public.finance_accounts a
  WHERE a.user_id = auth.uid()
  ORDER BY a.kind, lower(a.name);
$$;

-- ---------- RPC: buat akun + saldo awal (atomik) ----------
CREATE OR REPLACE FUNCTION public.finance_create_account(
  p_kind TEXT,
  p_name TEXT,
  p_opening_balance BIGINT DEFAULT 0
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_account_id UUID;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'TIDAK_TERAUTENTIKASI' USING ERRCODE = 'P0001';
  END IF;
  IF COALESCE(p_opening_balance, 0) < 0 THEN
    RAISE EXCEPTION 'SALDO_AWAL_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO public.finance_accounts (user_id, kind, name)
  VALUES (auth.uid(), p_kind, btrim(p_name))
  RETURNING id INTO v_account_id;

  IF COALESCE(p_opening_balance, 0) > 0 THEN
    INSERT INTO public.transactions (user_id, type, title, category, amount, account_id, transaction_date)
    VALUES (auth.uid(), 'opening_balance', 'Saldo Awal ' || btrim(p_name), 'Saldo Awal',
            p_opening_balance, v_account_id, now());
  END IF;

  RETURN v_account_id;
END;
$$;

-- ---------- RPC: buat piutang / hutang saya + mutasi ledger (atomik) ----------
CREATE OR REPLACE FUNCTION public.finance_create_loan(
  p_borrower_name TEXT,
  p_principal BIGINT,
  p_account_id UUID DEFAULT NULL,
  p_loan_date TIMESTAMPTZ DEFAULT now(),
  p_due_date DATE DEFAULT NULL,
  p_note TEXT DEFAULT NULL,
  p_direction TEXT DEFAULT 'receivable',
  p_funding_mode TEXT DEFAULT 'account'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_loan_id UUID;
  v_note TEXT := NULLIF(btrim(COALESCE(p_note, '')), '');
  v_direction TEXT := COALESCE(NULLIF(btrim(p_direction), ''), 'receivable');
  v_funding TEXT := CASE
    WHEN v_direction = 'receivable' THEN 'account'
    ELSE COALESCE(NULLIF(btrim(p_funding_mode), ''), 'account')
  END;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'TIDAK_TERAUTENTIKASI' USING ERRCODE = 'P0001';
  END IF;

  IF v_funding = 'account' AND p_account_id IS NULL THEN
    RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO public.finance_loans (
    user_id, direction, funding_mode, borrower_name, principal_amount, loan_date, due_date, note
  )
  VALUES (
    auth.uid(), v_direction, v_funding, btrim(p_borrower_name), p_principal,
    COALESCE(p_loan_date, now()), p_due_date, v_note
  )
  RETURNING id INTO v_loan_id;

  IF v_direction = 'receivable' THEN
    INSERT INTO public.transactions (
      user_id, type, title, category, amount, account_id, loan_id, transaction_date, note
    )
    VALUES (
      auth.uid(), 'loan_out', 'Pinjaman ke ' || btrim(p_borrower_name), 'Pinjaman Keluar',
      p_principal, p_account_id, v_loan_id, COALESCE(p_loan_date, now()), v_note
    );
  ELSIF v_funding = 'account' THEN
    INSERT INTO public.transactions (
      user_id, type, title, category, amount, account_id, loan_id, transaction_date, note
    )
    VALUES (
      auth.uid(), 'debt_in', 'Hutang dari ' || btrim(p_borrower_name), 'Pinjaman Masuk',
      p_principal, p_account_id, v_loan_id, COALESCE(p_loan_date, now()), v_note
    );
  END IF;

  RETURN v_loan_id;
END;
$$;

-- ---------- RPC: ubah piutang / hutang saya (atomik) ----------
CREATE OR REPLACE FUNCTION public.finance_update_loan(
  p_loan_id UUID,
  p_borrower_name TEXT,
  p_principal BIGINT,
  p_account_id UUID DEFAULT NULL,
  p_loan_date TIMESTAMPTZ DEFAULT now(),
  p_due_date DATE DEFAULT NULL,
  p_note TEXT DEFAULT NULL,
  p_funding_mode TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_direction TEXT;
  v_old_funding TEXT;
  v_next_funding TEXT;
  v_paid BIGINT;
  v_note TEXT := NULLIF(btrim(COALESCE(p_note, '')), '');
  v_has_debt_in BOOLEAN;
BEGIN
  SELECT l.direction, l.funding_mode
  INTO v_direction, v_old_funding
  FROM public.finance_loans l
  WHERE l.id = p_loan_id AND l.user_id = auth.uid()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'PINJAMAN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  v_next_funding := CASE
    WHEN v_direction = 'receivable' THEN 'account'
    ELSE COALESCE(NULLIF(btrim(p_funding_mode), ''), v_old_funding)
  END;

  SELECT COALESCE(SUM(t.amount), 0) INTO v_paid
  FROM public.transactions t
  WHERE t.loan_id = p_loan_id
    AND t.type = CASE WHEN v_direction = 'payable' THEN 'debt_repayment' ELSE 'loan_repayment' END;

  IF p_principal < v_paid THEN
    RAISE EXCEPTION 'POKOK_KURANG_DARI_DIBAYAR' USING ERRCODE = 'P0001';
  END IF;

  UPDATE public.finance_loans
  SET borrower_name = btrim(p_borrower_name),
      principal_amount = p_principal,
      funding_mode = v_next_funding,
      loan_date = COALESCE(p_loan_date, loan_date),
      due_date = p_due_date,
      note = v_note
  WHERE id = p_loan_id;

  IF v_direction = 'receivable' THEN
    IF p_account_id IS NULL THEN
      RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
    END IF;

    UPDATE public.transactions
    SET amount = p_principal,
        account_id = p_account_id,
        title = 'Pinjaman ke ' || btrim(p_borrower_name),
        transaction_date = COALESCE(p_loan_date, transaction_date),
        note = v_note
    WHERE loan_id = p_loan_id AND type = 'loan_out';

    UPDATE public.transactions
    SET title = 'Pembayaran pinjaman ' || btrim(p_borrower_name)
    WHERE loan_id = p_loan_id AND type = 'loan_repayment';
  ELSE
    IF v_next_funding = 'account' THEN
      IF p_account_id IS NULL THEN
        RAISE EXCEPTION 'AKUN_TIDAK_VALID' USING ERRCODE = 'P0001';
      END IF;

      SELECT EXISTS (
        SELECT 1 FROM public.transactions WHERE loan_id = p_loan_id AND type = 'debt_in'
      ) INTO v_has_debt_in;

      IF v_has_debt_in THEN
        UPDATE public.transactions
        SET amount = p_principal,
            account_id = p_account_id,
            title = 'Hutang dari ' || btrim(p_borrower_name),
            transaction_date = COALESCE(p_loan_date, transaction_date),
            note = v_note
        WHERE loan_id = p_loan_id AND type = 'debt_in';
      ELSE
        INSERT INTO public.transactions (
          user_id, type, title, category, amount, account_id, loan_id, transaction_date, note
        )
        VALUES (
          auth.uid(), 'debt_in', 'Hutang dari ' || btrim(p_borrower_name), 'Pinjaman Masuk',
          p_principal, p_account_id, p_loan_id, COALESCE(p_loan_date, now()), v_note
        );
      END IF;
    ELSE
      DELETE FROM public.transactions WHERE loan_id = p_loan_id AND type = 'debt_in';
    END IF;

    UPDATE public.transactions
    SET title = 'Pembayaran hutang ke ' || btrim(p_borrower_name)
    WHERE loan_id = p_loan_id AND type = 'debt_repayment';
  END IF;
END;
$$;

-- ---------- RPC: hapus piutang / hutang saya (urutan aman agar saldo tidak minus sementara) ----------
CREATE OR REPLACE FUNCTION public.finance_delete_loan(p_loan_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_direction TEXT;
BEGIN
  SELECT l.direction INTO v_direction
  FROM public.finance_loans l
  WHERE l.id = p_loan_id AND l.user_id = auth.uid()
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'PINJAMAN_TIDAK_VALID' USING ERRCODE = 'P0001';
  END IF;

  IF v_direction = 'receivable' THEN
    DELETE FROM public.transactions WHERE loan_id = p_loan_id AND type = 'loan_out';
    DELETE FROM public.transactions WHERE loan_id = p_loan_id AND type = 'loan_repayment';
  ELSE
    DELETE FROM public.transactions WHERE loan_id = p_loan_id AND type = 'debt_repayment';
    DELETE FROM public.transactions WHERE loan_id = p_loan_id AND type = 'debt_in';
  END IF;

  DELETE FROM public.finance_loans WHERE id = p_loan_id;
END;
$$;

-- ---------- Hak eksekusi fungsi ----------
REVOKE EXECUTE ON FUNCTION public.finance_account_balance(UUID) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.get_finance_overview() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.get_account_balances() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.finance_create_account(TEXT, TEXT, BIGINT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.finance_create_loan(TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.finance_update_loan(UUID, TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT, TEXT) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.finance_delete_loan(UUID) FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.finance_account_balance(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_finance_overview() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_account_balances() TO authenticated;
GRANT EXECUTE ON FUNCTION public.finance_create_account(TEXT, TEXT, BIGINT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.finance_create_loan(TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.finance_update_loan(UUID, TEXT, BIGINT, UUID, TIMESTAMPTZ, DATE, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.finance_delete_loan(UUID) TO authenticated;
