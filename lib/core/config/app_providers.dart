import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../config/env_config.dart';
import '../config/supabase_config.dart';
import '../constants/app_constants.dart';
import '../l10n/app_locale.dart';
import '../l10n/app_strings.dart';
import '../network/api_client.dart';

final envConfigProvider = Provider<EnvConfig>((ref) {
  return EnvConfig.fromEnvironment();
});

final supabaseBootstrapProvider = Provider<SupabaseBootstrapState>((ref) {
  return SupabaseBootstrapState(initialized: SupabaseConfig.isInitialized);
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final env = ref.watch(envConfigProvider);
  return ApiClient(
    envConfig: env,
    onUnauthorized: () {
      ref.read(authControllerProvider.notifier).markSessionExpired();
    },
  );
});

final appStringsProvider = Provider<AppStrings>((ref) {
  final language = ref.watch(appLocaleProvider);
  return AppStrings(language);
});

/// Controls optional compact IDR display (`Rp 10 jt`) on summary cards & lists.
/// Defaults to `false` (full Rupiah accuracy per AGENT.md).
class CompactCurrencyNotifier extends Notifier<bool> {
  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs?.getBool(StorageKeys.compactCurrency) ?? false;
  }

  Future<void> setCompact(bool value) async {
    if (state == value) return;
    state = value;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setBool(StorageKeys.compactCurrency, value);
  }

  Future<void> toggle() => setCompact(!state);
}

final compactCurrencyProvider = NotifierProvider<CompactCurrencyNotifier, bool>(
  CompactCurrencyNotifier.new,
);
