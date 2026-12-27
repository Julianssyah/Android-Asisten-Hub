import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/date_wib_formatter.dart';
import '../../../../data/models/todo_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/agenda_providers.dart';

Future<bool> showTodoFormSheet(
  BuildContext context, {
  TodoModel? editing,
  DateTime? initialTargetDate,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) =>
        TodoFormSheet(editing: editing, initialTargetDate: initialTargetDate),
  );
  return result == true;
}

class TodoFormSheet extends ConsumerStatefulWidget {
  const TodoFormSheet({super.key, this.editing, this.initialTargetDate});

  final TodoModel? editing;
  final DateTime? initialTargetDate;

  @override
  ConsumerState<TodoFormSheet> createState() => _TodoFormSheetState();
}

class _TodoFormSheetState extends ConsumerState<TodoFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;

  late DateTime _targetDate;
  late TodoPriority _priority;
  late bool _autoRollover;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    final nowWib = DateWibFormatter.nowWib();
    final todayOnly = DateTime(nowWib.year, nowWib.month, nowWib.day);

    if (editing != null) {
      _titleController = TextEditingController(text: editing.taskTitle);
      _targetDate = editing.targetDateCalendar ?? todayOnly;
      _priority = editing.priority;
      _autoRollover = editing.autoRollover;
    } else {
      _titleController = TextEditingController();
      _targetDate = widget.initialTargetDate ?? todayOnly;
      _priority = TodoPriority.medium;
      _autoRollover = true;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateWibFormatter.nowWib();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _targetDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final dateStr = DateWibFormatter.formatDateIso(_targetDate);

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final actions = ref.read(agendaActionsProvider);
      if (_isEditing) {
        await actions.updateTodo(
          id: widget.editing!.id,
          taskTitle: _titleController.text,
          targetDate: dateStr,
          priority: _priority,
          autoRollover: _autoRollover,
        );
      } else {
        await actions.createTodo(
          taskTitle: _titleController.text,
          targetDate: dateStr,
          priority: _priority,
          autoRollover: _autoRollover,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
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
                    ? strings.editTodoTitle
                    : strings.addTodoButton,
                onClose: () => Navigator.of(context).pop(false),
                closeTooltip: strings.closeButton,
              ),
              const SizedBox(height: 12),
              if (_errorMessage != null) ...<Widget>[
                SheetErrorBanner(message: _errorMessage!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('todo_form_title_field'),
                controller: _titleController,
                enabled: !_isSubmitting,
                maxLength: 200,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(labelText: strings.todoTitleLabel),
                validator: (val) {
                  if ((val?.trim() ?? '').isEmpty) {
                    return strings.todoTitleRequiredError;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: _isSubmitting ? null : _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: strings.todoTargetDateLabel,
                    prefixIcon: const Icon(LucideIcons.calendar),
                  ),
                  child: Text(
                    DateWibFormatter.formatDate(
                      _targetDate,
                      localeCode: localeCode,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                strings.todoPriorityFieldLabel,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              SegmentedButton<TodoPriority>(
                key: const Key('todo_form_priority_segment'),
                showSelectedIcon: false,
                segments: TodoPriority.values
                    .map(
                      (p) => ButtonSegment<TodoPriority>(
                        value: p,
                        label: Text(strings.todoPriorityLabel(p)),
                      ),
                    )
                    .toList(growable: false),
                selected: <TodoPriority>{_priority},
                onSelectionChanged: _isSubmitting
                    ? null
                    : (selection) {
                        if (selection.isNotEmpty) {
                          setState(() => _priority = selection.first);
                        }
                      },
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                key: const Key('todo_form_rollover_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(strings.todoAutoRolloverItemLabel),
                value: _autoRollover,
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _autoRollover = val),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('todo_form_submit_button'),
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
