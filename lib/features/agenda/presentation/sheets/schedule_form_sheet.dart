import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/schedule_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/agenda_providers.dart';

Future<ScheduleModel?> showScheduleFormSheet(
  BuildContext context, {
  ScheduleModel? editing,
  required DateTime initialDate,
}) async {
  return showModalBottomSheet<ScheduleModel?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) =>
        ScheduleFormSheet(editing: editing, initialDate: initialDate),
  );
}

class ScheduleFormSheet extends ConsumerStatefulWidget {
  const ScheduleFormSheet({super.key, this.editing, required this.initialDate});

  final ScheduleModel? editing;
  final DateTime initialDate;

  @override
  ConsumerState<ScheduleFormSheet> createState() => _ScheduleFormSheetState();
}

class _ScheduleFormSheetState extends ConsumerState<ScheduleFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;

  late String _category;
  late bool _isAllDay;
  late DateTime _startAtWib;
  DateTime? _endAtWib;
  late int _remindMinutes;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) {
      _titleController = TextEditingController(text: editing.title);
      _descController = TextEditingController(text: editing.description ?? '');
      _category = AppConstants.scheduleCategories.contains(editing.category)
          ? editing.category
          : AppConstants.scheduleCategories.first;
      _isAllDay = editing.isAllDay;
      _startAtWib = editing.startAtWib;
      _endAtWib = editing.endAtWib;
      _remindMinutes =
          AppConstants.scheduleRemindOptionsMinutes.contains(
            editing.remindMinutesBefore,
          )
          ? editing.remindMinutesBefore
          : AppConstants.defaultScheduleRemindMinutes;
    } else {
      final d = widget.initialDate;
      final nowWib = DateWibFormatter.nowWib();
      final isTodayWib =
          d.year == nowWib.year &&
          d.month == nowWib.month &&
          d.day == nowWib.day;
      var defaultStart = DateTime(d.year, d.month, d.day, 9, 0);
      if (isTodayWib && !defaultStart.isAfter(nowWib)) {
        defaultStart = nowWib.hour < 22
            ? DateTime(d.year, d.month, d.day, nowWib.hour + 1, 0)
            : DateTime(d.year, d.month, d.day, 23, 30);
      }
      _titleController = TextEditingController();
      _descController = TextEditingController();
      _category = AppConstants.scheduleCategories.first;
      _isAllDay = false;
      _startAtWib = defaultStart;
      _endAtWib = null;
      _remindMinutes = AppConstants.defaultScheduleRemindMinutes;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDateTime() async {
    final initialDate = DateTime(
      _startAtWib.year,
      _startAtWib.month,
      _startAtWib.day,
    );
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateWibFormatter.nowWib().year + 5, 12, 31),
    );
    if (pickedDate == null || !mounted) return;

    if (_isAllDay) {
      setState(() {
        _startAtWib = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          0,
          0,
        );
      });
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _startAtWib.hour,
        minute: _startAtWib.minute,
      ),
    );
    if (!mounted) return;

    setState(() {
      _startAtWib = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _startAtWib.hour,
        pickedTime?.minute ?? _startAtWib.minute,
      );
    });
  }

  Future<void> _pickEndDateTime() async {
    final base = _endAtWib ?? _startAtWib.add(const Duration(hours: 1));
    final initialDate = DateTime(base.year, base.month, base.day);
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateWibFormatter.nowWib().year + 5, 12, 31),
    );
    if (pickedDate == null || !mounted) return;

    if (_isAllDay) {
      setState(() {
        _endAtWib = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          23,
          59,
        );
      });
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    if (!mounted) return;

    setState(() {
      _endAtWib = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? base.hour,
        pickedTime?.minute ?? base.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final effectiveStart = _isAllDay
        ? DateTime(_startAtWib.year, _startAtWib.month, _startAtWib.day, 0, 0)
        : _startAtWib;
    final effectiveEnd = _endAtWib;

    if (effectiveEnd != null && effectiveEnd.isBefore(effectiveStart)) {
      setState(() => _errorMessage = strings.scheduleEndBeforeStartError);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final actions = ref.read(agendaActionsProvider);
      final startIso = DateWibFormatter.formatWibWallClockAsIso(effectiveStart);
      final endIso = effectiveEnd != null
          ? DateWibFormatter.formatWibWallClockAsIso(effectiveEnd)
          : null;

      final ScheduleModel saved;
      if (_isEditing) {
        saved = await actions.updateSchedule(
          id: widget.editing!.id,
          title: _titleController.text,
          description: _descController.text,
          clearDescription: _descController.text.trim().isEmpty,
          category: _category,
          startAtIso: startIso,
          endAtIso: endIso,
          clearEndAt: effectiveEnd == null,
          isAllDay: _isAllDay,
          remindMinutesBefore: _remindMinutes,
        );
      } else {
        saved = await actions.createSchedule(
          title: _titleController.text,
          description: _descController.text,
          category: _category,
          startAtIso: startIso,
          endAtIso: endIso,
          isAllDay: _isAllDay,
          remindMinutesBefore: _remindMinutes,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = strings.friendlyApiError(err);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final localeCode = strings.language.code;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SheetHeader(
                title: _isEditing
                    ? strings.editScheduleTitle
                    : strings.addScheduleButton,
                onClose: () => Navigator.of(context).pop(null),
                closeTooltip: strings.closeButton,
              ),
              const SizedBox(height: 12),
              if (_errorMessage != null) ...<Widget>[
                SheetErrorBanner(message: _errorMessage!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('schedule_form_title_field'),
                controller: _titleController,
                enabled: !_isSubmitting,
                maxLength: 160,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.scheduleTitleLabel,
                ),
                validator: (val) {
                  if ((val?.trim() ?? '').isEmpty) {
                    return strings.scheduleTitleRequiredError;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey<String>('schedule_cat_$_category'),
                initialValue: _category,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: strings.scheduleCategoryLabel,
                ),
                items: AppConstants.scheduleCategories
                    .map(
                      (cat) => DropdownMenuItem<String>(
                        value: cat,
                        child: Text(
                          strings.scheduleCategoryDisplayLabel(cat),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                onChanged: _isSubmitting
                    ? null
                    : (val) {
                        if (val != null) {
                          setState(() => _category = val);
                        }
                      },
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                key: const Key('schedule_form_allday_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(strings.scheduleAllDayLabel),
                value: _isAllDay,
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _isAllDay = val),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: _isSubmitting ? null : _pickStartDateTime,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: strings.scheduleStartAtLabel,
                    prefixIcon: const Icon(LucideIcons.calendarClock),
                  ),
                  child: Text(
                    _isAllDay
                        ? DateWibFormatter.formatDate(
                            _startAtWib,
                            localeCode: localeCode,
                          )
                        : DateWibFormatter.formatWibDateTime(
                            _startAtWib,
                            localeCode: localeCode,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _isSubmitting ? null : _pickEndDateTime,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: strings.scheduleEndAtOptionalLabel,
                    prefixIcon: const Icon(LucideIcons.clock),
                    suffixIcon: _endAtWib != null
                        ? IconButton(
                            onPressed: _isSubmitting
                                ? null
                                : () => setState(() => _endAtWib = null),
                            icon: const Icon(LucideIcons.x, size: 16),
                          )
                        : null,
                  ),
                  child: Text(
                    _endAtWib != null
                        ? (_isAllDay
                              ? DateWibFormatter.formatDate(
                                  _endAtWib!,
                                  localeCode: localeCode,
                                )
                              : DateWibFormatter.formatWibDateTime(
                                  _endAtWib!,
                                  localeCode: localeCode,
                                ))
                        : strings.scheduleNoEndTimeLabel,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: ValueKey<int>(_remindMinutes),
                initialValue: _remindMinutes,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: strings.scheduleReminderLabel,
                  prefixIcon: const Icon(LucideIcons.bell),
                ),
                items: AppConstants.scheduleRemindOptionsMinutes
                    .map(
                      (mins) => DropdownMenuItem<int>(
                        value: mins,
                        child: Text(
                          strings.remindOptionLabel(mins),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                onChanged: _isSubmitting
                    ? null
                    : (val) {
                        if (val != null) {
                          setState(() => _remindMinutes = val);
                        }
                      },
              ),
              if (_remindMinutes > 0 &&
                  !(_isAllDay
                          ? DateTime(
                              _startAtWib.year,
                              _startAtWib.month,
                              _startAtWib.day,
                              0,
                              0,
                            )
                          : _startAtWib)
                      .subtract(Duration(minutes: _remindMinutes))
                      .isAfter(DateWibFormatter.nowWib())) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  strings.schedulePastTriggerHint,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.warning),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _descController,
                enabled: !_isSubmitting,
                maxLines: 2,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: strings.scheduleDescriptionLabel,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('schedule_form_submit_button'),
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(strings.savingButton),
                        ],
                      )
                    : Text(strings.saveButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
