import 'package:asisten_pribadi/core/constants/app_constants.dart';
import 'package:asisten_pribadi/core/l10n/app_locale.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppLocaleNotifier (local-only persistence)', () {
    test('defaults to Indonesian when no local preference is saved', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(appLocaleProvider), AppLanguage.indonesian);
    });

    test('persists language switch locally in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await container
          .read(appLocaleProvider.notifier)
          .setLanguage(AppLanguage.english);

      expect(container.read(appLocaleProvider), AppLanguage.english);
      expect(prefs.getString(StorageKeys.appLocaleCode), 'en');
    });
  });
}
