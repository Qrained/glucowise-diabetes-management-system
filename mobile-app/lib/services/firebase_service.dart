import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class FirebaseService {
  static FirebaseMessaging? _messaging;
  static String? _fcmToken;

  /// Initialize Firebase Messaging (no Firebase.initializeApp here)
  static Future<void> initialize() async {
    // Get FirebaseMessaging instance (Firebase already initialized in main.dart)
    _messaging = FirebaseMessaging.instance;

    // Request permission for notifications
    await _requestPermission();

    // Get FCM token and store it locally
    await _getFCMToken();

    // Set up message listeners
    _setupMessageHandlers();

    // Check if the app was opened from a notification (cold start)
    await _checkForInitialMessage();
  }

  static Future<void> _checkForInitialMessage() async {
    if (_messaging != null) {
      RemoteMessage? initialMessage = await _messaging!.getInitialMessage();
      if (initialMessage != null) {
        if (kDebugMode) {
          debugPrint('App opened from notification: ${initialMessage.data}');
        }
        _handleNotificationTap(initialMessage);
      }
    }
  }

  static Future<void> _requestPermission() async {
    if (_messaging != null) {
      // Check current permission status first
      NotificationSettings currentSettings = await _messaging!.getNotificationSettings();
      
      // Only request if not already authorized or provisional
      if (currentSettings.authorizationStatus == AuthorizationStatus.notDetermined) {
        NotificationSettings settings = await _messaging!.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        if (kDebugMode) {
          debugPrint('User granted permission: ${settings.authorizationStatus}');
        }
      } else {
        if (kDebugMode) {
          debugPrint('Permission already granted: ${currentSettings.authorizationStatus}');
        }
      }
    }
  }

  static Future<void> _getFCMToken() async {
    if (_messaging != null) {
      try {
        _fcmToken = await _messaging!.getToken();
        if (kDebugMode) {
          debugPrint('FCM Token: $_fcmToken');
        }

        // Store token in SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('fcm_token', _fcmToken ?? '');
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error getting FCM token: $e');
        }
      }
    }
  }

  static void _setupMessageHandlers() {
    if (_messaging != null) {
      // Foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (kDebugMode) {
          debugPrint('📩 Foreground message: ${message.data}');
        }
        if (message.notification != null) {
          debugPrint('🔔 Notification: ${message.notification}');
        }
      });

      // Notification tapped while app is in background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        if (kDebugMode) {
          debugPrint('🔗 Notification tapped while backgrounded');
        }
        _handleNotificationTap(message);
      });
    }
  }

  static void _handleNotificationTap(RemoteMessage message) async {
    final data = message.data;

    if (kDebugMode) {
      debugPrint('Notification tapped with data: $data');
    }

    // If URL is included in notification, open it in browser
    if (data['url'] != null && data['url'].toString().isNotEmpty) {
      try {
        final uri = Uri.parse(data['url']);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (kDebugMode) {
            debugPrint('🌐 Opened URL: ${data['url']}');
          }
        } else {
          debugPrint('⚠️ Could not launch URL: ${data['url']}');
        }
      } catch (e) {
        debugPrint('❌ Error launching URL: $e');
      }
    }

    // Custom handling based on notification type
    if (data['type'] == 'approval') {
      debugPrint('✅ Application approved!');
    } else if (data['type'] == 'rejection') {
      debugPrint('❌ Application rejected!');
    }
  }

  static String? get fcmToken => _fcmToken;

  static Future<String?> getStoredFCMToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('fcm_token');
  }
}
