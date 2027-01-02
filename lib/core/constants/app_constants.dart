/// Canonical business constants mirrored from `documentation/constants.js`
/// and `documentation/schema.sql`.
///
/// Database enum values and category names are always sent in their canonical
/// backend forms regardless of the selected UI language (`id` or `en`).
abstract final class AppConstants {
  static const String appName = 'Asisten Hub';
  static const String wibTimezone = 'Asia/Jakarta';
  static const String wibOffset = '+07:00';
  static const int wibUtcOffsetHours = 7;

  static const int accountNameMaxLength = 60;
  static const int defaultBillRemindDays = 3;
  static const int defaultScheduleRemindMinutes = 30;

  static const String adjustmentCategory = 'Penyesuaian Kondisi Uang';
  static const String internalTransferCategory = 'Pindah Saldo';
  static const String loanOutCategory = 'Pinjaman Keluar';
  static const String loanRepaymentCategory = 'Pembayaran Pinjaman';
  static const String debtInCategory = 'Pinjaman Masuk';
  static const String debtRepaymentCategory = 'Pembayaran Hutang';
  static const String openingBalanceCategory = 'Saldo Awal';

  static const List<String> incomeCategories = <String>[
    'Uang Saku',
    'Transfer',
    'Gaji / Kerja',
    'Bonus / Hadiah',
    'Lainnya',
  ];

  /// Includes `Transfer` per `documentation/constants.js` and `schema.sql`
  /// `chk_transactions_category_valid`.
  static const List<String> expenseCategories = <String>[
    'Makanan & Minuman',
    'Transportasi',
    'Shopping',
    'Tagihan & Pulsa',
    'Hiburan',
    'Kesehatan',
    'Kebutuhan Harian',
    'Transfer',
    'Lainnya',
  ];

  static const Map<TransactionType, List<String>> categoriesByType =
      <TransactionType, List<String>>{
        TransactionType.income: incomeCategories,
        TransactionType.expense: expenseCategories,
        TransactionType.adjustment: <String>[adjustmentCategory],
        TransactionType.internalTransfer: <String>[internalTransferCategory],
        TransactionType.loanOut: <String>[loanOutCategory],
        TransactionType.loanRepayment: <String>[loanRepaymentCategory],
        TransactionType.debtIn: <String>[debtInCategory],
        TransactionType.debtRepayment: <String>[debtRepaymentCategory],
        TransactionType.openingBalance: <String>[openingBalanceCategory],
      };

  static const List<TransactionType> userCreatableTypes = <TransactionType>[
    TransactionType.income,
    TransactionType.expense,
    TransactionType.adjustment,
    TransactionType.internalTransfer,
  ];

  static const List<TransactionType> userEditableTypes = <TransactionType>[
    TransactionType.income,
    TransactionType.expense,
    TransactionType.adjustment,
  ];

  static const List<String> scheduleCategories = <String>[
    'Pribadi',
    'Sekolah / Kerja',
    'Acara / Event',
    'Lainnya',
  ];

  static const List<int> scheduleRemindOptionsMinutes = <int>[
    15,
    30,
    60,
    1440,
    0,
  ];
}

enum TransactionType {
  income('income'),
  expense('expense'),
  adjustment('adjustment'),
  internalTransfer('internal_transfer'),
  loanOut('loan_out'),
  loanRepayment('loan_repayment'),
  debtIn('debt_in'),
  debtRepayment('debt_repayment'),
  openingBalance('opening_balance');

  const TransactionType(this.value);
  final String value;

  static TransactionType? fromValue(String? raw) {
    for (final type in TransactionType.values) {
      if (type.value == raw) return type;
    }
    return null;
  }
}

enum AccountKind {
  cash('cash'),
  bank('bank'),
  ewallet('ewallet'),
  investment('investment');

  const AccountKind(this.value);
  final String value;

  static AccountKind? fromValue(String? raw) {
    for (final kind in AccountKind.values) {
      if (kind.value == raw) return kind;
    }
    return null;
  }
}

enum LoanDirection {
  receivable('receivable'),
  payable('payable');

  const LoanDirection(this.value);
  final String value;

  static LoanDirection fromValue(String? raw) {
    return raw == 'payable' ? LoanDirection.payable : LoanDirection.receivable;
  }
}

enum PayableFundingMode {
  account('account'),
  directCover('direct_cover');

  const PayableFundingMode(this.value);
  final String value;

  static PayableFundingMode fromValue(String? raw) {
    return raw == 'direct_cover'
        ? PayableFundingMode.directCover
        : PayableFundingMode.account;
  }
}

enum LoanStatus {
  hutang('hutang'),
  lunas('lunas');

  const LoanStatus(this.value);
  final String value;

  static LoanStatus fromValue(String? raw) {
    return raw == 'lunas' ? LoanStatus.lunas : LoanStatus.hutang;
  }
}

enum BillingCycle {
  weekly('weekly'),
  monthly('monthly'),
  yearly('yearly');

  const BillingCycle(this.value);
  final String value;

  static BillingCycle fromValue(String? raw) {
    for (final cycle in BillingCycle.values) {
      if (cycle.value == raw) return cycle;
    }
    return BillingCycle.monthly;
  }
}

enum TodoPriority {
  high('high'),
  medium('medium'),
  low('low');

  const TodoPriority(this.value);
  final String value;
}

enum FilterPeriod {
  today('today'),
  week('week'),
  month('month'),
  year('year'),
  custom('custom');

  const FilterPeriod(this.value);
  final String value;
}

/// Non-secret local storage keys persisted via `shared_preferences`.
abstract final class StorageKeys {
  static const String appLocaleCode = 'app_locale_code';
  static const String compactCurrency = 'app_compact_currency';
  static const String scanUnlockAt = 'finance_scan_unlock_at';
  static const String lastAccountPrefix = 'finance_last_account_';
  static const String localReminderIds = 'agenda_local_reminder_ids';
  static const String suppressedReminderIds = 'agenda_suppressed_reminder_ids';
  static const String deliveredCatchUpNotifKeys =
      'agenda_catchup_delivered_notifs';
  static const String notifInstallBaselineWib = 'agenda_notif_install_baseline';
  static const String lastBgSyncInfo = 'agenda_last_bg_sync_info';
  static const String agendaNotificationsEnabled = 'agenda_notifications_enabled';
}

/// Image compression constraints matching `documentation/constants.js` and
/// `documentation/_lib/receipt.js`.
abstract final class ImageCompressionConstants {
  static const int maxWidth = 900;
  static const double quality = 0.75;
  static const String outputMime = 'image/jpeg';
  static const int maxServerPayloadBytes = 1572864; // 1.5 MB
}
