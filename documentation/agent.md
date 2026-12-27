# AGENT.md — Asisten Hub Mobile (Android & iOS / Flutter)

**Status dokumen:** Pedoman utama pengembangan aplikasi native Android dan iOS berdasarkan aplikasi Web Asisten Hub yang sudah dibangun serta dokumentasi proyek.

**Produk:** Asisten Hub Mobile  
**Platform:** Android dan iOS  
**Framework:** Flutter  
**Backend produksi:** Supabase (PostgreSQL + Auth) dan Vercel Serverless Functions  
**Zona waktu bisnis:** `Asia/Jakarta` (WIB)  
**Bahasa antarmuka:** Bahasa Indonesia  
**Tema:** Light-only, Putih & Sky Blue  
**Fokus saat ini:** Membangun aplikasi Android/iOS yang menggunakan data, aturan bisnis, dan backend produksi yang sama dengan aplikasi Web.

Dokumen ini menggantikan instruksi pengembangan Web sebelumnya untuk konteks repository Flutter. **Aplikasi Web sudah menjadi produk yang dibangun lebih dahulu dan berfungsi sebagai referensi perilaku bisnis, data, serta pengalaman produk. Pekerjaan sekarang adalah membangun klien native Android/iOS, bukan mengulang atau membangun ulang website.**

Agent wajib membaca isi folder `documentation/` sebagai panduan proyek sebelum membuat perubahan. Tidak ada kewajiban pengguna mengirim lima file secara terpisah. Agent harus menemukan dan membaca dokumen yang tersedia di repository secara mandiri.

---

# 1. Tujuan Produk, Kondisi Existing, dan Ruang Lingkup

## 1.1 Gambaran Produk

**Asisten Hub Mobile** adalah aplikasi personal command center native lintas platform untuk Android dan iOS. Aplikasi terhubung ke backend yang sama dengan versi Web, sehingga transaksi, saldo, akun, pinjaman, tagihan, jadwal, dan tugas yang dicatat dari Web maupun aplikasi mobile tetap mengacu pada sumber data yang sama.

Aplikasi mobile bukan sistem keuangan baru dan tidak boleh membuat ledger, tabel, atau aturan saldo terpisah. Aplikasi mobile merupakan klien baru bagi backend produksi yang sudah digunakan oleh website.

## 1.2 Kondisi Proyek yang Harus Dianggap Existing

Hal-hal berikut merupakan kondisi awal yang wajib diverifikasi, bukan pekerjaan yang otomatis harus dibuat ulang:

- Aplikasi Web Asisten Hub telah dibangun lebih dahulu.
- Backend Supabase sudah digunakan oleh aplikasi Web.
- Tabel keuangan inti `public.finance_accounts`, `public.finance_loans`, dan `public.transactions` sudah ada dan harus dianggap berisi data penting/production.
- Fungsi RPC, trigger validasi saldo, kebijakan RLS, dan aturan ledger mungkin sudah aktif di production.
- Endpoint Vercel untuk fitur tertentu, khususnya AI Scan Struk, mungkin sudah tersedia.
- Dokumentasi produk, API, ERD, schema SQL, konstanta, dan aset visual disediakan di folder `documentation/` atau folder aset repository.

**Jangan menganggap semua hal di atas memiliki implementasi yang persis sama dengan rancangan dokumen.** Periksa kode aplikasi Web, dokumentasi, dan schema aktual sejauh akses tersedia sebelum menentukan integrasi.

## 1.3 Ruang Lingkup Aplikasi Mobile

Ruang lingkup aplikasi native saat ini meliputi:

1. Login single-user menggunakan Supabase Auth.
2. Dashboard utama setelah login.
3. Finance multi-akun dan ledger transaksi.
4. Penyesuaian kondisi uang dan audit bulanan.
5. AI Scan Struk, konfirmasi/koreksi item, serta penguncian rate limit.
6. Manajemen akun penyimpanan dana.
7. Piutang dan hutang.
8. Langganan dan tagihan rutin.
9. Agenda, kalender, jadwal, To-Do hari ini, dan rencana besok.
10. Integrasi kalender perangkat dan notifikasi lokal sesuai izin pengguna.
11. Export laporan keuangan PDF yang dapat disimpan atau dibagikan dari perangkat.

## 1.4 Bukan Ruang Lingkup

- Tidak membuat ulang aplikasi Web React/Vite.
- Tidak membangun backend atau database baru yang terpisah dari production.
- Tidak membuat sistem ledger kedua atau menyalin data production ke database lokal sebagai sumber kebenaran.
- Tidak membuat halaman pendaftaran publik, register, atau sign up.
- Tidak membuat modul Personality seperti habit tracker, journal, atau self-reflection kecuali diminta secara terpisah.
- Tidak mengubah identitas akun, data, saldo, atau riwayat transaksi existing hanya agar cocok dengan model Flutter.
- Tidak membuat fitur tambahan di luar fase yang sedang dikerjakan.

## 1.5 Target Platform dan Prioritas

- Target produk adalah Android dan iOS dari satu codebase Flutter.
- Implementasi harus mempertimbangkan perbedaan izin, lifecycle, navigasi, file sharing, kalender, dan notifikasi antarplatform.
- Jangan mengorbankan integritas data atau konsistensi backend demi membuat UI mobile tampak selesai.
- Jika fitur tertentu tidak didukung atau berbeda perilakunya di Android dan iOS, jelaskan perbedaannya dan sediakan fallback yang aman.

---

# 2. Documentation-First: Sumber Panduan Wajib

## 2.1 Folder `documentation/` adalah Panduan Proyek

Sebelum menulis kode, membuat model, mengubah konfigurasi, atau menghubungkan layanan, agent **wajib menginspeksi folder `documentation/`** pada root proyek.

Jangan meminta pengguna mengirim ulang daftar file tertentu. Jangan mengunci instruksi pada lima nama file. Agent harus menemukan isi folder secara mandiri karena dokumentasi dapat berubah atau bertambah.

Prosedur wajib:

1. Periksa apakah folder `documentation/` tersedia.
2. Inventarisasi seluruh file dan subfolder secara rekursif.
3. Baca seluruh dokumen teks yang relevan dengan fase yang sedang dikerjakan, termasuk PRD, ERD, schema/migration SQL, API contract, daftar konstanta, petunjuk backend, catatan perubahan, dan panduan UI.
4. Periksa file gambar, diagram, screenshot, dan aset visual bila dibutuhkan untuk memahami desain atau alur aplikasi.
5. Cari keterkaitan antar dokumen, misalnya nama RPC dalam API contract dengan signature SQL, atau enum transaksi dalam constants dengan constraint database.
6. Buat ringkasan internal tentang dokumen mana yang menjadi acuan untuk setiap fitur sebelum implementasi.
7. Bila ada file dokumentasi yang tidak dapat dibaca, laporkan nama/path dan keterbatasannya. Jangan berpura-pura sudah membacanya.

Jika folder `documentation/` belum ada atau kosong, periksa apakah panduan relevan berada pada folder lain yang jelas. Jangan langsung mengarang kontrak atau mengubah backend. Laporkan bahwa panduan belum ditemukan dan lanjutkan hanya pada pekerjaan yang aman serta dapat diverifikasi dari implementasi existing.

## 2.2 Jenis Dokumen yang Harus Dicari

Nama file tidak harus sama dengan daftar berikut. Cari berdasarkan isi dan fungsinya:

- Product Requirements Document (PRD), requirement, atau spesifikasi fitur.
- Entity Relationship Diagram (ERD), data dictionary, atau dokumentasi database.
- Schema SQL, migration SQL, definisi RPC, trigger, dan RLS policy.
- API contract, dokumentasi endpoint, contoh request/response, dan kode error.
- File konstanta JavaScript/TypeScript atau daftar enum kategori dan tipe transaksi.
- Dokumentasi source backend/Vercel Functions yang relevan.
- Panduan desain, warna, tipografi, screenshot, atau aset logo.
- Catatan implementasi Web yang menjelaskan perilaku fitur existing.

Dokumen dapat berupa Markdown, TXT, SQL, JSON, gambar, atau format lain yang dapat diperiksa.

## 2.3 Aturan Prioritas Sumber Kebenaran

Jika terdapat perbedaan informasi, gunakan urutan berikut:

1. **Perilaku backend dan data production aktual** yang berhasil diverifikasi.
2. **Dokumentasi terbaru dalam `documentation/`** yang secara eksplisit menjadi spesifikasi aktif.
3. Implementasi Web existing sebagai referensi perilaku dan alur pengguna.
4. Instruksi dalam `AGENT.md` ini.
5. Asumsi atau kebiasaan umum agent.

Jika dokumentasi terbaru bertentangan dengan schema production, jangan langsung mengubah production. Catat selisihnya, jelaskan dampaknya, dan siapkan opsi penyesuaian yang aman.

Jika dua dokumen terbaru saling bertentangan, jangan memilih secara diam-diam. Utamakan perilaku production yang dapat diverifikasi untuk menjaga data, lalu laporkan konflik spesifik beserta pilihan yang diperlukan.

## 2.4 Perlindungan Credential Saat Membaca Dokumentasi

- Jangan menampilkan isi rahasia `.env`, credential, token, atau private key di output agent.
- Boleh memeriksa nama environment variable dan keberadaannya, tetapi jangan mencetak nilainya.
- Jika dokumentasi berisi secret yang tidak sengaja tertulis, jangan menyalinnya ke kode, log, laporan, atau `AGENT.md`.
- Jika ditemukan indikasi secret terpapar di dokumentasi, beri tahu pengguna secara aman tanpa mengulang nilai secret.
- `.env` atau file credential lokal tidak boleh dimasukkan ke version control.

## 2.5 Dokumentasi sebagai Panduan, Bukan Alasan Menyalin Buta

- Dokumentasi menjadi acuan spesifikasi, tetapi agent tetap harus mengecek apakah endpoint, RPC, kolom, package, atau aset benar-benar tersedia.
- Jangan membuat model Dart hanya berdasarkan nama kolom yang belum diverifikasi.
- Jangan menganggap file SQL dalam dokumentasi sudah pernah dijalankan.
- Jangan mengeksekusi seluruh SQL dokumentasi secara otomatis.
- Jangan mengubah file dokumentasi yang disediakan pengguna kecuali diminta.
- Bila implementasi ternyata berbeda dari dokumentasi, laporkan perbedaannya sebelum mengubah kontrak.

---

# 3. Aturan Kerja Agent dan Perlindungan Proyek

## 3.1 Prinsip Utama

Agent bekerja dengan prinsip:

- **Existing-first:** lanjutkan sistem yang sudah dibangun; jangan mengulang pekerjaan.
- **Production-safe:** utamakan keselamatan data dan layanan production.
- **Compatibility-first:** mobile harus mengikuti kontrak backend dan ledger yang sudah digunakan Web.
- **Documentation-first:** baca `documentation/` sebelum implementasi.
- **Single source of truth:** Supabase/backend production adalah sumber data utama.
- **Modular:** pisahkan core, data, dan fitur aplikasi.
- **Secure-by-default:** tidak ada secret backend di aplikasi mobile.
- **Phase-based:** satu fase per giliran kecuali pengguna secara eksplisit meminta lebih.

## 3.2 Audit Sebelum Implementasi

Sebelum mengubah kode:

1. Baca `AGENT.md` dan dokumentasi relevan pada `documentation/`.
2. Periksa struktur repository Flutter.
3. Periksa `pubspec.yaml`, `pubspec.lock`, Flutter SDK, Dart SDK, dan struktur platform Android/iOS.
4. Periksa route, state management, model, provider, service, dan widget yang sudah ada.
5. Periksa konfigurasi Supabase dan cara aplikasi Web saat ini mengakses backend.
6. Periksa dokumentasi dan kontrak endpoint Vercel yang akan dipakai.
7. Periksa aset logo dan identitas visual yang disediakan.
8. Periksa apakah fitur yang diminta sudah ada sebagian atau seluruhnya.
9. Tandai setiap requirement sebagai `sudah ada`, `perlu penyesuaian`, `belum ada`, atau `belum dapat diverifikasi`.

Jangan mengubah file sebelum audit yang relevan selesai.

## 3.3 Satu Fase per Giliran

- Kerjakan satu fase roadmap per giliran.
- Setelah fase selesai, berhenti dan laporkan hasilnya.
- Jangan otomatis mengerjakan fase selanjutnya.
- Jangan menambahkan fitur di luar fase karena dianggap mudah.
- Bila pengguna meminta beberapa fase sekaligus secara eksplisit, ikuti permintaan terbaru tersebut.
- Jika ada blocker yang tidak memengaruhi keselamatan data, selesaikan bagian fase yang dapat dikerjakan dan laporkan sisanya.

## 3.4 Jangan Mengulang Implementasi Web atau Backend

- Jangan membuat ulang website.
- Jangan membuat project Supabase baru.
- Jangan membuat tabel keuangan inti baru.
- Jangan mengganti nama tabel/kolom production agar cocok dengan Dart model.
- Jangan membuat ulang RPC, trigger, atau policy yang sudah aktif.
- Jangan membuat ulang endpoint jika endpoint ekuivalen sudah tersedia.
- Jangan mengganti kontrak backend hanya karena pola implementasi Flutter berbeda.
- Jangan melakukan migrasi data ke struktur baru tanpa kebutuhan dan persetujuan.
- Jika backend perlu penyesuaian, audit terlebih dahulu dan utamakan perubahan kompatibel yang tidak memutus Web.

## 3.5 Persetujuan Eksplisit untuk Operasi Berisiko

Minta persetujuan pengguna sebelum:

- Menjalankan SQL migration ke production.
- Mengubah data transaksi, saldo, akun, pinjaman, audit, atau tagihan existing.
- Menghapus tabel, kolom, constraint, trigger, RPC, policy, index, atau data.
- Mengubah perhitungan saldo atau aturan pinjaman.
- Memperlonggar RLS atau mekanisme autentikasi.
- Mengganti endpoint production, credential, domain, atau konfigurasi Auth.
- Mengubah behavior backend yang digunakan Web.
- Mengganti dependency inti atau arsitektur proyek secara luas.
- Melakukan publikasi ke Play Store/App Store atau distribusi production.

Agent boleh membuat migration file, query inspeksi, test, dan rencana rollback. Membuat file SQL tidak berarti migration telah dijalankan.

## 3.6 Standar Implementasi

- Gunakan null-safety Dart.
- Pisahkan UI, state, model, repository, dan service.
- Hindari file atau widget raksasa yang mengerjakan banyak tanggung jawab.
- Gunakan Riverpod untuk state sesuai pola proyek.
- Gunakan GoRouter untuk navigasi dan proteksi auth.
- Gunakan model typed untuk data penting; jangan menyebarkan `dynamic` tanpa kebutuhan.
- Tangani loading, empty, error, success, offline, dan retry state.
- Cegah double submit pada mutasi.
- Validasi input di UI untuk kenyamanan, tetapi jangan menganggap validasi UI sebagai keamanan.
- Jangan menggunakan data dummy sebagai data production.
- Jangan membuat tombol atau menu tanpa aksi yang jelas.
- Jangan membungkus error backend menjadi pesan sukses palsu.
- Hindari `print()` untuk token, data keuangan sensitif, atau response pribadi.

## 3.7 Laporan Akhir Fase

Setiap laporan akhir fase harus menjelaskan:

1. Fase yang diselesaikan.
2. Dokumen dalam `documentation/` yang menjadi acuan.
3. Status requirement sebelum perubahan.
4. File yang dibuat atau diubah.
5. Ringkasan implementasi.
6. Package baru/yang diubah beserta alasannya.
7. SQL yang disiapkan (jika ada), statusnya, dan apakah belum dijalankan.
8. Test/analyzer/build yang benar-benar dijalankan beserta hasilnya.
9. Hal yang belum dapat diverifikasi.
10. Risiko atau langkah manual yang masih dibutuhkan.
11. Penegasan bahwa agent berhenti pada fase yang diminta.

---

# 4. Arsitektur Aplikasi dan Integrasi Backend

## 4.1 Prinsip Arsitektur

Aplikasi Flutter adalah klien native untuk backend yang sama dengan versi Web. Jangan mengimplementasikan business logic keuangan utama secara terpisah di perangkat.

Arsitektur tingkat tinggi:

```text
Android / iOS (Flutter)
        |
        +-- Supabase Auth (login dan session)
        |
        +-- Supabase PostgreSQL (query sesuai RLS)
        |
        +-- Supabase RPC (operasi atomik/business operation)
        |
        +-- Vercel Serverless Function (AI Scan Struk dan endpoint lain yang memang ditetapkan kontrak)
        |
        +-- Native Device APIs (kamera, galeri, kalender, notifikasi, file/PDF)
```

## 4.2 Strategi Akses Backend

Gunakan pendekatan hybrid sesuai kontrak backend production dan dokumentasi terbaru:

1. **Supabase Auth:** gunakan `supabase_flutter` untuk login email/password, pemulihan/refresh session, sign out, dan pemeriksaan status autentikasi.
2. **Query tabel:** gunakan Supabase client langsung untuk tabel yang memang diizinkan diakses client dan dilindungi RLS, sesuai dokumentasi proyek.
3. **RPC:** panggil RPC yang sudah ada untuk operasi bisnis atomik dan perhitungan saldo, misalnya `get_dashboard_overview`, `get_account_balances`, `get_finance_overview`, `finance_create_account`, fungsi finance loan, dan `pay_subscription_bill` jika signature-nya tersedia dan sesuai dokumentasi.
4. **Vercel Functions:** gunakan endpoint server untuk AI Scan Struk dan fungsi lain yang menurut kontrak wajib diproses di server.
5. **Unified API jika sudah menjadi kontrak production:** apabila dokumentasi terbaru dan implementasi production menetapkan endpoint `/api/v1/*` sebagai jalur wajib untuk operasi tertentu, Flutter harus memakai endpoint tersebut. Jangan melewatinya dengan query langsung ke tabel.
6. **Tidak membuat backend paralel:** jangan membuat endpoint baru, RPC baru, atau aturan bisnis baru hanya untuk memudahkan Flutter jika operasi ekuivalen sudah tersedia.

**Aturan penyelesaian konflik:** dokumentasi `documentation/` dan implementasi production menentukan jalur yang benar. Instruksi hybrid direct-Supabase di atas adalah pola umum aplikasi Flutter, bukan izin untuk mengabaikan unified API yang sudah ditetapkan dan digunakan production.

## 4.3 Autentikasi dan Konteks User

- Aplikasi adalah single-user, tetapi setiap query tetap wajib aman berdasarkan identitas session.
- Tidak ada register/sign up publik.
- Gunakan `auth.uid()` melalui session/RLS pada operasi yang menggunakan Supabase Auth.
- Jangan menerima `user_id` dari input pengguna untuk menentukan pemilik data.
- Jangan menaruh service role key di aplikasi Flutter.
- Jangan menganggap route yang tersembunyi sebagai proteksi keamanan; semua proteksi data tetap dilakukan backend/RLS.
- Session harus tetap valid setelah app ditutup/dibuka kembali sesuai mekanisme resmi `supabase_flutter`.
- Jika session kedaluwarsa, arahkan pengguna kembali ke login dengan pesan yang jelas.

## 4.4 AI Scan Struk

- Flutter mengirim gambar yang telah dikompresi ke Vercel endpoint sesuai path dan kontrak terbaru di `documentation/`.
- Sertakan `Authorization: Bearer <session.accessToken>` bila diwajibkan kontrak.
- `GEMINI_API_KEY` hanya berada di environment server Vercel.
- Jangan memanggil Gemini langsung dari aplikasi Flutter.
- Hasil AI selalu masuk ke layar koreksi terlebih dahulu sebelum disimpan ke ledger.

## 4.5 Mobile API Key dan Feed Kalender

- Jika dokumentasi production menetapkan Mobile API Key untuk widget atau klien eksternal, ikuti mekanisme tersebut sesuai kontrak.
- Mobile API Key bukan pengganti login utama aplikasi native jika login Supabase telah menjadi alur resmi.
- Jangan menanamkan Mobile API Key permanen di binary Flutter.
- Raw API Key tidak boleh disimpan atau dicetak di log.
- Jika API Key hanya diperuntukkan bagi widget/klien eksternal, jangan membuat atau menggunakan key tersebut sebagai credential statis aplikasi utama.
- Feed `.ics` dan token privat harus mengikuti kontrak dan mekanisme revoke/rotate yang sudah ada.

---

# 5. Teknologi dan Package Flutter

Gunakan package berikut sebagai daftar yang disetujui secara fungsional. Sebelum menambahkannya, periksa `pubspec.yaml` dan `pubspec.lock`; jangan menginstal ulang package yang sudah ada.

| Area | Package | Kegunaan |
|---|---|---|
| Backend dan Auth | `supabase_flutter` | Session Supabase, query RLS, RPC |
| State Management | `flutter_riverpod` | State reaktif dan dependency injection |
| Routing | `go_router` | Navigasi, redirect auth, deep link bila diperlukan |
| HTTP Client | `dio` | Request Vercel, interceptor token, handler error |
| Kamera/Galeri | `image_picker` | Mengambil atau memilih foto struk |
| Kompresi Gambar | `flutter_image_compress` | Resize dan kompresi foto sebelum upload |
| Kalender Perangkat | `device_calendar` | Membaca/menulis event kalender perangkat sesuai izin |
| Notifikasi Lokal | `flutter_local_notifications` | Alarm/reminder lokal |
| Zona Waktu | `timezone` | Penjadwalan berdasarkan zona waktu yang benar |
| PDF | `pdf` | Membuat dokumen PDF |
| Preview/Print | `printing` | Preview dan print PDF |
| Share | `share_plus` | Membagikan file PDF |
| Format | `intl` | Format Rupiah, tanggal, dan lokal `id_ID` |
| Font | `google_fonts` | Tipografi bila asset/font yang dipakai sesuai desain |
| Ikon | `lucide_icons_flutter` | Ikon UI konsisten |
| Preferensi Lokal | `shared_preferences` | Preferensi UI non-rahasia dan timestamp lock scanner |
| Launcher Icon | `flutter_launcher_icons` | Generate ikon Android/iOS dari logo resmi |

Aturan package:

- Versi package harus kompatibel dengan Flutter/Dart dan platform SDK yang ada di repository.
- Jangan memaksakan versi lama dari contoh dokumen jika tidak kompatibel dengan lockfile existing.
- Jangan menambahkan package alternatif untuk fungsi yang telah tersedia di dependency existing.
- Jalankan `flutter pub get` setelah perubahan dependency dan review perubahan lockfile.
- Hindari package yang tidak terawat atau membutuhkan permission berlebihan.
- Jika API package berubah, ikuti dokumentasi package yang cocok dengan versi terpasang.

## 5.1 Standar Optimasi Ukuran Aplikasi dan Performa

Optimasi ukuran binary, waktu startup, penggunaan memori, konsumsi jaringan, dan kelancaran UI merupakan bagian dari implementasi setiap fase—bukan pekerjaan kosmetik menjelang rilis. Optimasi harus berbasis pengukuran dan tidak boleh mengurangi akurasi ledger, keamanan, aksesibilitas, atau keterbacaan antarmuka.

### A. Prinsip Umum

1. **Measure before optimize:** catat baseline ukuran build dan performa sebelum melakukan optimasi besar. Jangan menyatakan aplikasi lebih ringan/cepat tanpa hasil pengukuran yang dapat dibandingkan.
2. **Optimize real bottlenecks:** prioritaskan temuan profiler, DevTools, ukuran asset, dependency tree, dan network trace. Hindari micro-optimization yang tidak memberi manfaat terukur.
3. **No premature complexity:** jangan menambahkan cache layer, isolate, state management tambahan, code generation, atau package optimasi jika masalahnya belum terbukti.
4. **No feature regression:** optimasi tidak boleh mengubah rumus saldo, urutan transaksi, hasil audit, aturan pinjaman, alur pembayaran, atau validasi backend.
5. **Keep changes reviewable:** lakukan optimasi kecil dan terukur. Catat perubahan, dampak, serta hasil sebelum/sesudah.

### B. Optimasi Ukuran Binary dan Dependency

- Periksa `pubspec.yaml`, `pubspec.lock`, dan dependency tree sebelum menambah package.
- Hindari package yang tumpang tindih dengan fungsi package existing.
- Pilih package yang benar-benar dibutuhkan; pertimbangkan ukuran transitive dependency, plugin native, permission, maintenance, dan dukungan Android/iOS.
- Jangan menambahkan SDK besar hanya untuk satu fungsi kecil jika implementasi yang sudah tersedia cukup.
- Hapus dependency yang terbukti tidak digunakan hanya setelah pencarian seluruh import, konfigurasi native, asset, generated code, dan pengujian.
- Jangan menjalankan perintah penghapusan dependency secara massal tanpa meninjau dampak ke platform Android dan iOS.
- Hindari memasukkan asset development, screenshot, sample data, file backup, file PSD/AI, dan dokumen yang tidak dipakai ke bundle aplikasi.
- Pastikan folder `documentation/`, file SQL, file `.env`, credential, test fixture besar, dan artefak build tidak ikut dikemas sebagai asset aplikasi.
- Jangan memasukkan seluruh direktori asset secara otomatis jika hanya beberapa file yang digunakan.
- Gunakan ikon vektor atau ikon dari package yang sudah ada untuk ikon UI sederhana; hindari gambar PNG berukuran besar untuk ikon kecil.
- Bila menggunakan font lokal, sertakan hanya keluarga dan weight yang benar-benar dipakai. Hindari menyertakan banyak variasi font tanpa kebutuhan desain.
- Jangan mengunduh font atau asset penting dari jaringan pada setiap startup. Pastikan tersedia fallback yang baik ketika offline.
- Pertahankan kualitas logo dan aset identitas resmi. Jangan mengompres atau mengubah logo sampai kualitas visualnya rusak.

### C. Optimasi Gambar dan Media

- Gunakan dimensi gambar yang mendekati ukuran tampil aktual; jangan memuat gambar resolusi sangat besar untuk thumbnail kecil.
- Pilih format sesuai kebutuhan: JPEG/WebP untuk foto bila kompatibel, PNG untuk transparansi atau grafis yang memerlukan lossless, serta SVG/vector untuk ilustrasi sederhana bila package mendukung dengan aman.
- Kompres foto struk sebelum upload sesuai kontrak backend (maksimum lebar 900 px dan kualitas JPEG sekitar 75% atau nilai yang ditetapkan dokumentasi).
- Jangan menyimpan base64 gambar dalam state jangka panjang atau log.
- Lepaskan referensi file/temporary image setelah proses selesai.
- Untuk daftar yang memuat banyak gambar, gunakan ukuran thumbnail dan lazy loading bila sesuai.
- Jangan mengompres berulang kali file yang sama karena dapat menurunkan kualitas tanpa mengurangi ukuran secara berarti.

### D. Optimasi Startup dan Inisialisasi

- Inisialisasi hanya layanan yang diperlukan untuk menampilkan layar pertama.
- Hindari menjalankan banyak query, parsing besar, pemrosesan gambar, atau inisialisasi plugin native secara sinkron sebelum `runApp()`.
- Jalankan `WidgetsFlutterBinding.ensureInitialized()` dan inisialisasi wajib secara terukur; jangan memasukkan semua inisialisasi opsional ke startup path.
- Inisialisasi kalender, notifikasi, PDF, dan fitur berat saat benar-benar diperlukan atau saat fase fitur tersebut diaktifkan.
- Jangan melakukan request dashboard berulang ketika aplikasi baru dibuka jika satu request resmi sudah mencakup seluruh widget dashboard.
- Tampilkan shell/loading state yang ringan jika autentikasi atau data awal masih dimuat.
- Hindari splash screen buatan yang hanya menunggu durasi tetap; lanjutkan segera setelah bootstrap yang benar-benar diperlukan selesai.
- Jangan menunda validasi session atau menampilkan data privat sebelum autentikasi selesai demi mempercepat tampilan.

### E. Optimasi Widget dan Rendering

- Gunakan `const` constructor pada widget/objek immutable ketika memungkinkan.
- Pecah widget besar menjadi komponen kecil berdasarkan tanggung jawab dan area rebuild, bukan sekadar memecah setiap baris menjadi widget baru.
- Hindari menjalankan operasi mahal, parsing besar, sorting berat, formatting massal, atau query di dalam `build()`.
- Jangan membuat object/controller/listener baru pada setiap rebuild jika dapat disimpan pada lifecycle yang tepat.
- Gunakan `ListView.builder`, `GridView.builder`, atau sliver untuk daftar panjang; jangan membangun seluruh transaksi sekaligus ke widget tree.
- Terapkan pagination atau incremental loading pada riwayat transaksi bila data besar dan API mendukungnya. Jangan mengambil seluruh histori tanpa batas.
- Gunakan key yang stabil pada daftar dinamis agar state item tidak tertukar.
- Hindari nested scroll view yang tidak diperlukan, layout bersarang berlebihan, clipping/shadow berat dalam jumlah besar, dan animasi dekoratif yang selalu berjalan.
- Hormati `MediaQuery` dan ukuran teks pengguna; jangan mengorbankan aksesibilitas demi layout lebih cepat.
- Animasi harus singkat dan seperlunya. Hindari animasi yang terus berjalan ketika widget tidak terlihat.
- Untuk perangkat 60 Hz, usahakan pekerjaan UI dan raster selesai dalam anggaran sekitar 16,7 ms per frame; pada layar refresh rate lebih tinggi, sesuaikan dengan frame budget perangkat. Gunakan Profile mode/DevTools untuk mengukurnya.

### F. Optimasi Riverpod dan State

- Letakkan provider pada scope fitur yang tepat; jangan membuat satu provider global yang memuat seluruh data aplikasi.
- Gunakan `select` atau pemisahan provider agar perubahan satu nilai tidak membangun ulang seluruh halaman.
- Jangan membuat provider yang memanggil backend pada setiap rebuild tanpa cache/invalidation policy yang jelas.
- Gunakan `autoDispose` untuk state sementara yang tidak perlu bertahan, dan pertahankan state yang memang harus lintas tab sesuai kebutuhan pengguna.
- Hindari invalidasi semua provider setelah mutasi jika hanya sebagian data yang berubah.
- Setelah transaksi berhasil, perbarui/invalidate data terkait secara terarah dan ambil saldo resmi dari backend.
- Jangan menyimpan derived state yang mudah dihitung jika hal itu berisiko menjadi stale atau berbeda dari sumber data.
- Hindari state ganda untuk satu nilai yang sama di beberapa provider/widget.

### G. Optimasi Network dan Konsumsi Data

- Hindari request duplikat untuk data yang sama dalam satu siklus layar.
- Gunakan satu endpoint/RPC agregat jika kontrak memang menyediakannya, misalnya dashboard overview; jangan menggantinya dengan banyak request kecil tanpa alasan.
- Batasi kolom yang diambil sesuai kebutuhan UI; hindari mengambil payload besar yang tidak digunakan.
- Terapkan pagination, filter tanggal, dan filter akun di server bila API mendukungnya.
- Atur timeout yang masuk akal dan tampilkan retry yang disengaja; jangan membuat retry loop tanpa batas.
- Jangan retry otomatis untuk operasi mutasi yang belum idempotent karena dapat membuat transaksi/pembayaran ganda.
- Debounce pencarian dan filter yang memicu request.
- Batalkan request lama jika pengguna mengganti filter/halaman dan response lama tidak lagi relevan, bila HTTP client mendukungnya.
- Cache hanya data yang aman dan memiliki aturan invalidasi jelas. Cache tidak boleh menjadi sumber saldo resmi atau menggantikan validasi server.
- Tampilkan data stale dengan penanda yang jelas jika strategi stale-while-revalidate dipakai; jangan menampilkan data lama seolah-olah baru.
- Hindari polling agresif. Gunakan refresh manual, lifecycle-aware refresh, atau mekanisme realtime resmi jika benar-benar dibutuhkan.

### H. Optimasi Memori, Lifecycle, dan Operasi Berat

- Selalu dispose `TextEditingController`, `FocusNode`, `ScrollController`, `AnimationController`, `StreamSubscription`, dan resource lain sesuai lifecycle.
- Hentikan timer/countdown ketika widget tidak aktif atau sudah dispose, lalu sinkronkan ulang dengan timestamp saat kembali aktif.
- Jangan menyimpan seluruh foto, dokumen PDF, atau riwayat transaksi dalam memori lebih lama dari kebutuhan.
- Untuk proses CPU-intensif (misalnya parsing/transformasi data besar), pertimbangkan `Isolate`/`compute` hanya setelah profiler menunjukkan pekerjaan tersebut menghambat UI.
- Jangan memindahkan operasi kecil ke isolate jika overhead komunikasi justru lebih besar.
- Pastikan proses async memeriksa `mounted` atau menggunakan pola lifecycle aman sebelum mengubah state setelah `await`.
- Tangani app pause/resume: refresh data yang memang stale, sinkronkan countdown dari timestamp, dan jangan menggandakan listener/notifikasi.
- Hindari memory leak dari listener global, stream, timer, dan callback native.

### I. Build Release dan Analisis Ukuran

- Ukur ukuran hasil build release, bukan hanya debug build.
- Gunakan mode release untuk pengukuran performa; debug mode bukan representasi performa final.
- Untuk Android, periksa ukuran AAB/APK dan gunakan fitur analisis ukuran Flutter/Android yang kompatibel dengan versi SDK terpasang.
- Jika mendistribusikan APK langsung, evaluasi split per ABI agar pengguna tidak mengunduh native library untuk arsitektur yang tidak dipakai. Untuk distribusi Play Store, evaluasi Android App Bundle sesuai pipeline rilis.
- Untuk iOS, periksa ukuran archive/IPA dan asset/resource yang ikut dikemas menggunakan tooling Xcode yang tersedia.
- Pertimbangkan obfuscation dan pemisahan debug symbols hanya pada release sesuai pipeline; simpan symbol/mapping secara aman agar crash dapat dianalisis. Jangan mengaktifkan opsi ini tanpa memahami dampaknya.
- Jangan menghapus symbol atau file yang diperlukan untuk crash reporting dan diagnostik.
- Simpan catatan ukuran build per versi agar regresi ukuran terlihat.
- Jangan menetapkan angka batas ukuran universal sebelum baseline dan target distribusi disepakati. Jika ukuran melonjak signifikan, cari penyebabnya dan laporkan sebelum menyatakan rilis siap.

### J. Larangan Optimasi yang Merusak

- Dilarang mengurangi akurasi nominal, presisi waktu, atau validasi untuk mempercepat aplikasi.
- Dilarang memindahkan secret atau business logic sensitif ke client demi mengurangi request.
- Dilarang mematikan RLS, TLS validation, atau security checks untuk mengurangi latency.
- Dilarang menyimpan data finansial sensitif secara permanen di cache lokal tanpa kebutuhan dan proteksi yang jelas.
- Dilarang menghapus fitur, aksesibilitas, atau state error/loading hanya untuk mengurangi ukuran kode.
- Dilarang menambah package optimasi tanpa alasan dan bukti kebutuhan.

---

# 6. Struktur Direktori Feature-First

Struktur target berikut merupakan pedoman. Bila proyek sudah memiliki struktur yang berfungsi, adaptasikan secara bertahap dan jangan memindahkan semua file secara massal.

```text
project-root/
├── AGENT.md
├── documentation/                  # Panduan PRD, ERD, SQL, API, UI, dan catatan proyek
├── assets/
│   ├── images/
│   │   └── logo.png                # Logo resmi, gunakan aset existing yang benar
│   └── fonts/                      # Font lokal bila disediakan
├── android/
├── ios/
├── lib/
│   ├── core/
│   │   ├── config/
│   │   │   ├── env_config.dart
│   │   │   └── supabase_config.dart
│   │   ├── constants/
│   │   │   └── app_constants.dart
│   │   ├── network/
│   │   │   ├── api_client.dart
│   │   │   └── api_endpoints.dart
│   │   ├── routing/
│   │   │   └── app_router.dart
│   │   ├── theme/
│   │   │   └── app_theme.dart
│   │   └── utils/
│   │       ├── currency_formatter.dart
│   │       ├── date_wib_formatter.dart
│   │       └── image_compressor.dart
│   ├── data/
│   │   ├── models/
│   │   ├── repositories/
│   │   └── services/
│   │       ├── supabase_service.dart
│   │       ├── receipt_api_service.dart
│   │       ├── local_notification_service.dart
│   │       └── device_calendar_service.dart
│   ├── features/
│   │   ├── auth/
│   │   │   ├── providers/
│   │   │   └── presentation/
│   │   │       └── login_screen.dart
│   │   ├── dashboard/
│   │   │   ├── providers/
│   │   │   └── presentation/
│   │   │       ├── dashboard_screen.dart
│   │   │       └── widgets/
│   │   ├── finance/
│   │   │   ├── models/
│   │   │   ├── providers/
│   │   │   ├── repositories/
│   │   │   ├── services/
│   │   │   ├── utils/
│   │   │   └── presentation/
│   │   │       ├── finance_screen.dart
│   │   │       ├── widgets/
│   │   │       └── sheets/
│   │   └── agenda/
│   │       ├── providers/
│   │       ├── repositories/
│   │       └── presentation/
│   │           ├── agenda_screen.dart
│   │           ├── widgets/
│   │           └── sheets/
│   └── main.dart
├── test/
├── pubspec.yaml
└── .gitignore
```

Tanggung jawab:

- `core/`: konfigurasi, tema, routing, konstanta, dan helper umum.
- `data/`: model bersama, adapter backend, repository, serta layanan native.
- `features/auth/`: login dan session state.
- `features/dashboard/`: ringkasan lintas modul.
- `features/finance/`: ledger, akun, pinjaman, tagihan, audit, scanner, dan PDF.
- `features/agenda/`: kalender, jadwal, dan To-Do.

Jangan memasukkan aturan bisnis keuangan ke dalam widget presentasi. Widget hanya menangani interaksi dan tampilan; repository/provider/service mengelola state dan akses data.

---

# 7. Identitas Visual, Tema, dan Ergonomi Mobile

## 7.1 Light-Only Theme

Seluruh aplikasi wajib menggunakan tema terang.

- Tetapkan `themeMode: ThemeMode.light` pada konfigurasi aplikasi.
- Jangan membuat dark theme.
- Jangan menambahkan toggle tema.
- Jangan otomatis mengikuti dark mode sistem.

## 7.2 Palet Warna

| Peran | Warna |
|---|---|
| Latar utama | `#F8FAFC` (Slate 50) |
| Permukaan kartu/sheet | `#FFFFFF` (White) |
| Aksen utama | `#0EA5E9` (Sky 500) |
| Active/pressed | `#0284C7` (Sky 600) |
| Highlight | `#F0F9FF` (Sky 50) |
| Border highlight | `#BAE6FD` (Sky 200) |
| Teks utama | `#0F172A` (Slate 900) |
| Teks sekunder | `#64748B` (Slate 500) |
| Border umum | `#E2E8F0` (Slate 200) |
| Pemasukan/tugas selesai | `#059669` (Emerald 600) |
| Pengeluaran/tagihan terlambat/prioritas tinggi | `#E11D48` (Rose 600) |
| Penyesuaian/peringatan jatuh tempo/tugas tertunda | `#D97706` (Amber 600) |

Jika dokumentasi desain memiliki token warna yang lebih baru, verifikasi dan gunakan token terbaru tanpa mengubah identitas light-only.

## 7.3 Prinsip UI Mobile

- Tampilan bersih, ringan, dan mudah dipahami.
- Gunakan `SafeArea` dan hormati status bar/navigation bar sistem.
- Hindari ukuran tetap yang menyebabkan overflow pada layar kecil.
- Gunakan scroll untuk konten panjang.
- Gunakan bottom sheet atau modal yang sesuai untuk form dan konfirmasi.
- Untuk form panjang, gunakan sheet yang dapat digulir dan tombol aksi yang mudah dijangkau.
- Hindari menumpuk terlalu banyak kartu dan dekorasi.
- Nominal saldo harus memiliki hierarki visual jelas.
- Semua label dan pesan menggunakan Bahasa Indonesia yang ringkas.

## 7.4 Navigasi Utama

Setelah login berhasil, tampilkan Dashboard Utama. Navigasi utama menggunakan tiga tab:

1. Dashboard.
2. Keuangan.
3. Agenda.

Bottom Navigation Bar harus mempertahankan tab aktif ketika pengguna berpindah halaman sesuai pola router/state yang dipilih. Detail route internal dapat disesuaikan, tetapi jangan mengubah urutan dan nama modul tanpa alasan.

## 7.5 Ergonomi dan Aksesibilitas

- Target sentuh harus cukup besar dan tidak berhimpitan.
- Input memiliki label dan hint yang jelas.
- Error harus muncul dekat field terkait bila memungkinkan.
- Ikon tanpa teks harus memiliki semantic label.
- Kontras teks dan background harus memadai.
- Jangan hanya menggunakan warna untuk menyampaikan status; sertakan teks atau ikon.
- Perhatikan keyboard, safe area, text scaling, dan ukuran layar.
- Pastikan dialog/sheet tidak tertutup keyboard.
- Uji tampilan pada perangkat kecil dan besar.

---

# 8. Format Data, Rupiah, dan Zona Waktu

## 8.1 Rupiah

- Mata uang utama adalah IDR.
- Nominal database menggunakan integer `BIGINT` satuan Rupiah penuh.
- Di Dart gunakan `int` untuk nominal yang berada dalam batas aman runtime.
- Jangan menggunakan `double` untuk menghitung uang.
- Tampilkan menggunakan locale `id_ID`, contoh `Rp 45.000`.
- Input nominal harus menolak kosong, negatif untuk income/expense, pecahan, dan nilai tidak valid.
- `adjustment` boleh positif atau negatif sesuai selisih.
- Pastikan konversi `BIGINT` dari JSON tidak kehilangan presisi. Jika skala nilai berpotensi melebihi integer aman platform, gunakan parsing dan representasi yang aman; jangan mengubah nominal menjadi floating point.

## 8.2 Zona Waktu WIB

Zona waktu bisnis wajib `Asia/Jakarta` (WIB, UTC+07:00).

- Inisialisasi timezone secara eksplisit untuk notifikasi dan kalkulasi waktu.
- Jangan menggunakan zona waktu perangkat sebagai satu-satunya sumber aturan bisnis.
- Timestamp database `TIMESTAMPTZ` harus dikonversi ke WIB saat ditampilkan.
- Kolom `DATE` harus diperlakukan sebagai tanggal kalender, bukan timestamp UTC.
- Format tampilan 24 jam, misalnya `24 Des 2026, 18:25`.
- Jangan menggeser tanggal hanya karena parsing string `YYYY-MM-DD` menjadi UTC.
- Konversi `DateTime` lokal menjadi ISO timestamp sesuai zona waktu dan kontrak backend.

## 8.3 Kalender dan Batas Periode

- Hari dimulai pukul 00.00 WIB.
- Untuk query rentang timestamp gunakan batas awal inklusif dan akhir eksklusif.
- Filter custom date range yang tanggal akhirnya inklusif harus dikonversi ke awal hari berikutnya sebagai batas eksklusif.
- Gunakan formatter/helper tunggal untuk tanggal, waktu, dan rentang tanggal.
- Uji pergantian bulan, tahun, akhir bulan, dan daylight/timezone behavior platform.

---

# 9. Model Data dan Aturan Ledger

## 9.1 Prinsip Ledger Existing

Backend menggunakan satu buku besar `public.transactions` yang terhubung ke `finance_accounts` dan `finance_loans`.

- Jangan membuat ledger lokal baru.
- Jangan menyimpan nilai saldo mandiri sebagai sumber kebenaran di Flutter.
- Saldo akun dan total saldo diambil dari RPC/sumber resmi backend yang telah diverifikasi.
- Setiap transaksi yang memengaruhi saldo harus terhubung ke akun yang tepat.
- Transfer internal harus mengurangi akun sumber dan menambah akun tujuan dengan jumlah yang sama.
- Trigger existing untuk mencegah saldo akun minus harus tetap berlaku.
- Model Dart hanya merepresentasikan data; ia tidak boleh mengubah aturan saldo server.

## 9.2 Sembilan Tipe Mutasi

Ikuti enum dan aturan yang didefinisikan di dokumentasi serta schema production. Target tipe dari ERD:

| `type` | Makna | Tanda `amount` |
|---|---|---|
| `income` | Pemasukan | Positif |
| `expense` | Pengeluaran | Positif |
| `adjustment` | Penyesuaian kondisi saldo | Positif atau negatif, tidak boleh nol |
| `internal_transfer` | Transfer antar akun | Positif |
| `loan_out` | Dana keluar terkait piutang/pinjaman | Positif |
| `loan_repayment` | Pengembalian piutang kepada pengguna | Positif |
| `debt_in` | Dana hutang diterima | Positif |
| `debt_repayment` | Pembayaran hutang | Positif |
| `opening_balance` | Saldo awal akun | Positif |

Jangan mengganti enum atau makna transaksi hanya karena istilah UI mobile berbeda.

## 9.3 Efek Saldo Konseptual

- `income`: menambah saldo akun.
- `expense`: mengurangi saldo akun.
- `adjustment`: menambah/mengurangi saldo menurut tanda nominal.
- `internal_transfer`: mengurangi akun sumber dan menambah akun tujuan; total seluruh akun netral.
- `loan_out`: aturan saldo sesuai `funding_mode` dan RPC pinjaman existing.
- `loan_repayment`: penerimaan cicilan piutang mengikuti RPC existing.
- `debt_in`: penerimaan dana hutang mengikuti RPC existing.
- `debt_repayment`: pembayaran hutang mengikuti RPC existing.
- `opening_balance`: menambah saldo akun.

Untuk aturan `funding_mode = account` dan `direct_cover`, jangan menebak. Baca definisi RPC dan trigger production.

## 9.4 Sumber Perhitungan Saldo

Gunakan RPC existing seperti `get_finance_overview()` dan `get_account_balances()` jika tersedia dan sesuai dokumentasi.

Jangan memakai rumus sederhana `income - expense + adjustment` sebagai satu-satunya sumber saldo setelah multi-account ledger, transfer, pinjaman, dan saldo awal digunakan.

Transfer internal netral terhadap total saldo. Statistik pemasukan/pengeluaran periode harus mengikuti aturan bisnis Web yang sudah ada, bukan menghitung semua jenis mutasi sebagai income/expense tanpa aturan.

## 9.5 Kepemilikan Relasi

- `account_id`, `to_account_id`, dan `loan_id` harus terkait dengan user yang sedang login.
- Jangan menganggap foreign key otomatis menjamin ownership yang benar.
- Ikuti RLS, trigger, dan RPC existing.
- Jangan menonaktifkan trigger saat insert gagal.
- Jangan mengirim `user_id` buatan klien sebagai identitas tepercaya.

## 9.6 Akun Penyimpanan Dana

Empat jenis akun yang digunakan:

- `cash`
- `bank`
- `ewallet`
- `investment`

Nama akun, maksimum karakter, aturan unique, dan validasi lainnya mengikuti dokumentasi/schema production.

## 9.7 Pinjaman dan Hutang

- `receivable`: pihak lain berhutang kepada pengguna.
- `payable`: pengguna berhutang kepada pihak lain.
- Pertahankan `funding_mode` (`account` atau `direct_cover`) sesuai implementasi existing.
- Sisa pokok dihitung berdasarkan seluruh transaksi pinjaman terkait, bukan nominal pokok yang disalin ke state UI.
- Semua operasi buat, ubah, hapus, dan cicil pinjaman menggunakan RPC/operasi backend existing.
- Jangan membuat cicilan yang tidak terhubung ke `loan_id` jika kontrak mengharuskannya.

## 9.8 Kategori Baku

Gunakan daftar kategori dari dokumentasi/konstanta terbaru. Jangan menduplikasi atau membuat daftar berbeda pada setiap screen.

Daftar baseline yang digunakan dalam rancangan:

**Pemasukan:**
- `Uang Saku`
- `Transfer`
- `Gaji / Kerja`
- `Bonus / Hadiah`
- `Lainnya`

**Pengeluaran:**
- `Makanan & Minuman`
- `Transportasi`
- `Shopping`
- `Tagihan & Pulsa`
- `Hiburan`
- `Kesehatan`
- `Kebutuhan Harian`
- `Lainnya`

**Penyesuaian:**
- `Penyesuaian Kondisi Uang`

Daftar ini harus dicocokkan dengan konstanta dan constraint di `documentation/` serta production. Bila berbeda, jangan memasukkan kategori baru sebelum aturan baku terverifikasi.

---

# 10. Database Production dan Migrasi SQL Non-Destruktif

## 10.1 Database Tidak Boleh Dibangun Ulang

Database Supabase production yang digunakan Website adalah sumber data bersama untuk aplikasi Flutter.

Tabel inti existing yang wajib dipertahankan:

- `public.finance_accounts`
- `public.finance_loans`
- `public.transactions`

Tabel/fitur pendamping yang didefinisikan dokumentasi dapat meliputi:

- `public.user_settings`
- `public.monthly_audits`
- `public.ai_scan_logs`
- `public.schedules`
- `public.todos`
- `public.subscriptions`
- `public.subscription_payments`

Daftar tersebut adalah target referensi. Periksa database aktual untuk mengetahui tabel mana yang sudah ada dan kolom mana yang belum tersedia.

## 10.2 Aturan Wajib SQL Production-Safe

**Tujuan utama adalah menambah kompatibilitas tanpa mengubah atau menghilangkan data production yang sudah ada.**

Dilarang:

- `DROP TABLE`.
- `TRUNCATE`.
- `DELETE` massal.
- Drop/recreate tabel inti.
- Drop/recreate primary key atau foreign key secara buta.
- Mengganti tipe kolom yang sudah berisi data tanpa rencana migrasi dan persetujuan.
- Mengubah nilai historis transaksi secara otomatis.
- Menghapus constraint, trigger, RPC, index, atau RLS policy tanpa audit dan persetujuan.
- Menjalankan SQL dokumentasi secara keseluruhan tanpa memeriksa apakah sudah pernah diterapkan.

Diutamakan:

- `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` untuk kolom tambahan yang benar-benar diperlukan.
- `CREATE TABLE IF NOT EXISTS` untuk tabel pendamping yang belum ada.
- `CREATE INDEX IF NOT EXISTS` untuk index yang belum ada dan telah diperiksa manfaatnya.
- Tambahkan constraint secara bertahap setelah memeriksa data existing.
- Gunakan migration yang idempotent jika memungkinkan.
- Pertahankan nama, ID, relasi, dan nilai historis.

`CREATE TABLE IF NOT EXISTS` tidak memperbaiki struktur tabel yang sudah ada. Setelah perintah tersebut, tetap inspeksi kolom, tipe, constraint, FK, index, trigger, dan RLS.

## 10.3 Flutter Tidak Menjalankan Migration

- Aplikasi Flutter tidak boleh menjalankan DDL atau SQL migration.
- Jangan menaruh kredensial database/admin di aplikasi.
- Jangan membuat fitur admin database di mobile.
- Jika ditemukan kebutuhan perubahan schema, dokumentasikan kebutuhan dan siapkan file SQL terpisah hanya bila diminta.
- Migration production harus dijalankan melalui proses yang disetujui pemilik proyek, bukan otomatis ketika aplikasi dibuka.

## 10.4 Prosedur Bila Perubahan Schema Benar-Benar Diperlukan

1. Inspeksi schema aktual terlebih dahulu melalui dokumentasi, migration history, atau query read-only yang berwenang.
2. Identifikasi tabel, kolom, tipe, constraint, index, trigger, RPC, dan policy yang terkait.
3. Pastikan fitur tidak dapat diselesaikan dengan schema yang sudah ada.
4. Jelaskan mengapa perubahan diperlukan untuk Android/iOS dan dampaknya terhadap Web.
5. Buat migration file yang hanya berisi perubahan minimum dan non-destruktif.
6. Tambahkan preflight query untuk mendeteksi konflik atau data lama yang tidak sesuai.
7. Gunakan `ALTER TABLE` pada tabel existing; jangan buat ulang tabel.
8. Jika menambah constraint, periksa seluruh row lama terlebih dahulu. Jangan memaksa constraint yang dapat membuat data valid existing gagal.
9. Sertakan postflight query untuk memverifikasi hasil.
10. Sertakan langkah rollback yang tidak menghapus data pengguna. Jika rollback membutuhkan drop atau kehilangan data, tandai secara eksplisit dan minta persetujuan.
11. Jangan menjalankan migration production tanpa persetujuan eksplisit.

## 10.5 Perubahan Constraint, Trigger, RPC, dan RLS

- Periksa definisi existing terlebih dahulu.
- Jangan menggunakan `DROP CONSTRAINT IF EXISTS` sebagai pola umum untuk mengganti constraint production.
- Bila constraint perlu diperluas, rancang cara aman yang kompatibel dengan data dan aplikasi Web.
- Jangan menghapus trigger saldo.
- Jangan mengganti RPC finance existing tanpa memastikan semua caller Web tetap kompatibel.
- Jangan memperlonggar RLS demi mengatasi error client.
- Gunakan `SECURITY INVOKER` sesuai pola keamanan project kecuali dokumentasi dan kebutuhan telah diverifikasi.
- Jika fungsi `SECURITY DEFINER` memang diperlukan, batasi privilege, set `search_path` dengan aman, dan minta review.

## 10.6 Deliverable Database Bila Diperlukan

File SQL harus disertai:

- Tujuan perubahan.
- Daftar objek existing yang disentuh.
- Penjelasan kenapa operasi bersifat non-destruktif.
- Preflight query.
- Migration SQL.
- Postflight query.
- Risiko dan langkah rollback.
- Dampak terhadap Web dan aplikasi Flutter.
- Status jelas: `belum dijalankan`, `sudah diuji di lingkungan non-production`, atau `sudah diterapkan dengan bukti`.

Jangan menulis status `sudah aman di production` hanya karena SQL terlihat idempotent.

---

# 11. Authentication, Environment, dan Keamanan Mobile

## 11.1 Single-User Authentication

- Hanya login email dan password.
- Tidak ada sign up/register publik.
- Login menggunakan `Supabase.instance.client.auth.signInWithPassword()` sesuai API package terpasang.
- Session harus dipertahankan melalui mekanisme resmi Supabase Flutter.
- Sediakan sign out.
- Route dashboard dan fitur privat harus diproteksi oleh auth state.
- Jangan menganggap single-user berarti RLS boleh dimatikan.

## 11.2 Konfigurasi Environment

Gunakan konfigurasi build-time yang sesuai repository, misalnya:

```bash
flutter run --dart-define-from-file=env.json
```

Variabel yang dapat digunakan sesuai dokumentasi:

```json
{
  "SUPABASE_URL": "https://project-id.supabase.co",
  "SUPABASE_ANON_KEY": "SUPABASE_PUBLIC_ANON_KEY",
  "VERCEL_API_URL": "https://domain-production.vercel.app"
}
```

Aturan:

- `env.json` wajib masuk `.gitignore` bila berisi konfigurasi lokal.
- Sediakan `env.example.json` dengan placeholder, bukan credential nyata.
- `SUPABASE_ANON_KEY` adalah public client key dan tetap wajib dilindungi oleh RLS; ia bukan pengganti keamanan database.
- `GEMINI_API_KEY` dilarang berada di Flutter.
- `SUPABASE_SERVICE_ROLE_KEY` dilarang berada di Flutter.
- Jangan menyimpan Mobile API Key server-side sebagai konstanta dalam source code.
- Jangan menulis credential ke log atau laporan.
- Validasi URL dan key saat bootstrap; tampilkan error konfigurasi tanpa membocorkan nilainya.

## 11.3 Penyimpanan Lokal

- `shared_preferences` hanya untuk preferensi non-rahasia dan cache state UI sederhana, misalnya timestamp lock scan.
- Jangan menyimpan raw credential atau service role key.
- Jangan membuat salinan session token sendiri jika Supabase SDK sudah mengelolanya.
- Untuk data sensitif yang benar-benar harus disimpan lokal, gunakan secure storage yang disetujui dan minta persetujuan bila memerlukan dependency tambahan.
- Cache data keuangan harus diperlakukan sebagai data sensitif dan tidak boleh menjadi sumber saldo resmi.

## 11.4 Network Security

- Gunakan HTTPS untuk semua koneksi production.
- Jangan menonaktifkan validasi sertifikat TLS.
- Jangan mencetak header Authorization.
- Jangan log base64 foto struk atau data finansial penuh.
- Tangani timeout, koneksi offline, token expired, HTTP 4xx, dan HTTP 5xx secara terpisah.
- Jangan menampilkan stack trace server kepada pengguna.

---

# 12. Konfigurasi Native Android dan iOS

## 12.1 Android

Periksa konfigurasi aktual di `android/` sebelum mengubah Gradle atau Manifest.

Baseline dari spesifikasi proyek:

- `minSdk` minimal 24 jika kompatibel dengan seluruh package yang dipakai.
- `compileSdk` dan `targetSdk` harus memenuhi kebutuhan Flutter, plugin, dan ketentuan distribusi Android yang berlaku pada saat build.
- Aktifkan desugaring hanya jika dibutuhkan plugin yang terpasang.

Permission ditambahkan hanya jika fitur benar-benar memerlukannya:

- `INTERNET` untuk komunikasi backend.
- `CAMERA` jika kamera digunakan.
- Akses galeri melalui mekanisme photo picker/permission yang sesuai versi Android.
- `POST_NOTIFICATIONS` untuk notifikasi Android versi yang memerlukannya.
- Permission kalender hanya jika `device_calendar` benar-benar membaca/menulis kalender perangkat.
- `SCHEDULE_EXACT_ALARM` hanya jika kebutuhan alarm tepat waktu dan kebijakan Android mengharuskannya.
- `RECEIVE_BOOT_COMPLETED` hanya jika plugin dan kebutuhan reminder mengharuskan penjadwalan ulang setelah restart.

Jangan meminta permission yang tidak digunakan. Sertakan penjelasan penggunaan yang sesuai.

## 12.2 iOS

Periksa `ios/Runner/Info.plist`, deployment target, entitlements, dan konfigurasi CocoaPods sebelum mengubah.

Tambahkan usage description yang relevan bila fitur digunakan:

- `NSCameraUsageDescription` untuk mengambil foto struk.
- `NSPhotoLibraryUsageDescription` untuk memilih foto struk dari galeri.
- Deskripsi akses kalender yang diwajibkan versi API iOS dan package kalender yang benar-benar digunakan.
- Deskripsi notifikasi sesuai alur permintaan izin.

Aturan:

- Jangan meminta full calendar access bila akses yang lebih terbatas cukup.
- Jelaskan tujuan akses dengan Bahasa Indonesia/Inggris yang sesuai konfigurasi aplikasi.
- Jangan menambahkan permission sensitif yang tidak digunakan.
- Pastikan konfigurasi cocok dengan versi plugin yang terpasang.

## 12.3 Build Platform

- Jalankan `flutter doctor -v` bila tersedia sebelum setup platform yang belum dikonfigurasi.
- Jangan menurunkan SDK/Gradle/Xcode deployment target hanya agar build lokal lolos tanpa mengecek kompatibilitas plugin.
- Jangan mengubah bundle identifier, application ID, signing, atau provisioning tanpa persetujuan.
- Jangan menyatakan aplikasi siap dirilis jika hanya build debug yang berhasil.

---

# 13. Fitur dan Business Logic Mobile

## 13.1 Dashboard Utama (`/dashboard`)

Setelah login berhasil, tampilkan Dashboard Utama, bukan langsung ke Finance.

Dashboard menampilkan:

1. Non-Blocking Monthly Audit Banner.
2. Peringatan tagihan mendekati atau melewati jatuh tempo.
3. Uang Tersisa/Saldo Riil Total seluruh akun.
4. Pemasukan bulan ini.
5. Pengeluaran bulan ini.
6. Tombol aksi cepat `+ Catat Transaksi`.
7. Jadwal hari ini yang diurutkan berdasarkan waktu.
8. To-Do hari ini dan progress selesai.
9. Rencana besok (`H+1`).
10. Maksimal tiga tagihan terdekat dengan tombol `Bayar`.

Gunakan RPC `get_dashboard_overview()` jika tersedia dan menjadi kontrak dashboard. Jangan menghitung ulang ringkasan dengan query berbeda yang menghasilkan angka tidak konsisten.

## 13.2 Monthly Audit Banner

- Banner muncul jika `monthly_audits` belum mempunyai status untuk periode `YYYY-MM` berjalan menurut WIB.
- Banner bersifat non-blocking dan tidak boleh menghalangi penggunaan Dashboard.
- **Cek Sekarang:** membuka form Penyesuaian Kondisi Uang.
- **Nanti Saja:** menyimpan status `dismissed` ke `monthly_audits` untuk bulan tersebut.
- Status dismiss harus mengikuti backend/database agar konsisten antarperangkat, bukan hanya SharedPreferences.
- Jika audit diselesaikan, simpan status `completed` pada periode yang sama.
- Status `dismissed` bukan bukti saldo telah benar-benar diaudit.
- Jangan menganggap audit selesai hanya dengan mencari transaksi adjustment pada `transaction_date` bulan berjalan. Gunakan `monthly_audits.period_month`.

## 13.3 Finance Multi-Akun

Bagian Finance menyediakan:

- Ringkasan saldo dan metrik sesuai periode.
- Riwayat ledger.
- Filter Hari Ini, Minggu Ini, Bulan Ini (default), 1 Tahun, dan Custom Date Range jika didukung Web.
- Manajemen akun cash, bank, e-wallet, dan investment.
- Pemasukan, pengeluaran, transfer internal, dan adjustment.
- Piutang dan hutang.
- Langganan/tagihan rutin.
- AI Scan Struk.
- Export PDF.

Saldo riil total tidak boleh berubah hanya karena filter periode berganti. Metrik pemasukan/pengeluaran/penyesuaian mengikuti periode yang dipilih dan aturan kategori dari Web.

## 13.4 Pencatatan Transaksi

Form transaksi mengikuti tipe yang didukung backend:

- Pemasukan.
- Pengeluaran.
- Transfer internal.
- Penyesuaian kondisi uang.

Aturan minimum:

- Pengeluaran wajib memilih akun sumber.
- Transfer wajib memilih akun asal dan tujuan berbeda.
- Adjustment boleh positif atau negatif.
- Income/expense nominal positif.
- Kategori mengambil konstanta baku.
- Tanggal default mengikuti WIB saat ini dan dapat diubah bila Web mendukung.
- Tampilkan hasil mutasi dan saldo terbaru dari backend setelah berhasil.
- Cegah double submit.
- Jika saldo tidak cukup dan backend mengembalikan `SALDO_TIDAK_CUKUP`, tampilkan pesan yang mudah dipahami dan jangan menutupi error tersebut.

## 13.5 Penyesuaian Kondisi Uang dan Audit Akun

Alur:

1. Pengguna memilih akun yang akan diaudit.
2. Tampilkan saldo sistem akun tersebut.
3. Pengguna memasukkan uang riil pada akun itu.
4. Hitung `difference = actual_balance - system_balance`.
5. Jika `difference == 0`, simpan audit selesai tanpa membuat transaksi adjustment bernilai nol.
6. Jika `difference != 0`, catat transaksi `adjustment` untuk akun tersebut.
7. Simpan `real_balance_snapshot` jika kolom tersedia dan diwajibkan kontrak.
8. Simpan record `monthly_audits` dengan `period_month` bulan berjalan.

Checkbox opsional **"Catat ke akhir bulan lalu"**:

- Jika aktif, set `transaction_date` pada hari terakhir bulan sebelumnya pukul 23:59 WIB.
- Status audit tetap untuk periode bulan berjalan (`YYYY-MM` saat audit dilakukan).
- Jangan memundurkan `created_at` atau tanggal record `audited_at`.
- Jika schema `monthly_audits` memiliki `account_id`, simpan akun yang diaudit.
- Jika schema belum memiliki `account_id`, jangan mengasumsikan kolom itu ada; verifikasi dokumentasi dan schema aktual. Perubahan schema hanya melalui proses non-destruktif dan persetujuan.

ERD awal menetapkan satu record audit per user per bulan. Jangan mengubahnya menjadi satu audit per akun tanpa persetujuan dan pembaruan desain data.

## 13.6 Filter Periode dan Ringkasan Finance

Pilihan filter:

- Hari Ini.
- Minggu Ini.
- Bulan Ini sebagai default.
- 1 Tahun.
- Custom Date Range.

Aturan:

- Saldo riil total selalu sepanjang waktu dari ledger seluruh akun.
- Pemasukan, pengeluaran, dan penyesuaian mengikuti periode aktif.
- Transfer internal netral untuk total saldo dan tidak boleh diklasifikasikan sebagai pemasukan/pengeluaran biasa tanpa aturan eksplisit.
- Rentang tanggal ditentukan berdasarkan WIB.

## 13.7 Akun, Pinjaman, dan Hutang

- Daftar akun mengambil saldo dari sumber resmi backend.
- Pembuatan akun bersaldo awal menggunakan RPC existing seperti `finance_create_account()` bila signature sesuai.
- Pencatatan pinjaman menggunakan fungsi `finance_create_loan()` atau RPC terbaru yang terdokumentasi.
- Update/delete pinjaman mengikuti RPC existing.
- Pelunasan/cicilan harus membuat mutasi ledger yang terhubung ke pinjaman.
- Jangan menghapus transaksi pinjaman secara manual dari client.
- Tampilkan sisa pokok berdasarkan response backend.

## 13.8 AI Scan Struk

Alur wajib:

1. Pengguna memilih kamera atau galeri.
2. Aplikasi memvalidasi file gambar.
3. Kompresi gambar di perangkat.
4. Kirim gambar ke endpoint Vercel sesuai `documentation/`.
5. Sertakan Bearer token Supabase bila kontrak mewajibkan.
6. Terima data hasil ekstraksi AI.
7. Tampilkan `ReceiptReviewSheet`.
8. Pengguna mengoreksi data dan memilih akun pembayaran.
9. Hitung ulang total.
10. Setelah konfirmasi, simpan transaksi ke ledger.

**Jangan pernah menyimpan hasil scan langsung tanpa layar review.**

Data yang dapat diedit:

- Merchant/nama toko.
- Kategori.
- Tanggal transaksi.
- Akun pembayaran.
- Nama item.
- Quantity.
- Subtotal item.
- Biaya tambahan.

Format response baseline:

```json
{
  "merchant": "Indomaret Sumbersari",
  "category": "Makanan & Minuman",
  "transaction_date": "2026-12-18T19:30",
  "items": [
    { "name": "Air Mineral 600ml", "qty": 2, "price": 7000 },
    { "name": "Roti Coklat", "qty": 1, "price": 12500 }
  ],
  "adjustment_fee": 0,
  "total_amount": 19500
}
```

Dalam kontrak baseline ini, `items[].price` adalah **subtotal per baris item**, bukan harga satuan. Maka:

`total_amount = SUM(items[].price) + adjustment_fee`

Jangan mengalikan `qty * price` lagi jika `price` sudah berupa subtotal. Jika kontrak terbaru di `documentation/` menyatakan semantik berbeda, gunakan kontrak terbaru dan sesuaikan kalkulasi setelah verifikasi.

Saat menyimpan:

- `type = expense`.
- `amount` bernilai positif dan sama dengan total final.
- `account_id` berasal dari akun yang dipilih.
- `source_method = receipt_scan` jika kolom/enum tersedia.
- `items` disimpan sebagai JSONB jika kolom tersedia.
- `note` dapat berisi ringkasan item yang mudah dibaca.

Cegah double submit dan pastikan total divalidasi kembali oleh backend.

## 13.9 Penguncian AI Rate Limit

- Backend/provider adalah sumber kebenaran lock.
- Periksa log/status server jika kontrak menyediakan query/RPC/API untuk mengetahui `unlock_at`.
- Jika HTTP `429`, simpan waktu unlock ke local preferences dengan key `finance_scan_unlock_at`.
- Gunakan `SharedPreferences` untuk persistensi countdown UI setelah app dibuka ulang.
- Jangan gunakan SharedPreferences sebagai satu-satunya perlindungan rate limit.
- Tombol scan disabled selama lock aktif.
- Tampilkan ikon gembok, countdown real-time, dan jam buka kembali dalam WIB.
- Jika waktu unlock telah lewat, hapus lock lokal lalu periksa status backend saat request berikutnya.
- Jangan memperpanjang lock tanpa response backend baru.

Format response 429 baseline:

```json
{
  "error": "AI_RATE_LIMIT",
  "limitType": "PER_MINUTE",
  "unlockAt": "2026-12-18T19:45:00+07:00",
  "retryAfterSeconds": 60
}
```

Gunakan path dan struktur response aktual sesuai API contract terbaru.

## 13.10 Langganan dan Tagihan Rutin

Master tagihan berulang setidaknya memiliki:

- Nama layanan/tagihan.
- Nominal estimasi.
- Kategori expense.
- Akun default (opsional).
- Siklus mingguan, bulanan, atau tahunan.
- `next_due_date`.
- `remind_days_before` (default 3).
- Status aktif/nonaktif.
- Catatan opsional.

Status visual:

- Terjadwal: di luar jendela pengingat (Sky Blue).
- Segera jatuh tempo: masuk jendela pengingat hingga hari H (Amber).
- Terlambat: tanggal jatuh tempo telah lewat (Rose).

Tombol **Bayar Sekarang**:

- Buka konfirmasi akun pembayaran dan nominal aktual.
- Gunakan RPC `pay_subscription_bill()` atau kontrak backend terbaru.
- Operasi harus atomik: transaksi expense, log payment, dan pemajuan `next_due_date` terjadi sebagai satu transaksi database.
- Jangan membuat transaksi expense dan mengubah subscription melalui dua operasi client terpisah.
- Jika gagal, tampilkan error dan jangan menampilkan status lunas.

## 13.11 Kalender, Jadwal, dan To-Do

Agenda terdiri dari kalender bulanan terpadu, jadwal kegiatan, dan papan To-Do:

- Jadwal: all-day atau waktu spesifik.
- Kategori jadwal: Pribadi, Sekolah/Kerja, Acara/Event, Lainnya (ikuti konstanta terbaru).
- Pengingat jadwal: 15 menit, 30 menit, 1 jam, atau H-1 sesuai kontrak.
- To-Do dipisahkan menjadi Hari Ini dan Rencana Besok (`H+1`).
- Prioritas: rendah, sedang, tinggi.
- Tugas tertunda yang belum selesai dapat di-rollover sesuai `auto_rollover_todos`/`auto_rollover`.
- Simpan `rolled_over_from` untuk menjaga tanggal asal.
- Tugas selesai tidak boleh ikut rollover.
- Auto-rollover harus idempotent dan tidak membuat duplikasi setiap kali Dashboard dibuka.

Jika RPC `get_dashboard_overview()` menjalankan rollover, jangan membuat rollover duplikat di Flutter. Ikuti kontrak backend.

## 13.12 Kalender Perangkat dan Notifikasi Lokal

- Gunakan `device_calendar` untuk membuat/memperbarui event kalender perangkat jika pengguna memberi izin.
- Gunakan `flutter_local_notifications` untuk reminder lokal sesuai kebutuhan produk.
- Gunakan `timezone` dan zona `Asia/Jakarta` untuk menjadwalkan pengingat.
- Minta izin pada saat fitur dibutuhkan, bukan tanpa konteks saat first launch.
- Tangani permission ditolak/permanently denied dengan fallback dan penjelasan.
- Jangan menganggap event berhasil dibuat sebelum plugin/backend mengembalikan hasil sukses.
- Hindari duplikasi event ketika pengguna menekan tombol simpan berulang; gunakan identifier event atau mekanisme pencocokan yang didukung plugin.
- Bedakan jadwal di database Asisten Hub dengan event kalender perangkat; jelaskan status sinkronisasinya.
- Jika `.ics` feed backend juga tersedia, jangan membuat implementasi yang bertentangan. Ikuti pilihan integrasi yang didokumentasikan.

## 13.13 Export PDF

Gunakan `pdf`, `printing`, dan `share_plus`.

PDF harus:

- Ukuran A4 portrait.
- Tema Putih & Sky Blue.
- Menggunakan logo resmi jika tersedia.
- Memuat ringkasan saldo total dan saldo per akun.
- Memuat metrik periode terpilih.
- Memuat tabel transaksi multi-halaman.
- Memformat nominal Rupiah dan tanggal WIB.
- Dapat dipratinjau, disimpan, dicetak, atau dibagikan melalui native share sheet.

Nama file baseline: `Laporan-Keuangan-[Periode].pdf`.

Jangan menyatakan PDF lengkap bila data transaksi belum berhasil diambil seluruhnya. Tampilkan pesan error bila export gagal.

---

# 14. Model Dart dan Kontrak Data

## 14.1 Prinsip Model

- Nama field JSON harus sama dengan kontrak backend; mapping ke nama Dart menggunakan `fromJson`/`toJson` yang eksplisit.
- Jangan mengganti nama kolom backend agar sesuai gaya Dart.
- Field nullable harus ditangani sesuai schema.
- Tanggal `DATE` dan timestamp harus menggunakan parsing yang berbeda.
- Nominal `BIGINT` harus diparse sebagai integer tanpa `double`.
- Jangan menyimpan response JSON mentah dalam state UI jika bisa dimodelkan dengan tipe yang jelas.
- Hindari default nilai yang menyembunyikan data malformed.

## 14.2 Model yang Umumnya Diperlukan

Sesuaikan dengan struktur aktual dan kebutuhan fase:

- `FinanceAccountModel`
- `FinanceLoanModel`
- `TransactionModel`
- `ReceiptItemModel`
- `SubscriptionModel`
- `SubscriptionPaymentModel`
- `MonthlyAuditModel`
- `ScheduleModel`
- `TodoModel`
- `DashboardOverviewModel`
- `AccountBalanceModel`

Jangan membuat seluruh model sekaligus bila fase yang diminta hanya membutuhkan satu bagian.

## 14.3 Penanganan Response dan Error

Buat adapter/repository yang menerjemahkan error Supabase/Dio menjadi error domain yang dapat ditangani UI.

Contoh kode error yang perlu dipertahankan bila dikembalikan backend:

- `SALDO_TIDAK_CUKUP`
- `AKUN_TIDAK_VALID`
- `TAGIHAN_TIDAK_VALID`
- `TIDAK_TERAUTENTIKASI`
- `AI_RATE_LIMIT`

Jangan mengganti kode error tersebut dengan string generik sebelum UI mendapat kesempatan menampilkan pesan yang tepat.

---

# 15. Testing, Validasi, dan Konsistensi

## 15.1 Minimum Static/Build Validation

Untuk fase yang mengubah kode, jalankan perintah yang tersedia dan relevan:

- `dart format` pada file yang diubah.
- `flutter analyze`.
- `flutter test` untuk test yang tersedia.
- `flutter build apk --debug` atau build platform sesuai lingkungan.
- Build iOS hanya dapat diverifikasi pada lingkungan macOS dengan Xcode yang sesuai.

Jangan mengaku menjalankan command jika environment tidak mendukungnya.

## 15.2 Test Auth

- Login berhasil mengarahkan ke Dashboard.
- Login gagal menampilkan pesan yang aman.
- Session yang masih valid dipulihkan setelah aplikasi dibuka ulang.
- Session expired mengarahkan ke login.
- Tidak ada register publik.
- Sign out menghapus akses ke halaman privat.

## 15.3 Test Ledger Minimum

- Income menambah saldo akun.
- Expense mengurangi saldo akun.
- Adjustment positif menambah saldo.
- Adjustment negatif mengurangi saldo.
- Transfer internal mengurangi akun sumber dan menambah akun tujuan dengan jumlah sama.
- Transfer tidak mengubah total saldo.
- Saldo akun tidak boleh minus jika trigger existing melarangnya.
- Pinjaman mengikuti `funding_mode` existing.
- Pengembalian/cicilan mengubah ledger sesuai aturan RPC.
- Perubahan state UI setelah mutasi mencerminkan response backend terbaru.

## 15.4 Test Monthly Audit

- Banner muncul jika belum ada status bulan berjalan.
- `Nanti Saja` menyimpan status `dismissed` di database.
- Audit sukses menyimpan status `completed`.
- Selisih nol tidak membuat transaksi amount nol.
- Selisih positif/negatif menghasilkan adjustment yang tepat.
- Checkbox akhir bulan lalu memundurkan `transaction_date`, bukan `created_at` atau periode audit.
- Audit tetap dikenali untuk periode bulan berjalan walau transaksi dicatat ke akhir bulan lalu.
- Banner muncul kembali pada bulan berikutnya.
- Jika audit dilakukan untuk akun tertentu, UI tidak mengklaim semua akun sudah diaudit.

## 15.5 Test AI Receipt

- Foto dari kamera dan galeri dapat dipilih sesuai permission.
- Gambar dikompresi sebelum upload.
- JWT dikirim sesuai API contract.
- Hasil scan tidak langsung masuk database.
- Item dapat ditambah, diedit, dan dihapus.
- Total dihitung ulang benar.
- Pengguna wajib memilih akun pembayaran.
- HTTP 429 mengunci tombol dan countdown ditampilkan.
- Lock bertahan setelah aplikasi ditutup/dibuka ulang.
- Error 401, 413, 429, dan 500 ditampilkan sesuai maknanya.
- Submit ganda tidak membuat transaksi duplikat.

## 15.6 Test Subscription

- Tagihan aktif dan nonaktif ditampilkan sesuai status.
- Badge jatuh tempo mengikuti `remind_days_before`.
- Pembayaran mengurangi saldo akun melalui mekanisme backend.
- Payment log dan transaksi tercipta secara atomik.
- Due date maju satu siklus.
- Pembayaran gagal tidak menampilkan status lunas.

## 15.7 Test Agenda dan Native Calendar

- Jadwal all-day tampil pada tanggal yang tepat.
- Jadwal berjam diurutkan dengan benar.
- To-Do hari ini dan besok tidak tertukar karena timezone.
- Tugas selesai tidak ikut rollover.
- Tugas tertunda hanya rollover sekali.
- Notifikasi dijadwalkan dalam WIB.
- Permission ditolak tidak menyebabkan aplikasi crash.
- Event kalender perangkat tidak dibuat ganda.

## 15.8 Cross-Platform Validation

Uji minimal pada:

- Android emulator atau perangkat Android.
- iOS Simulator atau perangkat iOS jika lingkungan tersedia.
- Ukuran layar kecil dan besar.
- Kondisi offline dan koneksi lambat.
- App resume setelah background.
- Penolakan izin kamera, kalender, dan notifikasi.

## 15.9 Test Ukuran Aplikasi dan Performa

- Catat ukuran build release Android dan iOS (jika lingkungan tersedia) sebagai baseline.
- Bandingkan ukuran sebelum/sesudah penambahan package, plugin native, font, dan asset besar.
- Pastikan file `documentation/`, `.env`, credential, test fixture, dan artefak development tidak masuk bundle.
- Jalankan pengukuran pada Profile/Release mode, bukan hanya Debug mode.
- Periksa frame jank pada Dashboard, daftar transaksi, kalender, bottom sheet, dan animasi yang digunakan.
- Periksa rebuild menggunakan Flutter DevTools pada layar yang memiliki banyak provider/widget.
- Periksa memory/leak setelah berpindah tab berulang kali, membuka/menutup sheet, scan struk, preview PDF, serta pause/resume aplikasi.
- Pastikan daftar transaksi panjang memakai lazy rendering dan pagination bila didukung API.
- Periksa request network agar tidak ada request duplikat atau retry mutasi yang berpotensi menggandakan data.
- Ukur startup awal dan cold start pada perangkat/emulator yang representatif; bandingkan dengan baseline proyek.
- Dokumentasikan perangkat, mode build, command/tool, dan hasil pengukuran. Jangan mengklaim peningkatan tanpa data pembanding.
- Jika optimasi menimbulkan regresi fitur atau konsistensi data, rollback perubahan optimasi tersebut.

---

# 16. Execution Roadmap dan Aturan Fase

Roadmap ini untuk membangun aplikasi native Flutter dengan memakai website/backend existing sebagai acuan. **Jangan mengulang tahapan pembuatan website.** Satu fase dikerjakan per giliran dan agent harus berhenti setelah menyelesaikannya.

| Fase | Fokus | Deliverable |
|---|---|---|
| **Fase 0** | Audit Dokumentasi dan Proyek | Inventaris `documentation/`, audit struktur Flutter, audit backend/API yang akan dipakai, daftar fitur existing dan gap. Tidak ada mutasi data. |
| **Fase 1** | Fondasi Flutter dan Konfigurasi | Periksa/setup package yang diperlukan, struktur modular, env config aman, Supabase initialization, tema White & Sky Blue, formatter Rupiah/WIB, launcher branding jika aset tersedia, serta baseline ukuran build dan startup. |
| **Fase 2** | Auth dan Navigasi Utama | Login single-user, session restore, AuthGate, GoRouter, MainShell, Bottom Navigation Dashboard/Keuangan/Agenda. |
| **Fase 3** | Dashboard Mobile | Integrasi dashboard overview, monthly audit banner, ringkasan saldo, jadwal hari ini, To-Do hari ini/besok, dan tagihan terdekat. |
| **Fase 4** | Finance Multi-Akun dan Ledger | Ringkasan, filter, ledger, input pemasukan/pengeluaran/transfer/adjustment, daftar akun, saldo per akun. |
| **Fase 5** | Pinjaman, Audit Bulanan, dan Tagihan | Piutang/hutang, repayment, penyesuaian saldo, Monthly Audit, subscription, dan pembayaran 1-klik sesuai RPC existing. |
| **Fase 6** | AI Scan Struk | Kamera/galeri, kompresi, Vercel endpoint, review item, rate-limit lock, penyimpanan ke ledger. |
| **Fase 7** | Agenda dan Integrasi Native | Kalender bulanan, jadwal, To-Do, auto-rollover sesuai backend, device calendar, dan local notifications. |
| **Fase 8** | Export PDF | Laporan keuangan A4, logo, ringkasan multi-akun, tabel, preview, save/share/print. |
| **Fase 9** | Pengujian, Optimasi, dan Stabilitas Android/iOS | Regression test, permission validation, lifecycle, network error, profiling UI/memori, analisis ukuran release, pemeriksaan dependency dan asset, build Android, serta build iOS bila lingkungan tersedia. |

## 16.1 Kriteria Fase 0 — Audit Dokumentasi dan Existing

- Folder `documentation/` telah diinventarisasi.
- Dokumen relevan telah dibaca.
- Konflik PRD/ERD/API telah dicatat.
- Struktur proyek Flutter dan package existing telah diperiksa.
- Backend dan schema production yang relevan telah diverifikasi sejauh akses tersedia.
- Tidak ada perubahan kode atau schema yang berisiko.
- Fitur yang sudah selesai oleh website tidak dibuat ulang.

## 16.2 Kriteria Fase 1 — Fondasi

- Project Flutter existing dipertahankan.
- Package yang sudah ada tidak diinstal ulang tanpa alasan.
- Environment config tidak memuat secret server.
- Supabase initialization menggunakan URL dan anon key yang benar.
- Tema light-only konsisten.
- Formatter Rupiah dan WIB terpusat.
- Logo diambil dari aset repository/dokumentasi yang benar, bukan dibuat ulang sembarangan.
- Baseline awal ukuran build dan waktu startup dicatat pada perangkat/emulator representatif bila toolchain tersedia.
- Tidak ada dependency atau asset besar yang ditambahkan tanpa kebutuhan dan alasan yang jelas.

## 16.3 Kriteria Fase 2 — Auth dan Navigasi

- Login email/password berfungsi.
- Tidak ada halaman register.
- Session restore berfungsi.
- Halaman privat terlindungi.
- Login sukses menuju Dashboard.
- Bottom navigation berisi Dashboard, Keuangan, dan Agenda.

## 16.4 Kriteria Fase 3 — Dashboard

- Data bersumber dari RPC/API resmi.
- Saldo total konsisten dengan Web.
- Monthly Audit Banner tidak blocking.
- Jadwal dan To-Do menggunakan tanggal WIB.
- Tagihan mendekati jatuh tempo tampil sesuai aturan.
- Empty/loading/error state tersedia.

## 16.5 Kriteria Fase Finance

- Ledger memakai tabel/backend existing.
- Akun dan saldo per akun tampil benar.
- Income, expense, transfer, dan adjustment mengikuti aturan server.
- Piutang/hutang mengikuti RPC existing.
- Audit bulanan tidak membuat adjustment nol.
- Pembayaran tagihan atomik.
- Scanner selalu melalui layar review.
- PDF memakai data aktual yang berhasil diambil.

## 16.6 Kriteria Fase Agenda

- Kalender dan jadwal mengikuti WIB.
- To-Do hari ini dan rencana besok bekerja.
- Auto-rollover tidak duplikatif.
- Sinkronisasi kalender meminta permission pada waktu yang tepat.
- Notifikasi lokal tidak menyebabkan duplikasi.

## 16.7 Kriteria Rilis Mobile

- Build release Android dianalisis ukuran dan dependency/asset yang berkontribusi besar.
- Performa Dashboard, daftar transaksi, kalender, dan alur utama diperiksa dalam Profile/Release mode.
- Tidak ada jank atau memory leak yang diketahui dan dibiarkan tanpa catatan/mitigasi.
- Ukuran build dibandingkan dengan baseline; kenaikan besar dijelaskan sebelum rilis.
- Build Android berhasil dan diuji pada perangkat/emulator yang tersedia.
- Build iOS diverifikasi pada macOS/Xcode jika tersedia.
- Tidak ada secret server dalam binary/config.
- Tidak ada permission yang tidak diperlukan.
- Tidak ada crash pada alur login, dashboard, finance, dan agenda yang diuji.
- Kontrak backend tetap kompatibel dengan Web.
- Tidak ada SQL production yang dijalankan tanpa persetujuan.
- Store release/signing hanya dilakukan atas instruksi pengguna.

---

# 17. Checklist Wajib Sebelum Menyatakan Selesai

## Dokumentasi dan Scope

- [ ] Folder `documentation/` telah diperiksa.
- [ ] Dokumen relevan telah dibaca dan dijadikan panduan.
- [ ] Tidak meminta pengguna mengirim ulang lima file satu per satu.
- [ ] Website tidak dibangun ulang.
- [ ] Aplikasi native memakai backend/data production yang sama.
- [ ] Personality dan register publik tidak dibuat.

## Flutter dan Platform

- [ ] Struktur Flutter existing dipertahankan.
- [ ] Dependency diperiksa sebelum ditambah.
- [ ] Android dan iOS dipertimbangkan.
- [ ] Navigasi Dashboard/Keuangan/Agenda konsisten.
- [ ] Tema light-only White & Sky Blue.
- [ ] UI aman pada layar kecil/besar.
- [ ] Permission diminta sesuai kebutuhan.

## Data dan Production

- [ ] Tidak membuat ulang tabel keuangan inti.
- [ ] Tidak membuat ledger kedua.
- [ ] Saldo diambil dari sumber resmi backend.
- [ ] Tidak ada operasi destruktif.
- [ ] SQL, bila diperlukan, memakai ALTER/non-destruktif.
- [ ] Schema production diperiksa sebelum migration dibuat.
- [ ] Tidak ada migration yang dijalankan otomatis dari aplikasi.
- [ ] Tidak ada perubahan production tanpa persetujuan.

## Business Logic

- [ ] Sembilan tipe ledger mengikuti backend.
- [ ] Transfer internal netral terhadap total.
- [ ] Adjustment dapat positif/negatif.
- [ ] Audit menyimpan status periode dengan benar.
- [ ] Pembayaran subscription atomik.
- [ ] AI scan membutuhkan review pengguna.
- [ ] Rate limit server tetap menjadi sumber kebenaran.
- [ ] Agenda dan rollover konsisten dengan Web.

## Security

- [ ] Tidak ada Gemini API key di Flutter.
- [ ] Tidak ada service role key di Flutter.
- [ ] RLS tidak dilemahkan.
- [ ] Session dan route privat terlindungi.
- [ ] Token tidak dicetak ke log.
- [ ] Data sensitif tidak disimpan di SharedPreferences.

## Ukuran Aplikasi dan Performa

- [ ] Baseline ukuran build dan performa sudah dicatat sebelum optimasi yang signifikan.
- [ ] Dependency baru memiliki alasan dan manfaat yang jelas.
- [ ] Asset, font, dan ikon hanya memuat resource yang benar-benar digunakan.
- [ ] Gambar ditampilkan/diunggah dengan ukuran yang sesuai kebutuhan.
- [ ] Daftar panjang menggunakan lazy rendering dan pagination bila tersedia.
- [ ] Tidak ada pekerjaan berat atau request backend di dalam `build()`.
- [ ] Rebuild provider/widget dibatasi sesuai data yang berubah.
- [ ] Controller, listener, timer, stream, dan resource native dilepas sesuai lifecycle.
- [ ] Tidak ada request duplikat atau retry mutasi yang tidak aman.
- [ ] Build release dianalisis untuk Android dan iOS jika toolchain tersedia.
- [ ] Hasil profiling dan perubahan ukuran dicatat; tidak ada klaim optimasi tanpa pengukuran.
- [ ] Optimasi tidak mengubah aturan ledger, security, accessibility, atau hasil bisnis.

## Testing dan Laporan

- [ ] `dart format` dijalankan untuk file yang diubah bila tersedia.
- [ ] `flutter analyze` dijalankan bila tersedia.
- [ ] Test dan build yang relevan dijalankan.
- [ ] Keterbatasan lingkungan dilaporkan.
- [ ] File yang diubah dan hasilnya dicatat.
- [ ] Agent berhenti pada fase yang diminta.

---

# 18. Instruksi Penutup

Bangun **Asisten Hub Mobile untuk Android dan iOS** dengan menjadikan aplikasi Web yang telah ada sebagai referensi perilaku dan Supabase/Vercel production sebagai backend bersama. Fokus pekerjaan sekarang adalah pengalaman native Flutter, bukan membuat ulang website.

Sebelum implementasi apa pun, baca dokumentasi yang tersedia di folder `documentation/`. Jangan meminta pengguna menyiapkan atau mengirim lima file tertentu; cari dan pelajari sendiri seluruh dokumen yang relevan. Gunakan dokumentasi terbaru bersama verifikasi repository dan backend aktual.

Jaga seluruh data production. Tabel `finance_accounts`, `finance_loans`, dan `transactions` tidak boleh dibuat ulang. Jika schema benar-benar perlu disesuaikan, utamakan `ALTER TABLE` dan perubahan aditif yang kompatibel, siapkan preflight/postflight serta rollback, dan jangan menjalankannya ke production tanpa persetujuan eksplisit. Jangan menghapus, truncate, atau mengubah data historis secara otomatis.

Kerjakan satu fase per giliran. Jangan mengulang fitur yang sudah dikerjakan pada Web atau backend. Gunakan kontrak, RPC, trigger, dan RLS existing. Setelah fase selesai, berikan laporan yang jujur dan berhenti menunggu instruksi berikutnya.

**Prioritas tertinggi:** kesesuaian data dengan Web, konsistensi saldo, keamanan credential, kompatibilitas backend, keselamatan database production, serta ukuran aplikasi dan performa yang dioptimalkan berdasarkan pengukuran tanpa mengurangi kualitas fitur dan responsif tampilan layar.

Note: jika merasa lag pada API itu tidak apa apa maklum namanya gratisan