import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/nutritionist/nutritionist_login.dart';
import 'package:glucosewise_new/nutritionist/nutritionist_check_email_new.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';

class NutritionistForgotPasswordPage extends StatefulWidget {
  const NutritionistForgotPasswordPage({super.key});

  @override
  State<NutritionistForgotPasswordPage> createState() =>
      _NutritionistForgotPasswordPageState();
}

class _NutritionistForgotPasswordPageState
    extends State<NutritionistForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(() {
      setState(() {}); // Update UI when email changes
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    if (email.isEmpty) return false;
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  bool get _canSendResetLink {
    final email = _emailController.text.trim();
    return !_isLoading && _isValidEmail(email);
  }

  Future<void> _handleSendResetLink() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final email = _emailController.text.trim().toLowerCase();
        final String apiBaseUrl = ApiConfig.baseUrl;
        final uri = Uri.parse('$apiBaseUrl/api/nutritionist/forgot-password');

        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) => true;

        final request = await client.postUrl(uri);
        request.headers.contentType = ContentType(
          "application",
          "json",
          charset: "utf-8",
        );
        request.add(utf8.encode(jsonEncode({'email': email})));

        final response = await request.close();
        final responseBody = await response.transform(utf8.decoder).join();
        client.close(force: true);

        if (mounted) {
          Navigator.of(context).pop(); // Close loading dialog
        }

        if (response.statusCode >= 200 && response.statusCode < 300) {
          if (mounted) {
            // Navigate to check email page
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => NutritionistCheckEmailPage(email: email),
              ),
            );
          }
        } else {
          String message = 'Failed to send reset link';
          try {
            final decoded = jsonDecode(responseBody);
            if (decoded is Map && decoded['error'] is String) {
              message = decoded['error'];
            } else if (decoded is Map && decoded['message'] is String) {
              message = decoded['message'];
            }
          } catch (_) {}

          if (mounted) {
            CustomDialogs.showErrorSnackBar(context, message);
          }
        }
      } catch (e) {
        if (mounted) {
          Navigator.of(context).pop(); // Close loading dialog
          CustomDialogs.showErrorSnackBar(context, 'Error: $e');
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  void _handleLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const NutritionistLoginPage()),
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

                      // Title
                      const Center(
                        child: Text(
                          'Forgot Password',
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
                          'No problem. Enter your email and we\'ll send you a reset link.',
                          style: TextStyle(fontSize: 15, color: textGrey),
                          textAlign: TextAlign.center,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // iOS-style grouped email field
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
                              enabled: !_isLoading,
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
                                if (!_isValidEmail(value)) {
                                  return 'Please enter a valid email address';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Send Reset Link button - solid iOS blue
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _canSendResetLink
                              ? _handleSendResetLink
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: iosBlue,
                            disabledBackgroundColor: iosBlue.withValues(alpha: 0.4),
                            foregroundColor: Colors.white,
                            disabledForegroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : const Text('Send Reset Link'),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Back to Login
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Remember your password? ',
                              style: TextStyle(color: textGrey, fontSize: 14),
                            ),
                            GestureDetector(
                              onTap: _handleLogin,
                              child: const Text(
                                'Log In',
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
