import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/patient/patient_homepage.dart';
import 'package:glucosewise_new/patient/patient_signup.dart';
import 'package:glucosewise_new/patient/patient_forgot_password.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/services/onboarding_service.dart';
import 'package:glucosewise_new/patient/onboarding/patient_onboarding_single_page.dart';
import '../utils/swipeable_page_route.dart';

class PatientLoginPage extends StatefulWidget {
  const PatientLoginPage({super.key});

  @override
  State<PatientLoginPage> createState() => _PatientLoginPageState();
}

class _PatientLoginPageState extends State<PatientLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _togglePasswordVisibility() {
    setState(() {
      _isPasswordVisible = !_isPasswordVisible;
    });
  }

  bool _isLoggingIn = false;

  Future<void> _handleLogin() async {
    // Prevent multiple simultaneous login attempts
    if (_isLoggingIn) {
      return;
    }

    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoggingIn = true;
      });

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final email = _emailController.text.trim().toLowerCase();
        final password = _passwordController.text;
        final String apiBaseUrl = ApiConfig.baseUrl;
        final uri = Uri.parse('$apiBaseUrl/api/patient/login');

        // Debug: Print the URL being used
        debugPrint('🔗 Attempting login to: $uri');
        debugPrint('📧 Email: $email');

        // Use http package which handles connection pooling properly
        final response = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'email': email, 'password': password}),
            )
            .timeout(
              const Duration(seconds: 20),
              onTimeout: () {
                debugPrint(
                  '❌ Login timeout - server did not respond within 20 seconds',
                );
                throw Exception(
                  'Connection timeout. Please check your network connection.',
                );
              },
            );

        debugPrint('📥 Login response status: ${response.statusCode}');
        debugPrint('📥 Login response body: ${response.body}');

        if (mounted) {
          Navigator.of(context).pop();
          setState(() {
            _isLoggingIn = false;
          });
        }

        if (response.statusCode >= 200 && response.statusCode < 300) {
          String? userName;
          int? userId;
          String? userEmail;
          try {
            final decoded = jsonDecode(response.body);
            if (decoded is Map) {
              // Handle different response formats
              if (decoded['user'] is Map) {
                final user = decoded['user'] as Map;
                // Try full_name first (new format), fall back to name for backward compatibility
                if (user['full_name'] is String) {
                  userName = user['full_name'] as String;
                } else if (user['name'] is String) {
                  userName = user['name'] as String;
                }
                if (user['id'] != null) {
                  userId = user['id'] is int
                      ? user['id']
                      : int.tryParse(user['id'].toString());
                }
                if (user['email'] is String) {
                  userEmail = user['email'] as String;
                }
              } else if (decoded['full_name'] is String) {
                userName = decoded['full_name'] as String;
              }
            }
          } catch (e) {
            debugPrint('Error parsing user data: $e');
          }

          // Check if onboarding is completed by querying the backend
          bool isOnboardingCompleted = false;
          if (userId != null) {
            try {
              final healthDataUri = Uri.parse('$apiBaseUrl/api/patient/$userId/health-data');
              final healthDataResponse = await http.get(healthDataUri).timeout(
                const Duration(seconds: 10),
              );
              
              if (healthDataResponse.statusCode == 200) {
                final healthData = jsonDecode(healthDataResponse.body);
                // Check if essential onboarding fields exist
                isOnboardingCompleted = healthData['health_goal'] != null && 
                                       healthData['gender'] != null;
                
                // Update local flag to match backend state
                await OnboardingService.setOnboardingCompleted(isOnboardingCompleted);
              }
            } catch (e) {
              debugPrint('Error checking onboarding status: $e');
              // Fallback to local check if backend fails
              isOnboardingCompleted = await OnboardingService.isOnboardingCompleted();
            }
          }

          if (!mounted) return;

          if (isOnboardingCompleted) {
            // Onboarding completed, go to homepage
            Navigator.of(context).pushReplacement(
              SwipeablePageRoute.create(
                builder: (_) => PatientHomepage(
                  userName: userName,
                  userId: userId,
                  userEmail: userEmail,
                ),
              ),
            );
          } else {
            // Onboarding not completed, redirect to onboarding
            if (userId != null) {
              await OnboardingService.setOnboardingUserId(userId);
            }
            if (!mounted) return;
            Navigator.of(context).pushReplacement(
              SwipeablePageRoute.create(
                builder: (_) => PatientOnboardingSinglePage(
                  userId: userId ?? 0, // Fallback to 0 if null
                  userName: userName ?? 'User',
                  userEmail: userEmail,
                ),
              ),
            );
          }
        } else {
          String message = 'Login failed';
          try {
            final decoded = jsonDecode(response.body);
            if (decoded is Map) {
              message = decoded['error'] ?? decoded['message'] ?? message;
            }
          } catch (e) {
            debugPrint('Error parsing error message: $e');
          }

          if (mounted) {
            CustomDialogs.showErrorSnackBar(context, message);
          }
        }
      } catch (e) {
        debugPrint('❌ Login exception caught: $e');
        debugPrint('❌ Exception type: ${e.runtimeType}');
        if (mounted) {
          Navigator.of(context).pop();
          setState(() {
            _isLoggingIn = false;
          });
          String errorMessage = 'Login failed. Please try again.';

          final errorStr = e.toString().toLowerCase();
          if (errorStr.contains('socketexception') ||
              errorStr.contains('no route to host') ||
              errorStr.contains('connection refused')) {
            errorMessage =
                'Cannot connect to server. Please check:\n'
                '• Your WiFi connection\n'
                '• Server is running on 192.0.2.1:3000\n'
                '• Phone and computer are on the same network\n'
                '• Firewall allows connections on port 3000';
            debugPrint('❌ Network connection error detected');
          } else if (errorStr.contains('timeout')) {
            errorMessage =
                'Connection timeout. Please check your network and try again.';
            debugPrint('❌ Connection timeout detected');
          } else {
            debugPrint('❌ Unknown error: $errorStr');
          }

          CustomDialogs.showErrorSnackBar(context, errorMessage);
        }
      }
    }
  }

  void _handleForgotPassword() {
    Navigator.of(context).push(
      SwipeablePageRoute.create(
        builder: (_) => const PatientForgotPasswordPage(),
      ),
    );
  }

  void _handleSignUp() {
    Navigator.of(context).push(
      SwipeablePageRoute.create(builder: (_) => const PatientSignupPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color iosBlue = Color(0xFF007AFF);
    const Color textGrey = Color(0xFF8E8E93);
    const Color fieldBackground = Color(0xFFF2F2F7);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFE3F2FD), // Light blue
              Color(0xFFFAFAFA), // Almost white
              Color(0xFFFFF5F0), // Very light peach
            ],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 12),

                      // App Logo
                      Center(
                        child: SizedBox(
                          width: 100,
                          height: 100,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset(
                              'assets/images/glucowise_logo.png',
                              width: 100,
                              height: 100,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Title
                      const Center(
                        child: Text(
                          'Welcome Back',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Subtitle
                      const Center(
                        child: Text(
                          'Your journey to better health continues here.',
                          style: TextStyle(fontSize: 15, color: textGrey),
                          textAlign: TextAlign.center,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Form fields grouped in iOS-style section
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: fieldBackground,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Email Address',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                hintText: 'Enter your email address',
                                hintStyle: TextStyle(
                                  color: textGrey,
                                  fontSize: 15,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 0,
                                  vertical: 10,
                                ),
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your email or username';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Password',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black,
                                  ),
                                ),
                                TextButton(
                                  onPressed: _handleForgotPassword,
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      color: iosBlue,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: !_isPasswordVisible,
                              decoration: InputDecoration(
                                hintText: 'Enter your password',
                                hintStyle: const TextStyle(
                                  color: textGrey,
                                  fontSize: 15,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 0,
                                  vertical: 10,
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _isPasswordVisible
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    color: textGrey,
                                  ),
                                  onPressed: _togglePasswordVisibility,
                                ),
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your password';
                                }
                                if (value.length < 6) {
                                  return 'Password must be at least 6 characters';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Login button - solid iOS blue
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isLoggingIn ? null : _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: iosBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Login'),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Sign Up Section
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Don\'t have an account? ',
                              style: TextStyle(color: textGrey, fontSize: 14),
                            ),
                            GestureDetector(
                              onTap: _handleSignUp,
                              child: const Text(
                                'Sign Up',
                                style: TextStyle(
                                  color: iosBlue,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Custom painter for fruit/apple icon
/*class _FruitIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color =
          const Color(0xFF42A5F5) // Blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    // Draw fruit/apple shape (simplified oval)
    final path = Path();
    path.addOval(
      Rect.fromLTWH(
        size.width * 0.2,
        size.height * 0.15,
        size.width * 0.6,
        size.height * 0.75,
      ),
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}*/
