import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/firebase_service.dart';
import 'firebase_options.dart';
import 'role_page.dart';
import 'utils/swipeable_page_route.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Initialize Firebase if not already initialized
    try {
      try {
        Firebase.app(); // Check if already initialized
      } catch (_) {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        }
      }
    } catch (e) {
      // Silently ignore duplicate initialization errors
      if (!e.toString().contains('duplicate-app')) {
        debugPrint('⚠️ Firebase init error: $e');
      }
    }

    // Set up notification message taps now that Firebase is ready
    _setupFirebaseMessageTaps();

    // Initialize FCM service in background
    FirebaseService.initialize().catchError((error) {
      debugPrint('⚠️ FirebaseService initialization error: $error');
    });

    // Wait a minimum time for smooth transition (even if Firebase is fast)
    // Also gives time for Flutter to finish initial rendering
    await Future.delayed(const Duration(milliseconds: 1200));

    // Navigate to RolePage
    if (mounted) {
      // Use a simpler route for faster navigation
      Navigator.of(context).pushReplacement(
        SwipeablePageRoute.create(builder: (context) => const RolePage()),
      );
    }
  }

  void _setupFirebaseMessageTaps() {
    try {
      // 1. Foreground
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('📩 Foreground message: ${message.data}');
      });

      // 2. App opened from background
      FirebaseMessaging.onMessageOpenedApp.listen((
        RemoteMessage message,
      ) async {
        await _openUrlFromMessage(message);
      });

      // 3. App launched from terminated state
      FirebaseMessaging.instance.getInitialMessage().then((message) async {
        if (message != null) await _openUrlFromMessage(message);
      });
    } catch (e) {
      debugPrint('⚠️ Error setting up Firebase message taps: $e');
    }
  }

  Future<void> _openUrlFromMessage(RemoteMessage message) async {
    final url = message.data['url'];
    if (url is String && url.isNotEmpty) {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('⚠️ Could not launch $url');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7), // iOS system background
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App Logo
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset(
                  'assets/images/glucowise_logo.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 32),
            // App Name
            const Text(
              'GlucoWise',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1C1C1E),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 48),
            // Loading Indicator
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF007AFF)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
