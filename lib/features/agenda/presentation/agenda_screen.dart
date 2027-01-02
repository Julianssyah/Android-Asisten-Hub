import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_locale.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_wib_formatter.dart';
import '../../../data/models/schedule_model.dart';
import '../../../data/models/todo_model.dart';
import '../../../data/services/local_notification_service.dart';
import '../providers/agenda_providers.dart';
import 'sheets/schedule_form_sheet.dart';
import 'sheets/todo_form_sheet.dart';
import 'widgets/monthly_calendar_card.dart';

class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  int _selectedSection = 0; // 0: Calendar & Schedules, 1: To-Do Board
  final Set<String> _busyIds = <String>{};

  Future<void> _handleRefresh() async {
    ref.invalidate(agendaMonthSchedulesProvider);
    ref.invalidate(agendaTodosProvider);
    try {
      if (_selectedSection == 0) {
        await ref.read(agendaMonthSchedulesProvider.future);
      } else {
        await ref.read(agendaTodosProvider.future);
      }
    } catch (_) {
      // AsyncValue error state displays retry UI safely.
    }
  }

  Future<void> _handleAddAction() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    if (_selectedSection == 0) {
      final selectedDate = ref.read(agendaCalendarProvider).selectedDate;
      final created = await showScheduleFormSheet(
        context,
        initialDate: selectedDate,
      );
      if (created != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.scheduleCreatedSuccess)));
      }
    } else {
      final created = await showTodoFormSheet(context);
      if (created && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.todoCreatedSuccess)));
      }
    }
  }

  Future<void> _handleEditSchedule(ScheduleModel schedule) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final updated = await showScheduleFormSheet(
      context,
      editing: schedule,
      initialDate: schedule.startAtWib,
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(strings.scheduleUpdatedSuccess)));
    }
  }

  Future<void> _handleToggleScheduleComplete(ScheduleModel schedule) async {
    if (_busyIds.contains(schedule.id)) return;
    final strings = ref.read(appStringsProvider);
    setState(() => _busyIds.add(schedule.id));

    try {
      await ref
          .read(agendaActionsProvider)
          .updateSchedule(id: schedule.id, isCompleted: !schedule.isCompleted);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.expense,
            content: Text(strings.friendlyApiError(err)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(schedule.id));
    }
  }

  Future<void> _handleDeleteSchedule(ScheduleModel schedule) async {
    if (_busyIds.contains(schedule.id)) return;
    final strings = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteScheduleConfirmTitle),
        content: Text(strings.deleteScheduleConfirmBody(schedule.title)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('schedule_delete_confirm_button'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(schedule.id));
    try {
      await ref.read(agendaActionsProvider).deleteSchedule(schedule.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.scheduleDeletedSuccess)));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.expense,
            content: Text(strings.friendlyApiError(err)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(schedule.id));
    }
  }

  Future<void> _handleToggleReminder(
    ScheduleModel schedule,
    bool currentlyActive,
  ) async {
    if (_busyIds.contains(schedule.id)) return;
    final strings = ref.read(appStringsProvider);
    setState(() => _busyIds.add(schedule.id));

    try {
      final actions = ref.read(agendaActionsProvider);
      if (currentlyActive) {
        await actions.cancelLocalReminder(schedule.id);
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(strings.reminderCancelledSuccess)),
            );
        }
        return;
      }

      final globalEnabled =
          ref.read(userSettingsProvider).value?.agendaNotificationsEnabled ??
          ref
              .read(sharedPreferencesProvider)
              ?.getBool(StorageKeys.agendaNotificationsEnabled) ??
          false;
      if (!globalEnabled) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AppColors.warning,
              content: Text(strings.reminderGlobalDisabledMsg),
            ),
          );
        return;
      }

      final result = await actions.scheduleLocalReminder(schedule);
      if (!mounted) return;

      final String message;
      final bool isWarning;
      switch (result.status) {
        case LocalNotificationSyncStatus.scheduled:
          message = result.usedInexactFallback
              ? strings.reminderScheduledInexactMsg
              : strings.reminderScheduledSuccess;
          isWarning = result.usedInexactFallback;
        case LocalNotificationSyncStatus.cancelled:
          message = strings.reminderCancelledSuccess;
          isWarning = false;
        case LocalNotificationSyncStatus.permissionDenied:
          message = strings.reminderPermissionDeniedMsg;
          isWarning = true;
        case LocalNotificationSyncStatus.skippedCompleted:
          message = strings.reminderCompletedMsg;
          isWarning = true;
        case LocalNotificationSyncStatus.skippedDisabled:
          message = strings.reminderDisabledMsg;
          isWarning = true;
        case LocalNotificationSyncStatus.skippedPast:
          message = strings.reminderPastMsg;
          isWarning = true;
        case LocalNotificationSyncStatus.unsupportedPlatform:
          message = strings.nativeNotSupportedMsg;
          isWarning = true;
        case LocalNotificationSyncStatus.failed:
          message = strings.reminderScheduleFailedMsg(result.errorMessage);
          isWarning = true;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: isWarning ? AppColors.warning : null,
            content: Text(message),
          ),
        );
    } finally {
      if (mounted) setState(() => _busyIds.remove(schedule.id));
    }
  }

  Future<void> _handleToggleTodo(TodoModel todo) async {
    if (_busyIds.contains(todo.id)) return;
    final strings = ref.read(appStringsProvider);
    setState(() => _busyIds.add(todo.id));

    try {
      await ref
          .read(agendaActionsProvider)
          .updateTodo(id: todo.id, isDone: !todo.isDone);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.expense,
            content: Text(strings.friendlyApiError(err)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(todo.id));
    }
  }

  Future<void> _handleEditTodo(TodoModel todo) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final strings = ref.read(appStringsProvider);
    final updated = await showTodoFormSheet(context, editing: todo);
    if (updated && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.todoUpdatedSuccess)));
    }
  }

  Future<void> _handleDeleteTodo(TodoModel todo) async {
    if (_busyIds.contains(todo.id)) return;
    final strings = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deleteTodoConfirmTitle),
        content: Text(strings.deleteTodoConfirmBody(todo.taskTitle)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('todo_delete_confirm_button'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(todo.id));
    try {
      await ref.read(agendaActionsProvider).deleteTodo(todo.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.todoDeletedSuccess)));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.expense,
            content: Text(strings.friendlyApiError(err)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(todo.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView(
        key: const Key('agenda_main_listview'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  strings.agendaTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                key: const Key('agenda_add_button'),
                onPressed: _handleAddAction,
                icon: const Icon(LucideIcons.plus, size: 16),
                label: Text(
                  _selectedSection == 0
                      ? strings.addScheduleButton
                      : strings.addTodoButton,
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            key: const Key('agenda_view_segment'),
            showSelectedIcon: false,
            segments: <ButtonSegment<int>>[
              ButtonSegment<int>(
                value: 0,
                icon: const Icon(LucideIcons.calendarDays, size: 16),
                label: Text(strings.agendaSchedulesTabLabel),
              ),
              ButtonSegment<int>(
                value: 1,
                icon: const Icon(LucideIcons.checkSquare, size: 16),
                label: Text(strings.agendaTodosTabLabel),
              ),
            ],
            selected: <int>{_selectedSection},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) {
                setState(() => _selectedSection = selection.first);
              }
            },
          ),
          const SizedBox(height: 14),
          if (_selectedSection == 0)
            _buildCalendarAndSchedulesSection(strings, textTheme)
          else
            _buildTodosSection(strings, textTheme),
        ],
      ),
    );
  }

  Widget _buildCalendarAndSchedulesSection(
    AppStrings strings,
    TextTheme textTheme,
  ) {
    final calState = ref.watch(agendaCalendarProvider);
    final schedulesAsync = ref.watch(agendaMonthSchedulesProvider);
    final agendaNotificationsEnabled =
        ref.watch(userSettingsProvider).value?.agendaNotificationsEnabled ??
        ref
            .watch(sharedPreferencesProvider)
            ?.getBool(StorageKeys.agendaNotificationsEnabled) ??
        false;
    ref.watch(nativeSyncRevisionProvider);
    final notificationService = ref.watch(localNotificationServiceProvider);
    final localeCode = strings.language.code;

    return schedulesAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => _AgendaErrorCard(
        title: strings.agendaLoadErrorTitle,
        message: strings.friendlyApiError(err),
        retryLabel: strings.retryButton,
        onRetry: _handleRefresh,
      ),
      data: (snapshot) {
        final daySchedules = snapshot.items
            .where((s) => s.occursOnWibDate(calState.selectedDate))
            .toList(growable: false);

        final dayLabel = DateWibFormatter.formatDate(
          calState.selectedDate,
          localeCode: localeCode,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            MonthlyCalendarCard(
              strings: strings,
              focusedMonth: calState.focusedMonth,
              selectedDate: calState.selectedDate,
              schedules: snapshot.items,
              onSelectDate: (day) =>
                  ref.read(agendaCalendarProvider.notifier).selectDate(day),
              onPreviousMonth: () =>
                  ref.read(agendaCalendarProvider.notifier).previousMonth(),
              onNextMonth: () =>
                  ref.read(agendaCalendarProvider.notifier).nextMonth(),
              onJumpToToday: () =>
                  ref.read(agendaCalendarProvider.notifier).jumpToToday(),
            ),
            const SizedBox(height: 10),
            Container(
              key: agendaNotificationsEnabled
                  ? null
                  : const Key('agenda_notifications_disabled_banner'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: agendaNotificationsEnabled
                    ? AppColors.highlight
                    : AppColors.warningSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: agendaNotificationsEnabled
                      ? AppColors.highlightBorder
                      : AppColors.warning.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    agendaNotificationsEnabled
                        ? LucideIcons.info
                        : LucideIcons.bellOff,
                    size: 16,
                    color: agendaNotificationsEnabled
                        ? AppColors.primaryPressed
                        : AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          agendaNotificationsEnabled
                              ? strings.syncBannerNote
                              : strings.agendaNotificationsDisabledBanner,
                          style: textTheme.labelSmall?.copyWith(
                            color: agendaNotificationsEnabled
                                ? AppColors.primaryPressed
                                : AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                        if (!agendaNotificationsEnabled) ...<Widget>[
                          const SizedBox(height: 6),
                          OutlinedButton.icon(
                            key: const Key('agenda_open_settings_button'),
                            onPressed: () => context.push(AppRoutes.settings),
                            icon: const Icon(
                              LucideIcons.arrowUpRight,
                              size: 14,
                            ),
                            label: Text(strings.openSettingsButton),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              backgroundColor: AppColors.surface,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              strings.schedulesForDayTitle(dayLabel),
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (daySchedules.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    strings.schedulesForDayEmpty,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ...daySchedules.map((s) {
                final isBusy = _busyIds.contains(s.id);
                final isReminderActive = notificationService
                    .hasScheduledReminder(s.id);
                final reminderAvailability = s.evaluateReminderAvailability(
                  nowWib: ref.watch(wibClockProvider)(),
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ScheduleDetailCard(
                    schedule: s,
                    strings: strings,
                    localeCode: localeCode,
                    isBusy: isBusy,
                    isReminderActive: isReminderActive,
                    reminderAvailability: reminderAvailability,
                    onToggleComplete: () => _handleToggleScheduleComplete(s),
                    onToggleReminder: () =>
                        _handleToggleReminder(s, isReminderActive),
                    onEdit: () => _handleEditSchedule(s),
                    onDelete: () => _handleDeleteSchedule(s),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget _buildTodosSection(AppStrings strings, TextTheme textTheme) {
    final todosAsync = ref.watch(agendaTodosProvider);

    return todosAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => _AgendaErrorCard(
        title: strings.agendaLoadErrorTitle,
        message: strings.friendlyApiError(err),
        retryLabel: strings.retryButton,
        onRetry: _handleRefresh,
      ),
      data: (snapshot) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              key: const Key('agenda_rollover_banner'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: snapshot.rolledCount > 0
                    ? AppColors.warningSurface
                    : AppColors.highlight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: snapshot.rolledCount > 0
                      ? AppColors.warning.withValues(alpha: 0.35)
                      : AppColors.highlightBorder,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    LucideIcons.refreshCcw,
                    size: 16,
                    color: snapshot.rolledCount > 0
                        ? AppColors.warning
                        : AppColors.primaryPressed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.autoRolloverBannerText(
                        snapshot.rolledCount,
                        snapshot.autoRolloverEnabled,
                      ),
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _TodoBoardGroup(
              title: strings.todayTodosTitle,
              emptyText: strings.todayTodosEmpty,
              todos: snapshot.todayTodos,
              strings: strings,
              busyIds: _busyIds,
              onToggle: _handleToggleTodo,
              onEdit: _handleEditTodo,
              onDelete: _handleDeleteTodo,
            ),
            const SizedBox(height: 12),
            _TodoBoardGroup(
              title: strings.tomorrowTodosTitle,
              emptyText: strings.tomorrowTodosEmpty,
              todos: snapshot.tomorrowTodos,
              strings: strings,
              busyIds: _busyIds,
              onToggle: _handleToggleTodo,
              onEdit: _handleEditTodo,
              onDelete: _handleDeleteTodo,
            ),
          ],
        );
      },
    );
  }
}

class _ScheduleDetailCard extends StatelessWidget {
  const _ScheduleDetailCard({
    required this.schedule,
    required this.strings,
    required this.localeCode,
    required this.isBusy,
    required this.isReminderActive,
    required this.reminderAvailability,
    required this.onToggleComplete,
    required this.onToggleReminder,
    required this.onEdit,
    required this.onDelete,
  });

  final ScheduleModel schedule;
  final AppStrings strings;
  final String localeCode;
  final bool isBusy;
  final bool isReminderActive;
  final ScheduleReminderAvailability reminderAvailability;
  final VoidCallback onToggleComplete;
  final VoidCallback onToggleReminder;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _reminderButtonLabel() {
    if (isReminderActive) return strings.cancelLocalReminderButton;
    switch (reminderAvailability) {
      case ScheduleReminderAvailability.available:
        return strings.enableLocalReminderButton;
      case ScheduleReminderAvailability.disabled:
        return strings.reminderDisabledStatusLabel;
      case ScheduleReminderAvailability.completed:
        return strings.reminderCompletedStatusLabel;
      case ScheduleReminderAvailability.expired:
        return strings.reminderExpiredStatusLabel;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final startTime = DateWibFormatter.formatTime24(schedule.startAtWib);
    final endTime = schedule.endAtWib != null
        ? DateWibFormatter.formatTime24(schedule.endAtWib!)
        : null;
    final timeStr = schedule.isAllDay
        ? strings.allDayLabel
        : (endTime != null ? '$startTime – $endTime WIB' : '$startTime WIB');

    return Card(
      key: Key('agenda_schedule_card_${schedule.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Checkbox(
                  key: Key('schedule_complete_${schedule.id}'),
                  value: schedule.isCompleted,
                  onChanged: isBusy ? null : (_) => onToggleComplete(),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        schedule.title,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          decoration: schedule.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: schedule.isCompleted
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$timeStr • ${strings.scheduleCategoryDisplayLabel(schedule.category)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (schedule.description != null &&
                          schedule.description!.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          schedule.description!,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  key: Key('schedule_edit_${schedule.id}'),
                  onPressed: isBusy ? null : onEdit,
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  tooltip: strings.editButton,
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  key: Key('schedule_delete_${schedule.id}'),
                  onPressed: isBusy ? null : onDelete,
                  icon: const Icon(
                    LucideIcons.trash2,
                    size: 16,
                    color: AppColors.expense,
                  ),
                  tooltip: strings.deleteButton,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (isReminderActive)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.incomeSurface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      strings.activeLocalReminderBadge,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.income,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else if (reminderAvailability ==
                    ScheduleReminderAvailability.available)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      strings.reminderWillTriggerChip(
                        schedule.remindMinutesBefore,
                      ),
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  key: Key('schedule_reminder_btn_${schedule.id}'),
                  onPressed: isBusy
                      ? null
                      : (isReminderActive ||
                            reminderAvailability ==
                                ScheduleReminderAvailability.available)
                      ? onToggleReminder
                      : null,
                  icon: Icon(
                    isReminderActive ||
                            reminderAvailability !=
                                ScheduleReminderAvailability.available
                        ? LucideIcons.bellOff
                        : LucideIcons.bell,
                    size: 14,
                  ),
                  label: Text(_reminderButtonLabel()),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TodoBoardGroup extends StatelessWidget {
  const _TodoBoardGroup({
    required this.title,
    required this.emptyText,
    required this.todos,
    required this.strings,
    required this.busyIds,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final String emptyText;
  final List<TodoModel> todos;
  final AppStrings strings;
  final Set<String> busyIds;
  final ValueChanged<TodoModel> onToggle;
  final ValueChanged<TodoModel> onEdit;
  final ValueChanged<TodoModel> onDelete;

  Color _priorityColor(TodoPriority priority) {
    return switch (priority) {
      TodoPriority.high => AppColors.expense,
      TodoPriority.medium => AppColors.warning,
      TodoPriority.low => AppColors.primaryPressed,
    };
  }

  Color _priorityBg(TodoPriority priority) {
    return switch (priority) {
      TodoPriority.high => AppColors.expenseSurface,
      TodoPriority.medium => AppColors.warningSurface,
      TodoPriority.low => AppColors.highlight,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (todos.isEmpty)
              Text(
                emptyText,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
            else
              ...todos.map((todo) {
                final isBusy = busyIds.contains(todo.id);
                return Padding(
                  key: Key('agenda_todo_item_${todo.id}'),
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Checkbox(
                        key: Key('agenda_todo_toggle_${todo.id}'),
                        value: todo.isDone,
                        onChanged: isBusy ? null : (_) => onToggle(todo),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                todo.taskTitle,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  decoration: todo.isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: todo.isDone
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _priorityBg(todo.priority),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      strings.todoPriorityLabel(todo.priority),
                                      style: textTheme.labelSmall?.copyWith(
                                        color: _priorityColor(todo.priority),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (todo.rolledOverFrom != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.warningSurface,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        strings.rolledOverLabel(
                                          todo.rolledOverFrom!,
                                        ),
                                        style: textTheme.labelSmall?.copyWith(
                                          color: AppColors.warning,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        key: Key('agenda_todo_edit_${todo.id}'),
                        onPressed: isBusy ? null : () => onEdit(todo),
                        icon: const Icon(LucideIcons.pencil, size: 15),
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        key: Key('agenda_todo_delete_${todo.id}'),
                        onPressed: isBusy ? null : () => onDelete(todo),
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 15,
                          color: AppColors.expense,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _AgendaErrorCard extends StatelessWidget {
  const _AgendaErrorCard({
    required this.title,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            const Icon(
              LucideIcons.circleAlert,
              size: 28,
              color: AppColors.expense,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('agenda_retry_button'),
              onPressed: onRetry,
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: Text(retryLabel),
            ),
          ],
        ),
      ),
    );
  }
}
