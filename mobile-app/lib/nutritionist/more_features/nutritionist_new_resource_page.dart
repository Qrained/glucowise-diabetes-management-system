import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:convert';
import 'package:flutter_quill/flutter_quill.dart';
import '../../widgets/ios_back_button.dart';
import '../../widgets/custom_dialogs.dart';
import '../../services/api_service.dart';

class NutritionistNewResourcePage extends StatefulWidget {
  final int nutritionistId;
  final Map<String, dynamic>? existingResource; // For editing
  final String?
  defaultType; // Default type when creating new resource (e.g., 'exercise')

  const NutritionistNewResourcePage({
    super.key,
    required this.nutritionistId,
    this.existingResource,
    this.defaultType,
  });

  @override
  State<NutritionistNewResourcePage> createState() =>
      _NutritionistNewResourcePageState();
}

class _NutritionistNewResourcePageState
    extends State<NutritionistNewResourcePage> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _setsRepsController = TextEditingController();
  final TextEditingController _videoUrlController = TextEditingController();
  late QuillController _descriptionController;
  late QuillController _contentController;

  File? _selectedImage;
  String?
  _selectedType; // article, tip, infographic, guide, reference, exercise
  String? _selectedCategory; // Diet, Monitoring, Lifestyle, Medical, Cultural
  bool _isActive = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    // Initialize Quill controllers
    String? descriptionDelta;
    String? contentDelta;

    // If editing, populate fields
    if (widget.existingResource != null) {
      _titleController.text = widget.existingResource!['title'] ?? '';
      // Try both camelCase (from API) and underscore (legacy) field names
      descriptionDelta =
          widget.existingResource!['descriptionDelta'] ??
          widget.existingResource!['description_delta'];
      contentDelta =
          widget.existingResource!['contentDelta'] ??
          widget.existingResource!['content_delta'];
      _selectedType =
          widget.existingResource!['type'] ?? widget.defaultType ?? 'article';
      _selectedCategory = widget.existingResource!['category'] ?? 'Diet';
      _setsRepsController.text =
          widget.existingResource!['setsReps'] ??
          widget.existingResource!['sets_reps'] ??
          '';
      _videoUrlController.text =
          widget.existingResource!['videoUrl'] ??
          widget.existingResource!['video_url'] ??
          '';
      // Convert isActive from int (0/1) or bool to bool
      final isActiveValue =
          widget.existingResource!['isActive'] ??
          widget.existingResource!['is_active'];
      if (isActiveValue != null) {
        _isActive = isActiveValue is bool
            ? isActiveValue
            : (isActiveValue == 1 || isActiveValue == true);
      } else {
        _isActive = true;
      }
    } else {
      // Default values for new resource
      _selectedType = widget.defaultType ?? 'article';
      // Set appropriate default category based on type
      if (_selectedType == 'exercise') {
        _selectedCategory = 'Full Body';
      } else {
        _selectedCategory = 'Diet';
      }
    }

    // Initialize Quill controllers with existing content or empty
    _descriptionController = QuillController.basic();
    _contentController = QuillController.basic();

    if (descriptionDelta != null && descriptionDelta.isNotEmpty) {
      try {
        _descriptionController.document = Document.fromJson(
          jsonDecode(descriptionDelta),
        );
      } catch (e) {
        // If delta is invalid, try to load as plain text
        final plainText = widget.existingResource!['description'] ?? '';
        if (plainText.isNotEmpty) {
          _descriptionController.document = Document()..insert(0, plainText);
        }
      }
    }

    if (contentDelta != null && contentDelta.isNotEmpty) {
      try {
        _contentController.document = Document.fromJson(
          jsonDecode(contentDelta),
        );
      } catch (e) {
        // If delta is invalid, try to load as plain text
        final plainText = widget.existingResource!['content'] ?? '';
        if (plainText.isNotEmpty) {
          _contentController.document = Document()..insert(0, plainText);
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _setsRepsController.dispose();
    _videoUrlController.dispose();
    _descriptionController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
        });
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(context, 'Error picking image: $e');
      }
    }
  }

  Future<void> _saveResource() async {
    // Validation
    if (_titleController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Title is required');
      return;
    }

    if (_selectedType == null) {
      CustomDialogs.showErrorSnackBar(context, 'Please select a type');
      return;
    }

    if (_selectedCategory == null) {
      CustomDialogs.showErrorSnackBar(context, 'Please select a category');
      return;
    }

    final descriptionText = _descriptionController.document
        .toPlainText()
        .trim();
    final contentText = _contentController.document.toPlainText().trim();

    if (descriptionText.isEmpty && contentText.isEmpty) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Description or content is required',
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Upload image first if one is selected
      String? imageUrl;
      if (_selectedImage != null) {
        try {
          imageUrl = await ApiService.uploadNutritionalResourceImage(
            nutritionistId: widget.nutritionistId,
            imageFile: _selectedImage!,
          );
        } catch (e) {
          if (!mounted) return;
          setState(() => _isSaving = false);
          CustomDialogs.showErrorSnackBar(
            context,
            'Failed to upload image: $e',
          );
          return;
        }
      }

      if (widget.existingResource != null) {
        // Update existing resource
        // Convert Quill documents to JSON and plain text
        final descriptionDelta = jsonEncode(
          _descriptionController.document.toDelta().toJson(),
        );
        final contentDelta = jsonEncode(
          _contentController.document.toDelta().toJson(),
        );
        final descriptionPlain = descriptionText.isEmpty
            ? null
            : descriptionText;
        final contentPlain = contentText.isEmpty ? null : contentText;

        // If new image was uploaded, use it; otherwise keep existing image URL
        String? finalImageUrl;
        if (imageUrl != null && imageUrl.isNotEmpty) {
          finalImageUrl = imageUrl;
        } else {
          // Keep existing image if no new one was selected
          final existingImageUrl =
              widget.existingResource!['imageUrl'] ??
              widget.existingResource!['image_url'] ??
              widget.existingResource!['image'];
          if (existingImageUrl != null &&
              existingImageUrl.toString().isNotEmpty) {
            finalImageUrl = existingImageUrl.toString();
          }
        }

        await ApiService.updateNutritionalResource(
          resourceId: widget.existingResource!['id'] as int,
          title: _titleController.text.trim(),
          type: _selectedType!,
          description: descriptionPlain,
          descriptionDelta: descriptionDelta,
          content: contentPlain,
          contentDelta: contentDelta,
          category: _selectedCategory!,
          imageUrl: finalImageUrl,
          setsReps: _setsRepsController.text.trim().isNotEmpty
              ? _setsRepsController.text.trim()
              : null,
          videoUrl: _videoUrlController.text.trim().isNotEmpty
              ? _videoUrlController.text.trim()
              : null,
          isActive: _isActive,
        );
      } else {
        // Convert Quill documents to JSON and plain text
        final descriptionDelta = jsonEncode(
          _descriptionController.document.toDelta().toJson(),
        );
        final contentDelta = jsonEncode(
          _contentController.document.toDelta().toJson(),
        );
        final descriptionPlain = descriptionText.isEmpty
            ? null
            : descriptionText;
        final contentPlain = contentText.isEmpty ? null : contentText;

        // Create new resource
        await ApiService.createNutritionalResource(
          nutritionistId: widget.nutritionistId,
          title: _titleController.text.trim(),
          type: _selectedType!,
          description: descriptionPlain,
          descriptionDelta: descriptionDelta,
          content: contentPlain,
          setsReps: _setsRepsController.text.trim().isNotEmpty
              ? _setsRepsController.text.trim()
              : null,
          videoUrl: _videoUrlController.text.trim().isNotEmpty
              ? _videoUrlController.text.trim()
              : null,
          contentDelta: contentDelta,
          category: _selectedCategory!,
          imageUrl: (imageUrl != null && imageUrl.isNotEmpty) ? imageUrl : null,
          isActive: _isActive,
        );
      }

      if (!mounted) return;
      setState(() => _isSaving = false);

      CustomDialogs.showSuccessSnackBar(
        context,
        widget.existingResource != null
            ? 'Resource updated successfully'
            : 'Resource created successfully',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      CustomDialogs.showErrorSnackBar(context, 'Failed to save resource: $e');
    }
  }

  String _getPageTitle() {
    final isExercise =
        _selectedType == 'exercise' ||
        widget.defaultType == 'exercise' ||
        (widget.existingResource != null &&
            widget.existingResource!['type'] == 'exercise');

    if (widget.existingResource != null) {
      return isExercise ? 'Edit Exercise' : 'Edit Resource';
    } else {
      return isExercise ? 'New Exercise' : 'New Resource';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: Text(
          _getPageTitle(),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onPressed: _isSaving ? null : _saveResource,
            child: _isSaving
                ? const CupertinoActivityIndicator()
                : const Text(
                    'Save',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF007AFF),
                      decoration: TextDecoration.none,
                    ),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: CupertinoScrollbar(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Photo Upload (first)
                _buildPhotoUploadCard(),
                const SizedBox(height: 24),

                // Title
                _buildLabeledField(
                  label: 'Title *',
                  child: CupertinoTextField(
                    controller: _titleController,
                    placeholder: 'Enter resource title',
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: _cupertinoFieldDecoration(),
                  ),
                ),
                const SizedBox(height: 24),

                // Type Selection
                _buildLabeledField(
                  label: 'Type *',
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _SelectionChip(
                          label: 'Article',
                          isSelected: _selectedType == 'article',
                          onTap: () {
                            setState(() {
                              final wasExercise = _selectedType == 'exercise';
                              _selectedType = 'article';
                              // Reset category to resource default if switching from exercise
                              if (wasExercise) {
                                _selectedCategory = 'Diet';
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _SelectionChip(
                          label: 'Tip',
                          isSelected: _selectedType == 'tip',
                          onTap: () {
                            setState(() {
                              final wasExercise = _selectedType == 'exercise';
                              _selectedType = 'tip';
                              if (wasExercise) {
                                _selectedCategory = 'Diet';
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _SelectionChip(
                          label: 'Infographic',
                          isSelected: _selectedType == 'infographic',
                          onTap: () {
                            setState(() {
                              final wasExercise = _selectedType == 'exercise';
                              _selectedType = 'infographic';
                              if (wasExercise) {
                                _selectedCategory = 'Diet';
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _SelectionChip(
                          label: 'Guide',
                          isSelected: _selectedType == 'guide',
                          onTap: () {
                            setState(() {
                              final wasExercise = _selectedType == 'exercise';
                              _selectedType = 'guide';
                              if (wasExercise) {
                                _selectedCategory = 'Diet';
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _SelectionChip(
                          label: 'Reference',
                          isSelected: _selectedType == 'reference',
                          onTap: () {
                            setState(() {
                              final wasExercise = _selectedType == 'exercise';
                              _selectedType = 'reference';
                              if (wasExercise) {
                                _selectedCategory = 'Diet';
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _SelectionChip(
                          label: 'Exercise',
                          isSelected: _selectedType == 'exercise',
                          onTap: () {
                            setState(() {
                              final wasExercise = _selectedType == 'exercise';
                              _selectedType = 'exercise';
                              // Reset category to exercise default if switching from non-exercise
                              if (!wasExercise) {
                                _selectedCategory = 'Full Body';
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Category Selection - different categories for exercises
                _buildLabeledField(
                  label: 'Category *',
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _selectedType == 'exercise'
                          ? [
                              // Exercise-specific categories
                              _SelectionChip(
                                label: 'Upper Body',
                                isSelected: _selectedCategory == 'Upper Body',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Upper Body';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Lower Body',
                                isSelected: _selectedCategory == 'Lower Body',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Lower Body';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Core',
                                isSelected: _selectedCategory == 'Core',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Core';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Cardio',
                                isSelected: _selectedCategory == 'Cardio',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Cardio';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Flexibility',
                                isSelected: _selectedCategory == 'Flexibility',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Flexibility';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Balance',
                                isSelected: _selectedCategory == 'Balance',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Balance';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Full Body',
                                isSelected: _selectedCategory == 'Full Body',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Full Body';
                                  });
                                },
                              ),
                            ]
                          : [
                              // Resource categories (non-exercise)
                              _SelectionChip(
                                label: 'Diet',
                                isSelected: _selectedCategory == 'Diet',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Diet';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Monitoring',
                                isSelected: _selectedCategory == 'Monitoring',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Monitoring';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Lifestyle',
                                isSelected: _selectedCategory == 'Lifestyle',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Lifestyle';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Medical',
                                isSelected: _selectedCategory == 'Medical',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Medical';
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              _SelectionChip(
                                label: 'Cultural',
                                isSelected: _selectedCategory == 'Cultural',
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = 'Cultural';
                                  });
                                },
                              ),
                            ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Sets/Reps (only for exercises)
                if (_selectedType == 'exercise') ...[
                  _buildLabeledField(
                    label: 'Sets & Repetitions',
                    child: CupertinoTextField(
                      controller: _setsRepsController,
                      placeholder: 'e.g., 2-3 sets × 10-15 reps',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Video URL (only for exercises)
                if (_selectedType == 'exercise') ...[
                  _buildLabeledField(
                    label: 'Video Link (Optional)',
                    child: CupertinoTextField(
                      controller: _videoUrlController,
                      placeholder: 'YouTube or other video URL',
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      keyboardType: TextInputType.url,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Description
                _buildLabeledField(
                  label: 'Description',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildRichTextToolbar(_descriptionController),
                      const SizedBox(height: 8),
                      Container(
                        decoration: _cupertinoFieldDecoration(),
                        constraints: const BoxConstraints(minHeight: 120),
                        child: QuillEditor.basic(
                          controller: _descriptionController,
                          config: const QuillEditorConfig(
                            placeholder:
                                'Enter description (for articles/infographics)',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Content (for tips)
                _buildLabeledField(
                  label: 'Content',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildRichTextToolbar(_contentController),
                      const SizedBox(height: 8),
                      Container(
                        decoration: _cupertinoFieldDecoration(),
                        constraints: const BoxConstraints(minHeight: 120),
                        child: QuillEditor.basic(
                          controller: _contentController,
                          config: const QuillEditorConfig(
                            placeholder: 'Enter content (for tips)',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Active Toggle
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Active',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1C1C1E),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    CupertinoSwitch(
                      value: _isActive,
                      onChanged: (value) {
                        setState(() {
                          _isActive = value;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoUploadCard() {
    final hasImage = _selectedImage != null;
    // Get existing image URL when editing
    String? existingImageUrl;
    if (widget.existingResource != null && _selectedImage == null) {
      existingImageUrl =
          widget.existingResource!['imageUrl'] ??
          widget.existingResource!['image_url'] ??
          widget.existingResource!['image'];
    }

    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFD1D1D6),
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selectedImage != null)
              FutureBuilder<ImageInfo>(
                future: _getImageInfo(_selectedImage!),
                builder: (context, snapshot) {
                  if (snapshot.hasData) {
                    final imageInfo = snapshot.data!;
                    final imageWidth = imageInfo.image.width.toDouble();
                    final imageHeight = imageInfo.image.height.toDouble();
                    final aspectRatio = imageWidth / imageHeight;

                    return ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: AspectRatio(
                        aspectRatio: aspectRatio,
                        child: Image.file(_selectedImage!, fit: BoxFit.contain),
                      ),
                    );
                  } else {
                    return const Center(child: CupertinoActivityIndicator());
                  }
                },
              )
            else if (existingImageUrl != null &&
                existingImageUrl.toString().isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: CachedNetworkImage(
                  imageUrl: existingImageUrl.toString(),
                  fit: BoxFit.contain,
                  placeholder: (context, url) =>
                      const Center(child: CupertinoActivityIndicator()),
                  errorWidget: (context, url, error) => const CircleAvatar(
                    radius: 32,
                    backgroundColor: Color(0xFFE5F0FF),
                    child: Icon(
                      CupertinoIcons.photo_on_rectangle,
                      size: 30,
                      color: CupertinoColors.activeBlue,
                    ),
                  ),
                ),
              )
            else
              const CircleAvatar(
                radius: 32,
                backgroundColor: Color(0xFFE5F0FF),
                child: Icon(
                  CupertinoIcons.photo_on_rectangle,
                  size: 30,
                  color: CupertinoColors.activeBlue,
                ),
              ),
            const SizedBox(height: 16),
            const Text(
              'Upload Photo',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1C1C1E),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasImage
                  ? 'Tap to change photo'
                  : 'Add a photo for this resource',
              style: const TextStyle(fontSize: 14, color: Color(0xFF8E8E93)),
            ),
          ],
        ),
      ),
    );
  }

  Future<ImageInfo> _getImageInfo(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return ImageInfo(image: frame.image, scale: 1.0);
  }

  Widget _buildLabeledField({
    required String label,
    String? subtitle,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Color(0xFF8E8E93),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: Color(0xFF8E8E93)),
          ),
        ],
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  BoxDecoration _cupertinoFieldDecoration() {
    return BoxDecoration(
      color: const Color(0xFFF9FAFB),
      borderRadius: BorderRadius.circular(6), // Even less rounded for true iOS
      border: Border.all(
        color: const Color(
          0xFFE5E5EA,
        ).withValues(alpha: 0.3), // Very subtle border (iOS default)
        width: 0.5, // Thin border
      ),
    );
  }

  Widget _buildRichTextToolbar(QuillController controller) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      constraints: const BoxConstraints(
        minHeight: 44,
      ), // iOS minimum touch target
      child: QuillSimpleToolbar(
        controller: controller,
        config: const QuillSimpleToolbarConfig(
          // Single row, not multiple rows
          multiRowsDisplay: false,
          showDividers: false,

          // ✅ Essential formatting (keep these)
          showBoldButton: true,
          showItalicButton: true,
          showUnderLineButton: true,
          showListBullets: true,
          showListNumbers: true,
          showLink: true,
          showClearFormat: true,

          // 🟡 Optional (text color - limited)
          showColorButton: true,
          showBackgroundColorButton: false, // Remove highlight
          // ❌ Remove desktop-level features
          showFontFamily: false,
          showFontSize: false,
          showSubscript: false,
          showSuperscript: false,
          showCodeBlock: false,
          showInlineCode: false,
          showAlignmentButtons: false,
          showLeftAlignment: false,
          showCenterAlignment: false,
          showRightAlignment: false,
          showJustifyAlignment: false,
          showListCheck: false, // Checkbox lists
          showSearchButton: false,
          showStrikeThrough: false,
          showHeaderStyle: false,
          showIndent: false,
          showQuote: false,
          showUndo: false,
          showRedo: false,
          showDirection: false,
        ),
      ),
    );
  }
}

// Selection chip widget matching the app's filter chip style
class _SelectionChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _SelectionChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF007AFF) : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF007AFF)
                : const Color(0xFFE5E5EA),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? Colors.white : const Color(0xFF8E8E93),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}
