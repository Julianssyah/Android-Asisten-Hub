import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';

enum ScheduleReminderAvailability { available, disabled, completed, expired }

class ScheduleModel {
  const ScheduleModel({
    required this.id,
    required this.title,
    this.description,
    required this.category,
    required this.startAtWib,
    this.endAtWib,
    required this.isAllDay,
    required this.remindMinutesBefore,
    required this.isCompleted,
  });

  factory ScheduleModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final title = json['title'] as String?;
    final startAtWib = DateWibFormatter.parseTimestampToWib(
      json['start_at'] as String?,
    );
    if (id == null || id.isEmpty || title == null || startAtWib == null) {
      throw const FormatException('Invalid ScheduleModel payload');
    }
    return ScheduleModel(
      id: id,
      title: title,
      description: json['description'] as String?,
      category: (json['category'] as String?) ?? 'Pribadi',
      startAtWib: startAtWib,
      endAtWib: DateWibFormatter.parseTimestampToWib(json['end_at'] as String?),
      isAllDay: json['is_all_day'] == true,
      remindMinutesBefore:
          CurrencyFormatter.tryParseBigIntFromJson(
            json['remind_minutes_before'],
          ) ??
          30,
      isCompleted: json['is_completed'] == true,
    );
  }

  final String id;
  final String title;
  final String? description;
  final String category;
  final DateTime startAtWib;
  final DateTime? endAtWib;
  final bool isAllDay;
  final int remindMinutesBefore;
  final bool isCompleted;

  /// Trigger wall-clock time in WIB, or `null` when reminders are disabled.
  DateTime? get reminderTriggerWib {
    if (remindMinutesBefore <= 0) return null;
    return startAtWib.subtract(Duration(minutes: remindMinutesBefore));
  }

  /// Evaluates whether a local reminder can currently be scheduled for this
  /// schedule at [nowWib] (defaults to current WIB wall-clock).
  ScheduleReminderAvailability evaluateReminderAvailability({
    DateTime? nowWib,
  }) {
    if (isCompleted) {
      return ScheduleReminderAvailability.completed;
    }
    final trigger = reminderTriggerWib;
    if (trigger == null) {
      return ScheduleReminderAvailability.disabled;
    }
    final current = nowWib ?? DateWibFormatter.nowWib();
    if (!trigger.isAfter(current)) {
      return ScheduleReminderAvailability.expired;
    }
    return ScheduleReminderAvailability.available;
  }

  /// Returns `true` when this schedule occurs on or overlaps [calendarDay] in WIB.
  bool occursOnWibDate(DateTime calendarDay) {
    final dayStart = DateTime(
      calendarDay.year,
      calendarDay.month,
      calendarDay.day,
    );
    final nextDayStart = DateTime(
      dayStart.year,
      dayStart.month,
      dayStart.day + 1,
    );
    if (endAtWib == null) {
      return !startAtWib.isBefore(dayStart) &&
          startAtWib.isBefore(nextDayStart);
    }
    return startAtWib.isBefore(nextDayStart) && !endAtWib!.isBefore(dayStart);
  }
}
