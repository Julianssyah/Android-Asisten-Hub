import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';
import 'schedule_model.dart';
import 'todo_model.dart';

class AgendaTodosSnapshot {
  const AgendaTodosSnapshot({
    required this.today,
    required this.tomorrow,
    required this.items,
    required this.todayTodos,
    required this.tomorrowTodos,
    required this.autoRolloverEnabled,
    required this.rolledCount,
  });

  factory AgendaTodosSnapshot.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final rawToday = json['todayTodos'];
    final rawTomorrow = json['tomorrowTodos'];
    final rolloverMap =
        (json['rolloverSummary'] as Map<String, dynamic>?) ??
        const <String, dynamic>{};

    return AgendaTodosSnapshot(
      today: (json['today'] as String?) ?? DateWibFormatter.todayDateString(),
      tomorrow: (json['tomorrow'] as String?) ?? '',
      items: _parseTodos(rawItems),
      todayTodos: _parseTodos(rawToday),
      tomorrowTodos: _parseTodos(rawTomorrow),
      autoRolloverEnabled: json['autoRolloverEnabled'] != false,
      rolledCount:
          CurrencyFormatter.tryParseBigIntFromJson(
            rolloverMap['rolledCount'],
          ) ??
          0,
    );
  }

  static List<TodoModel> _parseTodos(Object? raw) {
    if (raw is! List) return const <TodoModel>[];
    final result = <TodoModel>[];
    for (final entry in raw) {
      if (entry is Map<String, dynamic>) {
        try {
          result.add(TodoModel.fromJson(entry));
        } on FormatException {
          // Skip malformed entries safely.
        }
      }
    }
    return List<TodoModel>.unmodifiable(result);
  }

  final String today;
  final String tomorrow;
  final List<TodoModel> items;
  final List<TodoModel> todayTodos;
  final List<TodoModel> tomorrowTodos;
  final bool autoRolloverEnabled;
  final int rolledCount;
}

class AgendaSchedulesSnapshot {
  const AgendaSchedulesSnapshot({
    required this.items,
    required this.rangeStart,
    required this.rangeEnd,
    required this.totalCount,
  });

  factory AgendaSchedulesSnapshot.fromJson(Map<String, dynamic> json) {
    final parsed = <ScheduleModel>[];
    final rawItems = json['items'];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map<String, dynamic>) {
          try {
            parsed.add(ScheduleModel.fromJson(entry));
          } on FormatException {
            // Skip malformed schedule rows safely.
          }
        }
      }
    }
    final rangeMap =
        (json['range'] as Map<String, dynamic>?) ?? const <String, dynamic>{};

    return AgendaSchedulesSnapshot(
      items: List<ScheduleModel>.unmodifiable(parsed),
      rangeStart: (rangeMap['start'] as String?) ?? '',
      rangeEnd: (rangeMap['end'] as String?) ?? '',
      totalCount:
          CurrencyFormatter.tryParseBigIntFromJson(json['totalCount']) ??
          parsed.length,
    );
  }

  final List<ScheduleModel> items;
  final String rangeStart;
  final String rangeEnd;
  final int totalCount;
}

class UserSettingsModel {
  const UserSettingsModel({
    required this.autoRolloverTodos,
    required this.defaultBillRemindDays,
    this.agendaNotificationsEnabled = false,
    this.agendaNotificationsSchemaReady = true,
  });

  factory UserSettingsModel.fromJson(Map<String, dynamic> json) {
    final rawAutoRollover =
        json['autoRolloverTodos'] ?? json['auto_rollover_todos'];
    final rawBillRemind =
        json['defaultBillRemindDays'] ?? json['default_bill_remind_days'];
    final rawAgendaNotif =
        json['agendaNotificationsEnabled'] ??
        json['agenda_notifications_enabled'];
    final rawSchemaReady =
        json['agendaNotificationsSchemaReady'] ??
        json['agenda_notifications_schema_ready'];
    return UserSettingsModel(
      autoRolloverTodos: rawAutoRollover != false,
      defaultBillRemindDays:
          CurrencyFormatter.tryParseBigIntFromJson(rawBillRemind) ?? 3,
      agendaNotificationsEnabled: rawAgendaNotif == true,
      agendaNotificationsSchemaReady: rawSchemaReady != false,
    );
  }

  final bool autoRolloverTodos;
  final int defaultBillRemindDays;
  final bool agendaNotificationsEnabled;
  final bool agendaNotificationsSchemaReady;
}
