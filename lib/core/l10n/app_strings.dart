import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../data/models/dashboard_overview_model.dart';
import 'app_locale.dart';

/// Centralized bilingual strings (`id` and `en`) for Asisten Hub Mobile.
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isIndonesian => language == AppLanguage.indonesian;

  String get appTitle => 'Asisten Hub';
  String get appSubtitle => isIndonesian
      ? 'Kendali keuangan & agenda pribadi dalam satu tempat'
      : 'Personal finance & agenda command center in one place';

  // Navigation & Shell
  String get tabDashboard => 'Dashboard';
  String get tabFinance => isIndonesian ? 'Keuangan' : 'Finance';
  String get tabAgenda => 'Agenda';
  String get settingsTooltip => isIndonesian ? 'Pengaturan' : 'Settings';

  // Common Actions & States
  String get retryButton => isIndonesian ? 'Coba Lagi' : 'Try Again';
  String get cancelButton => isIndonesian ? 'Batal' : 'Cancel';
  String get saveButton => isIndonesian ? 'Simpan' : 'Save';
  String get savingButton => isIndonesian ? 'Menyimpan...' : 'Saving...';
  String get closeButton => isIndonesian ? 'Tutup' : 'Close';

  // Login Screen
  String get loginTitle => isIndonesian ? 'Masuk ke Akun' : 'Sign In';
  String get loginSubtitle => isIndonesian
      ? 'Gunakan akun terdaftar untuk menyinkronkan data dengan Web.'
      : 'Sign in with your registered account to sync with Web.';
  String get emailLabel => 'Email';
  String get emailHint => 'nama@email.com';
  String get passwordLabel => isIndonesian ? 'Kata Sandi' : 'Password';
  String get passwordHint =>
      isIndonesian ? 'Masukkan kata sandi' : 'Enter your password';
  String get showPasswordTooltip =>
      isIndonesian ? 'Tampilkan kata sandi' : 'Show password';
  String get hidePasswordTooltip =>
      isIndonesian ? 'Sembunyikan kata sandi' : 'Hide password';
  String get loginButton => isIndonesian ? 'Masuk' : 'Sign In';
  String get loggingInButton => isIndonesian ? 'Memproses...' : 'Signing in...';
  String get singleUserNotice => isIndonesian
      ? 'Akses khusus akun pribadi. Pendaftaran publik dinonaktifkan.'
      : 'Private single-user access. Public registration is disabled.';

  // Auth Validation & Errors
  String get emailRequiredError =>
      isIndonesian ? 'Email wajib diisi.' : 'Email is required.';
  String get emailInvalidError => isIndonesian
      ? 'Format email tidak valid.'
      : 'Please enter a valid email address.';
  String get passwordRequiredError =>
      isIndonesian ? 'Kata sandi wajib diisi.' : 'Password is required.';
  String get passwordTooShortError => isIndonesian
      ? 'Kata sandi minimal 6 karakter.'
      : 'Password must be at least 6 characters.';
  String get authInvalidCredentials => isIndonesian
      ? 'Email atau kata sandi salah.'
      : 'Incorrect email or password.';
  String get authEmailNotConfirmed => isIndonesian
      ? 'Email akun belum dikonfirmasi pada Supabase Auth.'
      : 'Account email has not been confirmed in Supabase Auth.';
  String get authInvalidApiKey => isIndonesian
      ? 'SUPABASE_ANON_KEY tidak valid atau tidak cocok dengan SUPABASE_URL.'
      : 'SUPABASE_ANON_KEY is invalid or does not match SUPABASE_URL.';
  String get authRateLimited => isIndonesian
      ? 'Terlalu banyak percobaan masuk. Tunggu beberapa saat lalu coba lagi.'
      : 'Too many sign-in attempts. Please wait a moment and try again.';
  String get authNetworkError => isIndonesian
      ? 'Gagal terhubung ke server autentikasi Supabase. Periksa koneksi internet dan SUPABASE_URL.'
      : 'Unable to reach Supabase authentication server. Check internet connection and SUPABASE_URL.';
  String get authEnvNotLoadedError => isIndonesian
      ? 'Konfigurasi env.json belum termuat ke build ini (nilai kosong). Jalankan atau build dengan --dart-define-from-file=env.json.'
      : 'env.json configuration was not passed to this build (empty values). Run or build with --dart-define-from-file=env.json.';
  String authEnvFieldsInvalidError(List<String> fields) => isIndonesian
      ? 'Konfigurasi env.json tidak valid pada field: ${fields.join(', ')}.'
      : 'Invalid env.json configuration in field(s): ${fields.join(', ')}.';
  String authSupabaseInitFailedError(String? detail) => isIndonesian
      ? 'Inisialisasi Supabase Auth gagal${detail == null ? '' : ' ($detail)'}. Periksa SUPABASE_URL dan SUPABASE_ANON_KEY.'
      : 'Supabase Auth initialization failed${detail == null ? '' : ' ($detail)'}. Check SUPABASE_URL and SUPABASE_ANON_KEY.';
  String get authNotConfiguredError => isIndonesian
      ? 'Konfigurasi Supabase pada env.json belum lengkap atau tidak valid.'
      : 'Supabase configuration in env.json is incomplete or invalid.';
  String get authSessionExpired => isIndonesian
      ? 'Sesi Anda telah berakhir. Silakan masuk kembali.'
      : 'Your session has expired. Please sign in again.';
  String authGenericError([String? detail]) => isIndonesian
      ? 'Terjadi kendala saat masuk${detail == null ? '' : ' ($detail)'}. Silakan coba lagi.'
      : 'Unable to sign in right now${detail == null ? '' : ' ($detail)'}. Please try again.';

  // Settings Screen
  String get settingsTitle => isIndonesian ? 'Pengaturan' : 'Settings';
  String get accountSectionTitle => isIndonesian ? 'Akun' : 'Account';
  String get signedInAsLabel => isIndonesian ? 'Masuk sebagai' : 'Signed in as';
  String get preferencesSectionTitle =>
      isIndonesian ? 'Preferensi' : 'Preferences';
  String get languageLabel => isIndonesian ? 'Bahasa Aplikasi' : 'App Language';
  String get languageHint => isIndonesian
      ? 'Disimpan lokal di perangkat tanpa mengubah database'
      : 'Saved locally on this device without altering the database';
  String get appInfoSectionTitle =>
      isIndonesian ? 'Informasi Aplikasi' : 'Application Info';
  String get timezoneLabel =>
      isIndonesian ? 'Zona Waktu Bisnis' : 'Business Timezone';
  String get timezoneValue => 'Asia/Jakarta (WIB, UTC+07:00)';
  String get backendStatusLabel =>
      isIndonesian ? 'Status Koneksi Konfigurasi' : 'Configuration Status';
  String get configuredBadge => isIndonesian ? 'Siap' : 'Ready';
  String get pendingBadge => isIndonesian ? 'Belum Diisi' : 'Not Set';
  String get signOutButton => isIndonesian ? 'Keluar' : 'Sign Out';
  String get signingOutButton =>
      isIndonesian ? 'Sedang keluar...' : 'Signing out...';
  String get signOutDialogTitle =>
      isIndonesian ? 'Keluar dari Akun?' : 'Sign Out?';
  String get signOutDialogBody => isIndonesian
      ? 'Sesi Anda di perangkat ini akan dihapus. Anda perlu masuk kembali untuk mengakses data.'
      : 'Your session on this device will be cleared. You will need to sign in again to access your data.';
  String get confirmSignOutButton =>
      isIndonesian ? 'Ya, Keluar' : 'Yes, Sign Out';
  String get signOutFailedError => isIndonesian
      ? 'Gagal keluar dari sesi. Silakan coba lagi.'
      : 'Failed to sign out. Please try again.';

  // Dashboard Overview
  String get dashboardLoadErrorTitle =>
      isIndonesian ? 'Gagal memuat Dashboard' : 'Failed to load Dashboard';
  String get remainingMoneyLabel =>
      isIndonesian ? 'Uang Tersisa (Saldo Riil)' : 'Remaining Balance (Real)';
  String get monthIncomeLabel =>
      isIndonesian ? 'Pemasukan Bulan Ini' : 'This Month Income';
  String get monthExpenseLabel =>
      isIndonesian ? 'Pengeluaran Bulan Ini' : 'This Month Expense';
  String get quickAddTransactionCta =>
      isIndonesian ? 'Catat Transaksi' : 'Record Transaction';

  // Monthly Audit Banner & Sheet
  String get auditBannerTitle =>
      isIndonesian ? 'Audit Saldo Bulanan' : 'Monthly Balance Audit';
  String auditBannerBody(String periodMonth) => isIndonesian
      ? 'Cocokkan saldo riil akun Anda dengan catatan sistem untuk periode $periodMonth.'
      : 'Match your actual account balance with system records for period $periodMonth.';
  String get auditCheckNowButton => isIndonesian ? 'Cek Sekarang' : 'Check Now';
  String get auditLaterButton => isIndonesian ? 'Nanti Saja' : 'Later';
  String get auditDismissedSuccess => isIndonesian
      ? 'Pengingat audit bulan ini ditunda.'
      : 'This month\'s audit reminder was dismissed.';
  String get auditCompletedSuccess => isIndonesian
      ? 'Audit bulanan berhasil disimpan.'
      : 'Monthly audit saved successfully.';
  String get auditSheetTitle =>
      isIndonesian ? 'Penyesuaian Kondisi Uang' : 'Balance Reconciliation';
  String get selectAccountLabel =>
      isIndonesian ? 'Pilih Akun' : 'Select Account';
  String get systemBalanceLabel =>
      isIndonesian ? 'Saldo Sistem' : 'System Balance';
  String get actualBalanceLabel =>
      isIndonesian ? 'Uang Riil Saat Ini (Rp)' : 'Actual Cash/Balance (Rp)';
  String get differenceLabel => isIndonesian ? 'Selisih' : 'Difference';
  String get noDifferenceHint => isIndonesian
      ? 'Selisih Rp 0 — audit selesai tanpa membuat transaksi adjustment.'
      : 'Difference is Rp 0 — audit will complete without an adjustment entry.';
  String get recordLastMonthLabel => isIndonesian
      ? 'Catat ke akhir bulan lalu'
      : 'Record to end of last month';
  String get recordLastMonthHint => isIndonesian
      ? 'Tanggal transaksi penyesuaian diset ke 23:59 WIB hari terakhir bulan lalu.'
      : 'Adjustment transaction date will be set to 23:59 WIB on the last day of last month.';
  String get noteOptionalLabel =>
      isIndonesian ? 'Catatan (opsional)' : 'Note (optional)';
  String get noAccountsAvailable => isIndonesian
      ? 'Belum ada akun penyimpanan. Tambahkan akun terlebih dahulu di menu Keuangan.'
      : 'No accounts found yet. Create an account in the Finance tab first.';

  // Bill Alerts & Upcoming Bills
  String get billAlertTitle =>
      isIndonesian ? 'Peringatan Tagihan Jatuh Tempo' : 'Due Bill Alerts';
  String get upcomingBillsTitle =>
      isIndonesian ? 'Tagihan Terdekat' : 'Upcoming Bills';
  String get upcomingBillsEmpty => isIndonesian
      ? 'Tidak ada tagihan aktif dalam waktu dekat.'
      : 'No active upcoming bills.';
  String get payButton => isIndonesian ? 'Bayar' : 'Pay';
  String get payBillSheetTitle =>
      isIndonesian ? 'Bayar Tagihan Rutin' : 'Pay Recurring Bill';
  String get payFromAccountLabel =>
      isIndonesian ? 'Bayar dari Akun' : 'Pay from Account';
  String get paidAmountLabel =>
      isIndonesian ? 'Nominal Pembayaran (Rp)' : 'Payment Amount (Rp)';
  String get confirmPayButton =>
      isIndonesian ? 'Konfirmasi Bayar' : 'Confirm Payment';
  String get payBillSuccess =>
      isIndonesian ? 'Tagihan berhasil dibayar.' : 'Bill payment recorded.';

  String billDueBadge(int daysUntilDue) {
    if (daysUntilDue < 0) {
      final daysLate = -daysUntilDue;
      return isIndonesian
          ? 'Terlambat $daysLate hari'
          : 'Overdue by $daysLate d';
    }
    if (daysUntilDue == 0) {
      return isIndonesian ? 'Jatuh tempo hari ini' : 'Due today';
    }
    return isIndonesian ? '$daysUntilDue hari lagi' : 'In $daysUntilDue d';
  }

  // Schedules & To-Dos
  String get todaySchedulesTitle =>
      isIndonesian ? 'Jadwal Hari Ini' : 'Today\'s Schedule';
  String get todaySchedulesEmpty => isIndonesian
      ? 'Tidak ada jadwal kegiatan untuk hari ini.'
      : 'No schedules planned for today.';
  String get allDayLabel => isIndonesian ? 'Seharian' : 'All-day';
  String get completedBadge => isIndonesian ? 'Selesai' : 'Done';

  String get todayTodosTitle =>
      isIndonesian ? 'To-Do Hari Ini' : 'Today\'s To-Dos';
  String get todayTodosEmpty => isIndonesian
      ? 'Belum ada tugas untuk hari ini.'
      : 'No tasks for today yet.';
  String todoProgressLabel(int done, int total) =>
      isIndonesian ? '$done dari $total selesai' : '$done of $total done';
  String rolledOverLabel(String fromDate) =>
      isIndonesian ? 'Tertunda dari $fromDate' : 'Rolled over from $fromDate';

  String get tomorrowTodosTitle =>
      isIndonesian ? 'Rencana Besok (H+1)' : 'Tomorrow\'s Plan (H+1)';
  String get tomorrowTodosEmpty => isIndonesian
      ? 'Belum ada rencana tugas untuk besok.'
      : 'No tasks planned for tomorrow yet.';

  // Quick Transaction Sheet
  String get quickTxSheetTitle =>
      isIndonesian ? 'Catat Transaksi Cepat' : 'Quick Transaction';
  String get txTypeLabel => isIndonesian ? 'Jenis Mutasi' : 'Type';
  String get txTitleLabel => isIndonesian ? 'Judul / Keterangan' : 'Title';
  String get txTitleHint =>
      isIndonesian ? 'Contoh: Makan siang atau Gaji' : 'e.g., Lunch or Salary';
  String get txCategoryLabel => isIndonesian ? 'Kategori' : 'Category';
  String get txAmountLabel => isIndonesian ? 'Nominal (Rp)' : 'Amount (Rp)';
  String get txSourceAccountLabel =>
      isIndonesian ? 'Akun Sumber' : 'Source Account';
  String get txAccountLabel => isIndonesian ? 'Akun' : 'Account';
  String get txTargetAccountLabel =>
      isIndonesian ? 'Akun Tujuan' : 'Target Account';
  String get txSavedSuccess =>
      isIndonesian ? 'Transaksi berhasil dicatat.' : 'Transaction recorded.';
  String get txTitleRequiredError =>
      isIndonesian ? 'Judul transaksi wajib diisi.' : 'Title is required.';
  String get txAmountInvalidError => isIndonesian
      ? 'Masukkan nominal Rupiah bulat lebih dari 0.'
      : 'Enter a whole Rupiah amount greater than 0.';
  String get txSameTransferAccountError => isIndonesian
      ? 'Akun tujuan harus berbeda dengan akun sumber.'
      : 'Target account must be different from source account.';
  String get actualBalanceInvalidError => isIndonesian
      ? 'Masukkan nominal saldo riil bulat (>= 0).'
      : 'Enter a whole Rupiah balance (>= 0).';

  String transactionTypeLabel(TransactionType type) {
    switch (type) {
      case TransactionType.income:
        return isIndonesian ? 'Pemasukan' : 'Income';
      case TransactionType.expense:
        return isIndonesian ? 'Pengeluaran' : 'Expense';
      case TransactionType.internalTransfer:
        return isIndonesian ? 'Transfer' : 'Transfer';
      case TransactionType.adjustment:
        return isIndonesian ? 'Penyesuaian' : 'Adjustment';
      case TransactionType.loanOut:
        return isIndonesian ? 'Pinjaman Keluar' : 'Loan Out';
      case TransactionType.loanRepayment:
        return isIndonesian ? 'Cicilan Piutang' : 'Loan Repayment';
      case TransactionType.debtIn:
        return isIndonesian ? 'Hutang Masuk' : 'Debt In';
      case TransactionType.debtRepayment:
        return isIndonesian ? 'Bayar Hutang' : 'Debt Repayment';
      case TransactionType.openingBalance:
        return isIndonesian ? 'Saldo Awal' : 'Opening Balance';
    }
  }

  String accountKindLabel(AccountKind kind) {
    switch (kind) {
      case AccountKind.cash:
        return isIndonesian ? 'Dompet' : 'Cash';
      case AccountKind.bank:
        return 'Bank';
      case AccountKind.ewallet:
        return 'E-Wallet';
      case AccountKind.investment:
        return isIndonesian ? 'Investasi' : 'Investment';
    }
  }

  String todoPriorityLabel(TodoPriority priority) {
    switch (priority) {
      case TodoPriority.high:
        return isIndonesian ? 'Tinggi' : 'High';
      case TodoPriority.medium:
        return isIndonesian ? 'Sedang' : 'Medium';
      case TodoPriority.low:
        return isIndonesian ? 'Rendah' : 'Low';
    }
  }

  String billingCycleLabel(BillingCycle cycle) {
    switch (cycle) {
      case BillingCycle.weekly:
        return isIndonesian ? 'Mingguan' : 'Weekly';
      case BillingCycle.monthly:
        return isIndonesian ? 'Bulanan' : 'Monthly';
      case BillingCycle.yearly:
        return isIndonesian ? 'Tahunan' : 'Yearly';
    }
  }

  String categoryDisplayLabel(String canonicalCategory) {
    if (isIndonesian) return canonicalCategory;
    return switch (canonicalCategory) {
      'Uang Saku' => 'Allowance',
      'Transfer' => 'Transfer',
      'Gaji / Kerja' => 'Salary / Work',
      'Bonus / Hadiah' => 'Bonus / Gift',
      'Makanan & Minuman' => 'Food & Beverage',
      'Transportasi' => 'Transportation',
      'Shopping' => 'Shopping',
      'Tagihan & Pulsa' => 'Bills & Top-up',
      'Hiburan' => 'Entertainment',
      'Kesehatan' => 'Health',
      'Kebutuhan Harian' => 'Daily Needs',
      'Penyesuaian Kondisi Uang' => 'Balance Adjustment',
      'Pindah Saldo' => 'Internal Transfer',
      'Lainnya' => 'Other',
      _ => canonicalCategory,
    };
  }

  String scheduleCategoryDisplayLabel(String canonicalCategory) {
    if (isIndonesian) return canonicalCategory;
    return switch (canonicalCategory) {
      'Pribadi' => 'Personal',
      'Sekolah / Kerja' => 'School / Work',
      'Acara / Event' => 'Event',
      'Lainnya' => 'Other',
      _ => canonicalCategory,
    };
  }

  String friendlyApiError(Object error) {
    if (error is AppApiException) {
      if (error.isInsufficientBalance) {
        return isIndonesian
            ? 'Maaf, saldo pada akun yang dipilih tidak mencukupi.'
            : 'Insufficient balance in the selected account.';
      }
      if (error.isUnauthorized) {
        return authSessionExpired;
      }
      if (error.errorCode == 'INVALID_ACCOUNT' ||
          error.errorCode == 'AKUN_TIDAK_VALID') {
        return isIndonesian
            ? 'Akun penyimpanan tidak ditemukan atau tidak valid.'
            : 'Selected account is invalid or not found.';
      }
      if (error.errorCode == 'ACCOUNT_IN_USE' ||
          error.errorCode == 'AKUN_MASIH_DIPAKAI') {
        return isIndonesian
            ? 'Akun masih memiliki riwayat transaksi sehingga tidak dapat dihapus.'
            : 'This account still has transaction history and cannot be deleted.';
      }
      if (error.errorCode == 'CONFLICT') {
        return isIndonesian
            ? 'Nama akun sudah digunakan untuk jenis akun yang sama.'
            : 'An account with this name already exists in the same kind.';
      }
      if (error.errorCode == 'INVALID_TRANSFER_TARGET') {
        return txSameTransferAccountError;
      }
      if (error.errorCode == 'TYPE_NOT_EDITABLE') {
        return isIndonesian
            ? 'Jenis transaksi ini tidak dapat diubah.'
            : 'This transaction type cannot be edited.';
      }
      if (error.errorCode == 'USE_LOAN_DELETE_ENDPOINT') {
        return loanManagedHint;
      }
      if (error.errorCode == 'OVERPAYMENT') {
        return isIndonesian
            ? 'Nominal pembayaran melebihi sisa pokok pinjaman.'
            : 'Repayment amount exceeds remaining loan balance.';
      }
      if (error.errorCode == 'INVALID_PRINCIPAL') {
        return isIndonesian
            ? 'Pokok pinjaman tidak boleh lebih kecil dari total yang sudah dibayar.'
            : 'Principal cannot be less than the total already repaid.';
      }
      if (error.errorCode == 'LOAN_HAS_MUTATIONS') {
        return isIndonesian
            ? 'Pinjaman masih memiliki mutasi aktif.'
            : 'Loan still has active mutations.';
      }
      if (error.errorCode == 'SUBSCRIPTION_NOT_FOUND' ||
          error.errorCode == 'SUBSCRIPTION_TIDAK_VALID') {
        return isIndonesian
            ? 'Tagihan rutin tidak ditemukan atau sudah nonaktif.'
            : 'Recurring bill was not found or is inactive.';
      }
      if (error.statusCode == 413 || error.errorCode == 'PAYLOAD_TOO_LARGE') {
        return isIndonesian
            ? 'Ukuran gambar struk melebihi batas maksimal 1,5 MB.'
            : 'Receipt image exceeds the 1.5 MB maximum payload limit.';
      }
      if (error.isRateLimited) {
        return error.message.isNotEmpty
            ? error.message
            : (isIndonesian
                  ? 'Limit pemindaian AI tercapai. Tunggu hingga waktu tunggu berakhir.'
                  : 'AI scan rate limit reached. Please wait until cooldown ends.');
      }
      if (error.errorCode == 'UNREADABLE_RECEIPT') {
        return error.message.isNotEmpty
            ? error.message
            : (isIndonesian
                  ? 'Struk tidak terbaca atau terlalu buram. Ambil ulang foto yang lebih jelas.'
                  : 'Receipt is unreadable or blurry. Please try a clearer photo.');
      }
      if (error.errorCode == 'AI_SERVICE_ERROR' ||
          error.errorCode == 'AI_AUTH_ERROR' ||
          error.errorCode == 'AI_MODEL_ERROR') {
        return error.message.isNotEmpty
            ? error.message
            : (isIndonesian
                  ? 'Layanan AI sedang bermasalah. Silakan coba lagi.'
                  : 'AI receipt service is currently unavailable. Please try again.');
      }
      if (error.errorCode == 'NETWORK_OFFLINE' ||
          error.errorCode == 'NETWORK_TIMEOUT') {
        return isIndonesian
            ? 'Koneksi bermasalah atau habis waktu. Periksa internet Anda.'
            : 'Connection error or timed out. Please check your internet.';
      }
      if (error.errorCode == 'API_NOT_CONFIGURED') {
        return isIndonesian
            ? 'VERCEL_API_URL di env.json belum dikonfigurasi.'
            : 'VERCEL_API_URL in env.json is not configured.';
      }
      if (error.errorCode == 'SCHEMA_NOT_READY') {
        return error.message.isNotEmpty
            ? error.message
            : (isIndonesian
                  ? 'Skema database belum siap. Jalankan migrasi supabase/schema_fix_v2.sql terlebih dahulu.'
                  : 'Database schema is not ready. Please run supabase/schema_fix_v2.sql migration first.');
      }
      return error.message;
    }
    return isIndonesian
        ? 'Terjadi kesalahan. Silakan coba lagi.'
        : 'Something went wrong. Please try again.';
  }

  // Finance Multi-Account & Ledger (Phase 4)
  String get financeLoadErrorTitle =>
      isIndonesian ? 'Gagal memuat Keuangan' : 'Failed to load Finance';
  String get periodIncomeLabel =>
      isIndonesian ? 'Pemasukan Periode' : 'Period Income';
  String get periodExpenseLabel =>
      isIndonesian ? 'Pengeluaran Periode' : 'Period Expense';
  String get periodAdjustmentLabel =>
      isIndonesian ? 'Penyesuaian' : 'Adjustment';

  String periodLabel(FilterPeriod period) {
    switch (period) {
      case FilterPeriod.today:
        return isIndonesian ? 'Hari Ini' : 'Today';
      case FilterPeriod.week:
        return isIndonesian ? 'Minggu Ini' : 'This Week';
      case FilterPeriod.month:
        return isIndonesian ? 'Bulan Ini' : 'This Month';
      case FilterPeriod.year:
        return isIndonesian ? '1 Tahun' : '1 Year';
      case FilterPeriod.custom:
        return isIndonesian ? 'Custom' : 'Custom';
    }
  }

  String get accountsSectionTitle =>
      isIndonesian ? 'Akun Penyimpanan' : 'Accounts';
  String accountsTotalCaption(String formattedTotal) =>
      isIndonesian ? 'Total: $formattedTotal' : 'Total: $formattedTotal';
  String get addAccountLabel => isIndonesian ? 'Tambah Akun' : 'Add Account';
  String get renameAccountLabel =>
      isIndonesian ? 'Ubah Nama' : 'Rename Account';
  String get deleteAccountLabel =>
      isIndonesian ? 'Hapus Akun' : 'Delete Account';
  String get viewHistoryLabel =>
      isIndonesian ? 'Lihat Riwayat' : 'View History';
  String accountMovementCountLabel(int count) =>
      isIndonesian ? '$count mutasi tercatat' : '$count recorded movements';

  String get accountKindLabelTitle =>
      isIndonesian ? 'Jenis Akun' : 'Account Kind';
  String get accountNameLabel => isIndonesian ? 'Nama Akun' : 'Account Name';
  String get accountNameHint => isIndonesian
      ? 'Contoh: Dompet Utama, BCA, GoPay'
      : 'e.g., Main Wallet, BCA, GoPay';
  String get openingBalanceLabel => isIndonesian
      ? 'Saldo Awal (Rp, opsional)'
      : 'Opening Balance (Rp, optional)';
  String get accountNameRequiredError =>
      isIndonesian ? 'Nama akun wajib diisi.' : 'Account name is required.';
  String get accountNameTooLongError => isIndonesian
      ? 'Nama akun maksimal 60 karakter.'
      : 'Account name must be at most 60 characters.';
  String get openingBalanceInvalidError => isIndonesian
      ? 'Saldo awal harus bilangan bulat >= 0.'
      : 'Opening balance must be a whole number >= 0.';
  String get accountCreatedSuccess =>
      isIndonesian ? 'Akun berhasil ditambahkan.' : 'Account added.';
  String get accountRenamedSuccess =>
      isIndonesian ? 'Nama akun berhasil diperbarui.' : 'Account renamed.';
  String get accountDeletedSuccess =>
      isIndonesian ? 'Akun berhasil dihapus.' : 'Account deleted.';
  String get deleteAccountConfirmTitle =>
      isIndonesian ? 'Hapus Akun?' : 'Delete Account?';
  String deleteAccountConfirmBody(String accountName) => isIndonesian
      ? 'Hapus akun "$accountName"? Akun yang masih memiliki mutasi tidak dapat dihapus.'
      : 'Delete account "$accountName"? Accounts with transaction history cannot be deleted.';

  String get ledgerSectionTitle =>
      isIndonesian ? 'Riwayat Transaksi' : 'Transaction Ledger';
  String get ledgerEmptyTitle => isIndonesian
      ? 'Belum ada transaksi pada periode ini.'
      : 'No transactions in this period yet.';
  String get loadMoreButton => isIndonesian ? 'Muat lebih banyak' : 'Load more';
  String get allTypesLabel => isIndonesian ? 'Semua Jenis' : 'All Types';
  String filteredByAccountLabel(String accountName) =>
      isIndonesian ? 'Akun: $accountName' : 'Account: $accountName';

  String get txFormEditTitle =>
      isIndonesian ? 'Ubah Transaksi' : 'Edit Transaction';
  String get txTitleTooLongError => isIndonesian
      ? 'Judul transaksi maksimal 200 karakter.'
      : 'Title must be at most 200 characters.';
  String get txUpdatedSuccess =>
      isIndonesian ? 'Transaksi berhasil diperbarui.' : 'Transaction updated.';
  String get txDeletedSuccess =>
      isIndonesian ? 'Transaksi berhasil dihapus.' : 'Transaction deleted.';
  String get txDateTimeLabel =>
      isIndonesian ? 'Tanggal & Waktu (WIB)' : 'Date & Time (WIB)';
  String get defaultAdjustmentTitle =>
      isIndonesian ? 'Penyesuaian Saldo Riil' : 'Actual Balance Adjustment';
  String get adjustmentZeroDifferenceHint => isIndonesian
      ? 'Saldo riil sudah sama dengan saldo sistem.'
      : 'Actual balance already matches system balance.';
  String get adjustmentZeroDifferenceError => isIndonesian
      ? 'Selisih Rp 0 — saldo riil sudah sama dengan saldo sistem.'
      : 'Difference is Rp 0 — actual balance already matches system balance.';
  String get adjustBalanceActionLabel =>
      isIndonesian ? 'Sesuaikan Saldo' : 'Adjust Balance';
  String get realBalanceSnapshotLabel =>
      isIndonesian ? 'Saldo Riil Tercatat' : 'Recorded Real Balance';
  String get adjustmentAddLabel => isIndonesian ? '+ Tambah' : '+ Add';
  String get adjustmentSubtractLabel =>
      isIndonesian ? '− Kurangi' : '− Subtract';

  String get txDetailTitle =>
      isIndonesian ? 'Detail Transaksi' : 'Transaction Detail';
  String get txSourceMethodLabel =>
      isIndonesian ? 'Metode Pencatatan' : 'Source Method';
  String get txItemsLabel =>
      isIndonesian ? 'Rincian Item & Biaya' : 'Items & Fee Breakdown';
  String get txBreakdownSectionTitle =>
      isIndonesian ? 'Rincian Item, Biaya & Diskon (Opsional)' : 'Items, Extra Fee & Discount (Optional)';
  String get txItemsSubtotalLabel =>
      isIndonesian ? 'Subtotal Barang' : 'Items Subtotal';
  String get txExtraFeeLabel =>
      isIndonesian ? 'Biaya Tambahan (Pajak / Ongkir)' : 'Extra Fee (Tax / Shipping)';
  String get txDiscountAmountLabel =>
      isIndonesian ? 'Diskon / Promo' : 'Discount / Promo';
  String get txFinalTotalLabel =>
      isIndonesian ? 'Total Akhir' : 'Final Total';
  String get txComputedFromItemsHint => isIndonesian
      ? 'Nominal otomatis dihitung dari Subtotal Barang + Biaya Tambahan − Diskon.'
      : 'Amount is automatically calculated from Items Subtotal + Extra Fee − Discount.';
  String get agendaNotificationsSchemaNotReadyHint => isIndonesian
      ? 'Kolom sinkronisasi notifikasi belum tersedia di database. Jalankan supabase/schema_fix_v2.sql untuk mengaktifkan.'
      : 'Notification sync column is not yet available in the database. Run supabase/schema_fix_v2.sql to enable it.';
  String get editButton => isIndonesian ? 'Ubah' : 'Edit';
  String get deleteButton => isIndonesian ? 'Hapus' : 'Delete';
  String get deleteTxConfirmTitle =>
      isIndonesian ? 'Hapus Transaksi?' : 'Delete Transaction?';
  String get deleteTxConfirmBody => isIndonesian
      ? 'Transaksi ini akan dihapus permanen dan saldo akun akan dihitung ulang.'
      : 'This transaction will be permanently deleted and account balances recalculated.';
  String get loanManagedHint => isIndonesian
      ? 'Kelola pelunasan dan penghapusan transaksi ini melalui menu Piutang & Hutang.'
      : 'Manage repayment or deletion via Receivables & Payables.';
  String get openLoansMenuCta =>
      isIndonesian ? 'Buka Piutang & Hutang' : 'Open Receivables & Payables';

  String sourceMethodLabel(String sourceMethod) {
    return switch (sourceMethod) {
      'receipt_scan' => isIndonesian ? 'Scan Struk AI' : 'AI Receipt Scan',
      'monthly_audit' => isIndonesian ? 'Audit Bulanan' : 'Monthly Audit',
      'subscription_auto' => isIndonesian ? 'Tagihan Rutin' : 'Recurring Bill',
      _ => isIndonesian ? 'Manual' : 'Manual',
    };
  }

  // Phase 7 Placeholder for remaining tab

  String get agendaPhaseBadge => isIndonesian ? 'Fase 7' : 'Phase 7';
  String get agendaPlaceholderTitle => isIndonesian
      ? 'Kalender, Jadwal & To-Do'
      : 'Calendar, Schedules & To-Dos';
  String get agendaPlaceholderBody => isIndonesian
      ? 'Kalender bulanan WIB, jadwal kegiatan, papan To-Do hari ini/besok, sinkronisasi kalender perangkat, dan pengingat lokal akan tersedia pada Fase 7.'
      : 'Monthly WIB calendar, schedules, today/tomorrow To-Do board, device calendar sync, and local reminders will be available in Phase 7.';

  String get compactCurrencyLabel =>
      isIndonesian ? 'Format Nominal Ringkas' : 'Compact Amount Format';
  String get compactCurrencyHint => isIndonesian
      ? 'Ringkas angka jutaan/miliar di kartu & daftar (contoh: Rp 10 jt). Form & detail tetap menampilkan angka penuh.'
      : 'Abbreviate millions/billions on cards & lists (e.g. Rp 10M). Forms & details still show full digits.';
  String compactToggleChip(bool compact) => isIndonesian
      ? (compact ? 'Ringkas (jt)' : 'Penuh')
      : (compact ? 'Compact' : 'Full');
  String get compactToggleTooltip => isIndonesian
      ? 'Ubah tampilan nominal (Penuh / Ringkas)'
      : 'Switch amount display (Full / Compact)';

  // Phase 5 — Loans, Monthly Audit Hub & Subscriptions
  String get loansMenuLabel =>
      isIndonesian ? 'Piutang & Hutang' : 'Loans & Debt';
  String get subscriptionsMenuLabel =>
      isIndonesian ? 'Tagihan Rutin' : 'Recurring Bills';
  String get monthlyAuditMenuLabel =>
      isIndonesian ? 'Audit Saldo' : 'Balance Audit';

  String auditStatusBadge(MonthlyAuditStatus status) {
    switch (status) {
      case MonthlyAuditStatus.completed:
        return isIndonesian ? 'Audit Selesai' : 'Audited';
      case MonthlyAuditStatus.dismissed:
        return isIndonesian ? 'Ditunda' : 'Dismissed';
      case MonthlyAuditStatus.pending:
        return isIndonesian ? 'Perlu Audit' : 'Pending';
    }
  }

  String get loansTitle =>
      isIndonesian ? 'Piutang & Hutang' : 'Receivables & Payables';
  String get loansLoadErrorTitle => isIndonesian
      ? 'Gagal memuat Piutang & Hutang'
      : 'Failed to load Receivables & Payables';
  String get allLoansTabLabel => isIndonesian ? 'Semua' : 'All';
  String get receivablesTabLabel => isIndonesian ? 'Piutang' : 'Receivables';
  String get payablesTabLabel => isIndonesian ? 'Hutang Saya' : 'Payables';
  String get addLoanButton => isIndonesian ? 'Catat Pinjaman' : 'Record Loan';
  String get editLoanTitle =>
      isIndonesian ? 'Ubah Pinjaman / Hutang' : 'Edit Receivable / Payable';
  String get totalPrincipalLabel =>
      isIndonesian ? 'Total Pokok' : 'Total Principal';
  String get totalPaidLabel => isIndonesian ? 'Sudah Dibayar' : 'Total Paid';
  String get totalRemainingLabel =>
      isIndonesian ? 'Sisa Pokok' : 'Remaining Balance';

  String loanDirectionLabel(LoanDirection direction) =>
      direction == LoanDirection.receivable
      ? (isIndonesian ? 'Piutang (Orang Lain)' : 'Receivable (Lent Out)')
      : (isIndonesian ? 'Hutang Saya' : 'Payable (Borrowed)');

  String loanStatusLabel(LoanStatus status) => status == LoanStatus.lunas
      ? (isIndonesian ? 'Lunas' : 'Settled')
      : (isIndonesian ? 'Belum Lunas' : 'Unpaid');

  String fundingModeLabel(PayableFundingMode mode) =>
      mode == PayableFundingMode.directCover
      ? (isIndonesian ? 'Talangan Langsung' : 'Direct Cover')
      : (isIndonesian ? 'Masuk ke Akun' : 'Deposit to Account');

  String get fundingModeHint => isIndonesian
      ? 'Masuk ke Akun menambah saldo akun saat berhutang; Talangan Langsung mencatat hutang tanpa menambah saldo akun.'
      : 'Deposit to Account increases account balance; Direct Cover records debt without adding cash to an account.';

  String borrowerFieldLabel(LoanDirection direction) =>
      direction == LoanDirection.receivable
      ? (isIndonesian ? 'Nama Peminjam' : 'Borrower Name')
      : (isIndonesian ? 'Nama Pemberi Pinjaman' : 'Lender Name');

  String get borrowerRequiredError => isIndonesian
      ? 'Nama pihak terkait wajib diisi.'
      : 'Counterparty name is required.';
  String get principalAmountLabel =>
      isIndonesian ? 'Nominal Pokok (Rp)' : 'Principal Amount (Rp)';
  String get loanDateLabel =>
      isIndonesian ? 'Tanggal Catat (WIB)' : 'Loan Date (WIB)';
  String get dueDateOptionalLabel =>
      isIndonesian ? 'Jatuh Tempo (Opsional)' : 'Due Date (Optional)';
  String get noDueDateLabel =>
      isIndonesian ? 'Belum ditentukan' : 'Not specified';
  String get fundingModeFieldLabel =>
      isIndonesian ? 'Mode Pencatatan Hutang' : 'Funding Mode';
  String get loanDetailTitle =>
      isIndonesian ? 'Detail Pinjaman' : 'Loan Detail';
  String get remainingBalanceLabel =>
      isIndonesian ? 'Sisa Pokok' : 'Remaining Principal';
  String get loanMutationsTitle =>
      isIndonesian ? 'Riwayat Mutasi Pinjaman' : 'Loan Mutation History';
  String get repayButton => isIndonesian ? 'Bayar / Cicil' : 'Repay';
  String get repaySheetTitle =>
      isIndonesian ? 'Pembayaran / Cicilan' : 'Loan Repayment';
  String repayAmountLabel(String formattedRemaining) => isIndonesian
      ? 'Nominal Bayar (Maks. $formattedRemaining)'
      : 'Repayment Amount (Max $formattedRemaining)';
  String get payFullButton =>
      isIndonesian ? 'Lunasi Semua' : 'Pay Full Remaining';
  String get repayAccountLabel =>
      isIndonesian ? 'Akun Pembayaran / Penerimaan' : 'Settlement Account';
  String get repayExceedsRemainingError => isIndonesian
      ? 'Nominal pembayaran melebihi sisa pokok.'
      : 'Amount exceeds remaining principal.';
  String get loanCreatedSuccess => isIndonesian
      ? 'Catatan pinjaman berhasil dibuat.'
      : 'Loan record created.';
  String get loanUpdatedSuccess => isIndonesian
      ? 'Catatan pinjaman berhasil diperbarui.'
      : 'Loan record updated.';
  String get loanDeletedSuccess => isIndonesian
      ? 'Catatan pinjaman dan mutasi terkait berhasil dihapus.'
      : 'Loan record and linked ledger mutations deleted.';
  String get loanRepaidSuccess => isIndonesian
      ? 'Pembayaran pinjaman berhasil dicatat.'
      : 'Repayment recorded.';
  String get deleteLoanConfirmTitle =>
      isIndonesian ? 'Hapus Catatan Pinjaman?' : 'Delete Loan Record?';
  String deleteLoanConfirmBody(String counterparty) => isIndonesian
      ? 'Menghapus pinjaman "$counterparty" juga akan menghapus seluruh mutasi ledger terkait secara atomik. Lanjutkan?'
      : 'Deleting "$counterparty" will also remove all linked ledger transactions atomically. Continue?';
  String get loansEmptyTitle => isIndonesian
      ? 'Belum ada catatan piutang atau hutang.'
      : 'No receivables or payables recorded yet.';

  String get subscriptionsTitle =>
      isIndonesian ? 'Langganan & Tagihan Rutin' : 'Subscriptions & Bills';
  String get subscriptionsLoadErrorTitle => isIndonesian
      ? 'Gagal memuat Tagihan Rutin'
      : 'Failed to load Recurring Bills';
  String get addSubscriptionButton =>
      isIndonesian ? 'Tambah Tagihan' : 'Add Bill';
  String get editSubscriptionTitle =>
      isIndonesian ? 'Ubah Tagihan Rutin' : 'Edit Recurring Bill';
  String get subscriptionNameLabel =>
      isIndonesian ? 'Nama Layanan / Tagihan' : 'Service / Bill Name';
  String get subscriptionNameRequiredError =>
      isIndonesian ? 'Nama tagihan wajib diisi.' : 'Bill name is required.';
  String get subscriptionAmountLabel =>
      isIndonesian ? 'Estimasi Nominal (Rp)' : 'Estimated Amount (Rp)';
  String get billingCycleFieldLabel =>
      isIndonesian ? 'Siklus Tagihan' : 'Billing Cycle';
  String get nextDueDateFieldLabel =>
      isIndonesian ? 'Jatuh Tempo Berikutnya' : 'Next Due Date';
  String get remindDaysLabel =>
      isIndonesian ? 'Ingatkan Sebelum (Hari)' : 'Remind Days Before';
  String get remindDaysInvalidError => isIndonesian
      ? 'Masukkan angka 0 sampai 365 hari.'
      : 'Enter a whole number between 0 and 365.';
  String get defaultAccountOptionalLabel => isIndonesian
      ? 'Akun Pembayaran Default (Opsional)'
      : 'Default Account (Optional)';
  String get noDefaultAccountLabel =>
      isIndonesian ? 'Pilih manual saat bayar' : 'Select when paying';
  String get isActiveBillLabel =>
      isIndonesian ? 'Tagihan Aktif' : 'Active Bill';
  String get subscriptionStatusScheduled =>
      isIndonesian ? 'Terjadwal' : 'Scheduled';
  String get subscriptionStatusInactive =>
      isIndonesian ? 'Nonaktif' : 'Inactive';
  String get subscriptionsEmptyTitle => isIndonesian
      ? 'Belum ada langganan atau tagihan rutin.'
      : 'No recurring bills configured yet.';
  String get recentPaymentsTitle =>
      isIndonesian ? 'Riwayat Pembayaran Terbaru' : 'Recent Payments';
  String get recentPaymentsEmpty => isIndonesian
      ? 'Belum ada riwayat pembayaran tagihan.'
      : 'No recent bill payments yet.';
  String get subscriptionCreatedSuccess =>
      isIndonesian ? 'Tagihan rutin berhasil ditambahkan.' : 'Bill created.';
  String get subscriptionUpdatedSuccess =>
      isIndonesian ? 'Tagihan rutin berhasil diperbarui.' : 'Bill updated.';
  String get subscriptionDeletedSuccess =>
      isIndonesian ? 'Tagihan rutin berhasil dihapus.' : 'Bill deleted.';
  String get deleteSubscriptionConfirmTitle =>
      isIndonesian ? 'Hapus Tagihan Rutin?' : 'Delete Recurring Bill?';
  String deleteSubscriptionConfirmBody(String name) => isIndonesian
      ? 'Hapus tagihan "$name"? Riwayat transaksi pengeluaran sebelumnya tetap aman di ledger.'
      : 'Delete "$name"? Past expense transactions remain safely recorded in your ledger.';

  // Phase 6 — AI Scan Struk & Rate Limit
  String get scanReceiptCta => isIndonesian ? 'Scan Struk' : 'Scan Receipt';
  String get scanReceiptTitle =>
      isIndonesian ? 'AI Scan Struk Belanja' : 'AI Receipt Scanner';
  String get scanReceiptSubtitle => isIndonesian
      ? 'Ambil foto atau pilih dari galeri, lalu koreksi item sebelum disimpan ke ledger.'
      : 'Capture or choose a receipt photo, then review items before saving.';
  String get scanFromCameraLabel =>
      isIndonesian ? 'Ambil Foto (Kamera)' : 'Take Photo (Camera)';
  String get scanFromGalleryLabel =>
      isIndonesian ? 'Pilih dari Galeri' : 'Choose from Gallery';
  String get scanProcessingLabel => isIndonesian
      ? 'Mengompres & memindai struk dengan AI...'
      : 'Compressing & scanning receipt with AI...';
  String get scanLockedTitle => isIndonesian
      ? 'AI Scan Struk Terkunci Sementara'
      : 'AI Receipt Scanner Locked';
  String scanLockedCountdownLabel(String countdown, String? unlockWib) =>
      isIndonesian
      ? 'Tunggu $countdown${unlockWib != null ? ' • Buka pada $unlockWib' : ''}'
      : 'Wait $countdown${unlockWib != null ? ' • Unlocks at $unlockWib' : ''}';
  String get scanLockedChipPrefix => isIndonesian ? 'Terkunci' : 'Locked';
  String get receiptReviewTitle =>
      isIndonesian ? 'Koreksi Hasil Scan Struk' : 'Review Scanned Receipt';
  String get receiptReviewSubtitle => isIndonesian
      ? 'Pastikan merchant, daftar item, dan total akhir sudah sesuai.'
      : 'Verify merchant, line items, and final total before saving.';
  String get receiptMerchantLabel =>
      isIndonesian ? 'Nama Toko / Merchant' : 'Merchant / Store Name';
  String get receiptMerchantRequiredError => isIndonesian
      ? 'Nama toko atau merchant wajib diisi.'
      : 'Merchant name is required.';
  String get receiptDateMissingHint => isIndonesian
      ? 'Tanggal struk tidak terdeteksi — menggunakan waktu sekarang (WIB).'
      : 'Receipt date not detected — defaulting to current WIB time.';
  String get receiptTotalMismatchHint => isIndonesian
      ? 'Total asli pada struk sedikit berbeda dari penjumlahan item; periksa kembali item atau biaya tambahan.'
      : 'Detected receipt total differs from item sum; please verify items or adjustment fee.';
  String get receiptItemsSectionTitle =>
      isIndonesian ? 'Daftar Item Struk' : 'Receipt Line Items';
  String get addReceiptItemButton => isIndonesian ? 'Tambah Item' : 'Add Item';
  String get receiptItemNameLabel => isIndonesian ? 'Nama Item' : 'Item Name';
  String get receiptItemNameRequiredError =>
      isIndonesian ? 'Nama item wajib diisi.' : 'Item name is required.';
  String get receiptItemQtyLabel => isIndonesian ? 'Qty' : 'Qty';
  String get receiptItemSubtotalLabel =>
      isIndonesian ? 'Subtotal (Rp)' : 'Subtotal (Rp)';
  String get receiptAdjustmentFeeLabel => isIndonesian
      ? 'Biaya Tambahan / Diskon (Rp)'
      : 'Additional Fee / Discount (Rp)';
  String get receiptAdjustmentAddLabel =>
      isIndonesian ? '+ Biaya / Pajak' : '+ Fee / Tax';
  String get receiptAdjustmentDiscountLabel =>
      isIndonesian ? '− Diskon / Promo' : '− Discount';
  String get receiptComputedTotalLabel =>
      isIndonesian ? 'Total Akhir Pengeluaran' : 'Final Expense Total';
  String get receiptTotalInvalidError => isIndonesian
      ? 'Total akhir pengeluaran harus lebih dari Rp 0.'
      : 'Final expense total must be greater than Rp 0.';
  String get receiptSavedSuccess => isIndonesian
      ? 'Transaksi hasil scan struk berhasil disimpan.'
      : 'Scanned receipt transaction saved.';
  String get retakePhotoButton => isIndonesian ? 'Foto Ulang' : 'Retake Photo';

  // Phase 7 — Agenda, Monthly Calendar, Schedules, To-Dos & Native Sync
  String get agendaTitle => 'Agenda';
  String get agendaLoadErrorTitle =>
      isIndonesian ? 'Gagal memuat Agenda' : 'Failed to load Agenda';
  String get agendaSchedulesTabLabel =>
      isIndonesian ? 'Kalender & Jadwal' : 'Calendar & Schedules';
  String get agendaTodosTabLabel =>
      isIndonesian ? 'Papan To-Do' : 'To-Do Board';
  String get todayButton => isIndonesian ? 'Hari Ini' : 'Today';
  String get addScheduleButton =>
      isIndonesian ? 'Tambah Jadwal' : 'Add Schedule';
  String get editScheduleTitle =>
      isIndonesian ? 'Ubah Jadwal' : 'Edit Schedule';
  String get scheduleTitleLabel =>
      isIndonesian ? 'Judul Jadwal' : 'Schedule Title';
  String get scheduleTitleRequiredError => isIndonesian
      ? 'Judul jadwal wajib diisi.'
      : 'Schedule title is required.';
  String get scheduleDescriptionLabel => isIndonesian
      ? 'Catatan / Lokasi (Opsional)'
      : 'Notes / Location (Optional)';
  String get scheduleCategoryLabel =>
      isIndonesian ? 'Kategori Jadwal' : 'Category';
  String get scheduleAllDayLabel =>
      isIndonesian ? 'Seharian Penuh (All-Day)' : 'All-Day Event';
  String get scheduleStartAtLabel =>
      isIndonesian ? 'Mulai (WIB)' : 'Starts (WIB)';
  String get scheduleEndAtOptionalLabel =>
      isIndonesian ? 'Selesai (WIB, Opsional)' : 'Ends (WIB, Optional)';
  String get scheduleNoEndTimeLabel =>
      isIndonesian ? 'Tanpa waktu selesai' : 'No end time';
  String get scheduleEndBeforeStartError => isIndonesian
      ? 'Waktu selesai tidak boleh lebih awal dari waktu mulai.'
      : 'End time cannot be earlier than start time.';
  String get scheduleReminderLabel =>
      isIndonesian ? 'Pengingat Lokal' : 'Local Reminder';

  String remindOptionLabel(int minutes) {
    if (minutes <= 0) {
      return isIndonesian ? 'Tanpa Pengingat' : 'No Reminder';
    }
    if (minutes >= 1440) {
      return isIndonesian ? 'H-1 (1 Hari Sebelumnya)' : '1 Day Before';
    }
    if (minutes == 60) {
      return isIndonesian ? '1 Jam Sebelumnya' : '1 Hour Before';
    }
    return isIndonesian
        ? '$minutes Menit Sebelumnya'
        : '$minutes Minutes Before';
  }

  String schedulesForDayTitle(String dateLabel) =>
      isIndonesian ? 'Jadwal • $dateLabel' : 'Schedules • $dateLabel';
  String get schedulesForDayEmpty => isIndonesian
      ? 'Belum ada jadwal pada tanggal ini.'
      : 'No schedules for this date yet.';
  String get scheduleCompletedBadge => isIndonesian ? 'Selesai' : 'Completed';
  String get scheduleCreatedSuccess =>
      isIndonesian ? 'Jadwal berhasil ditambahkan.' : 'Schedule added.';
  String get scheduleUpdatedSuccess =>
      isIndonesian ? 'Jadwal berhasil diperbarui.' : 'Schedule updated.';
  String get scheduleDeletedSuccess =>
      isIndonesian ? 'Jadwal berhasil dihapus.' : 'Schedule deleted.';
  String get deleteScheduleConfirmTitle =>
      isIndonesian ? 'Hapus Jadwal?' : 'Delete Schedule?';
  String deleteScheduleConfirmBody(String title) => isIndonesian
      ? 'Hapus jadwal "$title" dari database Asisten Hub beserta pengingat lokal terkait?'
      : 'Delete "$title" from Asisten Hub and cancel any local reminder?';

  String get enableLocalReminderButton =>
      isIndonesian ? 'Aktifkan Pengingat' : 'Set Reminder';
  String get activeLocalReminderBadge =>
      isIndonesian ? 'Pengingat Aktif' : 'Reminder Active';
  String get cancelLocalReminderButton =>
      isIndonesian ? 'Matikan Pengingat' : 'Cancel Reminder';
  String get reminderDisabledStatusLabel =>
      isIndonesian ? 'Pengingat Mati' : 'Reminder Off';
  String get reminderCompletedStatusLabel =>
      isIndonesian ? 'Jadwal Selesai' : 'Completed';
  String get reminderExpiredStatusLabel =>
      isIndonesian ? 'Pengingat Lewat' : 'Reminder Passed';
  String reminderWillTriggerChip(int minutes) =>
      isIndonesian ? 'Pengingat ${minutes}m sblm' : 'Remind ${minutes}m before';

  String get nativeNotSupportedMsg => isIndonesian
      ? 'Notifikasi pengingat perangkat hanya tersedia pada Android & iOS.'
      : 'Local notifications are only available on Android & iOS.';
  String get reminderScheduledSuccess => isIndonesian
      ? 'Pengingat lokal WIB berhasil dijadwalkan (tepat waktu).'
      : 'Local WIB reminder scheduled (exact alarm).';
  String get reminderScheduledInexactMsg => isIndonesian
      ? 'Pengingat dijadwalkan, tetapi izin "Alarm & pengingat" belum aktif sehingga notifikasi bisa terlambat beberapa menit.'
      : 'Reminder scheduled without "Alarms & reminders" permission; delivery may be delayed by Android.';
  String get reminderCancelledSuccess =>
      isIndonesian ? 'Pengingat lokal dimatikan.' : 'Local reminder cancelled.';
  String get reminderPermissionDeniedMsg => isIndonesian
      ? 'Izin notifikasi ditolak atau nonaktif. Aktifkan izin Notifikasi di Pengaturan Aplikasi HP.'
      : 'Notification permission denied or disabled. Enable Notifications in device App Settings.';
  String get reminderPastOrOffMsg => isIndonesian
      ? 'Waktu pengingat sudah lewat, jadwal selesai, atau pengingat dimatikan.'
      : 'Reminder time has already passed, schedule is completed, or reminder is turned off.';
  String get reminderDisabledMsg => isIndonesian
      ? 'Pengingat jadwal dimatikan (0 menit). Ubah opsi pengingat di menu Edit.'
      : 'Schedule reminder is off (0 min). Change the reminder option in Edit.';
  String get reminderCompletedMsg => isIndonesian
      ? 'Jadwal sudah selesai sehingga pengingat tidak perlu dijadwalkan.'
      : 'Schedule is already completed, so no reminder is scheduled.';
  String get reminderPastMsg => isIndonesian
      ? 'Waktu pengingat sudah lewat dari jam sekarang. Atur ulang jam mulai di Edit.'
      : 'Reminder trigger time is already in the past. Update the start time in Edit.';
  String reminderScheduleFailedMsg(String? detail) {
    final base = isIndonesian
        ? 'Gagal menjadwalkan pengingat lokal.'
        : 'Failed to schedule local reminder.';
    final clean = detail?.trim();
    if (clean == null || clean.isEmpty) return base;
    return '$base ($clean)';
  }

  String get testNotificationButton =>
      isIndonesian ? 'Uji Notifikasi HP Sekarang' : 'Send Test Notification';
  String get testNotificationTitle =>
      isIndonesian ? 'Tes Pengingat Asisten Hub' : 'Asisten Hub Reminder Test';
  String get testNotificationBody => isIndonesian
      ? 'Notifikasi lokal WIB dan izin alarm perangkat Anda sudah aktif.'
      : 'Your local WIB notification channel and permissions are active.';
  String get testNotificationSentExactMsg => isIndonesian
      ? 'Notifikasi uji terkirim dan izin alarm presisi sudah aktif.'
      : 'Test notification sent and exact alarm permission is enabled.';
  String get testNotificationSentInexactMsg => isIndonesian
      ? 'Notifikasi uji terkirim, tetapi izin "Alarm & pengingat" belum aktif agar pengingat terjadwal tepat waktu.'
      : 'Test notification sent, but enable "Alarms & reminders" for exact scheduled timing.';
  String get backgroundSyncInfoHint => isIndonesian
      ? 'Jika izin notifikasi aktif, sistem menjadwalkan alarm tepat waktu (AlarmClock) & sinkronisasi background ±15 menit.'
      : 'Once enabled, schedules use exact alarms (AlarmClock) plus ~15 min background sync.';
  String notifDiagPermissionRow(bool enabled) => isIndonesian
      ? 'Izin Notifikasi: ${enabled ? 'Aktif' : 'Nonaktif'}'
      : 'Notification Permission: ${enabled ? 'Active' : 'Disabled'}';
  String notifDiagExactAlarmRow(bool enabled) => isIndonesian
      ? 'Alarm Tepat Waktu (Saat APK Ditutup): ${enabled ? 'Aktif' : 'Belum Aktif'}'
      : 'Exact Alarms (When App Closed): ${enabled ? 'Active' : 'Not Active'}';
  String notifDiagBgSyncRow(String? info) => isIndonesian
      ? 'Sync Background Terakhir: ${info ?? 'Belum ada riwayat'}'
      : 'Last Background Sync: ${info ?? 'No runs recorded yet'}';
  String get enableExactAlarmButton => isIndonesian
      ? 'Aktifkan Alarm Latar Belakang'
      : 'Enable Background Exact Alarms';

  String get schedulePastTriggerHint => isIndonesian
      ? 'Catatan: waktu pemicu pengingat sudah lewat dari jam sekarang.'
      : 'Note: reminder trigger time is already in the past.';
  String get offlineBannerMsg => isIndonesian
      ? 'Koneksi internet terputus. Data & notifikasi tertahan akan disinkronkan saat online.'
      : 'You are offline. Held data & notifications will sync once internet returns.';
  String catchUpDeliveredBannerMsg(int count) => isIndonesian
      ? 'Terhubung kembali • $count notifikasi tertahan ditampilkan.'
      : 'Back online • $count held notification(s) delivered.';
  String catchUpScheduleTitle(String title) => title;
  String catchUpScheduleBody(
    String category,
    String time24Wib,
    bool isAllDay,
  ) => isAllDay
      ? (isIndonesian
            ? '$category • Jadwal hari ini (WIB)'
            : '$category • Today all-day (WIB)')
      : (isIndonesian
            ? '$category • Pukul $time24Wib WIB'
            : '$category • At $time24Wib WIB');
  String catchUpBillTitle(String name, bool isOverdue) => isOverdue
      ? (isIndonesian ? 'Tagihan Terlambat: $name' : 'Overdue Bill: $name')
      : (isIndonesian ? 'Pengingat Tagihan: $name' : 'Bill Reminder: $name');
  String catchUpBillBody(String formattedAmount, int daysUntilDue) {
    if (daysUntilDue < 0) {
      final days = daysUntilDue.abs();
      return isIndonesian
          ? '$formattedAmount • Terlambat $days hari'
          : '$formattedAmount • Overdue by $days day(s)';
    }
    if (daysUntilDue == 0) {
      return isIndonesian
          ? '$formattedAmount • Jatuh tempo hari ini'
          : '$formattedAmount • Due today';
    }
    return isIndonesian
        ? '$formattedAmount • Jatuh tempo $daysUntilDue hari lagi'
        : '$formattedAmount • Due in $daysUntilDue day(s)';
  }

  String catchUpTodoSummaryTitle(int count) => isIndonesian
      ? '$count To-Do Hari Ini Belum Selesai'
      : '$count Pending To-Do(s) Today';

  String catchUpTodoSummaryBody(List<String> titles) {
    final preview = titles.take(3).join(' • ');
    final extra = titles.length - 3;
    if (extra > 0) {
      return isIndonesian
          ? '$preview (+$extra lainnya)'
          : '$preview (+$extra more)';
    }
    return preview;
  }

  String get syncBannerNote => isIndonesian
      ? 'Jadwal tersimpan di database Asisten Hub. Izin notifikasi & alarm presisi diminta hanya saat Anda mengaktifkan pengingat.'
      : 'Schedules live in Asisten Hub database. Notification & exact-alarm permissions are requested only when enabling a reminder.';

  String get agendaNotificationsDisabledBanner => isIndonesian
      ? 'Notifikasi Agenda sedang dimatikan di Pengaturan (tersinkron dengan Web). Jadwal notifikasi lokal dibatalkan.'
      : 'Agenda notifications are turned off in Settings (synced with Web). Pending local notifications are cancelled.';
  String get openSettingsButton =>
      isIndonesian ? 'Buka Pengaturan' : 'Open Settings';
  String get reminderGlobalDisabledMsg => isIndonesian
      ? 'Aktifkan dulu Notifikasi Agenda di Pengaturan untuk menjadwalkan pengingat.'
      : 'Enable Agenda Notifications in Settings first to schedule reminders.';

  String get addTodoButton => isIndonesian ? 'Tambah To-Do' : 'Add To-Do';
  String get editTodoTitle => isIndonesian ? 'Ubah To-Do' : 'Edit To-Do';
  String get todoTitleLabel => isIndonesian ? 'Judul Tugas' : 'Task Title';
  String get todoTitleRequiredError =>
      isIndonesian ? 'Judul tugas wajib diisi.' : 'Task title is required.';
  String get todoTargetDateLabel =>
      isIndonesian ? 'Tanggal Target (WIB)' : 'Target Date (WIB)';
  String get todoPriorityFieldLabel => isIndonesian ? 'Prioritas' : 'Priority';
  String get todoAutoRolloverItemLabel => isIndonesian
      ? 'Pindahkan otomatis ke esok hari jika belum selesai'
      : 'Auto-rollover to next day if incomplete';
  String autoRolloverBannerText(int rolledCount, bool enabled) {
    if (!enabled) {
      return isIndonesian
          ? 'Auto-rollover backend sedang nonaktif.'
          : 'Backend auto-rollover is turned off.';
    }
    if (rolledCount > 0) {
      return isIndonesian
          ? '$rolledCount tugas tertunda otomatis dipindahkan ke hari ini.'
          : '$rolledCount pending task(s) automatically rolled over to today.';
    }
    return isIndonesian
        ? 'Tugas belum selesai otomatis mengikuti hari WIB aktif.'
        : 'Incomplete tasks with auto-rollover move to the next WIB day automatically.';
  }

  String get todoCreatedSuccess =>
      isIndonesian ? 'Tugas berhasil ditambahkan.' : 'To-Do created.';
  String get todoUpdatedSuccess =>
      isIndonesian ? 'Tugas berhasil diperbarui.' : 'To-Do updated.';
  String get todoDeletedSuccess =>
      isIndonesian ? 'Tugas berhasil dihapus.' : 'To-Do deleted.';
  String get deleteTodoConfirmTitle =>
      isIndonesian ? 'Hapus To-Do?' : 'Delete To-Do?';
  String deleteTodoConfirmBody(String title) =>
      isIndonesian ? 'Hapus tugas "$title"?' : 'Delete task "$title"?';

  String get agendaSettingsTitle => isIndonesian
      ? 'Sinkronisasi & Pengaturan Server'
      : 'Sync & Server Settings';
  String get agendaNotificationsSettingLabel => isIndonesian
      ? 'Notifikasi Agenda & Tagihan'
      : 'Agenda & Bill Notifications';
  String get agendaNotificationsSettingHint => isIndonesian
      ? 'Tersinkron dengan Web. Jika aktif, jadwal, To-Do hari ini, dan tagihan akan dijadwalkan ke notifikasi HP.'
      : 'Synced with Web. Schedules local notifications for events, today\'s To-Dos, and due bills when enabled.';
  String get autoRolloverSettingLabel =>
      isIndonesian ? 'Auto-Rollover To-Do Harian' : 'Daily To-Do Auto-Rollover';
  String get autoRolloverSettingHint => isIndonesian
      ? 'Pindahkan tugas belum selesai dari hari sebelumnya saat Dashboard/Agenda dibuka.'
      : 'Automatically carry unfinished tasks into today on WIB rollover.';
  String get defaultBillRemindDaysLabel => isIndonesian
      ? 'Pengingat Default Tagihan'
      : 'Default Bill Reminder Lead Time';
  String billRemindDaysOptionLabel(int days) {
    if (days <= 0) {
      return isIndonesian ? 'Hari H jatuh tempo' : 'On due date';
    }
    return isIndonesian ? '$days hari sebelumnya' : '$days day(s) before';
  }

  // Phase 8 Export PDF
  String get exportPdfCta => 'Export PDF';
  String get exportPdfSheetTitle =>
      isIndonesian ? 'Pratinjau Laporan PDF' : 'PDF Report Preview';
  String get exportPdfPreparing => isIndonesian
      ? 'Mengambil seluruh data akun & transaksi untuk PDF...'
      : 'Fetching complete accounts & ledger data for PDF...';
  String get exportPdfIncompleteError => isIndonesian
      ? 'Data transaksi belum lengkap terambil dari server sehingga PDF tidak dibuat.'
      : 'Incomplete transaction data received from server; PDF export was aborted.';
  String get exportPdfGenerateError => isIndonesian
      ? 'Gagal membuat dokumen laporan PDF.'
      : 'Failed to generate PDF report.';
  String get savePdfToFolderButton =>
      isIndonesian ? 'Simpan ke Folder' : 'Save to Folder';
  String get sharePdfButton => isIndonesian ? 'Bagikan PDF' : 'Share PDF';
  String get savePdfDialogTitle => isIndonesian
      ? 'Pilih Folder Simpan Laporan PDF'
      : 'Choose Folder to Save PDF Report';
  String savePdfSuccessMsg(String? location) {
    if (location == null || location.isEmpty) {
      return isIndonesian
          ? 'Laporan PDF berhasil disimpan.'
          : 'PDF report saved.';
    }
    return isIndonesian
        ? 'Laporan PDF tersimpan ke lokasi pilihan Anda.'
        : 'PDF report saved to your chosen location.';
  }

  String get savePdfCancelledMsg => isIndonesian
      ? 'Penyimpanan laporan PDF dibatalkan.'
      : 'Saving PDF report was cancelled.';
  String get savePdfPermissionDeniedMsg => isIndonesian
      ? 'Izin akses penyimpanan ditolak. Aktifkan izin Penyimpanan di Pengaturan Aplikasi HP untuk menyimpan PDF.'
      : 'Storage permission denied. Enable Storage access in device App Settings to save PDF.';
  String get sharePdfFailedMsg => isIndonesian
      ? 'Gagal membuka dialog bagikan PDF.'
      : 'Failed to open share sheet.';
  String get pdfReportTitle => isIndonesian
      ? 'Laporan Keuangan Asisten Hub'
      : 'Asisten Hub Financial Report';
  String get pdfPeriodLabel => isIndonesian ? 'Periode' : 'Period';
  String get pdfFilterLabel => isIndonesian ? 'Filter Aktif' : 'Active Filter';
  String get pdfGeneratedAtLabel =>
      isIndonesian ? 'Dibuat Pada (WIB)' : 'Generated (WIB)';
  String get pdfTotalBalanceLabel => isIndonesian
      ? 'Total Saldo Riil (Semua Akun)'
      : 'Total Real Balance (All Accounts)';
  String get pdfIncomeLabel => isIndonesian ? 'Pemasukan' : 'Income';
  String get pdfExpenseLabel => isIndonesian ? 'Pengeluaran' : 'Expense';
  String get pdfAdjustmentLabel => isIndonesian ? 'Penyesuaian' : 'Adjustment';
  String get pdfAccountsSectionTitle => isIndonesian
      ? 'Ringkasan Saldo Multi-Akun'
      : 'Multi-Account Balance Summary';
  String get pdfTransactionsSectionTitle =>
      isIndonesian ? 'Rincian Transaksi Ledger' : 'Ledger Transactions Detail';
  String get pdfNoTransactionsText => isIndonesian
      ? 'Tidak ada transaksi pada periode dan filter ini.'
      : 'No transactions recorded for this period and filter.';
  String get pdfColAccountName => isIndonesian ? 'Nama Akun' : 'Account';
  String get pdfColAccountKind => isIndonesian ? 'Jenis' : 'Type';
  String get pdfColBalance => isIndonesian ? 'Saldo (IDR)' : 'Balance (IDR)';
  String get pdfColDateWib => isIndonesian ? 'Tanggal (WIB)' : 'Date (WIB)';
  String get pdfColTitle => isIndonesian ? 'Judul & Catatan' : 'Title & Note';
  String get pdfColCategory => isIndonesian ? 'Kategori / Jenis' : 'Category';
  String get pdfColAmount => isIndonesian ? 'Nominal' : 'Amount';
  String pdfPageOfLabel(int page, int total) =>
      isIndonesian ? 'Halaman $page dari $total' : 'Page $page of $total';
  String pdfSummaryCountNote(int count) => isIndonesian
      ? 'Total $count transaksi lengkap'
      : '$count complete transactions';
  String pdfPreviewMetaLabel(int accountsCount, int transactionsCount) =>
      isIndonesian
      ? '$accountsCount akun • $transactionsCount transaksi'
      : '$accountsCount accounts • $transactionsCount transactions';

  // Foundation / Config Diagnostics
  String get envStatusTitle => isIndonesian
      ? 'Status Konfigurasi Backend'
      : 'Backend Configuration Status';
  String get envMissing => isIndonesian
      ? 'Konfigurasi env.json belum terbaca. Jalankan dengan --dart-define-from-file=env.json.'
      : 'env.json configuration not loaded. Run with --dart-define-from-file=env.json.';
  String get supabaseLabel => 'Supabase Auth';
  String get apiLabel => 'Unified API (/api/v1)';
}
