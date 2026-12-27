/// Build-time environment configuration loaded via `--dart-define-from-file=env.json`.
///
/// Only public client configuration (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, and
/// `VERCEL_API_URL`) is permitted here. Server secrets (`GEMINI_API_KEY`,
/// `SUPABASE_SERVICE_ROLE_KEY`) must never exist in Flutter code or `env.json`.
class EnvConfig {
  const EnvConfig({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.vercelApiUrl,
  });

  /// Loads configuration from compile-time `--dart-define` / `--dart-define-from-file`.
  factory EnvConfig.fromEnvironment() {
    return EnvConfig(
      supabaseUrl: _normalizeUrl(const String.fromEnvironment('SUPABASE_URL')),
      supabaseAnonKey: const String.fromEnvironment('SUPABASE_ANON_KEY').trim(),
      vercelApiUrl: _normalizeUrl(
        const String.fromEnvironment('VERCEL_API_URL'),
      ),
    );
  }

  final String supabaseUrl;
  final String supabaseAnonKey;
  final String vercelApiUrl;

  static String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.replaceAll(RegExp(r'/+$'), '');
  }

  static bool _isPlaceholder(String value) {
    final lower = value.toLowerCase();
    return lower.contains('your-project-id') ||
        lower.contains('your-supabase') ||
        lower.contains('your-deployment') ||
        lower.contains('domain-production');
  }

  static bool _isValidHttpUrl(String value, {bool allowLocalHttp = false}) {
    if (value.isEmpty || _isPlaceholder(value)) return false;
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.scheme == 'https') return true;
    if (allowLocalHttp && uri.scheme == 'http') {
      final host = uri.host.toLowerCase();
      return host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2';
    }
    return false;
  }

  bool get isCompletelyEmpty =>
      supabaseUrl.isEmpty && supabaseAnonKey.isEmpty && vercelApiUrl.isEmpty;

  bool get isSupabaseConfigured =>
      _isValidHttpUrl(supabaseUrl) &&
      supabaseAnonKey.isNotEmpty &&
      !_isPlaceholder(supabaseAnonKey);

  bool get isApiConfigured =>
      _isValidHttpUrl(vercelApiUrl, allowLocalHttp: true);

  bool get isFullyConfigured => isSupabaseConfigured && isApiConfigured;

  /// Returns non-sensitive configuration issue codes for UI diagnostics.
  List<EnvConfigIssue> get issues {
    final result = <EnvConfigIssue>[];
    if (!_isValidHttpUrl(supabaseUrl)) {
      result.add(EnvConfigIssue.invalidSupabaseUrl);
    }
    if (supabaseAnonKey.isEmpty || _isPlaceholder(supabaseAnonKey)) {
      result.add(EnvConfigIssue.missingSupabaseAnonKey);
    }
    if (!_isValidHttpUrl(vercelApiUrl, allowLocalHttp: true)) {
      result.add(EnvConfigIssue.invalidVercelApiUrl);
    }
    return result;
  }
}

enum EnvConfigIssue {
  invalidSupabaseUrl,
  missingSupabaseAnonKey,
  invalidVercelApiUrl,
}
