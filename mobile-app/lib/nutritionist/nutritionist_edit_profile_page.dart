import 'dart:io';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/services/api_service.dart';

class NutritionistEditProfilePage extends StatefulWidget {
  final int nutritionistId;

  const NutritionistEditProfilePage({
    super.key,
    required this.nutritionistId,
  });

  @override
  State<NutritionistEditProfilePage> createState() =>
      _NutritionistEditProfilePageState();
}

class _NutritionistEditProfilePageState
    extends State<NutritionistEditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _qualificationController;
  late TextEditingController _aboutController;
  late TextEditingController _specializationsController;

  String? _selectedGender;
  File? _selectedImage;
  bool _isLoadingImage = false;
  bool _isSaving = false;
  bool _isLoadingProfile = true;
  final ImagePicker _imagePicker = ImagePicker();

  // Experience and Education
  List<Map<String, dynamic>> _experiences = [];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _qualificationController = TextEditingController();
    _aboutController = TextEditingController();
    _specializationsController = TextEditingController();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoadingProfile = true;
    });

    try {
      final profile = await ApiService.getNutritionistProfile(
        widget.nutritionistId,
      );

      if (profile != null && mounted) {
        setState(() {
          _nameController.text = profile['name'] as String? ?? '';
          _phoneController.text = profile['phone'] as String? ?? '';
          _qualificationController.text = profile['qualification'] as String? ?? '';
          _aboutController.text = profile['about'] as String? ?? '';
          _specializationsController.text = profile['specializations'] as String? ?? '';
          _selectedGender = profile['gender'] as String?;
          
          // Load experiences if available
          if (profile['experiences'] != null) {
            _experiences = List<Map<String, dynamic>>.from(profile['experiences']);
          }
          
          _isLoadingProfile = false;
        });
      } else {
        setState(() {
          _isLoadingProfile = false;
        });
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

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _qualificationController.dispose();
    _aboutController.dispose();
    _specializationsController.dispose();
    super.dispose();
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
    if (_selectedImage == null) return;

    setState(() {
      _isLoadingImage = true;
    });

    try {
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse(
        '$apiBaseUrl/api/nutritionist/profile/${widget.nutritionistId}/image',
      );

      var request = http.MultipartRequest('POST', uri);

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
        setState(() {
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

  Future<void> _refreshData() async {
    await _loadProfile();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse(
        '$apiBaseUrl/api/nutritionist/profile/${widget.nutritionistId}',
      );

      final response = await http.put(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'qualification': _qualificationController.text.trim(),
          'about': _aboutController.text.trim(),
          'specializations': _specializationsController.text.trim(),
          'experiences': _experiences,
          'gender': _selectedGender,
        }),
      );

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      if (response.statusCode == 200) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'Profile updated successfully!',
        );
        Navigator.pop(context, true); // Return true to indicate success
      } else {
        final decoded = jsonDecode(response.body);
        CustomDialogs.showErrorSnackBar(
          context,
          decoded['error'] ?? 'Failed to update profile',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      CustomDialogs.showErrorSnackBar(
        context,
        'Error updating profile: $e',
      );
    }
  }

  void _addExperience() {
    showCupertinoDialog(
      context: context,
      builder: (context) => _ExperienceDialog(
        onSave: (experience) {
          setState(() {
            _experiences.add(experience);
          });
        },
      ),
    );
  }

  void _editExperience(int index) {
    showCupertinoDialog(
      context: context,
      builder: (context) => _ExperienceDialog(
        initialData: _experiences[index],
        onSave: (experience) {
          setState(() {
            _experiences[index] = experience;
          });
        },
      ),
    );
  }

  void _deleteExperience(int index) {
    setState(() {
      _experiences.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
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
          ),
        ),
        centerTitle: true,
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.only(right: 16),
            onPressed: _isSaving ? null : _saveProfile,
            child: _isSaving
                ? const CupertinoActivityIndicator()
                : const Text(
                    'Save',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
      ),
      body: _isLoadingProfile
          ? const Center(child: CupertinoActivityIndicator())
          : RefreshIndicator(
              onRefresh: _refreshData,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    // Profile Photo
                    Center(
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: Stack(
                          children: [
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFF6AB4F7).withValues(alpha: 0.1),
                                border: Border.all(
                                  color: const Color(0xFF6AB4F7),
                                  width: 2,
                                ),
                              ),
                              child: _isLoadingImage
                                  ? const Center(
                                      child: CupertinoActivityIndicator(),
                                    )
                                  : const Icon(
                                      CupertinoIcons.person_fill,
                                      size: 60,
                                      color: Color(0xFF6AB4F7),
                                    ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6AB4F7),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 3),
                                ),
                                child: const Icon(
                                  CupertinoIcons.camera_fill,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

              // Name Field
              _buildSectionTitle('Full Name'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _nameController,
                placeholder: 'Enter your full name',
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Phone Field
              _buildSectionTitle('Phone Number'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _phoneController,
                placeholder: 'Enter your phone number',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 20),

              // Gender Field (Read-only)
              _buildSectionTitle('Gender'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
                ),
                child: Row(
                  children: [
                    Icon(
                      _selectedGender == 'Male'
                          ? CupertinoIcons.person
                          : CupertinoIcons.person_fill,
                      size: 20,
                      color: const Color(0xFF007AFF),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _selectedGender ?? 'Not specified',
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
              ),
              const SizedBox(height: 20),

              // Qualification Field
              _buildSectionTitle('Qualification'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _qualificationController,
                placeholder: 'e.g., B.Sc. Nutrition, M.Sc. Dietetics',
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Qualification is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Specializations Field
              _buildSectionTitle('Specializations'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _specializationsController,
                placeholder: 'e.g., Weight Loss, Diabetes Management',
                maxLines: 4,
              ),
              const SizedBox(height: 20),

              // About Field
              _buildSectionTitle('About'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _aboutController,
                placeholder: 'Tell patients about yourself...',
                maxLines: 6,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'About section is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 32),

              // Experience & Education Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildSectionTitle('Experience & Education'),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _addExperience,
                    child: const Icon(
                      CupertinoIcons.add_circled_solid,
                      color: Color(0xFF6AB4F7),
                      size: 28,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_experiences.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Text(
                      'No experience or education added yet.\nTap + to add.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 14,
                      ),
                    ),
                  ),
                )
              else
                ...List.generate(_experiences.length, (index) {
                  final exp = _experiences[index];
                  return _buildExperienceCard(exp, index);
                }),

              const SizedBox(height: 32),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: Color(0xFF1C1C1E),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String placeholder,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E5EA)),
      ),
      child: CupertinoTextField(
        controller: controller,
        placeholder: placeholder,
        keyboardType: keyboardType,
        maxLines: maxLines,
        style: const TextStyle(
          fontSize: 16,
          color: Color(0xFF1C1C1E),
        ),
        placeholderStyle: const TextStyle(
          color: CupertinoColors.placeholderText,
        ),
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(),
      ),
    );
  }

  Widget _buildExperienceCard(Map<String, dynamic> exp, int index) {
    final isEducation = exp['type'] == 'education';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isEducation
              ? const Color(0xFF34C759).withValues(alpha: 0.3)
              : const Color(0xFF007AFF).withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isEducation
                  ? const Color(0xFF34C759).withValues(alpha: 0.1)
                  : const Color(0xFF007AFF).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              isEducation ? '🎓' : '💼',
              style: const TextStyle(fontSize: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exp['title'] ?? '',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  exp['institution'] ?? '',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF8E8E93),
                  ),
                ),
                if (exp['duration'] != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    exp['duration'],
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF8E8E93),
                    ),
                  ),
                ],
              ],
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => _editExperience(index),
            child: const Icon(
              CupertinoIcons.pencil,
              color: Color(0xFF007AFF),
              size: 20,
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => _deleteExperience(index),
            child: const Icon(
              CupertinoIcons.delete,
              color: CupertinoColors.systemRed,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExperienceDialog extends StatefulWidget {
  final Map<String, dynamic>? initialData;
  final Function(Map<String, dynamic>) onSave;

  const _ExperienceDialog({
    this.initialData,
    required this.onSave,
  });

  @override
  State<_ExperienceDialog> createState() => _ExperienceDialogState();
}

class _ExperienceDialogState extends State<_ExperienceDialog> {
  late TextEditingController _titleController;
  late TextEditingController _institutionController;
  late TextEditingController _durationController;
  String _type = 'experience'; // 'experience' or 'education'

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.initialData?['title'] ?? '',
    );
    _institutionController = TextEditingController(
      text: widget.initialData?['institution'] ?? '',
    );
    _durationController = TextEditingController(
      text: widget.initialData?['duration'] ?? '',
    );
    _type = widget.initialData?['type'] ?? 'experience';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _institutionController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(widget.initialData == null ? 'Add Entry' : 'Edit Entry'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 16),
          // Type Selector
          CupertinoSlidingSegmentedControl<String>(
            groupValue: _type,
            children: const {
              'experience': Text('Experience'),
              'education': Text('Education'),
            },
            onValueChanged: (value) {
              if (value != null) {
                setState(() {
                  _type = value;
                });
              }
            },
          ),
          const SizedBox(height: 16),
          CupertinoTextField(
            controller: _titleController,
            placeholder: _type == 'education' ? 'Degree/Course' : 'Job Title',
            padding: const EdgeInsets.all(12),
          ),
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: _institutionController,
            placeholder: _type == 'education' ? 'University/Institute' : 'Company',
            padding: const EdgeInsets.all(12),
          ),
          const SizedBox(height: 12),
          CupertinoTextField(
            controller: _durationController,
            placeholder: 'Duration (e.g., 2020-2024)',
            padding: const EdgeInsets.all(12),
          ),
        ],
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () {
            if (_titleController.text.trim().isEmpty ||
                _institutionController.text.trim().isEmpty) {
              return;
            }
            widget.onSave({
              'type': _type,
              'title': _titleController.text.trim(),
              'institution': _institutionController.text.trim(),
              'duration': _durationController.text.trim(),
            });
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
