import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import '../services/api_service.dart';

class NutritionistSignupPage extends StatefulWidget {
  const NutritionistSignupPage({super.key});

  @override
  State<NutritionistSignupPage> createState() => _NutritionistSignupPageState();
}

class _NutritionistSignupPageState extends State<NutritionistSignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _aboutController = TextEditingController();
  final _specializationsController = TextEditingController();

  String? _selectedGender;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _passwordsMatch = false;
  bool _showResumeUploaded = false; // Track if resume is uploaded
  bool _accountCreated = false; // Track if account was created successfully
  PlatformFile? _selectedFile;
  String? _fileName;

  // Validation state
  String? _emailError;
  String? _phoneError;
  Timer? _emailValidationTimer;
  Timer? _phoneValidationTimer;
  bool _isValidatingEmail = false;
  bool _isValidatingPhone = false;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_onEmailChanged);
    _phoneController.addListener(_onPhoneChanged);
  }

  @override
  void dispose() {
    _emailValidationTimer?.cancel();
    _phoneValidationTimer?.cancel();
    _emailController.removeListener(_onEmailChanged);
    _phoneController.removeListener(_onPhoneChanged);
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    _qualificationController.dispose();
    _aboutController.dispose();
    _specializationsController.dispose();
    super.dispose();
  }

  void _onEmailChanged() {
    _emailValidationTimer?.cancel();
    setState(() {
      _emailError = null;
      _isValidatingEmail = false;
    });

    if (_emailController.text.isEmpty) {
      return;
    }

    // Basic email format check
    if (!RegExp(
      r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
    ).hasMatch(_emailController.text)) {
      return;
    }

    setState(() {
      _isValidatingEmail = true;
    });

    _emailValidationTimer = Timer(const Duration(milliseconds: 800), () {
      _validateEmail();
    });
  }

  void _onPhoneChanged() {
    _phoneValidationTimer?.cancel();
    setState(() {
      _phoneError = null;
      _isValidatingPhone = false;
    });

    if (_phoneController.text.isEmpty) {
      return;
    }

    setState(() {
      _isValidatingPhone = true;
    });

    _phoneValidationTimer = Timer(const Duration(milliseconds: 800), () {
      _validatePhone();
    });
  }

  Future<void> _validateEmail() async {
    if (!mounted || _emailController.text.isEmpty) {
      return;
    }

    final result = await ApiService.validateEmailOrPhone(
      email: _emailController.text,
    );

    if (!mounted) return;

    setState(() {
      _isValidatingEmail = false;
      if (!result['available']) {
        _emailError = result['message'];
      } else {
        _emailError = null;
      }
    });
  }

  Future<void> _validatePhone() async {
    if (!mounted || _phoneController.text.isEmpty) {
      return;
    }

    final result = await ApiService.validateEmailOrPhone(
      phone: _phoneController.text,
    );

    if (!mounted) return;

    setState(() {
      _isValidatingPhone = false;
      if (!result['available']) {
        _phoneError = result['message'];
      } else {
        _phoneError = null;
      }
    });
  }

  void _togglePasswordVisibility() {
    setState(() {
      _isPasswordVisible = !_isPasswordVisible;
    });
  }

  void _toggleConfirmPasswordVisibility() {
    setState(() {
      _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
    });
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        PlatformFile file = result.files.first;

        // Check file size (5MB = 5 * 1024 * 1024 bytes)
        if (file.size > 5 * 1024 * 1024) {
          if (mounted) {
            CustomDialogs.showErrorSnackBar(
              context,
              'File size must be less than 5MB',
            );
          }
          return;
        }

        setState(() {
          _selectedFile = file;
          _fileName = file.name;
          _showResumeUploaded = true;
        });

        if (mounted) {
          CustomDialogs.showSuccessSnackBar(
            context,
            '${file.name} selected successfully',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(context, 'Error picking file: $e');
      }
    }
  }

  Future<void> _handleSignUp() async {
    if (_formKey.currentState!.validate() &&
        _showResumeUploaded &&
        _selectedFile != null &&
        _selectedGender != null) {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final result = await ApiService.submitApplication(
          fullName: _fullNameController.text,
          email: _emailController.text,
          phone: _phoneController.text,
          qualification: _qualificationController.text,
          password: _passwordController.text,
          about: _aboutController.text,
          specializations: _specializationsController.text,
          resumeFile: _selectedFile!,
          gender: _selectedGender!,
        );

        // Hide loading indicator
        if (!mounted) return;
        Navigator.of(context).pop();

        if (result['success'] == true) {
          setState(() {
            _accountCreated = true;
          });

          if (!mounted) return;
          CustomDialogs.showSuccessSnackBar(
            context,
            'Application submitted successfully! You will be notified when reviewed.',
            duration: const Duration(seconds: 5),
          );
        } else {
          if (!mounted) return;
          CustomDialogs.showErrorSnackBar(
            context,
            result['error'] ?? 'Failed to submit application',
          );
        }
      } catch (e) {
        // Hide loading indicator
        if (!mounted) return;
        Navigator.of(context).pop();

        if (!mounted) return;
        CustomDialogs.showErrorSnackBar(context, 'Error: $e');
      }
    } else if (!_showResumeUploaded) {
      // Show error if resume not uploaded
      CustomDialogs.showWarningSnackBar(context, 'Please upload your resume');
    } else if (_selectedGender == null) {
      // Show error if gender not selected
      CustomDialogs.showWarningSnackBar(context, 'Please select your gender');
    }
  }

  void _handleLogin() {
    Navigator.pop(context);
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),

                      if (_accountCreated)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F4EA),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFF38A169),
                              width: 1,
                            ),
                          ),
                          child: const Text(
                            'Your application has been submitted. You\'ll be notified once it is reviewed by the admin.',
                            style: TextStyle(
                              color: Color(0xFF276749),
                              fontSize: 14,
                            ),
                          ),
                        ),

                      const Center(
                        child: Text(
                          'Nutritionist Registration',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Center(
                        child: Text(
                          'Apply to join Glucowise as a certified nutritionist.',
                          style: TextStyle(fontSize: 15, color: textGrey),
                          textAlign: TextAlign.center,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Grouped personal + account fields (iOS-style)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: fieldBackground,
                          borderRadius: BorderRadius.circular(18),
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
                              controller: _fullNameController,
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
                                  return 'Please enter your full name';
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
                              decoration: InputDecoration(
                                hintText: 'Enter your email',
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
                                suffixIcon: _isValidatingEmail
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : _emailError != null
                                    ? const Icon(
                                        Icons.error_outline,
                                        color: Colors.red,
                                      )
                                    : null,
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your email';
                                }
                                if (!RegExp(
                                  r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                                ).hasMatch(value)) {
                                  return 'Please enter a valid email';
                                }
                                if (_emailError != null) {
                                  return _emailError;
                                }
                                return null;
                              },
                            ),
                            if (_emailError != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                _emailError!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ],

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
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.check_circle,
                                                  color: Color(0xFF4CAF50),
                                                  size: 18,
                                                ),
                                                SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    'Minimum 6 characters',
                                                  ),
                                                ),
                                              ],
                                            ),
                                            SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.check_circle,
                                                  color: Color(0xFF4CAF50),
                                                  size: 18,
                                                ),
                                                SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    'Mix of letters and numbers recommended',
                                                  ),
                                                ),
                                              ],
                                            ),
                                            SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.check_circle,
                                                  color: Color(0xFF4CAF50),
                                                  size: 18,
                                                ),
                                                SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    'Avoid common words',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context),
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
                              keyboardType: TextInputType.visiblePassword,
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
                                  splashRadius: 20,
                                  icon: Icon(
                                    _isPasswordVisible
                                        ? CupertinoIcons.eye_slash_fill
                                        : CupertinoIcons.eye_fill,
                                    color: textGrey,
                                    size: 18,
                                  ),
                                  onPressed: _togglePasswordVisibility,
                                ),
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              onChanged: (value) {
                                setState(() {
                                  _passwordsMatch =
                                      value ==
                                          _confirmPasswordController.text &&
                                      _confirmPasswordController
                                          .text
                                          .isNotEmpty;
                                });
                              },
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
                              keyboardType: TextInputType.visiblePassword,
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
                                  splashRadius: 20,
                                  icon: Icon(
                                    _isConfirmPasswordVisible
                                        ? CupertinoIcons.eye_slash_fill
                                        : CupertinoIcons.eye_fill,
                                    color: textGrey,
                                    size: 18,
                                  ),
                                  onPressed: _toggleConfirmPasswordVisibility,
                                ),
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              onChanged: (value) {
                                setState(() {
                                  _passwordsMatch =
                                      value == _passwordController.text &&
                                      value.isNotEmpty;
                                });
                              },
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

                            if (_confirmPasswordController.text.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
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
                              ),

                            const SizedBox(height: 16),

                            const Text(
                              'Phone Number',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                hintText: 'Enter your phone number',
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
                                suffixIcon: _isValidatingPhone
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : _phoneError != null
                                    ? const Icon(
                                        Icons.error_outline,
                                        color: Colors.red,
                                      )
                                    : null,
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your phone number';
                                }
                                if (_phoneError != null) {
                                  return _phoneError;
                                }
                                return null;
                              },
                            ),
                            if (_phoneError != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                _phoneError!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ],

                            const SizedBox(height: 16),

                            const Text(
                              'Gender',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedGender,
                              decoration: const InputDecoration(
                                hintText: 'Select your gender',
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
                              items: const [
                                DropdownMenuItem(
                                  value: 'Male',
                                  child: Text('Male'),
                                ),
                                DropdownMenuItem(
                                  value: 'Female',
                                  child: Text('Female'),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _selectedGender = value;
                                });
                              },
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please select your gender';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            const Text(
                              'Qualification',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _qualificationController,
                              keyboardType: TextInputType.text,
                              decoration: const InputDecoration(
                                hintText:
                                    'Certificate / professional qualification',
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
                                  return 'Please enter your qualification';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            const Text(
                              'About You',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _aboutController,
                              maxLines: 3,
                              keyboardType: TextInputType.multiline,
                              decoration: const InputDecoration(
                                hintText:
                                    'Short bio (e.g. years of experience, focus areas)',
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
                                  return 'Please add a short description about yourself';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 16),

                            const Text(
                              'Specializations',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _specializationsController,
                              maxLines: 2,
                              keyboardType: TextInputType.multiline,
                              decoration: const InputDecoration(
                                hintText:
                                    'e.g. Clinical Nutrition, Weight Management, Diabetes Care',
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
                                  return 'Please list at least one specialization';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Resume upload (separate white card)
                      const Text(
                        'Upload Resume (PDF, max 5MB)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _pickFile,
                        child: Container(
                          height: 110,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFD9D9D9),
                              width: 1.5,
                            ),
                          ),
                          child: _showResumeUploaded
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.check_circle,
                                        color: Color(0xFF4CAF50),
                                        size: 40,
                                      ),
                                      const SizedBox(height: 8),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        child: Text(
                                          _fileName ?? 'resume.pdf',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                          textAlign: TextAlign.center,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.cloud_upload_outlined,
                                        color: Colors.grey,
                                        size: 36,
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        'Tap to upload your resume',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'PDF only • Max 5MB',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Primary CTA – solid blue button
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
                          child: const Text('Submit Application'),
                        ),
                      ),

                      const SizedBox(height: 18),

                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Already have an account? ',
                              style: TextStyle(fontSize: 14, color: textGrey),
                            ),
                            TextButton(
                              onPressed: _handleLogin,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Login',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: iosBlue,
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
