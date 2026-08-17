import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum TaskPriority { high, medium, low }

TaskPriority taskPriorityFromString(String value) {
  switch (value.toLowerCase()) {
    case 'high':
      return TaskPriority.high;
    case 'low':
      return TaskPriority.low;
    case 'medium':
    default:
      return TaskPriority.medium;
  }
}

String taskPriorityToString(TaskPriority priority) {
  switch (priority) {
    case TaskPriority.high:
      return 'high';
    case TaskPriority.low:
      return 'low';
    case TaskPriority.medium:
      return 'medium';
  }
}

class NutritionistTask {
  final int id;
  final int nutritionistId;
  final String title;
  final String? description;
  final DateTime? dueAt;
  final String? assignedTo;
  final String? recurrence;
  final DateTime? recurrenceEndsAt;
  final bool hasReminder;
  final TaskPriority priority;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const NutritionistTask({
    required this.id,
    required this.nutritionistId,
    required this.title,
    this.description,
    this.dueAt,
    this.assignedTo,
    this.recurrence,
    this.recurrenceEndsAt,
    required this.hasReminder,
    required this.priority,
    required this.isCompleted,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  NutritionistTask copyWith({
    String? title,
    String? description,
    DateTime? dueAt,
    String? assignedTo,
    String? recurrence,
    DateTime? recurrenceEndsAt,
    bool? hasReminder,
    TaskPriority? priority,
    bool? isCompleted,
    DateTime? completedAt,
  }) {
    return NutritionistTask(
      id: id,
      nutritionistId: nutritionistId,
      title: title ?? this.title,
      description: description ?? this.description,
      dueAt: dueAt ?? this.dueAt,
      assignedTo: assignedTo ?? this.assignedTo,
      recurrence: recurrence ?? this.recurrence,
      recurrenceEndsAt: recurrenceEndsAt ?? this.recurrenceEndsAt,
      hasReminder: hasReminder ?? this.hasReminder,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  Color get priorityColor {
    switch (priority) {
      case TaskPriority.high:
        return const Color(0xFFFF3B30); // Red
      case TaskPriority.medium:
        return const Color(0xFFFF9500); // Orange
      case TaskPriority.low:
        return const Color(0xFF007AFF); // iOS Blue
    }
  }

  Color get priorityTagBackground {
    switch (priority) {
      case TaskPriority.high:
        return const Color(0xFFFF3B30);
      case TaskPriority.medium:
        return const Color(0xFFFFF4E5);
      case TaskPriority.low:
        return const Color(0xFFE5F0FF);
    }
  }

  Color get priorityTagTextColor {
    switch (priority) {
      case TaskPriority.high:
        return Colors.white;
      case TaskPriority.medium:
        return const Color(0xFFAD6200);
      case TaskPriority.low:
        return const Color(0xFF005BBB);
    }
  }

  factory NutritionistTask.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      if (value is DateTime) return value.toLocal();
      try {
        final str = value.toString().trim();
        // If it's a naive datetime string (no timezone), parse it as local time
        // Format: "2025-11-28 10:00:00" or "2025-11-28T10:00:00" (without Z or timezone offset)
        final hasTimezone = str.contains('Z') || 
                           str.contains('+') || 
                           (str.length > 19 && (str[19] == '+' || str[19] == '-'));
        
        if (!hasTimezone) {
          // Check if it matches MySQL DATETIME format: YYYY-MM-DD HH:MM:SS
          final naivePattern = RegExp(r'^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}:\d{2}');
          if (naivePattern.hasMatch(str)) {
            final cleanStr = str.replaceAll('T', ' ');
            final parts = cleanStr.split(' ');
            if (parts.length == 2) {
              final dateParts = parts[0].split('-');
              final timeParts = parts[1].split(':');
              if (dateParts.length == 3 && timeParts.length >= 2) {
                // Parse as local time (no timezone conversion)
                return DateTime(
                  int.parse(dateParts[0]),
                  int.parse(dateParts[1]),
                  int.parse(dateParts[2]),
                  int.parse(timeParts[0]),
                  int.parse(timeParts[1]),
                  timeParts.length > 2 ? int.parse(timeParts[2].split('.')[0]) : 0,
                );
              }
            }
          }
        }
        // Otherwise, parse normally and convert to local if needed
        final parsed = DateTime.parse(str);
        return parsed.isUtc ? parsed.toLocal() : parsed;
      } catch (_) {
        return null;
      }
    }

    return NutritionistTask(
      id: json['id'] is int
          ? json['id'] as int
          : int.parse(json['id'].toString()),
      nutritionistId: json['nutritionist_id'] is int
          ? json['nutritionist_id'] as int
          : int.parse(json['nutritionist_id'].toString()),
      title: json['title']?.toString() ?? 'Untitled Task',
      description: json['description']?.toString(),
      dueAt: parseDate(json['due_at']),
      assignedTo: json['assigned_to']?.toString(),
      recurrence: json['recurrence']?.toString(),
      recurrenceEndsAt: parseDate(json['recurrence_ends_at']),
      hasReminder: json['has_reminder'] == 1 || json['has_reminder'] == true,
      priority: taskPriorityFromString(
        json['priority']?.toString() ?? 'medium',
      ),
      isCompleted: json['is_completed'] == 1 || json['is_completed'] == true,
      completedAt: parseDate(json['completed_at']),
      createdAt: parseDate(json['created_at']) ?? DateTime.now(),
      updatedAt: parseDate(json['updated_at']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nutritionist_id': nutritionistId,
      'title': title,
      'description': description,
      'due_at': dueAt?.toUtc().toIso8601String(),
      'assigned_to': assignedTo,
      'recurrence': recurrence,
      'recurrence_ends_at': recurrenceEndsAt?.toUtc().toIso8601String(),
      'has_reminder': hasReminder,
      'priority': taskPriorityToString(priority),
      'is_completed': isCompleted,
      'completed_at': completedAt?.toUtc().toIso8601String(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  String get formattedDueDate {
    if (dueAt == null) return 'No due date';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDate = DateTime(dueAt!.year, dueAt!.month, dueAt!.day);

    if (dueDate == today) {
      return 'Today';
    } else if (dueDate == today.add(const Duration(days: 1))) {
      return 'Tomorrow';
    } else if (dueDate == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    }

    return '${dueAt!.day}/${dueAt!.month}/${dueAt!.year}';
  }

  String? get formattedDueTime {
    if (dueAt == null) return null;
    final hour = dueAt!.hour;
    final minute = dueAt!.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:$minute $period';
  }

  String get dueLabel {
    final datePart = formattedDueDate;
    final timePart = formattedDueTime;
    if (timePart == null) return datePart;
    return '$datePart, $timePart';
  }
}

class NutritionistTaskDraft {
  final String title;
  final String? description;
  final DateTime? dueAt;
  final String? assignedTo;
  final String? recurrence;
  final DateTime? recurrenceEndsAt;
  final bool hasReminder;
  final TaskPriority priority;
  final bool isCompleted;

  const NutritionistTaskDraft({
    required this.title,
    this.description,
    this.dueAt,
    this.assignedTo,
    this.recurrence,
    this.recurrenceEndsAt,
    this.hasReminder = true,
    this.priority = TaskPriority.medium,
    this.isCompleted = false,
  });

  Map<String, dynamic> toRequestBody(int nutritionistId) {
    String? formatDateTime(DateTime? value) {
      if (value == null) return null;
      final formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
      return formatter.format(value);
    }

    return {
      'nutritionist_id': nutritionistId,
      'title': title,
      'description': description,
      'due_at': formatDateTime(dueAt),
      'assigned_to': assignedTo,
      'recurrence': recurrence,
      'recurrence_ends_at': formatDateTime(recurrenceEndsAt),
      'has_reminder': hasReminder,
      'priority': taskPriorityToString(priority),
      'is_completed': isCompleted,
    };
  }
}
