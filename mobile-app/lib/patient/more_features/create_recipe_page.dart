import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../config/api.dart';
import '../../services/api_service.dart';
import '../../widgets/ios_back_button.dart';
import '../../widgets/custom_dialogs.dart';

class CreateRecipePage extends StatefulWidget {
  final int patientId;
  final Map<String, dynamic>? recipeToEdit; // Recipe data when editing

  const CreateRecipePage({
    super.key,
    required this.patientId,
    this.recipeToEdit,
  });

  @override
  State<CreateRecipePage> createState() => _CreateRecipePageState();
}

class _CreateRecipePageState extends State<CreateRecipePage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _prepTimeController = TextEditingController();
  final TextEditingController _servingsController = TextEditingController();
  final TextEditingController _instructionsController = TextEditingController();
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _proteinController = TextEditingController();
  final TextEditingController _carbsController = TextEditingController();
  final TextEditingController _fatController = TextEditingController();

  final List<_IngredientRowData> _ingredients = [_IngredientRowData()];
  final List<String> _optionalToppings = [];
  final Map<int, TextEditingController> _toppingControllers = {};

  bool _isSaving = false;
  final ImagePicker _imagePicker = ImagePicker();
  File? _selectedImage;
  String? _selectedMealType; // Breakfast, Lunch, Dinner, Snack, Dessert
  String? _existingPhotoUrl; // For edit mode

  @override
  void initState() {
    super.initState();
    if (widget.recipeToEdit != null) {
      _loadRecipeData();
    }
  }

  void _loadRecipeData() {
    final recipe = widget.recipeToEdit!;
    _nameController.text = recipe['title'] ?? '';
    _prepTimeController.text = recipe['prep_time_minutes']?.toString() ?? '';
    _servingsController.text = recipe['servings']?.toString() ?? '';
    _instructionsController.text = recipe['instructions'] ?? '';
    _caloriesController.text = recipe['calories_kcal']?.toString() ?? '';
    _proteinController.text = recipe['protein_g']?.toString() ?? '';
    _carbsController.text = recipe['carbs_g']?.toString() ?? '';
    _fatController.text = recipe['fat_g']?.toString() ?? '';
    _selectedMealType = recipe['meal_type'];
    _existingPhotoUrl = recipe['photo_url'];

    // Load ingredients
    final ingredients = recipe['ingredients'] as List<dynamic>? ?? [];
    _ingredients.clear();
    _optionalToppings.clear();
    if (ingredients.isEmpty) {
      _ingredients.add(_IngredientRowData());
    } else {
      for (var ing in ingredients) {
        final isOptional =
            ing['is_optional'] == true || ing['is_optional'] == 1;
        if (isOptional) {
          _optionalToppings.add(ing['name'] ?? '');
        } else {
          final row = _IngredientRowData();
          row.nameController.text = ing['name'] ?? '';
          row.amountController.text = ing['amount'] ?? '';
          row.unitController.text = ing['unit'] ?? '';
          _ingredients.add(row);
        }
      }
      if (_ingredients.isEmpty) {
        _ingredients.add(_IngredientRowData());
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _nameController.dispose();
    _prepTimeController.dispose();
    _servingsController.dispose();
    _instructionsController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    for (final ing in _ingredients) {
      ing.dispose();
    }
    for (final controller in _toppingControllers.values) {
      controller.dispose();
    }
    _toppingControllers.clear();
    super.dispose();
  }

  Future<void> _onSave() async {
    if (_nameController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter a recipe name.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Upload image first if one is selected
      String? photoUrl;
      if (_selectedImage != null) {
        try {
          photoUrl = await ApiService.uploadRecipeImage(
            patientId: widget.patientId,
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

      int? prepMinutes;
      if (_prepTimeController.text.trim().isNotEmpty) {
        // Extract number from text like "15 min" or "15 minutes" or just "15"
        final prepText = _prepTimeController.text
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[^0-9]'), '');
        prepMinutes = int.tryParse(prepText);
      }
      int? servings;
      if (_servingsController.text.trim().isNotEmpty) {
        servings = int.tryParse(_servingsController.text.trim());
      }
      int? calories;
      if (_caloriesController.text.trim().isNotEmpty) {
        // Extract number from text like "350 kcal" or "350kcal" or just "350"
        final caloriesText = _caloriesController.text
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[^0-9]'), '');
        calories = int.tryParse(caloriesText);
      }
      int? protein;
      if (_proteinController.text.trim().isNotEmpty) {
        protein = int.tryParse(
          _proteinController.text.trim().replaceAll('g', ''),
        );
      }
      int? carbs;
      if (_carbsController.text.trim().isNotEmpty) {
        carbs = int.tryParse(_carbsController.text.trim().replaceAll('g', ''));
      }
      int? fat;
      if (_fatController.text.trim().isNotEmpty) {
        fat = int.tryParse(_fatController.text.trim().replaceAll('g', ''));
      }

      final ingredients = _ingredients
          .where((ing) => ing.nameController.text.trim().isNotEmpty)
          .map((ing) {
            // Parse amount and unit from combined field
            final amountText = ing.amountController.text.trim();
            final parsed = _parseAmountAndUnit(amountText);

            return {
              'name': ing.nameController.text.trim(),
              'amount': parsed['amount'] ?? amountText,
              'unit': parsed['unit'] ?? ing.unitController.text.trim(),
              'is_optional': false,
            };
          })
          .toList();

      // Add optional toppings as ingredients with is_optional = true
      for (var topping in _optionalToppings) {
        if (topping.trim().isNotEmpty) {
          ingredients.add({
            'name': topping.trim(),
            'amount': '',
            'unit': '',
            'is_optional': true,
          });
        }
      }

      if (widget.recipeToEdit != null) {
        // Update existing recipe
        await ApiService.updatePatientRecipe(
          patientId: widget.patientId,
          recipeId: widget.recipeToEdit!['id'],
          title: _nameController.text.trim(),
          photoUrl: photoUrl ?? _existingPhotoUrl,
          mealType: _selectedMealType,
          prepTimeMinutes: prepMinutes,
          servings: servings,
          instructions: _instructionsController.text.trim().isEmpty
              ? null
              : _instructionsController.text.trim(),
          calories: calories,
          protein: protein,
          carbs: carbs,
          fat: fat,
          ingredients: ingredients,
        );
      } else {
        // Create new recipe
        await ApiService.createPatientRecipe(
          patientId: widget.patientId,
          title: _nameController.text.trim(),
          photoUrl: photoUrl,
          mealType: _selectedMealType,
          prepTimeMinutes: prepMinutes,
          servings: servings,
          instructions: _instructionsController.text.trim().isEmpty
              ? null
              : _instructionsController.text.trim(),
          calories: calories,
          protein: protein,
          carbs: carbs,
          fat: fat,
          ingredients: ingredients,
        );
      }

      if (!mounted) return;
      setState(() => _isSaving = false);

      CustomDialogs.showSuccessSnackBar(
        context,
        widget.recipeToEdit != null
            ? 'Recipe updated successfully.'
            : 'Recipe saved successfully.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      CustomDialogs.showErrorSnackBar(context, 'Failed to save recipe: $e');
    }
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
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(context, 'Error picking image: $e');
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
        centerTitle: true,
        title: Text(
          widget.recipeToEdit != null ? 'Edit Recipe' : 'New Recipe',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
          ),
        ),
      ),
      body: SafeArea(
        child: CupertinoScrollbar(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPhotoUploadCard(),
                const SizedBox(height: 24),
                _buildLabeledField(
                  label: 'Recipe Name',
                  child: CupertinoTextField(
                    controller: _nameController,
                    placeholder: 'e.g., Summer Quinoa Salad',
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: _cupertinoFieldDecoration(),
                  ),
                ),
                const SizedBox(height: 24),
                _buildLabeledField(
                  label: 'Meal Type',
                  child: _buildMealTypeSelector(),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _buildLabeledField(
                        label: 'Prep/Cook Time',
                        child: CupertinoTextField(
                          controller: _prepTimeController,
                          keyboardType: TextInputType.number,
                          placeholder: 'e.g., 15 min',
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: _cupertinoFieldDecoration(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildLabeledField(
                        label: 'No. of Servings',
                        child: CupertinoTextField(
                          controller: _servingsController,
                          keyboardType: TextInputType.number,
                          placeholder: 'e.g., 4',
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: _cupertinoFieldDecoration(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'Nutritional Information (per serving)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildLabeledField(
                        label: 'Calories (kcal)',
                        child: CupertinoTextField(
                          controller: _caloriesController,
                          keyboardType: TextInputType.number,
                          placeholder: 'e.g., 220kcal',
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: _cupertinoFieldDecoration(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildLabeledField(
                        label: 'Protein (g)',
                        child: CupertinoTextField(
                          controller: _proteinController,
                          keyboardType: TextInputType.number,
                          placeholder: 'e.g., 8g',
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: _cupertinoFieldDecoration(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildLabeledField(
                        label: 'Carbs (g)',
                        child: CupertinoTextField(
                          controller: _carbsController,
                          keyboardType: TextInputType.number,
                          placeholder: 'e.g., 39g',
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: _cupertinoFieldDecoration(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildLabeledField(
                        label: 'Fat (g)',
                        child: CupertinoTextField(
                          controller: _fatController,
                          keyboardType: TextInputType.number,
                          placeholder: 'e.g., 4g',
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: _cupertinoFieldDecoration(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'Ingredients',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 12),
                _buildIngredientsList(),
                const SizedBox(height: 24),
                const Text(
                  'Optional Toppings',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 12),
                _buildOptionalToppingsList(),
                const SizedBox(height: 24),
                _buildLabeledField(
                  label: 'Instructions',
                  child: CupertinoTextField(
                    controller: _instructionsController,
                    placeholder: 'Enter each step on a new line…',
                    maxLines: 6,
                    minLines: 4,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: _cupertinoFieldDecoration(),
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton.filled(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    borderRadius: BorderRadius.circular(26),
                    onPressed: _isSaving ? null : _onSave,
                    child: _isSaving
                        ? const CupertinoActivityIndicator()
                        : Text(
                            widget.recipeToEdit != null
                                ? 'Update Recipe'
                                : 'Save Recipe',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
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

  String _getImageUrl(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) {
      return '';
    }
    if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
      return photoUrl;
    }
    return '${ApiConfig.baseUrl}/uploads/recipe_images/$photoUrl';
  }

  Future<ImageInfo> _getImageInfo(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return ImageInfo(image: frame.image, scale: 1.0);
  }

  Widget _buildPhotoUploadCard() {
    final hasImage = _selectedImage != null || _existingPhotoUrl != null;
    final imageUrl = _existingPhotoUrl != null
        ? _getImageUrl(_existingPhotoUrl)
        : '';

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
            else if (imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) =>
                        const Center(child: CupertinoActivityIndicator()),
                    errorWidget: (context, url, error) => const Center(
                      child: Icon(
                        CupertinoIcons.photo,
                        size: 48,
                        color: Color(0xFF8E8E93),
                      ),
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
              hasImage ? 'Tap to change photo' : 'Add a photo of your recipe',
              style: const TextStyle(fontSize: 14, color: Color(0xFF8E8E93)),
            ),
          ],
        ),
      ),
    );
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
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
    );
  }

  Widget _buildIngredientsList() {
    return Column(
      children: [
        ..._ingredients.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                // Amount field (left) - e.g., "1", "2", "60ml", "130g", "1 tbsp"
                Expanded(
                  flex: 2,
                  child: CupertinoTextField(
                    controller: data.amountController,
                    keyboardType: TextInputType.text,
                    placeholder: '1',
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: _cupertinoFieldDecoration(),
                    onChanged: (value) {
                      // Auto-parse to populate hidden unit field for storage, but keep display as-is
                      final parsed = _parseAmountAndUnit(value);
                      if (parsed['unit'] != null &&
                          parsed['unit']!.isNotEmpty) {
                        data.unitController.text = parsed['unit']!;
                      }
                      // Don't modify the amountController - let user type freely
                    },
                  ),
                ),
                const SizedBox(width: 12),
                // Ingredient name field (right) - e.g., "medium sweet potato", "eggs"
                Expanded(
                  flex: 5,
                  child: CupertinoTextField(
                    controller: data.nameController,
                    placeholder: 'medium sweet potato',
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: _cupertinoFieldDecoration(),
                  ),
                ),
                // Keep unit field hidden but still used for storage
                SizedBox(
                  width: 0,
                  height: 0,
                  child: CupertinoTextField(controller: data.unitController),
                ),
                const SizedBox(width: 4),
                if (_ingredients.length > 1)
                  CupertinoButton(
                    padding: const EdgeInsets.all(4),
                    onPressed: () {
                      setState(() {
                        final removed = _ingredients.removeAt(index);
                        removed.dispose();
                      });
                    },
                    minimumSize: Size(30, 30),
                    child: const Icon(
                      CupertinoIcons.minus_circle_fill,
                      size: 20,
                      color: CupertinoColors.systemRed,
                    ),
                  ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 10),
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(14),
            onPressed: () {
              setState(() {
                _ingredients.add(_IngredientRowData());
              });
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(
                  CupertinoIcons.plus_circle,
                  size: 18,
                  color: CupertinoColors.activeBlue,
                ),
                SizedBox(width: 6),
                Text(
                  'Add Ingredient',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: CupertinoColors.activeBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionalToppingsList() {
    return Column(
      children: [
        ..._optionalToppings.asMap().entries.map((entry) {
          final index = entry.key;
          if (!_toppingControllers.containsKey(index)) {
            _toppingControllers[index] = TextEditingController(
              text: _optionalToppings[index],
            );
          }
          final controller = _toppingControllers[index]!;

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: CupertinoTextField(
                    controller: controller,
                    placeholder: 'e.g., Sriracha, Spring onions',
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: _cupertinoFieldDecoration(),
                    onChanged: (value) {
                      _optionalToppings[index] = value;
                    },
                  ),
                ),
                const SizedBox(width: 4),
                if (_optionalToppings.isNotEmpty)
                  CupertinoButton(
                    padding: const EdgeInsets.all(4),
                    onPressed: () {
                      setState(() {
                        _toppingControllers[index]?.dispose();
                        _toppingControllers.remove(index);
                        _optionalToppings.removeAt(index);
                        // Update indices for controllers after removed index
                        final keysToUpdate =
                            _toppingControllers.keys
                                .where((k) => k > index)
                                .toList()
                              ..sort();
                        for (var oldKey in keysToUpdate) {
                          final controller = _toppingControllers.remove(
                            oldKey,
                          )!;
                          _toppingControllers[oldKey - 1] = controller;
                        }
                      });
                    },
                    minimumSize: const Size(30, 30),
                    child: const Icon(
                      CupertinoIcons.minus_circle_fill,
                      size: 20,
                      color: CupertinoColors.systemRed,
                    ),
                  ),
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 10),
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(14),
            onPressed: () {
              setState(() {
                final newIndex = _optionalToppings.length;
                _optionalToppings.add('');
                _toppingControllers[newIndex] = TextEditingController();
              });
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  CupertinoIcons.plus_circle,
                  size: 18,
                  color: CupertinoColors.activeBlue,
                ),
                SizedBox(width: 6),
                Text(
                  'Add Optional Topping',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: CupertinoColors.activeBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMealTypeSelector() {
    const mealTypes = [
      'Breakfast',
      'Lunch',
      'Dinner',
      'Snack',
      'Dessert',
      'Drinks',
    ];

    return Container(
      decoration: _cupertinoFieldDecoration(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () {
          showCupertinoModalPopup(
            context: context,
            builder: (context) => CupertinoActionSheet(
              title: const Text('Select Meal Type'),
              actions: mealTypes.map((type) {
                return CupertinoActionSheetAction(
                  onPressed: () {
                    setState(() {
                      _selectedMealType = type;
                    });
                    Navigator.pop(context);
                  },
                  child: Text(type),
                );
              }).toList(),
              cancelButton: CupertinoActionSheetAction(
                onPressed: () => Navigator.pop(context),
                isDefaultAction: true,
                child: const Text('Cancel'),
              ),
            ),
          );
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _selectedMealType ?? 'Select meal type',
              style: TextStyle(
                fontSize: 16,
                color: _selectedMealType != null
                    ? const Color(0xFF1C1C1E)
                    : const Color(0xFF8E8E93),
              ),
            ),
            const Icon(
              CupertinoIcons.chevron_down,
              size: 16,
              color: Color(0xFFC7C7CC),
            ),
          ],
        ),
      ),
    );
  }

  // Helper function to parse "100g" or "1 cup" format into amount and unit
  Map<String, String> _parseAmountAndUnit(String input) {
    if (input.isEmpty) return {'amount': '', 'unit': ''};

    // Remove extra spaces
    final trimmed = input.trim();

    // Common unit patterns (g, kg, ml, l, cup, cups, tsp, tbsp, oz, lb, etc.)
    final unitPattern =
        r'\s*(g|kg|ml|l|cup|cups|tsp|tbsp|tablespoon|tablespoons|teaspoon|teaspoons|oz|ounce|ounces|lb|pound|pounds|piece|pieces|slice|slices|clove|cloves|bunch|bunches|head|heads|can|cans|package|packages)\s*$';
    final regex = RegExp(unitPattern, caseSensitive: false);

    final match = regex.firstMatch(trimmed);
    if (match != null) {
      final unit = match.group(1)?.toLowerCase() ?? '';
      final amount = trimmed.substring(0, match.start).trim();

      // Normalize common units
      String normalizedUnit = unit;
      if (unit == 'cups') {
        normalizedUnit = 'cup';
      } else if (unit == 'tablespoons') {
        normalizedUnit = 'tbsp';
      } else if (unit == 'teaspoons') {
        normalizedUnit = 'tsp';
      } else if (unit == 'ounces') {
        normalizedUnit = 'oz';
      } else if (unit == 'pounds') {
        normalizedUnit = 'lb';
      } else if (unit == 'pieces') {
        normalizedUnit = 'piece';
      } else if (unit == 'slices') {
        normalizedUnit = 'slice';
      } else if (unit == 'cloves') {
        normalizedUnit = 'clove';
      } else if (unit == 'bunches') {
        normalizedUnit = 'bunch';
      } else if (unit == 'heads') {
        normalizedUnit = 'head';
      } else if (unit == 'cans') {
        normalizedUnit = 'can';
      } else if (unit == 'packages') {
        normalizedUnit = 'package';
      }

      return {'amount': amount, 'unit': normalizedUnit};
    }

    // If no unit found, check if it's just a number
    final numberOnly = double.tryParse(trimmed);
    if (numberOnly != null) {
      return {'amount': trimmed, 'unit': ''};
    }

    // Otherwise, return as-is (might be a description like "to taste")
    return {'amount': trimmed, 'unit': ''};
  }
}

class _IngredientRowData {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  final TextEditingController unitController = TextEditingController();

  void dispose() {
    nameController.dispose();
    amountController.dispose();
    unitController.dispose();
  }
}
