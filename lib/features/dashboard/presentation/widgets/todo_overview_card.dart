import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/todo_model.dart';

/// Displays Today's To-Dos (with completion progress) and Tomorrow's Plan (`H+1`).
class TodoOverviewCard extends StatelessWidget {
  const TodoOverviewCard({
    super.key,
    required this.strings,
    required this.todayTodos,
    required this.tomorrowTodos,
    required this.busyTodoIds,
    required this.onToggleTodo,
  });

  final AppStrings strings;
  final List<TodoModel> todayTodos;
  final List<TodoModel> tomorrowTodos;
  final Set<String> busyTodoIds;
  final Future<void> Function(TodoModel todo) onToggleTodo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final doneCount = todayTodos.where((t) => t.isDone).length;
    final totalCount = todayTodos.length;
    final progress = totalCount == 0 ? 0.0 : doneCount / totalCount;

    return Column(
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.checkSquare,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.todayTodosTitle,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (totalCount > 0)
                      Text(
                        strings.todoProgressLabel(doneCount, totalCount),
                        style: textTheme.labelSmall?.copyWith(
                          color: doneCount == totalCount
                              ? AppColors.income
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                if (totalCount > 0) ...<Widget>[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.border,
                      color: doneCount == totalCount
                          ? AppColors.income
                          : AppColors.primary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (todayTodos.isEmpty)
                  Text(
                    strings.todayTodosEmpty,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  )
                else
                  ...todayTodos.map(
                    (todo) => _TodoRow(
                      todo: todo,
                      strings: strings,
                      isBusy: busyTodoIds.contains(todo.id),
                      onToggle: () => onToggleTodo(todo),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.listTodo,
                      size: 18,
                      color: AppColors.primaryPressed,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.tomorrowTodosTitle,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (tomorrowTodos.isEmpty)
                  Text(
                    strings.tomorrowTodosEmpty,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  )
                else
                  ...tomorrowTodos.map(
                    (todo) => _TodoRow(
                      todo: todo,
                      strings: strings,
                      isBusy: busyTodoIds.contains(todo.id),
                      onToggle: () => onToggleTodo(todo),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({
    required this.todo,
    required this.strings,
    required this.isBusy,
    required this.onToggle,
  });

  final TodoModel todo;
  final AppStrings strings;
  final bool isBusy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final priorityColor = switch (todo.priority) {
      TodoPriority.high => AppColors.expense,
      TodoPriority.medium => AppColors.warning,
      TodoPriority.low => AppColors.textSecondary,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: isBusy ? null : onToggle,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: <Widget>[
              if (isBusy)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Checkbox(
                  value: todo.isDone,
                  onChanged: (_) => onToggle(),
                  activeColor: AppColors.income,
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      todo.taskTitle,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                        decoration: todo.isDone
                            ? TextDecoration.lineThrough
                            : null,
                        color: todo.isDone
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              LucideIcons.flag,
                              size: 11,
                              color: priorityColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              strings.todoPriorityLabel(todo.priority),
                              style: textTheme.labelSmall?.copyWith(
                                color: priorityColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        if (todo.rolledOverFrom != null)
                          Text(
                            strings.rolledOverLabel(todo.rolledOverFrom!),
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
