import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_providers.dart';
import 'core/config/env_config.dart';
import 'core/config/supabase_config.dart';
import 'core/l10n/app_locale.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/date_wib_formatter.dart';
import 'data/services/background_sync_service.dart';
import 'data/services/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  DateWibFormatter.ensureInitialized();
  await Future.wait(<Future<void>>[
    initializeDateFormatting('id_ID'),
    initializeDateFormatting('en_US'),
  ]);

  final prefs = await SharedPreferences.getInstance();
  await PluginLocalNotificationService(prefs: prefs)
      .getOrInitInstallBaselineWib();
  await PluginLocalNotificationService(prefs: prefs)
      .getOrInitInstallBaselineWib();
  final env = EnvConfig.fromEnvironment();
  final supabaseBootstrap = await SupabaseConfig.initialize(env);
  unawaited(PluginBackgroundWorkScheduler().initialize());

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        envConfigProvider.overrideWithValue(env),
        supabaseBootstrapProvider.overrideWithValue(supabaseBootstrap),
      ],
      child: const AsistenHubApp(),
    ),
  );
}

class AsistenHubApp extends ConsumerWidget {
  const AsistenHubApp({super.key, this.useGoogleFonts = true});

  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLocaleProvider);
    final strings = ref.watch(appStringsProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: strings.appTitle,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: AppTheme.buildLightTheme(useGoogleFonts: useGoogleFonts),
      locale: language.locale,
      supportedLocales: const <Locale>[Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
