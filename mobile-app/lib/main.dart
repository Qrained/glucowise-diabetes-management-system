import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'firebase_options.dart';
import 'providers/theme_provider.dart';
import 'splash_screen.dart';

/// Step 3: Background message handler at top level
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Ensure Firebase is initialized in the background isolate
  try {
    // Try to get existing app first (fast check)
    try {
      Firebase.app();
    } catch (_) {
      // Only initialize if not already initialized
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    }
  } catch (e) {
    // Silently ignore all initialization errors in background handler
    // Firebase is likely already initialized by the main isolate
  }
  // Handles background messages (no UI here)
  debugPrint('🔕 Background message: ${message.data}');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Step 1: Register background handler once (must be before runApp)
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // ✅ Step 2: Run app immediately - SplashScreen will handle Firebase initialization
  // This shows UI instantly without blocking on Firebase
  runApp(const MyApp());

  // ✅ Step 3: Set up notification listeners after app starts (non-blocking)
  // Wait a bit for Firebase to initialize, then set up listeners
  Future.delayed(const Duration(milliseconds: 100), () {
    _setupFirebaseMessageTaps();
  });
}

// Step 6: Handle notification taps and open URLs
void _setupFirebaseMessageTaps() {
  try {
    // Check if Firebase is initialized
    try {
      Firebase.app();
    } catch (_) {
      // Firebase not initialized yet, retry later
      Future.delayed(const Duration(milliseconds: 500), () {
        _setupFirebaseMessageTaps();
      });
      return;
    }

    // 1. Foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('📩 Foreground message: ${message.data}');
    });

    // 2. App opened from background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
      await _openUrlFromMessage(message);
    });

    // 3. App launched from terminated state
    FirebaseMessaging.instance.getInitialMessage().then((message) async {
      if (message != null) await _openUrlFromMessage(message);
    });
  } catch (e) {
    // If Firebase still not ready, retry later
    debugPrint('⚠️ Firebase not ready for message taps, retrying...');
    Future.delayed(const Duration(milliseconds: 500), () {
      _setupFirebaseMessageTaps();
    });
  }
}

// Step 7: Launch external link from notification data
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

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final ThemeProvider _themeProvider = globalThemeProvider;

  @override
  void initState() {
    super.initState();
    _themeProvider.initialize();
    _themeProvider.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    // Don't dispose global instance
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GlucoWise',
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      themeMode: _themeProvider.themeMode,
      home: const SplashScreen(), // Show splash screen first
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en', ''), Locale('ms', '')],
    );
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      // iOS-style color scheme
      colorScheme: ColorScheme.light(
        primary: const Color(0xFF007AFF), // iOS Blue
        secondary: const Color(0xFF5856D6), // iOS Purple
        surface: const Color(0xFFF2F2F7),
        error: const Color(0xFFFF3B30), // iOS Red
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: const Color(0xFF1C1C1E),
        onError: Colors.white,
      ),
      useMaterial3: true,
      // iOS-style typography (SF Pro Text equivalent)
      fontFamily: '.SF Pro Text',
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: Color(0xFF1C1C1E),
        ),
        displayMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: Color(0xFF1C1C1E),
        ),
        displaySmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Color(0xFF1C1C1E),
        ),
        headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Color(0xFF1C1C1E),
        ),
        titleLarge: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: Color(0xFF1C1C1E),
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: Color(0xFF1C1C1E),
        ),
        bodyLarge: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.4,
          color: Color(0xFF1C1C1E),
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.2,
          color: Color(0xFF1C1C1E),
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.1,
          color: Color(0xFF6E6E73),
        ),
        labelLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: Color(0xFF007AFF),
        ),
      ),
      // iOS-style card theme
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      // iOS-style button theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF007AFF),
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
          ),
        ),
      ),
      // iOS-style input decoration
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF2F2F7),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      // iOS-style app bar
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Color(0xFF1C1C1E),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: Color(0xFF1C1C1E),
        ),
      ),
      // iOS-style scaffold
      scaffoldBackgroundColor: const Color(0xFFF2F2F7),
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      // iOS-style dark color scheme
      colorScheme: ColorScheme.dark(
        primary: const Color(0xFF0A84FF), // iOS Blue (lighter in dark mode)
        secondary: const Color(0xFF5E5CE6), // iOS Purple
        surface: const Color(0xFF1C1C1E), // iOS Dark Gray
        error: const Color(0xFFFF453A), // iOS Red
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: const Color(0xFFFFFFFF), // White text on dark
        onError: Colors.white, // Pure black background
      ),
      useMaterial3: true,
      // iOS-style typography (SF Pro Text equivalent)
      fontFamily: '.SF Pro Text',
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: Color(0xFFFFFFFF),
        ),
        displayMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: Color(0xFFFFFFFF),
        ),
        displaySmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Color(0xFFFFFFFF),
        ),
        headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: Color(0xFFFFFFFF),
        ),
        titleLarge: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: Color(0xFFFFFFFF),
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: Color(0xFFFFFFFF),
        ),
        bodyLarge: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.4,
          color: Color(0xFFFFFFFF),
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.2,
          color: Color(0xFFFFFFFF),
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.1,
          color: Color(0xFF8E8E93), // iOS Gray for secondary text
        ),
        labelLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: Color(0xFF0A84FF), // iOS Blue
        ),
      ),
      // iOS-style card theme (dark)
      cardTheme: CardThemeData(
        color: const Color(0xFF1C1C1E), // Dark gray cards
        elevation: 0,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      // iOS-style button theme (dark)
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0A84FF),
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
          ),
        ),
      ),
      // iOS-style input decoration (dark)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF2C2C2E), // Darker gray for inputs
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      // iOS-style app bar (dark)
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1C1C1E),
        foregroundColor: Color(0xFFFFFFFF),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: Color(0xFFFFFFFF),
        ),
      ),
      // iOS-style scaffold (dark)
      scaffoldBackgroundColor: const Color(0xFF000000), // Pure black
    );
  }
}

// Global accessor for theme provider (simplified approach)
final ThemeProvider globalThemeProvider = ThemeProvider();
