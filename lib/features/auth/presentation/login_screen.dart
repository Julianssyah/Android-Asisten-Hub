import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/config/env_config.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/auth_service.dart';
import '../../../shared/widgets/language_selector_control.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey _bannerKey = GlobalKey();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _resolveConfigError(
    AppStrings strings,
    EnvConfig env,
    SupabaseBootstrapState bootstrap,
  ) {
    if (env.isCompletelyEmpty) {
      return strings.authEnvNotLoadedError;
    }
    if (!env.isSupabaseConfigured) {
      final invalidFields = <String>[
        if (env.issues.contains(EnvConfigIssue.invalidSupabaseUrl))
          'SUPABASE_URL',
        if (env.issues.contains(EnvConfigIssue.missingSupabaseAnonKey))
          'SUPABASE_ANON_KEY',
      ];
      if (invalidFields.isNotEmpty) {
        return strings.authEnvFieldsInvalidError(invalidFields);
      }
      return strings.authNotConfiguredError;
    }
    if (bootstrap.errorMessage == 'SUPABASE_INIT_FAILED') {
      return strings.authSupabaseInitFailedError(bootstrap.errorDetailType);
    }
    return strings.authNotConfiguredError;
  }

  String? _resolveBannerMessage({
    required AuthControllerState authState,
    required AppStrings strings,
    required EnvConfig env,
    required SupabaseBootstrapState bootstrap,
    required bool isSupabaseReady,
  }) {
    if (!isSupabaseReady) {
      return _resolveConfigError(strings, env, bootstrap);
    }
    if (authState.sessionExpiredNotice && authState.failureCode == null) {
      return strings.authSessionExpired;
    }
    switch (authState.failureCode) {
      case AuthFailureCode.invalidCredentials:
        return strings.authInvalidCredentials;
      case AuthFailureCode.emailNotConfirmed:
        return strings.authEmailNotConfirmed;
      case AuthFailureCode.invalidApiKey:
        return strings.authInvalidApiKey;
      case AuthFailureCode.rateLimited:
        return strings.authRateLimited;
      case AuthFailureCode.networkError:
        return strings.authNetworkError;
      case AuthFailureCode.notConfigured:
        return _resolveConfigError(strings, env, bootstrap);
      case AuthFailureCode.sessionExpired:
        return strings.authSessionExpired;
      case AuthFailureCode.unknown:
        return strings.authGenericError(authState.failureDiagnosticCode);
      case null:
        return null;
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final ok = await ref
        .read(authControllerProvider.notifier)
        .signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

    if (!ok && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final bannerCtx = _bannerKey.currentContext;
        if (bannerCtx != null) {
          Scrollable.ensureVisible(
            bannerCtx,
            duration: const Duration(milliseconds: 220),
            alignment: 0.1,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final env = ref.watch(envConfigProvider);
    final bootstrap = ref.watch(supabaseBootstrapProvider);
    final authService = ref.watch(authServiceProvider);
    final authState = ref.watch(authControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    // Require actual AuthService readiness so failed Supabase.initialize
    // is never masked by env.isSupabaseConfigured alone.
    final isSupabaseReady = authService.isConfigured;
    final bannerMessage = _resolveBannerMessage(
      authState: authState,
      strings: strings,
      env: env,
      bootstrap: bootstrap,
      isSupabaseReady: isSupabaseReady,
    );
    final showAsError = !isSupabaseReady
        ? authState.failureCode == AuthFailureCode.notConfigured
        : authState.failureCode != null;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerRight,
                    child: Semantics(
                      label: strings.languageLabel,
                      child: const LanguageSelectorControl(compact: true),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Image.asset(
                      'assets/images/logo.png',
                      height: 44,
                      fit: BoxFit.contain,
                      semanticLabel: strings.appTitle,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.appSubtitle,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              strings.loginTitle,
                              textAlign: TextAlign.center,
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              strings.loginSubtitle,
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (bannerMessage != null) ...<Widget>[
                              KeyedSubtree(
                                key: _bannerKey,
                                child: _LoginStatusBanner(
                                  message: bannerMessage,
                                  isWarning: !isSupabaseReady && !showAsError,
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextFormField(
                              key: const Key('login_email_field'),
                              controller: _emailController,
                              enabled: !authState.isSubmitting,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const <String>[
                                AutofillHints.email,
                              ],
                              decoration: InputDecoration(
                                labelText: strings.emailLabel,
                                hintText: strings.emailHint,
                                prefixIcon: const Icon(LucideIcons.mail),
                              ),
                              onChanged: (_) {
                                ref
                                    .read(authControllerProvider.notifier)
                                    .clearFeedback();
                              },
                              validator: (value) {
                                final trimmed = value?.trim() ?? '';
                                if (trimmed.isEmpty) {
                                  return strings.emailRequiredError;
                                }
                                if (!_emailPattern.hasMatch(trimmed)) {
                                  return strings.emailInvalidError;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('login_password_field'),
                              controller: _passwordController,
                              enabled: !authState.isSubmitting,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: const <String>[
                                AutofillHints.password,
                              ],
                              onFieldSubmitted: (_) {
                                if (!authState.isSubmitting) {
                                  _submit();
                                }
                              },
                              decoration: InputDecoration(
                                labelText: strings.passwordLabel,
                                hintText: strings.passwordHint,
                                prefixIcon: const Icon(LucideIcons.lock),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? strings.showPasswordTooltip
                                      : strings.hidePasswordTooltip,
                                  icon: Icon(
                                    _obscurePassword
                                        ? LucideIcons.eye
                                        : LucideIcons.eyeOff,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                              ),
                              onChanged: (_) {
                                ref
                                    .read(authControllerProvider.notifier)
                                    .clearFeedback();
                              },
                              validator: (value) {
                                final raw = value ?? '';
                                if (raw.isEmpty) {
                                  return strings.passwordRequiredError;
                                }
                                if (raw.length < 6) {
                                  return strings.passwordTooShortError;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              key: const Key('login_submit_button'),
                              onPressed: authState.isSubmitting
                                  ? null
                                  : _submit,
                              child: authState.isSubmitting
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: <Widget>[
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(strings.loggingInButton),
                                      ],
                                    )
                                  : Text(strings.loginButton),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(
                        LucideIcons.shieldCheck,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          strings.singleUserNotice,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginStatusBanner extends StatelessWidget {
  const _LoginStatusBanner({required this.message, required this.isWarning});

  final String message;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final bg = isWarning ? AppColors.warningSurface : AppColors.expenseSurface;
    final fg = isWarning ? AppColors.warning : AppColors.expense;

    return Container(
      key: const Key('login_status_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            isWarning ? LucideIcons.triangleAlert : LucideIcons.circleAlert,
            color: fg,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
