import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/local_notification_service.dart';
import '../../../shared/widgets/language_selector_control.dart';
import '../../agenda/providers/agenda_providers.dart';
import '../../auth/providers/auth_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isUpdatingSettings = false;

  Future<void> _updateServerSettings({
    bool? autoRolloverTodos,
    int? defaultBillRemindDays,
    bool? agendaNotificationsEnabled,
  }) async {
    if (_isUpdatingSettings) return;
    final strings = ref.read(appStringsProvider);
    setState(() => _isUpdatingSettings = true);
    try {
      await ref
          .read(agendaActionsProvider)
          .updateSettings(
            autoRolloverTodos: autoRolloverTodos,
            defaultBillRemindDays: defaultBillRemindDays,
            agendaNotificationsEnabled: agendaNotificationsEnabled,
          );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AppColors.expense,
              content: Text(strings.friendlyApiError(err)),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingSettings = false);
      }
    }
  }

  Future<void> _confirmAndSignOut(BuildContext context, WidgetRef ref) async {
    final strings = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(strings.signOutDialogTitle),
          content: Text(strings.signOutDialogBody),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(strings.cancelButton),
            ),
            FilledButton(
              key: const Key('confirm_sign_out_button'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(strings.confirmSignOutButton),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final success = await ref.read(authControllerProvider.notifier).signOut();
    if (!success && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.signOutFailedError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final authState = ref.watch(authControllerProvider);
    final env = ref.watch(envConfigProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(strings.settingsTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                _SectionHeader(title: strings.accountSectionTitle),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.highlight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.highlightBorder),
                      ),
                      child: const Icon(
                        LucideIcons.userCheck,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      strings.signedInAsLabel,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    subtitle: Text(
                      authState.user?.email ?? '-',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _SectionHeader(title: strings.preferencesSectionTitle),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.languages,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              strings.languageLabel,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.languageHint,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const LanguageSelectorControl(),
                        const Divider(height: 28),
                        SwitchListTile.adaptive(
                          key: const Key('settings_compact_currency_switch'),
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(
                            LucideIcons.minimize2,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            strings.compactCurrencyLabel,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              strings.compactCurrencyHint,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          value: ref.watch(compactCurrencyProvider),
                          onChanged: (value) => ref
                              .read(compactCurrencyProvider.notifier)
                              .setCompact(value),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _SectionHeader(title: strings.agendaSettingsTitle),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: ref
                        .watch(userSettingsProvider)
                        .when(
                          loading: () => const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          error: (err, _) => Row(
                            children: <Widget>[
                              const Icon(
                                LucideIcons.circleAlert,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  strings.friendlyApiError(err),
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    ref.invalidate(userSettingsProvider),
                                child: Text(strings.retryButton),
                              ),
                            ],
                          ),
                          data: (serverSettings) {
                            final remindDayOptions = <int>{
                              0,
                              1,
                              2,
                              3,
                              5,
                              7,
                              14,
                              serverSettings.defaultBillRemindDays,
                            }.toList()..sort();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                SwitchListTile.adaptive(
                                  key: const Key(
                                    'settings_agenda_notifications_switch',
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                  secondary: const Icon(
                                    LucideIcons.bell,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  title: Text(
                                    strings.agendaNotificationsSettingLabel,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    strings.agendaNotificationsSettingHint,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  value:
                                      serverSettings.agendaNotificationsEnabled,
                                  onChanged:
                                      (_isUpdatingSettings ||
                                          !serverSettings
                                              .agendaNotificationsSchemaReady)
                                      ? null
                                      : (val) => _updateServerSettings(
                                          agendaNotificationsEnabled: val,
                                        ),
                                ),
                                if (!serverSettings
                                    .agendaNotificationsSchemaReady) ...<Widget>[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.warningSurface,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppColors.warning.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      strings
                                          .agendaNotificationsSchemaNotReadyHint,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                                const Divider(height: 20),
                                SwitchListTile.adaptive(
                                  key: const Key(
                                    'settings_auto_rollover_switch',
                                  ),
                                  contentPadding: EdgeInsets.zero,
                                  secondary: const Icon(
                                    LucideIcons.refreshCcw,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  title: Text(
                                    strings.autoRolloverSettingLabel,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    strings.autoRolloverSettingHint,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  value: serverSettings.autoRolloverTodos,
                                  onChanged: _isUpdatingSettings
                                      ? null
                                      : (val) => _updateServerSettings(
                                          autoRolloverTodos: val,
                                        ),
                                ),
                                const Divider(height: 20),
                                DropdownButtonFormField<int>(
                                  key: ValueKey<String>(
                                    'settings_bill_remind_days_${serverSettings.defaultBillRemindDays}',
                                  ),
                                  initialValue:
                                      serverSettings.defaultBillRemindDays,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText:
                                        strings.defaultBillRemindDaysLabel,
                                    prefixIcon: const Icon(
                                      LucideIcons.calendarClock,
                                    ),
                                  ),
                                  items: remindDayOptions
                                      .map(
                                        (days) => DropdownMenuItem<int>(
                                          value: days,
                                          child: Text(
                                            strings.billRemindDaysOptionLabel(
                                              days,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(growable: false),
                                  onChanged: _isUpdatingSettings
                                      ? null
                                      : (val) {
                                          if (val != null &&
                                              val !=
                                                  serverSettings
                                                      .defaultBillRemindDays) {
                                            _updateServerSettings(
                                              defaultBillRemindDays: val,
                                            );
                                          }
                                        },
                                ),
                                const Divider(height: 24),
                              OutlinedButton.icon(
                                key: const Key('settings_test_notif_btn'),
                                onPressed: () async {
                                  final res = await ref
                                      .read(agendaActionsProvider)
                                      .sendTestLocalNotification(
                                        title: strings.testNotificationTitle,
                                        body: strings.testNotificationBody,
                                      );
                                  if (!context.mounted) return;
                                  final String msg;
                                  final bool warn;
                                  if (res.status ==
                                      LocalNotificationSyncStatus.scheduled) {
                                    msg = res.usedInexactFallback
                                        ? strings.testNotificationSentInexactMsg
                                        : strings.testNotificationSentExactMsg;
                                    warn = res.usedInexactFallback;
                                  } else if (res.status ==
                                      LocalNotificationSyncStatus
                                          .permissionDenied) {
                                    msg = strings.reminderPermissionDeniedMsg;
                                    warn = true;
                                  } else if (res.status ==
                                      LocalNotificationSyncStatus
                                          .unsupportedPlatform) {
                                    msg = strings.nativeNotSupportedMsg;
                                    warn = true;
                                  } else {
                                    msg = strings.reminderScheduleFailedMsg(
                                      res.errorMessage,
                                    );
                                    warn = true;
                                  }
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        backgroundColor: warn
                                            ? AppColors.warning
                                            : null,
                                        content: Text(msg),
                                      ),
                                    );
                                },
                                icon: const Icon(
                                  LucideIcons.bellRing,
                                  size: 15,
                                ),
                                label: Text(strings.testNotificationButton),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                strings.backgroundSyncInfoHint,
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                              ref
                                  .watch(notificationDiagnosticsProvider)
                                  .when(
                                    loading: () => const SizedBox.shrink(),
                                    error: (_, _) => const SizedBox.shrink(),
                                    data: (diag) => Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: <Widget>[
                                            Text(
                                              strings.notifDiagPermissionRow(
                                                diag.notificationsEnabled,
                                              ),
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        diag.notificationsEnabled
                                                        ? AppColors.income
                                                        : AppColors.warning,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              strings.notifDiagExactAlarmRow(
                                                diag.exactAlarmsEnabled,
                                              ),
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        diag.exactAlarmsEnabled
                                                        ? AppColors.income
                                                        : AppColors.warning,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              strings.notifDiagBgSyncRow(
                                                diag.lastBgSync,
                                              ),
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                            ),
                                            if (!diag.exactAlarmsEnabled) ...<
                                              Widget
                                            >[
                                              const SizedBox(height: 8),
                                              OutlinedButton.icon(
                                                key: const Key(
                                                  'settings_enable_exact_alarm_btn',
                                                ),
                                                onPressed: () async {
                                                  await ref
                                                      .read(
                                                        agendaActionsProvider,
                                                      )
                                                      .requestExactAlarmPermission();
                                                },
                                                icon: const Icon(
                                                  LucideIcons.alarmClock,
                                                  size: 14,
                                                ),
                                                label: Text(
                                                  strings
                                                      .enableExactAlarmButton,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                            ],
                          );
                          },
                        ),
                  ),
                ),
                const SizedBox(height: 20),
                _SectionHeader(title: strings.appInfoSectionTitle),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        leading: const Icon(
                          LucideIcons.clock,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        title: Text(
                          strings.timezoneLabel,
                          style: textTheme.bodyMedium,
                        ),
                        subtitle: Text(
                          strings.timezoneValue,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(
                          LucideIcons.server,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        title: Text(
                          strings.backendStatusLabel,
                          style: textTheme.bodyMedium,
                        ),
                        trailing: _ConfigBadge(
                          isReady: env.isFullyConfigured,
                          readyLabel: strings.configuredBadge,
                          pendingLabel: strings.pendingBadge,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  key: const Key('settings_sign_out_button'),
                  onPressed: authState.isSubmitting
                      ? null
                      : () => _confirmAndSignOut(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.expense,
                    side: BorderSide(
                      color: AppColors.expense.withValues(alpha: 0.4),
                    ),
                  ),
                  icon: authState.isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.logOut, size: 18),
                  label: Text(
                    authState.isSubmitting
                        ? strings.signingOutButton
                        : strings.signOutButton,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ConfigBadge extends StatelessWidget {
  const _ConfigBadge({
    required this.isReady,
    required this.readyLabel,
    required this.pendingLabel,
  });

  final bool isReady;
  final String readyLabel;
  final String pendingLabel;

  @override
  Widget build(BuildContext context) {
    final fg = isReady ? AppColors.income : AppColors.warning;
    final bg = isReady ? AppColors.incomeSurface : AppColors.warningSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            isReady ? LucideIcons.check : LucideIcons.clock,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            isReady ? readyLabel : pendingLabel,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: fg, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
