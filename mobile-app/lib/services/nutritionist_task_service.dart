import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api.dart';
import '../models/nutritionist_task.dart';

class NutritionistTaskService {
  static String get _baseUrl => ApiConfig.baseUrl;

  static Uri _tasksUri(int nutritionistId) =>
      Uri.parse('$_baseUrl/api/nutritionist/$nutritionistId/tasks');

  static Uri _taskUri(int nutritionistId, int taskId) =>
      Uri.parse('$_baseUrl/api/nutritionist/$nutritionistId/tasks/$taskId');

  static Future<List<NutritionistTask>> fetchTasks(int nutritionistId) async {
    final response = await http.get(
      _tasksUri(nutritionistId),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body) as List<dynamic>;
      return data
          .map(
            (item) => NutritionistTask.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    }

    throw Exception('Failed to load tasks: ${response.body}');
  }

  static Future<NutritionistTask> createTask({
    required int nutritionistId,
    required NutritionistTaskDraft draft,
  }) async {
    final response = await http.post(
      _tasksUri(nutritionistId),
      headers: {'Content-Type': 'application/json'},
      body: json.encode(draft.toRequestBody(nutritionistId)),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      final Map<String, dynamic> data =
          json.decode(response.body) as Map<String, dynamic>;
      return NutritionistTask.fromJson(data);
    }

    throw Exception('Failed to create task: ${response.body}');
  }

  static Future<NutritionistTask> updateTask({
    required int nutritionistId,
    required int taskId,
    required NutritionistTaskDraft draft,
  }) async {
    final response = await http.put(
      _taskUri(nutritionistId, taskId),
      headers: {'Content-Type': 'application/json'},
      body: json.encode(draft.toRequestBody(nutritionistId)),
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> data =
          json.decode(response.body) as Map<String, dynamic>;
      return NutritionistTask.fromJson(data);
    }

    throw Exception('Failed to update task: ${response.body}');
  }

  static Future<void> deleteTask({
    required int nutritionistId,
    required int taskId,
  }) async {
    final response = await http.delete(
      _taskUri(nutritionistId, taskId),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Failed to delete task: ${response.body}');
    }
  }

  static Future<NutritionistTask> toggleCompletion({
    required int nutritionistId,
    required int taskId,
    required bool isCompleted,
  }) async {
    final response = await http.patch(
      _taskUri(nutritionistId, taskId),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'is_completed': isCompleted}),
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> data =
          json.decode(response.body) as Map<String, dynamic>;
      return NutritionistTask.fromJson(data);
    }

    throw Exception('Failed to update completion: ${response.body}');
  }
}
