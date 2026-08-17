import 'dart:io' show Platform;
import 'package:flutter/foundation.dart'
    show kIsWeb, kReleaseMode, TargetPlatform, defaultTargetPlatform, debugPrint;

class ApiConfig {
  ApiConfig._();

  // 🌐 PRODUCTION API URL (MANDATORY FOR RELEASE BUILDS)
  // CRITICAL: Production builds MUST use --dart-define=API_BASE_URL=https://api.glucowise.my
  // Example: flutter build apk --dart-define=API_BASE_URL=https://api.glucowise.my

  // 🔄 LOCAL DEVELOPMENT SETTINGS (DEBUG MODE ONLY)
  // Set to true to use Android emulator (192.0.2.1)
  // Set to false to use physical device (requires _realDeviceIp below)
  static const bool _useEmulator = false;
      //true; // 👈 Change to false for real device testing

  // ⚠️ FOR REAL ANDROID DEVICE (DEBUG MODE ONLY): Replace with your computer's local IP address
  // To find your IP:
  //   Windows: Open PowerShell/CMD and run: ipconfig (look for "IPv4 Address" under your WiFi adapter)
  //   Mac/Linux: Open Terminal and run: ifconfig or ip addr (look for "inet" under your WiFi adapter)
  //   Make sure your phone and computer are on the SAME WiFi network
  //   Example: '192.0.2.1' (without http://)
  static const String _realDeviceIp = '192.0.2.1'; // 👈 computer ip address (Wi-Fi)
    //'192.0.2.1'; // 👈 hotspot ip address (ACTIVE)
  static const int _serverPort =
      3000; // Backend server port (matches Backend/server.js)

  // Admin panel URL (PHP web app)
  static String get adminUrl {
    if (kReleaseMode) {
      return 'https://admin.glucowise.my/';
    }
    // Debug mode: use local IP
    return 'http://$_realDeviceIp/glucowise_web/index.php';
  }

  // Track if we've already logged the URL (to avoid spam)
  static bool _hasLoggedUrl = false;

  // Detects a sensible default base URL depending on platform.
  // CRITICAL: In RELEASE mode, API_BASE_URL MUST be set or app will fail.
  static String get baseUrl {
    // Priority 1: Compile-time environment variable (MANDATORY for production)
    // Usage: flutter build apk --dart-define=API_BASE_URL=https://api.glucowise.my
    const envUrl = String.fromEnvironment('API_BASE_URL');

    // CRITICAL: In release mode, API_BASE_URL MUST be provided
    if (kReleaseMode && envUrl.isEmpty) {
      throw StateError(
        '❌ CRITICAL ERROR: API_BASE_URL not set in release build!\n'
        'Production builds MUST use: --dart-define=API_BASE_URL=https://api.glucowise.my\n'
        'Example: flutter build apk --dart-define=API_BASE_URL=https://api.glucowise.my',
      );
    }

    if (envUrl.isNotEmpty) {
      if (!_hasLoggedUrl) {
        debugPrint('🔗 ✅ Using API_BASE_URL from environment: $envUrl');
        _hasLoggedUrl = true;
      }
      return envUrl;
    }

    // RELEASE MODE: Never fallback to localhost/192.168 in production
    if (kReleaseMode) {
      throw StateError(
        '❌ CRITICAL ERROR: Release build must have API_BASE_URL set!\n'
        'Build with: --dart-define=API_BASE_URL=https://api.glucowise.my',
      );
    }

    // DEBUG MODE ONLY: Local development URLs
    if (kIsWeb) {
      // For web in debug mode
      const webUrl = String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://localhost:3000',
      );
      if (!_hasLoggedUrl) {
        debugPrint('🔗 Web API URL (DEBUG): $webUrl');
        _hasLoggedUrl = true;
      }
      return webUrl;
    }

    // DEBUG MODE ONLY: Android local development
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Use emulator address if flag is set
      if (_useEmulator) {
        final url = 'http://192.0.2.1:$_serverPort';
        if (!_hasLoggedUrl) {
          debugPrint('🔗 Using EMULATOR URL (DEBUG): $url');
          _hasLoggedUrl = true;
        }
        return url;
      }
      // Otherwise use physical device IP (DEBUG ONLY)
      final url = 'http://$_realDeviceIp:$_serverPort';
      if (!_hasLoggedUrl) {
        debugPrint('🔗 Using REAL DEVICE URL (DEBUG): $url (IP: $_realDeviceIp)');
        _hasLoggedUrl = true;
      }
      return url;
    }

    // DEBUG MODE ONLY: iOS simulator and desktop can use localhost
    if (Platform.isIOS ||
        Platform.isMacOS ||
        Platform.isWindows ||
        Platform.isLinux) {
      final url = 'http://localhost:$_serverPort';
      if (!_hasLoggedUrl) {
        debugPrint('🔗 Using LOCALHOST URL (DEBUG): $url');
        _hasLoggedUrl = true;
      }
      return url;
    }

    // Fallback (DEBUG ONLY)
    return 'http://localhost:$_serverPort';
  }
}
