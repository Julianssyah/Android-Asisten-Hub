import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/utils/date_wib_formatter.dart';
import '../models/agenda_models.dart';
import '../models/schedule_model.dart';
import '../models/todo_model.dart';

/// Data boundary for Schedules, To-Dos (including backend idempotent rollover),
/// and User Settings (`/api/v1/schedules*`, `/api/v1/todos*`, `/api/v1/settings*`).
abstract class AgendaRepository {
  Future<AgendaSchedulesSnapshot> fetchSchedulesForMonth(String monthYYYYMM);

  Future<AgendaSchedulesSnapshot> fetchSchedulesForRange({
    required String startDate,
    required String endDate,
  });

  Future<ScheduleModel> createSchedule({
    required String title,
    String? description,
    required String category,
    required String startAtIso,
    String? endAtIso,
    required bool isAllDay,
    required int remindMinutesBefore,
  });

  Future<ScheduleModel> updateSchedule({
    required String id,
    String? title,
    String? description,
    bool clearDescription = false,
    String? category,
    String? startAtIso,
    String? endAtIso,
    bool clearEndAt = false,
    bool? isAllDay,
    int? remindMinutesBefore,
    bool? isCompleted,
  });

  Future<void> deleteSchedule(String id);

  Future<AgendaTodosSnapshot> fetchTodos({String? todayWib});

  Future<TodoModel> createTodo({
    required String taskTitle,
    required String targetDate,
    required TodoPriority priority,
    required bool autoRollover,
  });

  Future<TodoModel> updateTodo({
    required String id,
    String? taskTitle,
    String? targetDate,
    TodoPriority? priority,
    bool? isDone,
    bool? autoRollover,
  });

  Future<void> deleteTodo(String id);

  Future<UserSettingsModel> fetchSettings();

  Future<UserSettingsModel> updateSettings({
    bool? autoRolloverTodos,
    int? defaultBillRemindDays,
    bool? agendaNotificationsEnabled,
  });
}

class ApiAgendaRepository implements AgendaRepository {
  const ApiAgendaRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForMonth(
    String monthYYYYMM,
  ) async {
    final data = await _apiClient.get(
      ApiEndpoints.schedules,
      queryParameters: <String, dynamic>{'month': monthYYYYMM},
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons jadwal tidak valid.',
      );
    }
    return AgendaSchedulesSnapshot.fromJson(data);
  }

  @override
  Future<AgendaSchedulesSnapshot> fetchSchedulesForRange({
    required String startDate,
    required String endDate,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.schedules,
      queryParameters: <String, dynamic>{'start': startDate, 'end': endDate},
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons jadwal tidak valid.',
      );
    }
    return AgendaSchedulesSnapshot.fromJson(data);
  }

  @override
  Future<ScheduleModel> createSchedule({
    required String title,
    String? description,
    required String category,
    required String startAtIso,
    String? endAtIso,
    required bool isAllDay,
    required int remindMinutesBefore,
  }) async {
    final trimmedDesc = description?.trim();
    final effectiveDesc = (trimmedDesc != null && trimmedDesc.isNotEmpty)
        ? trimmedDesc
        : null;

    final data = await _apiClient.post(
      ApiEndpoints.schedules,
      data: <String, dynamic>{
        'title': title.trim(),
        'description': ?effectiveDesc,
        'category': category,
        'start_at': startAtIso,
        'end_at': ?endAtIso,
        'is_all_day': isAllDay,
        'remind_minutes_before': remindMinutesBefore,
      },
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons pembuatan jadwal tidak valid.',
      );
    }
    return ScheduleModel.fromJson(data);
  }

  @override
  Future<ScheduleModel> updateSchedule({
    required String id,
    String? title,
    String? description,
    bool clearDescription = false,
    String? category,
    String? startAtIso,
    String? endAtIso,
    bool clearEndAt = false,
    bool? isAllDay,
    int? remindMinutesBefore,
    bool? isCompleted,
  }) async {
    final trimmedDesc = description?.trim();
    final patch = <String, dynamic>{};
    if (title != null) patch['title'] = title.trim();
    if (clearDescription) {
      patch['description'] = null;
    } else if (trimmedDesc != null) {
      patch['description'] = trimmedDesc.isEmpty ? null : trimmedDesc;
    }
    if (category != null) patch['category'] = category;
    if (startAtIso != null) patch['start_at'] = startAtIso;
    if (clearEndAt) {
      patch['end_at'] = null;
    } else if (endAtIso != null) {
      patch['end_at'] = endAtIso;
    }
    if (isAllDay != null) patch['is_all_day'] = isAllDay;
    if (remindMinutesBefore != null) {
      patch['remind_minutes_before'] = remindMinutesBefore;
    }
    if (isCompleted != null) patch['is_completed'] = isCompleted;

    final data = await _apiClient.patch(
      ApiEndpoints.scheduleById(id),
      data: patch,
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons pembaruan jadwal tidak valid.',
      );
    }
    return ScheduleModel.fromJson(data);
  }

  @override
  Future<void> deleteSchedule(String id) async {
    await _apiClient.delete(ApiEndpoints.scheduleById(id));
  }

  @override
  Future<AgendaTodosSnapshot> fetchTodos({String? todayWib}) async {
    final today = todayWib ?? DateWibFormatter.todayDateString();
    final data = await _apiClient.get(
      ApiEndpoints.todos,
      queryParameters: <String, dynamic>{'today': today},
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons tugas To-Do tidak valid.',
      );
    }
    return AgendaTodosSnapshot.fromJson(data);
  }

  @override
  Future<TodoModel> createTodo({
    required String taskTitle,
    required String targetDate,
    required TodoPriority priority,
    required bool autoRollover,
  }) async {
    final data = await _apiClient.post(
      ApiEndpoints.todos,
      data: <String, dynamic>{
        'task_title': taskTitle.trim(),
        'target_date': targetDate,
        'priority': priority.value,
        'auto_rollover': autoRollover,
      },
    );
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons pembuatan tugas tidak valid.',
      );
    }
    return TodoModel.fromJson(data);
  }

  @override
  Future<TodoModel> updateTodo({
    required String id,
    String? taskTitle,
    String? targetDate,
    TodoPriority? priority,
    bool? isDone,
    bool? autoRollover,
  }) async {
    final patch = <String, dynamic>{};
    if (taskTitle != null) patch['task_title'] = taskTitle.trim();
    if (targetDate != null) patch['target_date'] = targetDate;
    if (priority != null) patch['priority'] = priority.value;
    if (isDone != null) patch['is_done'] = isDone;
    if (autoRollover != null) patch['auto_rollover'] = autoRollover;

    final data = await _apiClient.patch(ApiEndpoints.todoById(id), data: patch);
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons pembaruan tugas tidak valid.',
      );
    }
    return TodoModel.fromJson(data);
  }

  @override
  Future<void> deleteTodo(String id) async {
    await _apiClient.delete(ApiEndpoints.todoById(id));
  }

  @override
  Future<UserSettingsModel> fetchSettings() async {
    final data = await _apiClient.get(ApiEndpoints.settings);
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons pengaturan tidak valid.',
      );
    }
    return UserSettingsModel.fromJson(data);
  }

  @override
  Future<UserSettingsModel> updateSettings({
    bool? autoRolloverTodos,
    int? defaultBillRemindDays,
    bool? agendaNotificationsEnabled,
  }) async {
    final patch = <String, dynamic>{};
    if (autoRolloverTodos != null) {
      patch['auto_rollover_todos'] = autoRolloverTodos;
    }
    if (defaultBillRemindDays != null) {
      patch['default_bill_remind_days'] = defaultBillRemindDays;
    }
    if (agendaNotificationsEnabled != null) {
      patch['agenda_notifications_enabled'] = agendaNotificationsEnabled;
    }

    final data = await _apiClient.patch(ApiEndpoints.settings, data: patch);
    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons pengaturan tidak valid.',
      );
    }
    return UserSettingsModel.fromJson(data);
  }
}
