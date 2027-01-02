<p align="center">
  <img src="assets/images/logo.png" alt="Asisten Hub" width="440" />
</p>

<h1 align="center">Asisten Hub</h1>

<p align="center">
  Aplikasi mobile pendamping (Flutter Android/iOS) untuk mengelola keuangan pribadi, pemindaian struk AI, agenda jadwal, tugas To-Do, dan pengingat tagihan rutin yang tersinkron dengan backend web.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Versi-1.0.19%2B20-2563EB?style=flat-square" alt="Versi 1.0.19+20" />
  <img src="https://img.shields.io/badge/Flutter-Android%20%26%20iOS-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/API-Unified%20REST%20v1-0EA5E9?style=flat-square" alt="Unified REST API v1" />
  <img src="https://img.shields.io/badge/Timezone-WIB%20(UTC%2B7)-10B981?style=flat-square" alt="Timezone WIB" />
</p>

---

## Tentang Aplikasi

**Asisten Hub** membantu mencatat aktivitas harian dan finansial dalam satu tempat yang terhubung langsung ke backend Unified REST API (`/api/v1/*`) menggunakan autentikasi **Supabase Auth JWT** dan standar zona waktu **WIB (`Asia/Jakarta`, `UTC+07:00`)**.

### Fitur Utama

- **Dashboard**: Ringkasan kondisi keuangan, jadwal hari ini, tugas To-Do, pengingat tagihan mendekati jatuh tempo, serta status audit saldo bulanan.
- **Keuangan & Ledger**: Pengelolaan multi-akun, pencatatan pemasukan, pengeluaran, transfer antar-akun, penyesuaian saldo, filter periode, dan ekspor laporan PDF.
- **AI Scan Struk**: Pemindaian foto struk belanja otomatis beserta pratinjau dan penyesuaian rincian item, biaya tambahan, maupun diskon sebelum disimpan.
- **Pinjaman & Tagihan Rutin**: Pencatatan piutang/hutang beserta riwayat cicilan, serta manajemen langganan berulang dengan pembayaran cepat.
- **Agenda, To-Do & Notifikasi Lokal**: Kalender bulanan, jadwal harian maupun seharian (`is_all_day`), To-Do dengan dukungan *auto-rollover*, dan penjadwalan notifikasi pengingat lokal di perangkat.
- **Pengaturan Tersinkron**: Preferensi bahasa (Indonesia/Inggris), format ringkas mata uang, *auto-rollover* To-Do, batas hari pengingat tagihan, dan status sinkronisasi notifikasi agenda.

---

## Pembaruan Versi Terbaru (`v1.0.19+20`)

- **Sinkronisasi Penuh Unified REST API (`/api/v1/*`)**: Menyelaraskan seluruh modul keuangan, AI Scan Struk, agenda, To-Do, tagihan rutin, dan pengaturan server menggunakan autentikasi Supabase Auth JWT pada zona waktu WIB (`Asia/Jakarta`).
- **Rincian Transaksi & AI Scan Struk Seragam**: Mendukung rincian barang (`items`), biaya tambahan/pajak/ongkir (`extra_fee >= 0`), diskon/promo (`discount_amount >= 0`), serta penanda `source_method` (`manual` / `receipt_scan`) secara konsisten di form tambah/edit transaksi manual, halaman review hasil scan struk, dan detail transaksi.
- **Catatan Murni & Tampilan Detail 1 Versi**: Catatan user (`note`) dipisahkan bersih dari daftar item/biaya/diskon saat menyimpan, dan format `note` transaksi lama otomatis dirapikan agar Detail Transaksi hanya menampilkan satu versi rincian yang terstruktur.
- **Validasi & Penanganan Error Skema**: Validasi total akhir `> 0` sebelum pengiriman transaksi manual (`income`/`expense`) dan pesan Bahasa Indonesia yang informatif saat backend mengembalikan `503 SCHEMA_NOT_READY`.
- **Notifikasi Agenda Tersinkron Web & HP**: Menambahkan sakelar notifikasi agenda pada Pengaturan (`GET`/`PATCH /api/v1/settings` dengan `agenda_notifications_enabled`), penjadwalan notifikasi lokal untuk rentang jadwal mendatang (`/api/v1/schedules?start=...&end=...` termasuk pengingat H-1 `1440` menit dan `is_all_day`), To-Do hari ini, serta tagihan rutin aktif — dan otomatis membatalkan notifikasi tertunda saat dinonaktifkan.

---

## Konfigurasi & Build Lokal

1. Salin file contoh environment dan isi konfigurasi publik klien:
   ```bash
   cp env.example.json env.json
   ```
   Isi `SUPABASE_URL`, `SUPABASE_ANON_KEY`, dan `VERCEL_API_URL` pada `env.json` (jangan pernah memasukkan key rahasia server seperti `SUPABASE_SERVICE_ROLE_KEY` atau `GEMINI_API_KEY`).

2. Pasang dependensi & verifikasi proyek:
   ```bash
   flutter pub get
   dart analyze
   flutter test --no-pub
   ```

3. Build APK release dengan menyertakan `env.json`:
   ```bash
   flutter build apk --release --dart-define-from-file=env.json
   ```
