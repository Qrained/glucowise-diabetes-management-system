import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'dart:convert';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/patient/setting/select_nutritionist_page.dart';
import 'package:glucosewise_new/patient/setting/patient_change_password_page.dart';
import 'package:glucosewise_new/patient/setting/patient_edit_profile_page.dart';
import 'package:glucosewise_new/patient/setting/patient_health_goals_page.dart';
import 'package:glucosewise_new/patient/patient_notifications.dart';
import 'package:glucosewise_new/utils/measurement_units.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'package:glucosewise_new/role_page.dart';

class PatientSettingsPage extends StatefulWidget {
  final String? userName;
  final String? userEmail;
  final int? userId;
  final Color primaryGreen;
  final VoidCallback? onBackToHome;
  final ValueChanged<String?>? onProfileImageUpdated;

  const PatientSettingsPage({
    super.key,
    required this.userName,
    this.userEmail,
    this.userId,
    required this.primaryGreen,
    this.onBackToHome,
    this.onProfileImageUpdated,
  });

  @override
  State<PatientSettingsPage> createState() => _PatientSettingsPageState();
}

class _PatientSettingsPageState extends State<PatientSettingsPage> {
  // Measurement unit
  MeasurementUnit _measurementUnit = MeasurementUnit.cm;

  // Profile data
  String? _displayName;
  String? _displayEmail;
  String? _profileImageUrl;
  File? _selectedImage;
  bool _isLoading = false;
  bool _isLoadingProfile = true;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _displayName = widget.userName;
    _displayEmail = widget.userEmail;
    _loadProfile();
    _loadMeasurementUnit();
  }

  Future<void> _loadMeasurementUnit() async {
    final unit = await MeasurementUnits.getUnit();
    setState(() {
      _measurementUnit = unit;
    });
  }

  Future<void> _loadProfile() async {
    if (widget.userId == null) {
      setState(() {
        _isLoadingProfile = false;
      });
      return;
    }

    try {
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse('$apiBaseUrl/api/patient/profile/${widget.userId}');

      final response = await http
          .get(uri)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Connection timeout');
            },
          );

      if (mounted) {
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final profileImage = decoded['profile_image'];
            debugPrint(
              'Patient Settings: Loaded profile image URL: "$profileImage"',
            );
            setState(() {
              _displayName = decoded['full_name'] ?? widget.userName;
              _displayEmail = decoded['email'] ?? widget.userEmail;
              _profileImageUrl = profileImage;
              _isLoadingProfile = false;
            });
          } else {
            debugPrint('Patient Settings: Invalid response format');
            setState(() {
              _isLoadingProfile = false;
            });
          }
        } else {
          debugPrint(
            'Patient Settings: Failed to load profile - Status code: ${response.statusCode}',
          );
          setState(() {
            _isLoadingProfile = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) {
        setState(() {
          _isLoadingProfile = false;
        });
      }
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
    if (widget.userId == null || _selectedImage == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse(
        '$apiBaseUrl/api/patient/profile/${widget.userId}/image',
      );

      var request = http.MultipartRequest('POST', uri);

      // Determine MIME type from file extension
      String? contentType;
      final extension = _selectedImage!.path.toLowerCase().split('.').last;
      switch (extension) {
        case 'jpg':
        case 'jpeg':
          contentType = 'image/jpeg';
          break;
        case 'png':
          contentType = 'image/png';
          break;
        case 'gif':
          contentType = 'image/gif';
          break;
        case 'webp':
          contentType = 'image/webp';
          break;
        default:
          contentType = 'image/jpeg'; // Default fallback
      }

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          _selectedImage!.path,
          contentType: MediaType.parse(contentType),
        ),
      );

      final response = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Upload timeout');
        },
      );

      if (!mounted) return;
      
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final decoded = jsonDecode(responseBody);

        setState(() {
          _profileImageUrl = decoded['profile_image'];
          _selectedImage = null;
          _isLoading = false;
        });

        // Notify homepage about the update
        if (widget.onProfileImageUpdated != null) {
          widget.onProfileImageUpdated!(_profileImageUrl);
        }

        if (!mounted) return;
        CustomDialogs.showSuccessSnackBar(context, 'Profile image updated');
      } else {
        // Try to parse error message from response
        String errorMessage = 'Failed to upload image';
        try {
          final decoded = jsonDecode(responseBody);
          if (decoded is Map && decoded['error'] != null) {
            errorMessage = decoded['error'].toString();
          }
        } catch (_) {
          errorMessage =
              'Failed to upload image (Status: ${response.statusCode})';
        }

        setState(() {
          _isLoading = false;
        });
        debugPrint(
          'Upload error: Status ${response.statusCode}, Body: $responseBody',
        );
        if (!mounted) return;
        CustomDialogs.showErrorSnackBar(context, errorMessage);
      }
    } catch (e) {
      debugPrint('Error uploading image: $e');
      if (!mounted) return;
      
      setState(() {
        _isLoading = false;
      });
      String errorMsg = 'Error uploading image';
      if (e.toString().contains('timeout')) {
        errorMsg = 'Upload timeout. Please check your connection.';
      } else if (e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup')) {
        errorMsg = 'Network error. Please check your connection.';
      } else {
        errorMsg = 'Error: ${e.toString()}';
      }
      CustomDialogs.showErrorSnackBar(context, errorMsg);
    }
  }

  Future<void> _showMeasurementUnitPicker() async {
    await showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text(
          'Measurement Units',
          style: TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: Color(0xFF1C1C1E),
          ),
        ),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await MeasurementUnits.setUnit(MeasurementUnit.cm);
              setState(() {
                _measurementUnit = MeasurementUnit.cm;
              });
              navigator.pop();
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Centimeters (cm)',
                  style: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: _measurementUnit == MeasurementUnit.cm
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: _measurementUnit == MeasurementUnit.cm
                        ? const Color(0xFF007AFF)
                        : const Color(0xFF1C1C1E),
                  ),
                ),
                if (_measurementUnit == MeasurementUnit.cm) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    CupertinoIcons.checkmark,
                    color: Color(0xFF007AFF),
                    size: 18,
                  ),
                ],
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              final navigator = Navigator.of(context);
              await MeasurementUnits.setUnit(MeasurementUnit.inches);
              setState(() {
                _measurementUnit = MeasurementUnit.inches;
              });
              navigator.pop();
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Inches (in)',
                  style: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: _measurementUnit == MeasurementUnit.inches
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: _measurementUnit == MeasurementUnit.inches
                        ? const Color(0xFF007AFF)
                        : const Color(0xFF1C1C1E),
                  ),
                ),
                if (_measurementUnit == MeasurementUnit.inches) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    CupertinoIcons.checkmark,
                    color: Color(0xFF007AFF),
                    size: 18,
                  ),
                ],
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF007AFF),
            ),
          ),
        ),
      ),
    );
  }

  void _handleLogout(BuildContext context) {
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    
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
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const RolePage()),
          (route) => false,
        );
        scaffoldMessenger.showSnackBar(
          const SnackBar(content: Text('Logged out successfully')),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const Color textGrey = Color(0xFF8A8F98);

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 90,
        leading: IOSBackButton(
          onPressed: () {
            if (widget.onBackToHome != null) {
              widget.onBackToHome!();
            } else {
              Navigator.of(context).maybePop();
            }
          },
        ),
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
                            color: widget.primaryGreen.withValues(alpha: 0.1),
                            border: Border.all(
                              color: widget.primaryGreen,
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: _isLoading
                                ? const Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : _selectedImage != null
                                    ? Image.file(
                                        _selectedImage!,
                                        fit: BoxFit.cover,
                                      )
                                    : _profileImageUrl != null &&
                                            _profileImageUrl!.isNotEmpty
                                        ? Image.network(
                                            _profileImageUrl!,
                                            fit: BoxFit.cover,
                                            loadingBuilder: (context, child,
                                                loadingProgress) {
                                              if (loadingProgress == null) {
                                                return child;
                                              }
                                              return const Center(
                                                child:
                                                    CupertinoActivityIndicator(),
                                              );
                                            },
                                            errorBuilder:
                                                (context, error, stackTrace) {
                                              return Icon(
                                                CupertinoIcons.person_fill,
                                                size: 35,
                                                color: widget.primaryGreen,
                                              );
                                            },
                                          )
                                        : Icon(
                                            CupertinoIcons.person_fill,
                                            size: 35,
                                            color: widget.primaryGreen,
                                          ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: widget.primaryGreen,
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
                                _displayName ?? 'Jane Doe',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _displayEmail ?? 'user@example.com',
                                style: TextStyle(fontSize: 14, color: textGrey),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Account Section
            _SettingsSection(
              title: 'ACCOUNT',
              children: [
                _SettingsItem(
                  icon: CupertinoIcons.lock,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Change Password',
                  onTap: () {
                    Navigator.push(
                      context,
                      SwipeablePageRoute.create(
                        builder: (_) => PatientChangePasswordPage(
                          userId: widget.userId,
                          userEmail: _displayEmail ?? widget.userEmail,
                          accentColor: widget.primaryGreen,
                        ),
                      ),
                    );
                  },
                ),
                _SettingsItem(
                  icon: CupertinoIcons.person_2,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Nutritionist',
                  onTap: () {
                    if (widget.userId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Please sign in again to manage nutritionists.',
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      SwipeablePageRoute.create(
                        builder: (context) =>
                            SelectNutritionistPage(patientId: widget.userId!),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Personal Information Section
            _SettingsSection(
              title: 'PERSONAL INFORMATION',
              children: [
                _SettingsItem(
                  icon: CupertinoIcons.person,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Edit Profile',
                  onTap: () {
                    Navigator.push(
                      context,
                      SwipeablePageRoute.create(
                        builder: (_) => PatientEditProfilePage(
                          userId: widget.userId,
                          currentName: _displayName,
                          currentEmail: _displayEmail,
                        ),
                      ),
                    ).then((success) {
                      if (success == true) {
                        // Reload profile data
                        _loadProfile();
                      }
                    });
                  },
                ),
                _SettingsItem(
                  icon: CupertinoIcons.flag,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Health Goals',
                  onTap: () {
                    Navigator.push(
                      context,
                      SwipeablePageRoute.create(
                        builder: (_) =>
                            PatientHealthGoalsPage(patientId: widget.userId),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Notifications Section
            _SettingsSection(
              title: 'NOTIFICATIONS',
              children: [
                _SettingsItem(
                  icon: CupertinoIcons.bell,
                  iconColor: const Color(0xFF007AFF),
                  title: 'View Notifications',
                  onTap: () {
                    if (widget.userId != null) {
                      Navigator.push(
                        context,
                        SwipeablePageRoute.create(
                          builder: (_) =>
                              PatientNotifications(patientId: widget.userId!),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),

            // General Section
            _SettingsSection(
              title: 'GENERAL',
              children: [
                _SettingsItem(
                  icon: CupertinoIcons.square_list,
                  iconColor: const Color(0xFF007AFF),
                  title: 'Measurement Units',
                  trailing: Text(
                    _measurementUnit == MeasurementUnit.inches
                        ? 'Inches'
                        : 'Centimeters',
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF6E6E73),
                    ),
                  ),
                  onTap: () => _showMeasurementUnitPicker(),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Log Out Button at the bottom
            Center(
              child: InkWell(
                onTap: () => _handleLogout(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.logout, color: Colors.red[600], size: 20),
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

// Settings Item Widget (with arrow)
class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget? trailing;
  final VoidCallback onTap;

  const _SettingsItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.trailing,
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
            if (trailing != null) ...[trailing!, const SizedBox(width: 8)],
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

