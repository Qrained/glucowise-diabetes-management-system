import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/nutritionist/nutritionist_login.dart';
import 'package:glucosewise_new/nutritionist/nutritionist_reset_password.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';

class NutritionistCheckEmailPage extends StatefulWidget {
  final String email;

  const NutritionistCheckEmailPage({super.key, required this.email});

  @override
  State<NutritionistCheckEmailPage> createState() =>
      _NutritionistCheckEmailPageState();
}

class _NutritionistCheckEmailPageState
    extends State<NutritionistCheckEmailPage> {
  // Code input controllers (6 digits)
  final List<TextEditingController> _codeControllers = List.generate(
    6,
    (index) => TextEditingController(),
  );
  final List<FocusNode> _codeFocusNodes = List.generate(
    6,
    (index) => FocusNode(),
  );

  bool _isVerifying = false;
  bool _isResending = false;
  
  // Countdown timer
  Timer? _countdownTimer;
  int _remainingSeconds = 900; // 15 minutes = 900 seconds
  bool _isExpired = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    for (var controller in _codeControllers) {
      controller.dispose();
    }
    for (var node in _codeFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(() {
      _remainingSeconds = 900; // Reset to 15 minutes
      _isExpired = false;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_remainingSeconds > 0) {
            _remainingSeconds--;
          } else {
            _isExpired = true;
            timer.cancel();
          }
        });
      }
    });
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _getEnteredCode() {
    return _codeControllers.map((c) => c.text).join();
  }

  bool _isCodeComplete() {
    return _getEnteredCode().length == 6;
  }

  Future<void> _handleVerifyCode() async {
    if (!_isCodeComplete()) {
      CustomDialogs.showErrorSnackBar(
          context, 'Please enter the complete 6-digit code');
      return;
    }

    if (_isExpired) {
      CustomDialogs.showErrorSnackBar(
          context, 'Code has expired. Please request a new one.');
      return;
    }

    setState(() {
      _isVerifying = true;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final code = _getEnteredCode();
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse('$apiBaseUrl/api/nutritionist/verify-reset-code');

      final client = HttpClient();
      client.badCertificateCallback = (cert, host, port) => true;

      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType(
        "application",
        "json",
        charset: "utf-8",
      );
      request.add(utf8.encode(jsonEncode({
        'email': widget.email,
        'code': code,
      })));

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();
      client.close(force: true);

      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
      }

      final decoded = jsonDecode(responseBody);

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded['valid'] == true) {
        // Code is valid! Navigate to reset password page
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => NutritionistResetPasswordPage(
                email: widget.email,
                token: code, // Pass the verified code
              ),
            ),
          );
        }
      } else {
        // Invalid or expired code
        String errorMessage = 'Invalid code';

        if (decoded['expired'] == true) {
          errorMessage = 'Code has expired. Please request a new one.';
          setState(() {
            _isExpired = true;
          });
        } else if (decoded['error'] != null) {
          errorMessage = decoded['error'];
        }

        if (mounted) {
          CustomDialogs.showErrorSnackBar(context, errorMessage);
          // Clear the code inputs
          for (var controller in _codeControllers) {
            controller.clear();
          }
          _codeFocusNodes[0].requestFocus();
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
          _isVerifying = false;
        });
      }
    }
  }

  Future<void> _handleResendCode() async {
    setState(() {
      _isResending = true;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final email = widget.email.trim().toLowerCase();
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
          CustomDialogs.showSuccessSnackBar(
            context,
            'New code has been sent to your email',
          );
          // Clear code inputs and restart timer
          for (var controller in _codeControllers) {
            controller.clear();
          }
          _codeFocusNodes[0].requestFocus();
          _startCountdown();
        }
      } else {
        String message = 'Failed to resend code';
        try {
          final decoded = jsonDecode(responseBody);
          if (decoded is Map && decoded['error'] is String) {
            message = decoded['error'];
          }
        } catch (_) {}

        if (mounted) {
          CustomDialogs.showErrorSnackBar(context, message);
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        CustomDialogs.showErrorSnackBar(context, 'Error: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
        });
      }
    }
  }

  void _handleBackToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const NutritionistLoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color iosBlue = Color(0xFF007AFF);
    const Color textGrey = Color(0xFF8E8E93);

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
                child: Column(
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
                    const Text(
                      'Check Your Email',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 8),

                    // Subtitle
                    Text(
                      'We\'ve sent a 6-digit reset code to\n${widget.email}',
                      style: const TextStyle(
                        fontSize: 15,
                        color: textGrey,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 32),

                    // Enter Code Label
                    const Text(
                      'Enter Code',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 6-digit Code Input
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(6, (index) {
                        return Container(
                          width: 50,
                          height: 60,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          child: TextField(
                            controller: _codeControllers[index],
                            focusNode: _codeFocusNodes[index],
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            maxLength: 1,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE5E5EA),
                                  width: 1.5,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE5E5EA),
                                  width: 1.5,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: iosBlue,
                                  width: 2,
                                ),
                              ),
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (value) {
                              if (value.isNotEmpty && index < 5) {
                                // Move to next field
                                _codeFocusNodes[index + 1].requestFocus();
                              } else if (value.isEmpty && index > 0) {
                                // Move to previous field on backspace
                                _codeFocusNodes[index - 1].requestFocus();
                              }
                              setState(() {}); // Update button state
                            },
                          ),
                        );
                      }),
                    ),

                    const SizedBox(height: 24),

                    // Countdown Timer
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _isExpired
                            ? const Color(0xFFFEE2E2)
                            : const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isExpired
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF10B981),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isExpired
                                ? Icons.error_outline
                                : Icons.timer_outlined,
                            color: _isExpired
                                ? const Color(0xFFEF4444)
                                : const Color(0xFF10B981),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isExpired
                                ? 'Code Expired'
                                : 'Expires in: ${_formatTime(_remainingSeconds)}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _isExpired
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFF10B981),
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Verify Code Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: (_isCodeComplete() &&
                                !_isExpired &&
                                !_isVerifying)
                            ? _handleVerifyCode
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: iosBlue,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFFE5E5EA),
                          disabledForegroundColor: const Color(0xFF8E8E93),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Verify Code'),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Resend Code Button
                    TextButton(
                      onPressed: _isResending ? null : _handleResendCode,
                      style: TextButton.styleFrom(
                        foregroundColor: iosBlue,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      child: Text(
                        _isResending
                            ? 'Sending...'
                            : 'Didn\'t receive it? Resend Code',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Back to Login
                    TextButton(
                      onPressed: _handleBackToLogin,
                      style: TextButton.styleFrom(
                        foregroundColor: textGrey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      child: const Text(
                        'Back to Login',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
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
