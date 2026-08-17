import 'package:flutter/foundation.dart';

import '../../models/nutritionist_task.dart';
import '../../services/nutritionist_task_service.dart';

class NutritionistTaskStore extends ChangeNotifier {
  NutritionistTaskStore._();

  static final NutritionistTaskStore instance = NutritionistTaskStore._();

  final List<NutritionistTask> _tasks = [];
  bool _isLoading = false;
  String? _error;
  int? _nutritionistId;
  bool _isInitialized = false;

  List<NutritionistTask> get tasks => List.unmodifiable(_tasks);
  bool get isLoading => _isLoading;
  String? get error => _error;
  int? get nutritionistId => _nutritionistId;
  bool get isInitialized => _isInitialized;

  NutritionistTask? taskById(int taskId) {
    try {
      return _tasks.firstWhere((task) => task.id == taskId);
    } catch (_) {
      return null;
    }
  }

  Future<void> loadTasks({
    required int nutritionistId,
    bool force = false,
  }) async {
    if (_isLoading) return;
    if (!force && _isInitialized && _nutritionistId == nutritionistId) {
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await NutritionistTaskService.fetchTasks(nutritionistId);
      _tasks
        ..clear()
        ..addAll(results);
      _nutritionistId = nutritionistId;
      _isInitialized = true;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (_nutritionistId == null) return;
    await loadTasks(nutritionistId: _nutritionistId!, force: true);
  }

  Future<NutritionistTask?> createTask({
    required int nutritionistId,
    required NutritionistTaskDraft draft,
  }) async {
    try {
      final created = await NutritionistTaskService.createTask(
        nutritionistId: nutritionistId,
        draft: draft,
      );
      _nutritionistId = nutritionistId;
      _isInitialized = true;
      final index = _tasks.indexWhere((task) => task.id == created.id);
      if (index == -1) {
        _tasks.insert(0, created);
      } else {
        _tasks[index] = created;
      }
      notifyListeners();
      return created;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<NutritionistTask?> updateTask({
    required int nutritionistId,
    required int taskId,
    required NutritionistTaskDraft draft,
  }) async {
    try {
      final updated = await NutritionistTaskService.updateTask(
        nutritionistId: nutritionistId,
        taskId: taskId,
        draft: draft,
      );
      _nutritionistId = nutritionistId;
      final index = _tasks.indexWhere((task) => task.id == taskId);
      if (index != -1) {
        _tasks[index] = updated;
        notifyListeners();
      }
      return updated;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteTask({
    required int nutritionistId,
    required int taskId,
  }) async {
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;

    final removed = _tasks.removeAt(index);
    notifyListeners();

    try {
      await NutritionistTaskService.deleteTask(
        nutritionistId: nutritionistId,
        taskId: taskId,
      );
    } catch (e) {
      _tasks.insert(index, removed);
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> toggleCompletion({
    required int nutritionistId,
    required int taskId,
    required bool isCompleted,
  }) async {
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;

    final current = _tasks[index];
    _tasks[index] = current.copyWith(isCompleted: isCompleted);
    notifyListeners();

    try {
      final updated = await NutritionistTaskService.toggleCompletion(
        nutritionistId: nutritionistId,
        taskId: taskId,
        isCompleted: isCompleted,
      );
      _nutritionistId = nutritionistId;
      _isInitialized = true;
      _tasks[index] = updated;
      notifyListeners();
    } catch (e) {
      _tasks[index] = current;
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }
}
