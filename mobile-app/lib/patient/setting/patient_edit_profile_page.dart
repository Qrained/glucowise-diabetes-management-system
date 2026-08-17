import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/patient/setting/patient_health_goals_page.dart';

class PatientEditProfilePage extends StatefulWidget {
  final int? userId;
  final String? currentName;
  final String? currentEmail;

  const PatientEditProfilePage({
    super.key,
    required this.userId,
    this.currentName,
    this.currentEmail,
  });

  @override
  State<PatientEditProfilePage> createState() => _PatientEditProfilePageState();
}

class _PatientEditProfilePageState extends State<PatientEditProfilePage> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  DateTime? _dateOfBirth;
  String? _gender; // Add gender
  bool _isLoading = false;
  bool _isLoadingData = true;
  bool _isLoadingImage = false;

  String? _profileImageUrl;
  File? _selectedImage;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.currentName ?? '';
    _emailController.text = widget.currentEmail ?? '';
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    if (widget.userId == null) {
      setState(() {
        _isLoadingData = false;
      });
      return;
    }

    try {
      // Load basic profile data
      final profileUri = Uri.parse(
        '${ApiConfig.baseUrl}/api/patient/profile/${widget.userId}',
      );
      final profileResponse = await http
          .get(profileUri)
          .timeout(const Duration(seconds: 10));

      if (profileResponse.statusCode == 200) {
        final data = json.decode(profileResponse.body);
        if (mounted) {
          setState(() {
            _nameController.text =
                data['full_name'] ?? widget.currentName ?? '';
            _emailController.text = data['email'] ?? widget.currentEmail ?? '';
            _phoneController.text = data['phone'] ?? '';
            _dateOfBirth =
                data['date_of_birth'] != null && data['date_of_birth'] != ''
                ? DateTime.tryParse(data['date_of_birth'])
                : null;
            _profileImageUrl = data['profile_image'];
          });
        }
      }

      // Load gender from health-data (patient_onboarding table)
      final healthUri = Uri.parse(
        '${ApiConfig.baseUrl}/api/patient/${widget.userId}/health-data',
      );
      final healthResponse = await http
          .get(healthUri)
          .timeout(const Duration(seconds: 10));

      if (healthResponse.statusCode == 200) {
        final healthData = json.decode(healthResponse.body);
        if (mounted) {
          setState(() {
            _gender = healthData['gender'];
          });
        }
      }

      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
      }
    }
  }

  Future<void> _selectDateOfBirth() async {
    final now = DateTime.now();
    final initialDate = _dateOfBirth ?? DateTime(now.year - 30, 1, 1);
    final firstDate = DateTime(now.year - 120);
    final lastDate = now;

    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => Container(
        height: 216,
        padding: const EdgeInsets.only(top: 6.0),
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        color: CupertinoColors.systemBackground.resolveFrom(context),
        child: SafeArea(
          top: false,
          child: CupertinoDatePicker(
            initialDateTime: initialDate,
            mode: CupertinoDatePickerMode.date,
            maximumDate: lastDate,
            minimumDate: firstDate,
            use24hFormat: true,
            onDateTimeChanged: (DateTime newDate) {
              setState(() {
                _dateOfBirth = newDate;
              });
            },
          ),
        ),
      ),
    );
  }

  String _getAgeText() {
    if (_dateOfBirth == null) return '';

    final now = DateTime.now();
    final birthDate = _dateOfBirth!;

    int years = now.year - birthDate.year;
    int months = now.month - birthDate.month;

    // Adjust if birthday hasn't occurred this year yet
    if (months < 0 || (months == 0 && now.day < birthDate.day)) {
      years--;
      months += 12;
    }

    // Adjust months if day hasn't occurred this month yet
    if (now.day < birthDate.day) {
      months--;
      if (months < 0) {
        months = 11;
        years--;
      }
    }

    if (years == 0) {
      return '$months ${months == 1 ? 'month' : 'months'} old';
    } else if (months == 0) {
      return '$years ${years == 1 ? 'year' : 'years'} old';
    } else {
      return '$years ${years == 1 ? 'year' : 'years'} $months ${months == 1 ? 'month' : 'months'} old';
    }
  }

  Future<void> _pickImage() async {
    final scaffoldContext = context;
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Change Profile Photo'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final XFile? image = await _imagePicker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 85,
                  maxWidth: 800,
                );
                if (image != null && mounted) {
                  setState(() {
                    _selectedImage = File(image.path);
                  });
                  await _uploadProfileImage();
                }
              } catch (e) {
                if (!mounted) return;
                CustomDialogs.showErrorSnackBar(
                  scaffoldContext,
                  'Error taking photo: $e',
                );
              }
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.camera, size: 20),
                SizedBox(width: 8),
                Text('Take Photo'),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final XFile? image = await _imagePicker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 85,
                  maxWidth: 800,
                );
                if (image != null && mounted) {
                  setState(() {
                    _selectedImage = File(image.path);
                  });
                  await _uploadProfileImage();
                }
              } catch (e) {
                if (!mounted) return;
                CustomDialogs.showErrorSnackBar(
                  scaffoldContext,
                  'Error picking image: $e',
                );
              }
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.photo, size: 20),
                SizedBox(width: 8),
                Text('Choose from Gallery'),
              ],
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  Future<void> _uploadProfileImage() async {
    if (widget.userId == null || _selectedImage == null) return;

    setState(() {
      _isLoadingImage = true;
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
          contentType = 'image/jpeg';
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
          _isLoadingImage = false;
        });
        if (!mounted) return;
        CustomDialogs.showSuccessSnackBar(context, 'Profile photo updated');
      } else {
        final decoded = jsonDecode(responseBody);
        if (!mounted) return;
        CustomDialogs.showErrorSnackBar(
          context,
          decoded['error'] ?? 'Failed to upload image',
        );
        setState(() {
          _isLoadingImage = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(context, 'Error uploading image: $e');
      setState(() {
        _isLoadingImage = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    // Manual validation since CupertinoTextField doesn't support FormField validation
    if (_nameController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Full name is required');
      return;
    }
    if (_emailController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Email is required');
      return;
    }
    if (!RegExp(
      r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
    ).hasMatch(_emailController.text.trim())) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter a valid email');
      return;
    }

    if (widget.userId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please sign in again to update profile.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/api/patient/profile/${widget.userId}',
      );
      final response = await http
          .put(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'full_name': _nameController.text.trim(),
              'email': _emailController.text.trim(),
              'phone': _phoneController.text.trim().isEmpty
                  ? null
                  : _phoneController.text.trim(),
              'date_of_birth': _dateOfBirth?.toIso8601String().split('T')[0],
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (mounted) {
        if (response.statusCode == 200) {
          CustomDialogs.showSuccessSnackBar(
            context,
            'Profile updated successfully!',
          );
          Navigator.of(context).pop(true); // Return true to indicate success
        } else {
          final body = json.decode(response.body);
          CustomDialogs.showErrorSnackBar(
            context,
            body['error'] ?? 'Failed to update profile',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error updating profile: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Edit Profile',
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
      body: SafeArea(
        child: Material(
          color: Colors.transparent,
          child: Theme(
            data: Theme.of(context).copyWith(
              inputDecorationTheme: const InputDecorationTheme(
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                border: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
              ),
            ),
            child: _isLoadingData
                ? const Center(child: CupertinoActivityIndicator())
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Profile Picture
                              const SizedBox(height: 20),
                              GestureDetector(
                                onTap: _isLoadingImage ? null : _pickImage,
                                child: Stack(
                                  children: [
                                    Container(
                                      width: 100,
                                      height: 100,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(
                                          0xFF6AB4F7,
                                        ).withValues(alpha: 0.1),
                                        border: Border.all(
                                          color: const Color(0xFF6AB4F7),
                                          width: 2,
                                        ),
                                      ),
                                      child: ClipOval(
                                        child: _isLoadingImage
                                            ? const Center(
                                                child:
                                                    CupertinoActivityIndicator(),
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
                                                loadingBuilder:
                                                    (
                                                      context,
                                                      child,
                                                      loadingProgress,
                                                    ) {
                                                      if (loadingProgress ==
                                                          null) {
                                                        return child;
                                                      }
                                                      return const Center(
                                                        child:
                                                            CupertinoActivityIndicator(),
                                                      );
                                                    },
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) {
                                                      return const Icon(
                                                        CupertinoIcons
                                                            .person_fill,
                                                        size: 50,
                                                        color: Color(
                                                          0xFF6AB4F7,
                                                        ),
                                                      );
                                                    },
                                              )
                                            : const Icon(
                                                CupertinoIcons.person_fill,
                                                size: 50,
                                                color: Color(0xFF6AB4F7),
                                              ),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: CupertinoColors.activeBlue,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: const Icon(
                                          CupertinoIcons.camera_fill,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Tap to change photo',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF8E8E93),
                                ),
                              ),
                              const SizedBox(height: 40),

                              // Full Name Field
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _SectionTitle(
                                  title: 'Full Name',
                                  textTheme: textTheme,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _TextField(
                                controller: _nameController,
                                placeholder: 'Enter your full name',
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: 24),

                              // Email Field
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _SectionTitle(
                                  title: 'Email',
                                  textTheme: textTheme,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _TextField(
                                controller: _emailController,
                                placeholder: 'Enter your email',
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: 24),

                              // Phone Number Field
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _SectionTitle(
                                  title: 'Phone Number',
                                  textTheme: textTheme,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _TextField(
                                controller: _phoneController,
                                placeholder:
                                    'Enter your phone number (optional)',
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: 24),

                              // Gender Field (Read-only)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _SectionTitle(
                                  title: 'Gender',
                                  textTheme: textTheme,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _GenderDisplay(gender: _gender),
                              const SizedBox(height: 24),

                              // Date of Birth Field
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _SectionTitle(
                                  title: 'Date of Birth',
                                  textTheme: textTheme,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _DatePickerField(
                                date: _dateOfBirth,
                                onTap: _selectDateOfBirth,
                              ),

                              // Age Display
                              if (_dateOfBirth != null) ...[
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        CupertinoIcons.calendar,
                                        size: 14,
                                        color: Color(0xFF8E8E93),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _getAgeText(),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF8E8E93),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 32),

                              // Link to Health Goals
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    CupertinoPageRoute(
                                      builder: (context) =>
                                          PatientHealthGoalsPage(
                                            patientId: widget.userId,
                                          ),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: CupertinoColors.systemBlue
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: CupertinoColors.activeBlue
                                          .withValues(alpha: 0.3),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: CupertinoColors.activeBlue
                                              .withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: const Icon(
                                          CupertinoIcons.chart_bar_alt_fill,
                                          color: CupertinoColors.activeBlue,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Edit Health & Fitness Goals',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    CupertinoColors.activeBlue,
                                              ),
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              'Update weight, goals, activity level & more',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFF8E8E93),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        CupertinoIcons.chevron_right,
                                        size: 18,
                                        color: Color(0xFF8E8E93),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                      // Save Button - Fixed at bottom
                      Container(
                        padding: const EdgeInsets.all(20),
                        child: SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: CupertinoButton(
                            color: CupertinoColors.activeBlue,
                            borderRadius: BorderRadius.circular(25),
                            padding: EdgeInsets.zero,
                            onPressed: _isLoading ? null : _saveProfile,
                            child: _isLoading
                                ? const CupertinoActivityIndicator(
                                    color: Colors.white,
                                  )
                                : Text(
                                    'Save Changes',
                                    style: textTheme.titleLarge?.copyWith(
                                      color: Colors.white,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final TextTheme textTheme;

  const _SectionTitle({required this.title, required this.textTheme});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: Color(0xFF8E8E93),
      ),
    );
  }
}

class _TextField extends StatelessWidget {
  final TextEditingController controller;
  final String placeholder;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;

  const _TextField({
    required this.controller,
    required this.placeholder,
    this.keyboardType,
    this.textInputAction,
  });

  @override
  Widget build(BuildContext context) {
    // iOS-style text field matching create recipe page
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
      ),
      child: CupertinoTextField(
        controller: controller,
        placeholder: placeholder,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: const BoxDecoration(),
        enableSuggestions: false,
        autocorrect: false,
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  final DateTime? date;
  final VoidCallback onTap;

  const _DatePickerField({required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // iOS-style date field: looks like a text field but tappable, no icon
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              date != null
                  ? '${date!.day}/${date!.month}/${date!.year}'
                  : 'Select date of birth',
              style: TextStyle(
                fontSize: 17,
                color: date != null
                    ? const Color(0xFF1C1C1E)
                    : const Color(0xFF8E8E93),
              ),
            ),
            const Icon(
              CupertinoIcons.chevron_right,
              color: Color(0xFFC7C7CC),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}

// Gender Display Widget (Read-only)
class _GenderDisplay extends StatelessWidget {
  final String? gender;

  const _GenderDisplay({required this.gender});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
      ),
      child: Row(
        children: [
          Icon(
            gender == 'Male'
                ? CupertinoIcons.person
                : CupertinoIcons.person_fill,
            size: 20,
            color: const Color(0xFF007AFF),
          ),
          const SizedBox(width: 12),
          Text(
            gender ?? 'Not specified',
            style: const TextStyle(
              fontSize: 17,
              color: Color(0xFF1C1C1E),
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE5E5EA),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'Set during signup',
              style: TextStyle(
                fontSize: 11,
                color: Color(0xFF8E8E93),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
