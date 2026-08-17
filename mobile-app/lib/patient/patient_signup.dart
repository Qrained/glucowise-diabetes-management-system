import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/patient/patient_login.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/patient/onboarding/patient_onboarding_single_page.dart';
import 'package:glucosewise_new/services/onboarding_service.dart';

class PatientSignupPage extends StatefulWidget {
  const PatientSignupPage({super.key});

  @override
  State<PatientSignupPage> createState() => _PatientSignupPageState();
}

class _PatientSignupPageState extends State<PatientSignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _passwordsMatch = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text
        .split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }

  Future<void> _handleSignUp() async {
    if (_formKey.currentState!.validate()) {
      final fullName = _toTitleCase(_nameController.text.trim());
      final email = _emailController.text.trim().toLowerCase();
      final password = _passwordController.text;

      // Resolve base URL per platform (Android emulator uses 192.0.2.1)
      final String apiBaseUrl = ApiConfig.baseUrl;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final uri = Uri.parse('$apiBaseUrl/api/patient/register');

        // Use dart:io HttpClient to avoid adding dependencies here
        // but we can also use the built-in HttpClient via HttpClientRequest
        // For simplicity and readability, use HttpClient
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
            jsonEncode({
              'fullName': fullName,
              'email': email,
              'password': password,
            }),
          ),
        );

        final response = await request.close();
        final responseBody = await response.transform(utf8.decoder).join();
        client.close(force: true);

        if (!mounted) return;
        Navigator.of(context).pop();

        if (response.statusCode >= 200 && response.statusCode < 300) {
          // Try to extract user ID from response
          int? userId;
          try {
            final decoded = jsonDecode(responseBody);
            if (decoded is Map) {
              // Check if response has user_id or id
              if (decoded['user_id'] != null) {
                userId = decoded['user_id'] is int
                    ? decoded['user_id']
                    : int.tryParse(decoded['user_id'].toString());
              } else if (decoded['id'] != null) {
                userId = decoded['id'] is int
                    ? decoded['id']
                    : int.tryParse(decoded['id'].toString());
              } else if (decoded['user'] is Map) {
                final user = decoded['user'] as Map;
                if (user['id'] != null) {
                  userId = user['id'] is int
                      ? user['id']
                      : int.tryParse(user['id'].toString());
                }
              }
            }
          } catch (e) {
            debugPrint('Error parsing user ID from response: $e');
          }

          // If we have a user ID, save it and redirect to onboarding
          if (userId != null) {
            await OnboardingService.setOnboardingUserId(userId);
            await OnboardingService.setOnboardingCompleted(false);

            if (mounted) {
              CustomDialogs.showSuccessSnackBar(
                context,
                'Account created successfully!',
              );
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => PatientOnboardingSinglePage(
                    userId: userId!,
                    userName: fullName,
                    userEmail: email,
                  ),
                ),
              );
            }
          } else {
            // Fallback: if no user ID, try to redirect to onboarding anyway
            // The onboarding flow will need to handle this case
            if (mounted) {
              CustomDialogs.showSuccessSnackBar(
                context,
                'Account created successfully!',
              );
              // Try to get user ID from login or show error
              CustomDialogs.showErrorSnackBar(
                context,
                'Please login to continue with onboarding.',
              );
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const PatientLoginPage()),
              );
            }
          }
        } else {
          String message = 'Failed to sign up';
          try {
            final decoded = jsonDecode(responseBody);
            if (decoded is Map && decoded['error'] is String) {
              message = decoded['error'];
            }
          } catch (_) {}

          CustomDialogs.showErrorSnackBar(context, message);
        }
      } catch (e) {
        if (mounted) {
          Navigator.of(context).pop();
          CustomDialogs.showErrorSnackBar(context, 'Error: $e');
        }
      }
    }
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PatientLoginPage()),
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
            colors: [Color(0xFFE3F2FD), Color(0xFFFAFAFA), Color(0xFFFFF5F0)],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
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
                    // Logo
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
                        'Create Account',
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
                        'Start your path to wellness with us.',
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
                            'Full Name',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _nameController,
                            keyboardType: TextInputType.name,
                            decoration: const InputDecoration(
                              hintText: 'Enter your full name',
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
                                return 'Please enter Full Name';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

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
                                return 'Please enter your email address';
                              }
                              final regex = RegExp(
                                r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                              );
                              if (!regex.hasMatch(value)) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          Row(
                            children: [
                              const Text(
                                'Password',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () {
                                  showDialog(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text(
                                        'Password Requirements',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      content: const Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(Icons.check_circle, 
                                                color: Color(0xFF4CAF50), 
                                                size: 18,
                                              ),
                                              SizedBox(width: 8),
                                              Expanded(
                                                child: Text('Minimum 6 characters'),
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Icon(Icons.check_circle, 
                                                color: Color(0xFF4CAF50), 
                                                size: 18,
                                              ),
                                              SizedBox(width: 8),
                                              Expanded(
                                                child: Text('Mix of letters and numbers recommended'),
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Icon(Icons.check_circle, 
                                                color: Color(0xFF4CAF50), 
                                                size: 18,
                                              ),
                                              SizedBox(width: 8),
                                              Expanded(
                                                child: Text('Avoid common words'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(context),
                                          child: const Text('Got it'),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                child: const Icon(
                                  Icons.help_outline,
                                  size: 16,
                                  color: textGrey,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: !_isPasswordVisible,
                            decoration: InputDecoration(
                              hintText: 'Create a password',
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

                          const SizedBox(height: 16),

                          const Text(
                            'Confirm Password',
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
                            onChanged: (value) {
                              setState(() {
                                _passwordsMatch =
                                    value == _passwordController.text &&
                                    value.isNotEmpty;
                              });
                            },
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
                              fontSize: 16,
                              color: Colors.black,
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
                            _passwordsMatch ? Icons.check_circle : Icons.error,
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

                    // Solid iOS-style Sign Up button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _handleSignUp,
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
                        child: const Text('Sign Up'),
                      ),
                    ),

                    const SizedBox(height: 18),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Already have an account? ',
                          style: TextStyle(color: textGrey, fontSize: 14),
                        ),
                        GestureDetector(
                          onTap: _goToLogin,
                          child: const Text(
                            'Login',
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
    );
  }
}

// Reuse same logo painter
/*class _FruitIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF42A5F5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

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
