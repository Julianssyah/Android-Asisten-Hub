import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Supported UI languages. Stored locally only via `shared_preferences`
/// (never persisted to or altering the Supabase database).
enum AppLanguage {
  indonesian('id', Locale('id', 'ID'), 'Bahasa Indonesia'),
  english('en', Locale('en', 'US'), 'English');

  const AppLanguage(this.code, this.locale, this.nativeLabel);

  final String code;
  final Locale locale;
  final String nativeLabel;

  static AppLanguage fromCode(String? code) {
    if (code == 'en') return AppLanguage.english;
    return AppLanguage.indonesian;
  }
}

/// Provides the preloaded [SharedPreferences] instance (overridden in `main.dart`).
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Reactive controller managing the user's selected UI language locally.
class AppLocaleNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedCode = prefs?.getString(StorageKeys.appLocaleCode);
    return AppLanguage.fromCode(savedCode);
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (state == language) return;
    state = language;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setString(StorageKeys.appLocaleCode, language.code);
  }
}

final appLocaleProvider = NotifierProvider<AppLocaleNotifier, AppLanguage>(
  AppLocaleNotifier.new,
);
