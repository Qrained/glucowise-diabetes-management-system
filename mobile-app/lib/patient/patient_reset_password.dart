import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/patient/patient_login.dart';
import 'package:glucosewise_new/patient/patient_reset_success.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';

class PatientResetPasswordPage extends StatefulWidget {
  final String?
  email; // Optional - can be passed from email link or entered manually
  final String?
  token; // Optional - can be passed from email link or entered manually

  const PatientResetPasswordPage({super.key, this.email, this.token});

  @override
  State<PatientResetPasswordPage> createState() =>
      _PatientResetPasswordPageState();
}

class _PatientResetPasswordPageState extends State<PatientResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  bool _passwordsMatch = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill email and token if provided
    if (widget.email != null) {
      _emailController.text = widget.email!;
    }
    if (widget.token != null) {
      _tokenController.text = widget.token!;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    if (email.isEmpty) return false;
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  Future<void> _handleResetPassword() async {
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
        final token = _tokenController.text.trim();
        final password = _passwordController.text;

        final String apiBaseUrl = ApiConfig.baseUrl;
        final uri = Uri.parse('$apiBaseUrl/api/patient/reset-password');

        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) => true;

        final request = await client.postUrl(uri);
        request.headers.contentType = ContentType(
          "application",
          "json",
          charset: "utf-8",
        );
        request.add(
          utf8.encode(
            jsonEncode({'email': email, 'token': token, 'password': password}),
          ),
        );

        final response = await request.close();
        final responseBody = await response.transform(utf8.decoder).join();
        client.close(force: true);

        if (mounted) {
          Navigator.of(context).pop(); // Close loading dialog
        }

        if (response.statusCode >= 200 && response.statusCode < 300) {
          if (mounted) {
            // Navigate to success page
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => const PatientResetSuccessPage(),
              ),
            );
          }
        } else {
          String message = 'Failed to reset password';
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Icon
                      Center(
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: iosBlue, width: 2.2),
                          ),
                          child: const Icon(
                            Icons.vpn_key,
                            color: iosBlue,
                            size: 40,
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      const Center(
                        child: Text(
                          'Reset Your Password',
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
                          'Enter your reset code and new password.',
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
                              enabled: !_isLoading,
                              decoration: const InputDecoration(
                                hintText: 'Enter your email',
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

                            const SizedBox(height: 16),

                            const Text(
                              'Reset Code',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _tokenController,
                              enabled: !_isLoading,
                              decoration: const InputDecoration(
                                hintText: 'Enter the reset code from email',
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
                                letterSpacing: 1.2,
                              ),
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter the reset code';
                                }
                                if (value.length != 6) {
                                  return 'Reset code must be 6 digits';
                                }
                                if (!RegExp(r'^\d{6}$').hasMatch(value)) {
                                  return 'Reset code must be 6 digits only';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            const Text(
                              'New Password',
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
                              enabled: !_isLoading,
                              decoration: InputDecoration(
                                hintText: 'Enter your new password',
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
                                  onPressed: () {
                                    setState(() {
                                      _isPasswordVisible = !_isPasswordVisible;
                                    });
                                  },
                                ),
                              ),
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 16,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter a new password';
                                }
                                if (value.length < 6) {
                                  return 'Password must be at least 6 characters';
                                }
                                return null;
                              },
                              onChanged: (value) {
                                setState(() {
                                  _passwordsMatch =
                                      _confirmPasswordController
                                          .text
                                          .isNotEmpty &&
                                      value == _confirmPasswordController.text;
                                });
                                if (_confirmPasswordController
                                    .text
                                    .isNotEmpty) {
                                  _formKey.currentState?.validate();
                                }
                              },
                            ),

                            const SizedBox(height: 16),

                            const Text(
                              'Confirm New Password',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: !_isConfirmPasswordVisible,
                              enabled: !_isLoading,
                              decoration: InputDecoration(
                                hintText: 'Re-enter your password',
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
                                    _isConfirmPasswordVisible
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    color: textGrey,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _isConfirmPasswordVisible =
                                          !_isConfirmPasswordVisible;
                                    });
                                  },
                                ),
                              ),
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 16,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please confirm your password';
                                }
                                if (value != _passwordController.text) {
                                  return 'Passwords do not match';
                                }
                                return null;
                              },
                              onChanged: (value) {
                                setState(() {
                                  _passwordsMatch =
                                      value == _passwordController.text &&
                                      value.isNotEmpty;
                                });
                                if (_confirmPasswordController
                                    .text
                                    .isNotEmpty) {
                                  _formKey.currentState?.validate();
                                }
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 8),
                      if (_confirmPasswordController.text.isNotEmpty)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            Icon(
                              _passwordsMatch
                                  ? Icons.check_circle
                                  : Icons.error,
                              color: _passwordsMatch
                                  ? const Color(0xFF4CAF50)
                                  : Colors.redAccent,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _passwordsMatch
                                  ? 'Passwords match'
                                  : 'Passwords do not match',
                              style: TextStyle(
                                color: _passwordsMatch
                                    ? const Color(0xFF4CAF50)
                                    : Colors.redAccent,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),

                      const SizedBox(height: 28),

                      // Solid iOS-style button
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _handleResetPassword,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isLoading
                                ? iosBlue.withValues(alpha: 0.4)
                                : iosBlue,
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
                              : const Text('Reset Password'),
                        ),
                      ),

                      const SizedBox(height: 18),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Remember your password? ',
                            style: TextStyle(color: textGrey, fontSize: 14),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const PatientLoginPage(),
                                ),
                                (route) => false,
                              );
                            },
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
