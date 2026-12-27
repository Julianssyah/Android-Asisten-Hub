import 'package:supabase_flutter/supabase_flutter.dart';

import 'env_config.dart';

/// Result of attempting to bootstrap Supabase during app startup.
class SupabaseBootstrapState {
  const SupabaseBootstrapState({
    required this.initialized,
    this.errorMessage,
    this.errorDetailType,
  });

  final bool initialized;
  final String? errorMessage;

  /// Non-secret exception type/name when initialization fails.
  final String? errorDetailType;
}

/// Manages safe Supabase initialization without exposing keys or throwing
/// unrecoverable startup exceptions when local `env.json` is not yet configured.
abstract final class SupabaseConfig {
  static bool _isInitialized = false;

  static bool get isInitialized => _isInitialized;

  static SupabaseClient? get clientOrNull =>
      _isInitialized ? Supabase.instance.client : null;

  static Future<SupabaseBootstrapState> initialize(
    EnvConfig env, {
    bool headlessBackground = false,
  }) async {
    if (!env.isSupabaseConfigured) {
      _isInitialized = false;
      return SupabaseBootstrapState(
        initialized: false,
        errorMessage: env.isCompletelyEmpty
            ? 'ENV_NOT_PASSED'
            : 'SUPABASE_NOT_CONFIGURED',
      );
    }

    if (_isInitialized) {
      return const SupabaseBootstrapState(initialized: true);
    }

    try {
      await Supabase.initialize(
        url: env.supabaseUrl,
        publishableKey: env.supabaseAnonKey,
        authOptions: FlutterAuthClientOptions(
          autoRefreshToken: !headlessBackground,
          detectSessionInUri: !headlessBackground,
        ),
        debug: false,
      );
      _isInitialized = true;
      return const SupabaseBootstrapState(initialized: true);
    } catch (err) {
      _isInitialized = false;
      return SupabaseBootstrapState(
        initialized: false,
        errorMessage: 'SUPABASE_INIT_FAILED',
        errorDetailType: err.runtimeType.toString(),
      );
    }
  }
}
