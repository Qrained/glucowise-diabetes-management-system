import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'nutritionist_notifications.dart';
import 'nutritionist_patient_reviews.dart';
import 'nutritionist_edit_profile_page.dart';
import 'nutritionist_change_password_page.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import '../role_page.dart';

class NutritionistSettings extends StatefulWidget {
  final String? nutritionistName;
  final String? nutritionistEmail;
  final int? nutritionistId;
  final ValueChanged<String?>? onProfileImageUpdated;

  const NutritionistSettings({
    super.key,
    this.nutritionistName,
    this.nutritionistEmail,
    this.nutritionistId,
    this.onProfileImageUpdated,
  });

  @override
  State<NutritionistSettings> createState() => _NutritionistSettingsState();
}

class _NutritionistSettingsState extends State<NutritionistSettings> {
  String? _displayName;
  String? _displayEmail;
  File? _selectedImage;
  bool _isLoading = false;
  bool _isLoadingProfile = true;
  final ImagePicker _imagePicker = ImagePicker();
  static const Color iconBlue = Color(0xFF6AB4F7);

  @override
  void initState() {
    super.initState();
    _displayName = widget.nutritionistName;
    _displayEmail = widget.nutritionistEmail;
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (widget.nutritionistId == null) {
      setState(() {
        _isLoadingProfile = false;
      });
      return;
    }

    try {
      // Fetch nutritionist profile directly by ID
      final profile = await ApiService.getNutritionistProfile(
        widget.nutritionistId!,
      );

      if (profile != null) {
        setState(() {
          _displayName = profile['name'] as String? ?? widget.nutritionistName;
          _displayEmail =
              profile['email'] as String? ?? widget.nutritionistEmail;
          _isLoadingProfile = false;
        });
      } else {
        setState(() {
          _isLoadingProfile = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading profile: $e');
      // Use provided values if API call fails
      setState(() {
        _isLoadingProfile = false;
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 800,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
        });
        await _uploadProfileImage();
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(context, 'Error picking image: $e');
      }
    }
  }

  Future<void> _uploadProfileImage() async {
    if (widget.nutritionistId == null || _selectedImage == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final imageUrl = await ApiService.uploadNutritionistProfileImage(
        nutritionistId: widget.nutritionistId!,
        imageFile: _selectedImage!,
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
          _selectedImage = null;
        });

        // Notify homepage about the update (same as patient pattern)
        if (widget.onProfileImageUpdated != null) {
          widget.onProfileImageUpdated!(imageUrl);
        }

        CustomDialogs.showSuccessSnackBar(context, 'Profile image updated');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        CustomDialogs.showErrorSnackBar(context, 'Error uploading image: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Settings',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User Profile Section
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Profile Picture with upload functionality
                  GestureDetector(
                    onTap: _isLoading ? null : _pickImage,
                    child: Stack(
                      children: [
                        Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: iconBlue.withValues(alpha: 0.1),
                            border: Border.all(color: iconBlue, width: 2),
                          ),
                          child: _isLoading
                              ? const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  CupertinoIcons.person_fill,
                                  size: 35,
                                  color: iconBlue,
                                ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: iconBlue,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              CupertinoIcons.camera_fill,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Name and Email
                  Expanded(
                    child: _isLoadingProfile
                        ? const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _displayName ?? 'Dr. Nutritionist',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _displayEmail ?? 'user@example.com',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF8A8F98),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Account Settings Section
            _SettingsSection(
              title: 'ACCOUNT',
              children: [
                _SettingsItem(
                  icon: CupertinoIcons.person,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Edit Profile',
                  onTap: () async {
                    if (widget.nutritionistId == null) return;
                    final result = await Navigator.push(
                      context,
                      SwipeablePageRoute.create(
                        builder: (context) => NutritionistEditProfilePage(
                          nutritionistId: widget.nutritionistId!,
                        ),
                      ),
                    );
                    if (result == true) {
                      _loadProfile();
                    }
                  },
                ),
                _SettingsItem(
                  icon: CupertinoIcons.lock,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Change Password',
                  onTap: () {
                    Navigator.of(context).push(
                      SwipeablePageRoute.create(
                        builder: (context) => NutritionistChangePasswordPage(
                          userId: widget.nutritionistId,
                          userEmail: _displayEmail,
                          accentColor: iconBlue,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Additional Settings Section
            _SettingsSection(
              title: 'SETTINGS',
              children: [
                _SettingsItem(
                  icon: CupertinoIcons.star,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Patient Reviews',
                  onTap: () {
                    if (widget.nutritionistId != null) {
                      Navigator.push(
                        context,
                        SwipeablePageRoute.create(
                          builder: (context) => NutritionistPatientReviews(
                            nutritionistId: widget.nutritionistId!,
                          ),
                        ),
                      );
                    } else {
                      showCupertinoDialog(
                        context: context,
                        builder: (context) => CupertinoAlertDialog(
                          title: const Text('Error'),
                          content: const Text(
                            'Unable to load reviews. Please try logging out and back in.',
                          ),
                          actions: [
                            CupertinoDialogAction(
                              child: const Text('OK'),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                ),
                _SettingsItem(
                  icon: CupertinoIcons.bell,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Notifications',
                  onTap: () {
                    if (widget.nutritionistId != null) {
                      Navigator.push(
                        context,
                        SwipeablePageRoute.create(
                          builder: (context) => NutritionistNotifications(
                            nutritionistId: widget.nutritionistId!,
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Log Out Button at the bottom
            Center(
              child: InkWell(
                onTap: () {
                  _showLogoutDialog(context);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.power,
                        color: Colors.red[600],
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Log Out',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.red[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    CustomDialogs.showConfirmationDialog(
      context,
      title: 'Log Out',
      message: 'Are you sure you want to log out?',
      confirmText: 'Log Out',
      cancelText: 'Cancel',
      confirmColor: Colors.red,
      icon: Icons.logout,
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const RolePage()),
          (route) => false,
        );
        CustomDialogs.showSuccessSnackBar(context, 'Logged out successfully');
      }
    });
  }
}

// Settings Section Widget
class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.08,
              color: Color(0xFF8E8E93),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: List.generate(children.length, (index) {
              final isLast = index == children.length - 1;
              return Column(
                children: [
                  children[index],
                  if (!isLast)
                    Divider(
                      height: 1,
                      thickness: 0.5,
                      indent: 56,
                      color: const Color(0xFFE5E5EA),
                    ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color iconColor;
  final VoidCallback onTap;

  const _SettingsItem({
    required this.icon,
    required this.title,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF1C1C1E),
                ),
              ),
            ),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: Color(0xFFC7C7CC),
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
