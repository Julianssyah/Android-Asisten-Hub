/// Unified REST API (`/api/v1/*`) endpoint paths matching
/// `documentation/api-v1-contract.md` and `documentation/v1/*.js`.
abstract final class ApiEndpoints {
  static const String health = '/api/v1/health';
  static const String me = '/api/v1/me';
  static const String dashboard = '/api/v1/dashboard';

  static const String accounts = '/api/v1/accounts';
  static String accountById(String id) => '/api/v1/accounts/$id';

  static const String transactions = '/api/v1/transactions';
  static String transactionById(String id) => '/api/v1/transactions/$id';

  static const String loans = '/api/v1/loans';
  static String loanById(String id) => '/api/v1/loans/$id';
  static String loanRepay(String id) => '/api/v1/loans/$id/repay';

  static const String monthlyAudit = '/api/v1/monthly-audit';

  static const String subscriptions = '/api/v1/subscriptions';
  static String subscriptionById(String id) => '/api/v1/subscriptions/$id';
  static String subscriptionPay(String id) => '/api/v1/subscriptions/$id/pay';

  static const String schedules = '/api/v1/schedules';
  static String scheduleById(String id) => '/api/v1/schedules/$id';

  static const String todos = '/api/v1/todos';
  static String todoById(String id) => '/api/v1/todos/$id';

  static const String scanReceipt = '/api/v1/scan-receipt';
  static const String settings = '/api/v1/settings';
}
