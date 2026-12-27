import '../../core/constants/app_constants.dart';
import '../../core/utils/date_wib_formatter.dart';

class TodoModel {
  const TodoModel({
    required this.id,
    required this.taskTitle,
    required this.targetDate,
    required this.priority,
    required this.isDone,
    this.completedAtWib,
    required this.autoRollover,
    this.rolledOverFrom,
  });

  factory TodoModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final taskTitle = json['task_title'] as String?;
    final targetDate = (json['target_date'] as String?) ?? '';
    if (id == null || id.isEmpty || taskTitle == null || targetDate.isEmpty) {
      throw const FormatException('Invalid TodoModel payload');
    }
    return TodoModel(
      id: id,
      taskTitle: taskTitle,
      targetDate: targetDate,
      priority: _parsePriority(json['priority'] as String?),
      isDone: json['is_done'] == true,
      completedAtWib: DateWibFormatter.parseTimestampToWib(
        json['completed_at'] as String?,
      ),
      autoRollover: json['auto_rollover'] != false,
      rolledOverFrom: json['rolled_over_from'] as String?,
    );
  }

  static TodoPriority _parsePriority(String? raw) {
    for (final value in TodoPriority.values) {
      if (value.value == raw) return value;
    }
    return TodoPriority.medium;
  }

  DateTime? get targetDateCalendar =>
      DateWibFormatter.parseDateOnly(targetDate);

  final String id;
  final String taskTitle;
  final String targetDate;
  final TodoPriority priority;
  final bool isDone;
  final DateTime? completedAtWib;
  final bool autoRollover;
  final String? rolledOverFrom;

  TodoModel copyWith({bool? isDone}) {
    return TodoModel(
      id: id,
      taskTitle: taskTitle,
      targetDate: targetDate,
      priority: priority,
      isDone: isDone ?? this.isDone,
      completedAtWib: completedAtWib,
      autoRollover: autoRollover,
      rolledOverFrom: rolledOverFrom,
    );
  }
}
