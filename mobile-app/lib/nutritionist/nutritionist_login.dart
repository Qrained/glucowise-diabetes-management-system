import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'nutritionist_signup.dart';
import 'nutritionist_homepage.dart';
import 'nutritionist_forgot_password.dart';
import '../config/api.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import '../utils/swipeable_page_route.dart';

class NutritionistLoginPage extends StatefulWidget {
  const NutritionistLoginPage({super.key});

  @override
  State<NutritionistLoginPage> createState() => _NutritionistLoginPageState();
}

class _NutritionistLoginPageState extends State<NutritionistLoginPage> {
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

  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final email = _emailController.text.trim().toLowerCase();
        final password = _passwordController.text;

        // Call login endpoint which verifies password and checks application status
        final String apiBaseUrl = ApiConfig.baseUrl;
        final uri = Uri.parse('$apiBaseUrl/api/nutritionist/login');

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
                debugPrint('❌ Login timeout - server did not respond within 20 seconds');
                throw Exception(
                  'Connection timeout. Please check your network connection.',
                );
              },
            );
        
        debugPrint('📥 Login response status: ${response.statusCode}');
        debugPrint('📥 Login response body: ${response.body}');

        // Hide loading indicator
        if (mounted) {
          Navigator.of(context).pop();
        }

        if (response.statusCode == 200) {
          // Login successful
          try {
            final decoded = jsonDecode(response.body);
            if (decoded['success'] == true) {
              final user = decoded['user'] as Map<String, dynamic>?;
              final name = user?['full_name'] ?? _deriveNameFromEmail(email);
              final idValue = user?['id'];
              if (idValue == null) {
                if (mounted) {
                  CustomDialogs.showErrorSnackBar(
                    context,
                    'Login succeeded but user id is missing.',
                  );
                }
                return;
              }
              final nutritionistId = idValue is int
                  ? idValue
                  : int.tryParse(idValue.toString());
              if (nutritionistId == null) {
                if (mounted) {
                  CustomDialogs.showErrorSnackBar(
                    context,
                    'Unable to parse nutritionist id from response.',
                  );
                }
                return;
              }
              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  SwipeablePageRoute.create(
                    builder: (context) => NutritionistHomepage(
                      nutritionistName: name,
                      nutritionistId: nutritionistId,
                    ),
                  ),
                );
              }
            } else {
              if (mounted) {
                CustomDialogs.showErrorSnackBar(
                  context,
                  decoded['error'] ?? 'Login failed',
                );
              }
            }
          } catch (e) {
            debugPrint('Error parsing login response: $e');
            if (mounted) {
              CustomDialogs.showErrorSnackBar(
                context,
                'Error parsing server response. Please try again.',
              );
            }
          }
        } else if (response.statusCode == 401) {
          // Invalid credentials
          try {
            final decoded = jsonDecode(response.body);
            if (mounted) {
              CustomDialogs.showErrorSnackBar(
                context,
                decoded['error'] ?? 'Invalid email or password',
              );
            }
          } catch (e) {
            if (mounted) {
              CustomDialogs.showErrorSnackBar(
                context,
                'Invalid email or password',
              );
            }
          }
        } else if (response.statusCode == 403) {
          // Application status issue
          try {
            final decoded = jsonDecode(response.body);
            String message = decoded['error'] ?? 'Access denied';
            if (mounted) {
              if (decoded['status'] == 'pending') {
                CustomDialogs.showInfoSnackBar(context, message);
              } else if (decoded['status'] == 'rejected') {
                CustomDialogs.showErrorSnackBar(
                  context,
                  message,
                  duration: const Duration(seconds: 8),
                );
              } else {
                CustomDialogs.showWarningSnackBar(context, message);
              }
            }
          } catch (e) {
            if (mounted) {
              CustomDialogs.showErrorSnackBar(context, 'Access denied');
            }
          }
        } else {
          // Other error (500, network error, etc.)
          String message = 'Failed to login';
          try {
            final decoded = jsonDecode(response.body);
            message = decoded['error'] ?? decoded['message'] ?? message;
            // Log for debugging
            debugPrint(
              'Login error: Status ${response.statusCode}, Message: $message',
            );
          } catch (e) {
            debugPrint('Login error parsing response: $e, Body: ${response.body}');
          }

          if (mounted) {
            CustomDialogs.showErrorSnackBar(
              context,
              'Error: $message (Status: ${response.statusCode})',
            );
          }
        }
      } catch (e) {
        // Hide loading indicator
        if (mounted) {
          Navigator.of(context).pop();
          debugPrint('❌ Login exception caught: $e');
          debugPrint('❌ Exception type: ${e.runtimeType}');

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

  String _deriveNameFromEmail(String email) {
    try {
      final local = email.split('@').first.trim();
      if (local.isEmpty) return 'Nutritionist';
      final parts = local
          .split(RegExp(r'[._-]+'))
          .where((p) => p.isNotEmpty)
          .toList();
      final first = parts.isNotEmpty ? parts.first : local;
      final lower = first.toLowerCase();
      return lower[0].toUpperCase() + lower.substring(1);
    } catch (_) {
      return 'Nutritionist';
    }
  }

  void _handleForgotPassword() {
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) => const NutritionistForgotPasswordPage(),
      ),
    );
  }

  void _handleSignUp() {
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) => const NutritionistSignupPage(),
      ),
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
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFE1F5FE), // Very light blue (upper-left)
              Color(0xFFF3F9FF), // Almost white with hint of blue
              Color(0xFFFFF5F5), // Very light pink/white (center)
              Color(0xFFE8F4FD), // Light blue (bottom-right)
            ],
            stops: [0.0, 0.3, 0.7, 1.0],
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

                      const Center(
                        child: Text(
                          'Nutritionist Login',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Sign in to manage your nutrition clients and consultations.',
                          style: TextStyle(fontSize: 15, color: textGrey),
                          textAlign: TextAlign.center,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // iOS-style grouped fields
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
                                color: Colors.black,
                                fontSize: 16,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your email address';
                                }
                                if (!RegExp(
                                  r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                                ).hasMatch(value)) {
                                  return 'Please enter a valid email address';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            const Text(
                              'Password',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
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
                                color: Colors.black,
                                fontSize: 16,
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

                      // Login button – solid iOS blue
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _handleLogin,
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

                      // Forgot password
                      Center(
                        child: TextButton(
                          onPressed: _handleForgotPassword,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(
                              color: iosBlue,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Sign up
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'No account yet? ',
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
