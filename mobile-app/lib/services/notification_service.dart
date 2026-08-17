import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:glucosewise_new/services/api_service.dart';

/// Data class for notification tap events
class NotificationTapEvent {
  final String? type;
  final int? relatedId;
  final String? relatedType;
  final String? payload;

  NotificationTapEvent({
    this.type,
    this.relatedId,
    this.relatedType,
    this.payload,
  });

  factory NotificationTapEvent.fromPayload(String? payload) {
    if (payload == null || payload.isEmpty) {
      return NotificationTapEvent();
    }
    try {
      final data = json.decode(payload) as Map<String, dynamic>;
      return NotificationTapEvent(
        type: data['type'] as String?,
        relatedId: data['related_id'] as int?,
        relatedType: data['related_type'] as String?,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Failed to parse notification payload: $e');
      return NotificationTapEvent(payload: payload);
    }
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  // Stream controller for notification tap events
  static final StreamController<NotificationTapEvent> _onNotificationTapController =
      StreamController<NotificationTapEvent>.broadcast();

  /// Stream to listen for notification tap events
  static Stream<NotificationTapEvent> get onNotificationTap =>
      _onNotificationTapController.stream;

  // Default meal times (24-hour format)
  static const Map<String, int> defaultMealTimes = {
    'breakfast': 8, // 8:00 AM
    'lunch': 12, // 12:00 PM
    'dinner': 18, // 6:00 PM
  };

  Future<void> initialize() async {
    if (_initialized) return;

    // Initialize timezone
    tz.initializeTimeZones();
    tz.setLocalLocation(
      tz.getLocation('Asia/Kuala_Lumpur'),
    ); // Adjust to your timezone

    // Android initialization settings
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    // iOS initialization settings
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Request permissions for iOS
    await _requestIOSPermissions();

    _initialized = true;
  }

  Future<void> _requestIOSPermissions() async {
    await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  void _onNotificationTapped(NotificationResponse response) {
    debugPrint('Notification tapped: ${response.payload}');
    // Parse the payload and emit event to stream
    final event = NotificationTapEvent.fromPayload(response.payload);
    _onNotificationTapController.add(event);
  }

  // Schedule task reminder notification
  Future<void> scheduleTaskReminder({
    required int taskId,
    required String title,
    required DateTime dueAt,
    int? nutritionistId,
  }) async {
    if (!_initialized) await initialize();

    final notificationId = taskId + 100000;
    final scheduledDate = _convertToTZDateTime(dueAt);

    // Create payload for navigation
    final payload = json.encode({
      'type': 'task',
      'related_id': taskId,
      'nutritionist_id': nutritionistId,
    });

    await _notifications.zonedSchedule(
      notificationId,
      'Task Reminder',
      title,
      scheduledDate,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'task_reminders',
          'Task Reminders',
          channelDescription: 'Reminders for nutritionist tasks',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: payload,
    );
  }

  // Cancel task reminder notification
  Future<void> cancelTaskReminder(int taskId) async {
    final notificationId = taskId + 100000;
    await _notifications.cancel(notificationId);
  }

  // Helper to convert DateTime to TZDateTime
  tz.TZDateTime _convertToTZDateTime(DateTime dateTime) {
    return tz.TZDateTime(
      tz.local,
      dateTime.year,
      dateTime.month,
      dateTime.day,
      dateTime.hour,
      dateTime.minute,
    );
  }

  // Schedule meal reminder notifications
  Future<void> scheduleMealReminders({
    required int patientId,
    required bool enabled,
    Map<String, int>? customMealTimes,
  }) async {
    if (!_initialized) await initialize();

    // Cancel all existing meal reminders first
    await cancelMealReminders(patientId);

    if (!enabled) return;

    final mealTimes = customMealTimes ?? defaultMealTimes;
    final now = tz.TZDateTime.now(tz.local);

    for (final entry in mealTimes.entries) {
      final mealType = entry.key;
      final hour = entry.value;

      // Create time for today at the specified hour
      var scheduledTime = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        0,
      );

      // If the time has already passed today, schedule for tomorrow
      if (scheduledTime.isBefore(now)) {
        scheduledTime = scheduledTime.add(const Duration(days: 1));
      }

      // Create payload for meal reminder navigation
      final mealPayload = json.encode({
        'type': 'meal_reminder',
        'meal_type': mealType,
        'patient_id': patientId,
      });

      // Schedule daily repeating notification
      await _notifications.zonedSchedule(
        _getMealReminderId(patientId, mealType),
        'Meal Reminder',
        _getMealReminderBody(mealType),
        _nextInstanceOfTime(hour, 0),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'meal_reminders',
            'Meal Reminders',
            channelDescription: 'Reminders for breakfast, lunch, and dinner',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: mealPayload,
      );

      // Create payload for missed log navigation
      final missedLogPayload = json.encode({
        'type': 'missed_meal_log',
        'meal_type': mealType,
        'patient_id': patientId,
      });

      // Schedule "missed log" notification 2 hours after meal time
      // This will remind users if they haven't logged their meal
      final missedLogHour = (hour + 2) % 24; // 2 hours after meal time
      await _notifications.zonedSchedule(
        _getMissedMealLogId(patientId, mealType),
        'Missed Meal Log',
        _getMissedMealLogBody(mealType),
        _nextInstanceOfTime(missedLogHour, 0),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'missed_logs',
            'Missed Logs',
            channelDescription: 'Reminders for missed meal and progress logs',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: missedLogPayload,
      );
    }

    // Save preference
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('patient_${patientId}_meal_reminders', true);
  }

  // Cancel meal reminder notifications
  Future<void> cancelMealReminders(int patientId) async {
    for (final mealType in defaultMealTimes.keys) {
      await _notifications.cancel(_getMealReminderId(patientId, mealType));
      await _notifications.cancel(_getMissedMealLogId(patientId, mealType));
    }

    // Save preference
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('patient_${patientId}_meal_reminders', false);
  }

  // Cancel missed log notification when meal is logged
  Future<void> cancelMissedMealLogNotification(
    int patientId,
    String mealType,
  ) async {
    await _notifications.cancel(_getMissedMealLogId(patientId, mealType));
  }

  // Check and notify for missed logs
  Future<void> checkMissedLogs(int patientId) async {
    if (!_initialized) await initialize();

    final progressAlertsEnabled = await getProgressAlertsPreference(patientId);
    if (!progressAlertsEnabled) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    try {
      // Check if any food entries exist for today
      final foodEntries = await ApiService.getFoodDiaryEntries(
        patientId,
        today,
      );

      // Check if any glucose entries exist for today
      final dayStart = today;
      final dayEnd = today
          .add(const Duration(days: 1))
          .subtract(const Duration(seconds: 1));

      List<Map<String, dynamic>> glucoseEntries = [];
      List<Map<String, dynamic>> exerciseEntries = [];

      try {
        glucoseEntries = await ApiService.getGlucoseEntries(
          patientId,
          dayStart,
          dayEnd,
        );
      } catch (e) {
        // Silently handle errors
      }

      try {
        // Check if any exercise entries exist for today
        exerciseEntries = await ApiService.getExerciseEntries(
          patientId,
          dayStart,
          dayEnd,
        );
      } catch (e) {
        // Silently handle errors
      }

      // If no entries at all for today and it's past 2 PM, remind user
      if (foodEntries.isEmpty &&
          glucoseEntries.isEmpty &&
          exerciseEntries.isEmpty &&
          now.hour >= 14) {
        // Only send once per day
        final prefs = await SharedPreferences.getInstance();
        final lastReminderDate = prefs.getString(
          'patient_${patientId}_last_progress_reminder_date',
        );

        final todayStr = today.toIso8601String().split('T')[0];
        if (lastReminderDate != todayStr) {
          await showProgressAlert(
            title: 'Track Your Progress',
            body:
                "You haven't logged any progress today. Remember to track your meals, glucose readings, or exercise!",
            type: 'reminder',
            patientId: patientId,
          );

          await prefs.setString(
            'patient_${patientId}_last_progress_reminder_date',
            todayStr,
          );
        }
      }
    } catch (e) {
      // Silently fail - don't interrupt user experience
      debugPrint('Error checking missed logs: $e');
    }
  }

  // Show progress alert notification
  Future<void> showProgressAlert({
    required String title,
    required String body,
    String? type, // 'glucose', 'food', 'exercise', 'reminder'
    int? patientId,
  }) async {
    if (!_initialized) await initialize();

    // Create payload for navigation
    final payload = json.encode({
      'type': type ?? 'progress',
      'patient_id': patientId,
    });

    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'progress_alerts',
          'Progress Alerts',
          channelDescription: 'Alerts for health progress updates',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: payload,
    );
  }

  // Helper: Get meal reminder notification ID
  int _getMealReminderId(int patientId, String mealType) {
    final mealIds = {'breakfast': 1000, 'lunch': 2000, 'dinner': 3000};
    return patientId * 10000 + (mealIds[mealType] ?? 0);
  }

  // Helper: Get missed meal log notification ID
  int _getMissedMealLogId(int patientId, String mealType) {
    final mealIds = {'breakfast': 1100, 'lunch': 2100, 'dinner': 3100};
    return patientId * 10000 + (mealIds[mealType] ?? 0);
  }

  // Helper: Get missed meal log body text
  String _getMissedMealLogBody(String mealType) {
    switch (mealType.toLowerCase()) {
      case 'breakfast':
        return "You haven't logged breakfast yet. Don't forget to track your meal!";
      case 'lunch':
        return "You haven't logged lunch yet. Remember to track your nutrition!";
      case 'dinner':
        return "You haven't logged dinner yet. Log your meal to track your progress!";
      default:
        return "You haven't logged your meal yet. Don't forget to track it!";
    }
  }

  // Helper: Get meal reminder body text
  String _getMealReminderBody(String mealType) {
    switch (mealType.toLowerCase()) {
      case 'breakfast':
        return "Time for breakfast! Don't forget to log your meal.";
      case 'lunch':
        return "Lunch time! Remember to track your nutrition.";
      case 'dinner':
        return "Dinner reminder! Log your meal to track your progress.";
      default:
        return "Time to log your meal!";
    }
  }

  // Helper: Get next instance of a specific time
  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    return scheduledDate;
  }

  // Load meal reminders preference
  static Future<bool> getMealRemindersPreference(int patientId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('patient_${patientId}_meal_reminders') ?? true;
  }

  // Load progress alerts preference
  static Future<bool> getProgressAlertsPreference(int patientId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('patient_${patientId}_progress_alerts') ?? true;
  }

  // Save progress alerts preference
  static Future<void> saveProgressAlertsPreference(
    int patientId,
    bool enabled,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('patient_${patientId}_progress_alerts', enabled);
  }
}
