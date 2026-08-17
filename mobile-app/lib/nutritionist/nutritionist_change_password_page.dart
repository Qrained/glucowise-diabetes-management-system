import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:http/http.dart' as http;

class NutritionistChangePasswordPage extends StatefulWidget {
  final int? userId;
  final String? userEmail;
  final Color accentColor;

  const NutritionistChangePasswordPage({
    super.key,
    required this.userId,
    this.userEmail,
    this.accentColor = const Color(0xFF6AB4F7),
  });

  @override
  State<NutritionistChangePasswordPage> createState() =>
      _NutritionistChangePasswordPageState();
}

class _NutritionistChangePasswordPageState
    extends State<NutritionistChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _isSubmitting = false;
  bool _passwordsMatch = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleChangePassword() async {
    if (!_formKey.currentState!.validate()) return;

    if (widget.userId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Unable to change password: missing user information.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/nutritionist/change-password');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': widget.userId,
              'email': widget.userEmail,
              'currentPassword': _currentPasswordController.text.trim(),
              'newPassword': _newPasswordController.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      final responseBody = response.body;
      Map<String, dynamic>? decoded;
      try {
        decoded = responseBody.isNotEmpty
            ? jsonDecode(responseBody) as Map<String, dynamic>
            : null;
      } catch (_) {
        decoded = null;
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
          });
          CustomDialogs.showSuccessSnackBar(
            context,
            decoded?['message'] ?? 'Password updated successfully',
          );
          Navigator.of(context).maybePop();
        }
      } else {
        final errorMessage = decoded?['error'] ??
            decoded?['message'] ??
            'Failed to update password (code ${response.statusCode}).';
        if (mounted) {
          setState(() {
            _isSubmitting = false;
          });
          CustomDialogs.showErrorSnackBar(context, errorMessage);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        CustomDialogs.showErrorSnackBar(
          context,
          e.toString().contains('Timeout')
              ? 'Connection timeout. Please try again.'
              : 'Something went wrong. Please try again.',
        );
      }
    }
  }

  String? _validateCurrent(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your current password.';
    }
    return null;
  }

  String? _validateNew(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'New password is required.';
    }
    if (value.trim().length < 8) {
      return 'Use at least 8 characters.';
    }
    if (!RegExp(r'^(?=.*[A-Za-z])(?=.*\d).{8,}$').hasMatch(value.trim())) {
      return 'Include letters and numbers.';
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please confirm your new password.';
    }
    if (value.trim() != _newPasswordController.text.trim()) {
      return 'Passwords do not match.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFFF7F8FA);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 90,
        leading: IOSBackButton(
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Change Password',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          children: [
            _buildHeaderCard(),
            const SizedBox(height: 24),
            _buildFormCard(context),
            const SizedBox(height: 32),
            _buildActionButtons(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accentColor.withValues(alpha: 0.15),
                ),
                child: Icon(
                  CupertinoIcons.lock_shield,
                  size: 46,
                  color: widget.accentColor,
                ),
              ),
              Positioned(
                bottom: -2,
                right: -2,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: widget.accentColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: const Icon(
                    CupertinoIcons.pencil,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Update Password',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.userEmail ?? 'Keep your account secure',
            style: const TextStyle(
              color: Color(0xFF8A8F98),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PasswordField(
              label: 'Current Password',
              controller: _currentPasswordController,
              isVisible: _showCurrent,
              onVisibilityToggle: () {
                setState(() {
                  _showCurrent = !_showCurrent;
                });
              },
              validator: _validateCurrent,
            ),
            const SizedBox(height: 18),
            _PasswordField(
              label: 'New Password',
              controller: _newPasswordController,
              isVisible: _showNew,
              onVisibilityToggle: () {
                setState(() {
                  _showNew = !_showNew;
                });
              },
              onChanged: (value) {
                setState(() {
                  _passwordsMatch = value == _confirmPasswordController.text &&
                      _confirmPasswordController.text.isNotEmpty;
                });
              },
              validator: _validateNew,
            ),
            const SizedBox(height: 18),
            _PasswordField(
              label: 'Confirm New Password',
              controller: _confirmPasswordController,
              isVisible: _showConfirm,
              onVisibilityToggle: () {
                setState(() {
                  _showConfirm = !_showConfirm;
                });
              },
              onChanged: (value) {
                setState(() {
                  _passwordsMatch = value == _newPasswordController.text &&
                      value.isNotEmpty;
                });
              },
              validator: _validateConfirm,
            ),
            if (_confirmPasswordController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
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
            const SizedBox(height: 24),
            _buildGuidelines(),
          ],
        ),
      ),
    );
  }

  Widget _buildGuidelines() {
    const infoColor = Color(0xFF8A8F98);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6FB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            'Password Guidelines',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '• At least 8 characters\n'
            '• Include both letters and numbers\n'
            '• Avoid using common words or sequences',
            style: TextStyle(
              color: infoColor,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 16),
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFFE1E4EC),
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF1B1E28)),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: CupertinoButton.filled(
            padding: const EdgeInsets.symmetric(vertical: 16),
            borderRadius: BorderRadius.circular(14),
            onPressed: _isSubmitting ? null : _handleChangePassword,
            child: _isSubmitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text('Save Changes'),
          ),
        ),
      ],
    );
  }
}

class _PasswordField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool isVisible;
  final VoidCallback onVisibilityToggle;
  final String? Function(String?) validator;
  final Function(String)? onChanged;

  const _PasswordField({
    required this.label,
    required this.controller,
    required this.isVisible,
    required this.onVisibilityToggle,
    required this.validator,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: !isVisible,
          validator: validator,
          onChanged: onChanged,
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFF8F9FC),
            hintText: label,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE1E4EC)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE1E4EC)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Theme.of(context).primaryColor),
            ),
            suffixIcon: IconButton(
              icon: Icon(
                isVisible ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                color: const Color(0xFF8A8F98),
              ),
              onPressed: onVisibilityToggle,
            ),
          ),
        ),
      ],
    );
  }
}
