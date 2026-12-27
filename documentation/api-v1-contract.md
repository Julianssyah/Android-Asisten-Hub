# Kontrak Unified REST API (`/api/v1/*`) — Fondasi Fase 2

Dokumen ini mendefinisikan standar protokol, autentikasi, validasi, format respons, dan header keamanan untuk seluruh endpoint `/api/v1/*` pada **Personal Modular Hub / Asisten Hub**.

---

## 1. Base Path & Kompatibilitas
- Base path Unified API: `/api/v1/*` yang di-route melalui satu Vercel Serverless Function entrypoint (`api/v1.js` + `vercel.json` rewrite -> handler privat di `api/_v1/`) agar kompatibel dengan batas 12 Serverless Functions pada Vercel Hobby plan.
- Endpoint legacy `/api/scan-receipt` dipertahankan untuk kompatibilitas mundur dan berbagi helper dengan `/api/v1/scan-receipt`.
- Dev server lokal (`npm run dev`) me-route `/api/*` via middleware di `vite.config.js`, sekaligus menolak akses langsung ke direktori privat `api/_lib/*` dan `api/_v1/*`.

---

## 2. Autentikasi Ganda (`api/_lib/auth.js`)
Setiap endpoint terproteksi memanggil `authenticateRequest(req, { allowJwt, allowApiKey })`:

1. **Supabase JWT (`authMode: 'jwt'`)**
   - Header: `Authorization: Bearer <supabase_jwt>`
   - Diverifikasi lewat `supabase.auth.getUser(token)`.
   - Operasi database memakai client dengan konteks JWT agar RLS & `auth.uid()` aktif native.

2. **Mobile API Key (`authMode: 'api_key'`)**
   - Header: `X-API-Key: <raw_key>` (format prefix `ah_live_...`).
   - Server menghitung SHA-256 hex (`hashMobileApiKey`) dan mencocokkan terhadap `user_settings.mobile_api_key_hash` memakai `crypto.timingSafeEqual`.
   - Raw key **tidak pernah** disimpan atau dicatat di log.
   - Percobaan key gagal dibatasi per IP (maksimal 10 kali per 5 menit → HTTP `429 API_KEY_RATE_LIMITED`).
   - Operasi server-side wajib membatasi query dengan `scopeUserQuery(query)` (`.eq('user_id', userId)`) dan `assertOwnedRecord()` untuk mencegah IDOR.

3. **Anti-IDOR**
   - Field `user_id` / `userId` dalam body request klien ditolak (`400 FORBIDDEN_FIELD`). Identitas pemilik hanya berasal dari hasil autentikasi.

---

## 3. Format Response & Kode Error (`api/_lib/response.js`)

### Sukses
```json
{
  "ok": true,
  "data": {}
}
```

### Error
```json
{
  "ok": false,
  "error": "ERROR_CODE",
  "message": "Pesan ramah Bahasa Indonesia"
}
```

### Mapping Status HTTP
- `200` / `201`: Sukses
- `204`: Preflight `OPTIONS` CORS valid
- `400`: Input / JSON / Content-Type / field tidak valid, saldo tidak cukup (`INSUFFICIENT_BALANCE`)
- `401`: Token / API key tidak ada atau tidak valid (`UNAUTHORIZED`)
- `403`: Metode auth tidak diizinkan (`AUTH_METHOD_NOT_ALLOWED`), origin CORS ditolak (`CORS_FORBIDDEN`), atau akses RLS ditolak
- `404`: Data / endpoint tidak ditemukan (`NOT_FOUND`)
- `405`: HTTP method tidak diizinkan (`METHOD_NOT_ALLOWED`)
- `409`: Konflik data / duplikat (`CONFLICT`, `ACCOUNT_IN_USE`, `LOAN_HAS_MUTATIONS`)
- `413`: Ukuran payload melebihi batas (`PAYLOAD_TOO_LARGE`)
- `429`: Rate limit AI atau brute-force API key (`AI_RATE_LIMIT`, `API_KEY_RATE_LIMITED`)
- `500`: Kegagalan internal atau konfigurasi server (tanpa stack trace atau secret)

---

## 4. Keamanan HTTP & CORS
Seluruh response `/api/v1/*` menyertakan header:
- `X-Content-Type-Options: nosniff`
- `X-Frame-Options: DENY`
- `Cache-Control: no-store`
- `Pragma: no-cache`
- `Referrer-Policy: no-referrer`

CORS memakai allowlist (`CORS_ALLOWED_ORIGINS`, `VERCEL_URL`, `VERCEL_PROJECT_PRODUCTION_URL`, dan `localhost`/`127.0.0.1` saat dev lokal). Wildcard `*` tidak pernah digunakan bersama kredensial.

---

## 5. Endpoint Tersedia (Fase 2–8)

| Method & Path | Auth | Deskripsi |
| :--- | :--- | :--- |
| `GET /api/v1/health` | Publik | Liveness check `/api/v1/*`, jam WIB server, dan status boolean kesiapan konfigurasi |
| `GET /api/v1/me` | JWT / `X-API-Key` | Menguji autentikasi ganda dan mengembalikan `{ authenticated, userId, authMode }` |
| `GET /api/v1/dashboard?today=YYYY-MM-DD` | JWT / `X-API-Key` | Ringkasan dashboard (`get_dashboard_overview`), auto-rollover To-Do, status audit, jadwal hari ini, to-do, dan tagihan |
| `GET /api/v1/accounts` | JWT / `X-API-Key` | Daftar akun penyimpanan dan saldo dinamis (`get_account_balances` / ledger) |
| `POST /api/v1/accounts` | JWT / `X-API-Key` | Membuat akun baru beserta saldo awal atomik (`finance_create_account`) |
| `PATCH / DELETE /api/v1/accounts/:id` | JWT / `X-API-Key` | Mengubah nama akun atau menghapus akun (dilindungi guard riwayat mutasi) |
| `GET /api/v1/transactions` | JWT / `X-API-Key` | Daftar transaksi ledger berpaginasi (`start`, `end`, `type`, `account_id`, `limit`, `offset`), `periodSummary`, `overview`, dan `monthlyAuditStatus` |
| `POST /api/v1/transactions` | JWT / `X-API-Key` | Mencatat `income`, `expense`, `internal_transfer`, atau `adjustment` |
| `PATCH / DELETE /api/v1/transactions/:id` | JWT / `X-API-Key` | Mengedit transaksi editable (`income`/`expense`/`adjustment`) atau menghapus transaksi |
| `GET /api/v1/loans` | JWT / `X-API-Key` | Daftar piutang & hutang saya (opsional `?direction=receivable\|payable`) |
| `POST /api/v1/loans` | JWT / `X-API-Key` | Mencatat piutang atau hutang saya secara atomik (`finance_create_loan`) |
| `PATCH / DELETE /api/v1/loans/:id` | JWT / `X-API-Key` | Memperbarui atau menghapus catatan pinjaman beserta mutasi terkait |
| `POST /api/v1/loans/:id/repay` | JWT / `X-API-Key` | Mencatat pembayaran/cicilan piutang maupun pelunasan hutang saya |
| `GET /api/v1/monthly-audit?period_month=YYYY-MM` | JWT / `X-API-Key` | Status audit saldo bulanan (`pending` / `completed` / `dismissed`) dari `monthly_audits` |
| `POST /api/v1/monthly-audit` | JWT / `X-API-Key` | Menyimpan audit bulanan (`completed` + opsional `adjustment` atomik via `save_monthly_audit`, atau `dismissed`) |
| `GET /api/v1/subscriptions` | JWT / `X-API-Key` | Daftar tagihan rutin & langganan (termasuk `days_until_due` WIB & opsional `recentPayments`) |
| `POST /api/v1/subscriptions` | JWT / `X-API-Key` | Menambahkan tagihan rutin baru (`weekly` / `monthly` / `yearly`) |
| `PATCH / DELETE /api/v1/subscriptions/:id` | JWT / `X-API-Key` | Mengedit jadwal/status aktif atau menghapus tagihan rutin |
| `POST /api/v1/subscriptions/:id/pay` | JWT / `X-API-Key` | Membayar tagihan 1-klik (`expense` + `subscription_payments` + majukan `next_due_date` via `pay_subscription_bill`) |
| `GET /api/v1/schedules` | JWT / `X-API-Key` | Daftar jadwal pada rentang kalender WIB (`?start=&end=` atau `?month=YYYY-MM`), overlap multi-hari & urutan all-day |
| `POST /api/v1/schedules` | JWT / `X-API-Key` | Membuat jadwal baru (`is_all_day`, jam mulai/selesai WIB, pengingat, kategori) |
| `PATCH / DELETE /api/v1/schedules/:id` | JWT / `X-API-Key` | Mengubah detail/status selesai jadwal atau menghapus jadwal |
| `GET /api/v1/todos` | JWT / `X-API-Key` | Mengambil To-Do (`todayTodos`, `tomorrowTodos`, atau rentang kalender) disertai auto-rollover idempoten |
| `POST /api/v1/todos` | JWT / `X-API-Key` | Membuat To-Do baru dengan `target_date` WIB, `priority`, dan `auto_rollover` |
| `PATCH / DELETE /api/v1/todos/:id` | JWT / `X-API-Key` | Memperbarui judul/target/prioritas/`is_done` (otomatis set `completed_at`) atau menghapus To-Do |
| `GET /api/v1/scan-receipt` | JWT / `X-API-Key` | Mengecek status lock rate-limit AI aktif pada server (`ai_scan_logs.unlock_at`) |
| `POST /api/v1/scan-receipt` | JWT / `X-API-Key` | Scan struk via Gemini (`gemini-2.5-flash-lite` + fallback), cek lock server-side dulu, batas 1,5 MB, dan catat `ai_scan_logs` |
| `GET / PATCH /api/v1/settings` | JWT / `X-API-Key` | Mengambil atau memperbarui preferensi aplikasi (`auto_rollover_todos`, `default_bill_remind_days`) |
