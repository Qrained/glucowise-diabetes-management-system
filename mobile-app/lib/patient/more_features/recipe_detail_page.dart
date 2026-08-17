import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';

import '../../config/api.dart';
import '../../services/api_service.dart';
import '../../widgets/ios_back_button.dart';
import '../../widgets/custom_dialogs.dart';
import '../../services/food_diary_sync.dart';
import '../../utils/swipeable_page_route.dart';
import 'create_recipe_page.dart';

Color _badgeColor(String value) {
  final v = value.toLowerCase();
  if (v == 'breakfast') return const Color(0xFF007AFF);
  if (v == 'lunch') return const Color(0xFF34C759);
  if (v == 'dinner') return const Color(0xFFFF9500);
  if (v == 'snack') return const Color(0xFFFF2D55);
  if (v == 'dessert') return const Color(0xFFAF52DE);
  return const Color(0xFF6E6E73);
}

String _capitalizeTitle(String? title) {
  if (title == null || title.isEmpty) return '';
  return title
      .split(' ')
      .map(
        (word) => word.isEmpty
            ? ''
            : word[0].toUpperCase() + word.substring(1).toLowerCase(),
      )
      .join(' ');
}

enum RecipeDetailMode { library, tracking }

class RecipeDetailPage extends StatefulWidget {
  final int? patientId;
  final int recipeId;
  final RecipeDetailMode mode;
  final int? diaryEntryId;
  final double? diaryServings;
  final int? nutritionistId;

  const RecipeDetailPage({
    super.key,
    this.patientId,
    required this.recipeId,
    this.mode = RecipeDetailMode.library,
    this.diaryEntryId,
    this.diaryServings,
    this.nutritionistId,
  });

  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> {
  Map<String, dynamic>? _recipe;
  bool _isLoading = true;
  String? _error;
  Set<String> _checkedIngredients = {};
  Set<int> _completedSteps = {};
  int _currentServings = 1;
  int? _originalServings;
  double? _diaryServings;
  double? _savedDiaryServings;
  bool _isSavingDiaryServings = false;

  bool get _isViewingDiaryEntry =>
      widget.mode == RecipeDetailMode.tracking && widget.diaryEntryId != null;

  String _prefsKey(String suffix) {
    final userId = widget.patientId ?? widget.nutritionistId ?? 0;
    final userType = widget.patientId != null ? 'patient' : 'nutritionist';
    final scope = widget.mode == RecipeDetailMode.tracking
        ? 'tracking_${userType}_$userId'
        : 'library_${userType}_$userId';
    return '${scope}_recipe_${widget.recipeId}_$suffix';
  }

  void _updateDiaryServingsLocally(double newValue) {
    final double clamped = newValue.clamp(0.5, 20).toDouble();
    setState(() {
      _diaryServings = clamped;
    });
  }

  bool get _hasPendingDiaryChange {
    if (!_isViewingDiaryEntry) return false;
    final double current = _diaryServings ?? -1;
    final double saved = _savedDiaryServings ?? -1;
    return (current - saved).abs() > 0.0001;
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  // Get static nutrition value (for Recipe Details page - shows original recipe values)
  int _staticNutritionValue(dynamic value) {
    return _toDouble(value).round();
  }

  // Get scaled nutrition value (for Add to Diary - scales based on servings eaten)
  int _scaledNutritionValue(dynamic value, {double? overrideServings}) {
    if (overrideServings == null) {
      // If no override, return static value (for Recipe Details page)
      return _staticNutritionValue(value);
    }

    // For Add to Diary: Recipe nutritional values are stored as TOTAL for the recipe
    // Calculate: (base value / original servings) * servings eaten
    final base = _toDouble(value);
    final originalServings = _originalServings ?? 1;
    final perServing = base / originalServings;
    return (perServing * overrideServings).round();
  }

  String _formatServings(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }

  @override
  void initState() {
    super.initState();
    _diaryServings = widget.diaryServings;
    _savedDiaryServings = _diaryServings;
    _loadRecipe();
  }

  Future<void> _loadRecipe() async {
    try {
      // NOTE: Nutritionist recipes are no longer available.
      // Nutritionists now create meal plan templates instead.
      if (widget.nutritionistId != null) {
        throw Exception('Nutritionist recipes are no longer available. Nutritionists now create meal plan templates.');
      }
      final recipe = await ApiService.getPatientRecipe(
        widget.patientId!,
        widget.recipeId,
      );
      if (!mounted) return;

      // Get original servings from recipe
      final originalServings = recipe['servings'] as int? ?? 1;

      // Load checked ingredients, servings, and completed steps from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final recipeKey = _prefsKey('checked_ingredients');
      final servingsKey = _prefsKey('servings');
      final stepsKey = _prefsKey('completed_steps');

      final checkedList = prefs.getStringList(recipeKey) ?? [];
      final savedServings = prefs.getInt(servingsKey);
      final completedStepsList = prefs.getStringList(stepsKey) ?? [];

      setState(() {
        _recipe = recipe;
        _originalServings = originalServings;
        _currentServings = savedServings ?? originalServings;
        _checkedIngredients = checkedList.toSet();
        _completedSteps = completedStepsList.map((s) => int.parse(s)).toSet();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _getIngredientKey(Map<String, dynamic> ingredient) {
    // Use ingredient ID if available, otherwise create a composite key
    final id = ingredient['id'];
    if (id != null) {
      return 'ingredient_$id';
    }
    // Fallback: use name + amount + unit as key
    final name = ingredient['name'] ?? '';
    final amount = ingredient['amount'] ?? '';
    final unit = ingredient['unit'] ?? '';
    return '${name}_${amount}_$unit';
  }

  Future<void> _toggleIngredient(String ingredientKey) async {
    setState(() {
      if (_checkedIngredients.contains(ingredientKey)) {
        _checkedIngredients.remove(ingredientKey);
      } else {
        _checkedIngredients.add(ingredientKey);
      }
    });

    // Save to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final recipeKey = _prefsKey('checked_ingredients');
    await prefs.setStringList(recipeKey, _checkedIngredients.toList());
  }

  Future<void> _updateServings(int newServings) async {
    if (newServings < 1) return;

    setState(() {
      _currentServings = newServings;
    });

    // Save to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final servingsKey = _prefsKey('servings');
    await prefs.setInt(servingsKey, newServings);
  }

  String _scaleAmount(String? amount, String? unit) {
    final double servingsMultiplier =
        _isViewingDiaryEntry && _diaryServings != null
        ? _diaryServings!
        : _currentServings.toDouble();

    if (amount == null ||
        amount.isEmpty ||
        _originalServings == null ||
        _originalServings == 0) {
      return amount ?? '';
    }

    // Try to parse the amount as a number
    final amountNum = double.tryParse(amount);
    if (amountNum == null) {
      // If it's not a number, return as is
      return amount;
    }

    // Calculate scaled amount
    final scaleFactor = servingsMultiplier / (_originalServings ?? 1);
    final scaledAmount = amountNum * scaleFactor;

    // Format the result (remove trailing zeros if it's a whole number)
    if (scaledAmount == scaledAmount.roundToDouble()) {
      return scaledAmount.toInt().toString();
    } else {
      // Round to 1 decimal place
      return scaledAmount.toStringAsFixed(1);
    }
  }

  Future<void> _shareRecipeAsPdf() async {
    if (_recipe == null) return;

    try {
      // Show loading
      showCupertinoDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CupertinoActivityIndicator(radius: 20),
        ),
      );

      final pdf = pw.Document();
      final name = _recipe!['title'] ?? 'Recipe';
      final description = _recipe!['description'] ?? '';
      final ingredients = _recipe!['ingredients'] as List? ?? [];
      final instructions = _recipe!['instructions'] as String? ?? '';
      final prepTime = _recipe!['prep_time_minutes'];
      final servings = _recipe!['servings'];
      final calories = _recipe!['calories_kcal'] ?? 0;
      final carbs = _recipe!['carbs_g'] ?? 0;
      final protein = _recipe!['protein_g'] ?? 0;
      final fat = _recipe!['fat_g'] ?? 0;

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return [
              // Title
              pw.Header(
                level: 0,
                child: pw.Text(
                  _capitalizeTitle(name),
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 10),

              // Description
              if (description.isNotEmpty) ...[
                pw.Text(
                  description,
                  style: const pw.TextStyle(fontSize: 12),
                ),
                pw.SizedBox(height: 15),
              ],

              // Prep time and servings
              if (prepTime != null || servings != null) ...[
                pw.Row(
                  children: [
                    if (prepTime != null)
                      pw.Text(
                        '⏱ Prep Time: $prepTime min',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    if (prepTime != null && servings != null)
                      pw.SizedBox(width: 20),
                    if (servings != null)
                      pw.Text(
                        '👥 Servings: $servings',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                  ],
                ),
                pw.SizedBox(height: 15),
              ],

              // Nutrition info
              if (calories > 0) ...[
                pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Nutritional Information (per serving)',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                        children: [
                          pw.Text('🔥 $calories kcal'),
                          pw.Text('🥩 ${protein}g Protein'),
                          pw.Text('🌾 ${carbs}g Carbs'),
                          pw.Text('🥑 ${fat}g Fat'),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 20),
              ],

              // Ingredients
              if (ingredients.isNotEmpty) ...[
                pw.Header(
                  level: 1,
                  child: pw.Text(
                    'Ingredients',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 8),
                ...ingredients.map((ingredient) {
                  final ingredientName = ingredient['name'] ?? '';
                  final amount = ingredient['amount'] ?? '';
                  final unit = ingredient['unit'] ?? '';
                  final isOptional = ingredient['is_optional'] == true || ingredient['is_optional'] == 1;
                  final text = amount.isNotEmpty
                      ? '• $amount$unit $ingredientName'
                      : '• $ingredientName';
                  final displayText = isOptional ? '$text (optional)' : text;
                  return pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 4),
                    child: pw.Text(displayText, style: const pw.TextStyle(fontSize: 11)),
                  );
                }),
                pw.SizedBox(height: 20),
              ],

              // Instructions
              if (instructions.isNotEmpty) ...[
                pw.Header(
                  level: 1,
                  child: pw.Text(
                    'Instructions',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 8),
                ...instructions
                    .split('\n')
                    .where((s) => s.trim().isNotEmpty)
                    .map((s) => _cleanInstructionText(s))
                    .where((s) => s.isNotEmpty)
                    .toList()
                    .asMap()
                    .entries
                    .map((entry) {
                      final stepNumber = entry.key + 1;
                      final step = entry.value;
                      return pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 8),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              '$stepNumber. ',
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.Expanded(
                              child: pw.Text(step, style: const pw.TextStyle(fontSize: 11)),
                            ),
                          ],
                        ),
                      );
                    }),
                pw.SizedBox(height: 20),
              ],

              // Footer
              pw.Divider(),
              pw.SizedBox(height: 10),
              pw.Center(
                child: pw.Text(
                  'Shared from GlucoseWise 💚',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey600,
                  ),
                ),
              ),
            ];
          },
        ),
      );

      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      // Save and share PDF
      final output = await getTemporaryDirectory();
      final file = File('${output.path}/recipe_${name.replaceAll(' ', '_')}.pdf');
      await file.writeAsBytes(await pdf.save());

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: name,
          text: 'Check out this recipe from GlucoseWise!',
        ),
      );
    } catch (e) {
      // Close loading dialog if still open
      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        CustomDialogs.showErrorSnackBar(context, 'Failed to create PDF: $e');
      }
    }
  }

  String _getImageUrl(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) {
      return ''; // Return empty string for error handling
    }
    // If it's already a full URL, return as is
    if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
      return photoUrl;
    }
    // Otherwise construct from filename
    return '${ApiConfig.baseUrl}/uploads/recipe_images/$photoUrl';
  }

  bool _canEditRecipe() {
    // Only allow edit/delete if recipe belongs to current patient
    if (_recipe == null || widget.patientId == null) return false;
    final recipePatientId = _recipe!['patient_id'];
    return recipePatientId == widget.patientId;
  }

  void _showActionSheet() {
    final canEdit = _canEditRecipe();

    showCupertinoModalPopup(
      context: context,
      builder: (BuildContext context) => CupertinoActionSheet(
        actions: [
          if (canEdit)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(context).pop();
                _editRecipe();
              },
              child: const Text(
                'Edit Recipe',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF007AFF),
                ),
              ),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(context).pop();
              _shareRecipeAsPdf();
            },
            child: const Text(
              'Share as PDF',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w400,
                color: Color(0xFF007AFF),
              ),
            ),
          ),
          if (canEdit)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                Navigator.of(context).pop();
                _deleteRecipe();
              },
              child: const Text(
                'Delete Recipe',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFFFF3B30),
                ),
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          isDefaultAction: true,
          child: const Text(
            'Cancel',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF007AFF),
            ),
          ),
        ),
      ),
    );
  }

  void _editRecipe() {
    if (_recipe == null || widget.patientId == null) return;
    Navigator.of(context)
        .push(
          SwipeablePageRoute.create(
            builder: (context) => CreateRecipePage(
              patientId: widget.patientId!,
              recipeToEdit: _recipe,
            ),
          ),
        )
        .then((result) {
          // Reload recipe if it was updated
          if (result == true) {
            _loadRecipe();
          }
        });
  }

  Future<void> _deleteRecipe() async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete Recipe'),
        content: Text(
          'Are you sure you want to delete "${_recipe!['title']}"? This action cannot be undone.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && widget.patientId != null) {
      try {
        await ApiService.deletePatientRecipe(
          widget.patientId!,
          widget.recipeId,
        );
        if (!mounted) return;

        CustomDialogs.showSuccessSnackBar(
          context,
          'Recipe deleted successfully',
        );

        Navigator.of(context).pop(true); // Return true to indicate deletion
      } catch (e) {
        if (!mounted) return;
        CustomDialogs.showErrorSnackBar(context, 'Failed to delete recipe: $e');
      }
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
        title: const Text(
          'Recipe Details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            onPressed: _showActionSheet,
            child: const Icon(
              CupertinoIcons.ellipsis,
              color: Color(0xFF1C1C1E),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CupertinoActivityIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Error loading recipe',
                    style: TextStyle(color: Colors.red[700]),
                  ),
                  const SizedBox(height: 12),
                  CupertinoButton(
                    onPressed: _loadRecipe,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _recipe == null
          ? const Center(child: Text('Recipe not found'))
          : SingleChildScrollView(
              child: Builder(
                builder: (context) {
                  final mealTypeLabel =
                      (_recipe!['meal_type'] ?? _recipe!['badge'] ?? '')
                          .toString()
                          .trim();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Recipe Image
                      _buildRecipeImage(),
                      // Title
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _capitalizeTitle(_recipe!['title']),
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1C1C1E),
                              ),
                            ),
                            if (mealTypeLabel.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _badgeColor(
                                    mealTypeLabel,
                                  ).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  mealTypeLabel,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _badgeColor(mealTypeLabel),
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      // Prep Time & Servings
                      _buildPrepTimeAndServings(),
                      const SizedBox(height: 16),
                      // Nutritional Info
                      _buildNutritionalInfo(),
                      if (_isViewingDiaryEntry && _diaryServings != null)
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 20,
                            right: 20,
                            top: 10,
                          ),
                          child: Text(
                            'Logged servings: ${_formatServings(_diaryServings!)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF6E6E73),
                            ),
                          ),
                        ),
                      const SizedBox(height: 35),
                      // Ingredients
                      _buildIngredientsSection(),
                      // Optional toppings (separate section)
                      _buildOptionalToppingsSection(),
                      const SizedBox(height: 24),
                      // Instructions
                      _buildInstructionsSection(),
                      const SizedBox(height: 32),
                      // Action Buttons
                      _buildActionButtons(),
                      const SizedBox(height: 32),
                    ],
                  );
                },
              ),
            ),
    );
  }

  Widget _buildRecipeImage() {
    final photoUrl = _recipe!['photo_url'];
    final imageUrl = _getImageUrl(photoUrl);

    return Container(
      width: double.infinity,
      height: 300,
      color: const Color(0xFFF2F2F7),
      child: imageUrl.isEmpty
          ? const Center(
              child: Icon(
                CupertinoIcons.photo,
                size: 80,
                color: Color(0xFF8E8E93),
              ),
            )
          : CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              errorWidget: (context, url, error) => const Center(
                child: Icon(
                  CupertinoIcons.photo,
                  size: 80,
                  color: Color(0xFF8E8E93),
                ),
              ),
              placeholder: (context, url) =>
                  const Center(child: CupertinoActivityIndicator()),
            ),
    );
  }

  Widget _buildPrepTimeAndServings() {
    final prepTime = _recipe!['prep_time_minutes'];
    final servings = _recipe!['servings'];

    // Return empty widget if both are null
    if (prepTime == null && servings == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          if (prepTime != null)
            Expanded(
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.clock,
                    size: 18,
                    color: Color(0xFF6E6E73),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$prepTime min',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF6E6E73),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          if (prepTime != null && servings != null) ...[
            const SizedBox(width: 12),
            const Text(
              '•',
              style: TextStyle(fontSize: 16, color: Color(0xFFC7C7CC)),
            ),
            const SizedBox(width: 12),
          ],
          if (servings != null)
            Expanded(
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.person_2,
                    size: 18,
                    color: Color(0xFF6E6E73),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    servings == 1 ? '$servings serving' : '$servings servings',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF6E6E73),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNutritionalInfo() {
    // If viewing from diary/meal tracker, scale values based on servings eaten
    // Otherwise, show static values (original recipe values)
    final calories = _isViewingDiaryEntry && _diaryServings != null
        ? _scaledNutritionValue(
            _recipe!['calories_kcal'],
            overrideServings: _diaryServings,
          )
        : _staticNutritionValue(_recipe!['calories_kcal']);
    final protein = _isViewingDiaryEntry && _diaryServings != null
        ? _scaledNutritionValue(
            _recipe!['protein_g'],
            overrideServings: _diaryServings,
          )
        : _staticNutritionValue(_recipe!['protein_g']);
    final carbs = _isViewingDiaryEntry && _diaryServings != null
        ? _scaledNutritionValue(
            _recipe!['carbs_g'],
            overrideServings: _diaryServings,
          )
        : _staticNutritionValue(_recipe!['carbs_g']);
    final fat = _isViewingDiaryEntry && _diaryServings != null
        ? _scaledNutritionValue(
            _recipe!['fat_g'],
            overrideServings: _diaryServings,
          )
        : _staticNutritionValue(_recipe!['fat_g']);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildNutritionItem(
            icon: CupertinoIcons.flame_fill,
            iconColor: const Color(0xFFFF9F0A),
            label: '$calories kcal',
          ),
          _buildNutritionItem(
            icon: CupertinoIcons.square_list_fill,
            iconColor: const Color(0xFF5AC8FA),
            label: '$protein g Protein',
          ),
          _buildNutritionItem(
            icon: CupertinoIcons.circle_grid_3x3_fill,
            iconColor: const Color(0xFF30D158),
            label: '$carbs g Carbs',
          ),
          _buildNutritionItem(
            icon: CupertinoIcons.drop_fill,
            iconColor: const Color(0xFFBF5AF2),
            label: '$fat g Fat',
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionItem({
    required IconData icon,
    required Color iconColor,
    required String label,
  }) {
    return Column(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildIngredientsSection() {
    final allIngredients = _recipe!['ingredients'] as List<dynamic>? ?? [];

    // Only show regular ingredients (optional toppings are in separate section)
    final regularIngredients = allIngredients.where((ing) {
      final isOptional = ing['is_optional'] == true || ing['is_optional'] == 1;
      return !isOptional;
    }).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with title and servings adjuster
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'Ingredients',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              if (_originalServings != null && !_isViewingDiaryEntry)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ServingsIconButton(
                        icon: CupertinoIcons.minus,
                        onPressed: () {
                          _updateServings(_currentServings - 1);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '$_currentServings',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1C1C1E),
                          ),
                        ),
                      ),
                      _ServingsIconButton(
                        icon: CupertinoIcons.add,
                        onPressed: () {
                          _updateServings(_currentServings + 1);
                        },
                      ),
                    ],
                  ),
                )
              else if (_isViewingDiaryEntry)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ServingsIconButton(
                        icon: CupertinoIcons.minus,
                        onPressed: () {
                          _updateDiaryServingsLocally(
                            (_diaryServings ?? 1) - 0.5,
                          );
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          _diaryServings != null
                              ? _formatServings(_diaryServings!)
                              : '-',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1C1C1E),
                          ),
                        ),
                      ),
                      _ServingsIconButton(
                        icon: CupertinoIcons.add,
                        onPressed: () {
                          _updateDiaryServingsLocally(
                            (_diaryServings ?? 1) + 0.5,
                          );
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Regular ingredients
          ...regularIngredients.map((ing) {
            final ingredientKey = _getIngredientKey(ing);
            final name = ing['name'] ?? '';
            final originalAmount = ing['amount'] ?? '';
            final unit = ing['unit'] ?? '';

            // Scale the amount based on servings
            final scaledAmount = _scaleAmount(originalAmount, unit);

            // Build ingredient text (no space between amount and unit, e.g., "60ml" not "60 ml")
            final amountWithUnit = scaledAmount.isNotEmpty
                ? '$scaledAmount$unit' // No space: "60ml", "130g"
                : unit;
            final ingredientText = amountWithUnit.isNotEmpty
                ? '$amountWithUnit $name'
                : name;

            final isChecked = _checkedIngredients.contains(ingredientKey);

            return Column(
              children: [
                GestureDetector(
                  onTap: () => _toggleIngredient(ingredientKey),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        _IngredientToggle(isChecked: isChecked),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            ingredientText,
                            style: TextStyle(
                              fontSize: 16,
                              color: const Color(0xFF1C1C1E),
                              decoration: isChecked
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              decorationColor: const Color(0xFF6E6E73),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  height: 1,
                  color: const Color(0xFFE5E5EA),
                  margin: const EdgeInsets.only(bottom: 12),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildOptionalToppingsSection() {
    final allIngredients = _recipe!['ingredients'] as List<dynamic>? ?? [];

    final optionalToppings = allIngredients.where((ing) {
      final isOptional = ing['is_optional'] == true || ing['is_optional'] == 1;
      return isOptional;
    }).toList();

    if (optionalToppings.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),
          const Text(
            'Optional toppings:',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 16),
          ...optionalToppings.map((ing) {
            final ingredientKey = _getIngredientKey(ing);
            final name = ing['name'] ?? '';
            final isChecked = _checkedIngredients.contains(ingredientKey);

            return Column(
              children: [
                GestureDetector(
                  onTap: () => _toggleIngredient(ingredientKey),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        _IngredientToggle(isChecked: isChecked),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontSize: 16,
                              color: const Color(0xFF1C1C1E),
                              decoration: isChecked
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              decorationColor: const Color(0xFF6E6E73),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  height: 1,
                  color: const Color(0xFFE5E5EA),
                  margin: const EdgeInsets.only(bottom: 12),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Future<void> _toggleStepCompletion(int stepIndex) async {
    setState(() {
      if (_completedSteps.contains(stepIndex)) {
        _completedSteps.remove(stepIndex);
      } else {
        _completedSteps.add(stepIndex);
      }
    });

    // Save to SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final stepsKey = _prefsKey('completed_steps');
    await prefs.setStringList(
      stepsKey,
      _completedSteps.map((s) => s.toString()).toList(),
    );
  }

  /// Removes leading numbers and common separators from instruction text
  /// Examples: "1. Buy" -> "Buy", "2) Wash" -> "Wash", "3 - Cook" -> "Cook"
  String _cleanInstructionText(String text) {
    // Remove leading whitespace
    String cleaned = text.trim();

    // Pattern to match: optional whitespace + one or more digits + optional separator (., ), -, :, etc.) + optional whitespace
    final regex = RegExp(r'^\s*\d+[.)\-\:\s]*\s*', caseSensitive: false);
    cleaned = cleaned.replaceFirst(regex, '');

    return cleaned.trim();
  }

  Widget _buildInstructionsSection() {
    final instructions = _recipe!['instructions'] as String? ?? '';
    final steps = instructions
        .split('\n')
        .where((s) => s.trim().isNotEmpty)
        .map((s) => _cleanInstructionText(s))
        .where((s) => s.isNotEmpty)
        .toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Instructions',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 16),
          ...steps.asMap().entries.map((entry) {
            final index = entry.key;
            final stepNumber = index + 1;
            final step =
                entry.value; // Already cleaned by _cleanInstructionText
            final isCompleted = _completedSteps.contains(index);

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GestureDetector(
                onTap: () => _toggleStepCompletion(index),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Step number badge
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: CupertinoColors.activeBlue.withValues(
                            alpha: 0.2,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '$stepNumber',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: CupertinoColors.activeBlue,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Instruction text
                      Expanded(
                        child: Text(
                          step,
                          style: TextStyle(
                            fontSize: 16,
                            color: const Color(0xFF1C1C1E),
                            height: 1.5,
                            decoration: isCompleted
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                            decorationColor: const Color(0xFF6E6E73),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    final bool isEditMode = _isViewingDiaryEntry;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 18),
        borderRadius: BorderRadius.circular(16),
        color: CupertinoColors.activeBlue,
        onPressed: isEditMode
            ? (_hasPendingDiaryChange && !_isSavingDiaryServings
                  ? _saveDiaryServings
                  : null)
            : _showAddToDiarySheet,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isEditMode
                  ? CupertinoIcons.pencil_circle
                  : CupertinoIcons.add,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              isEditMode
                  ? (_isSavingDiaryServings
                        ? 'Saving...'
                        : 'Update Servings')
                  : 'Add to Diary',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddToDiarySheet() async {
    final recipe = _recipe;
    if (recipe == null) return;

    String selectedMealType = recipe['meal_type']?.toString().isNotEmpty == true
        ? recipe['meal_type']
        : 'Breakfast';
    DateTime selectedDate = DateTime.now();
    double selectedServings;
    if (_isViewingDiaryEntry && _diaryServings != null) {
      selectedServings = _diaryServings!;
    } else if (widget.mode == RecipeDetailMode.tracking) {
      selectedServings = _currentServings.toDouble();
    } else {
      // Default to recipe's original servings number
      selectedServings = (_originalServings ?? 1).toDouble();
    }
    String notes = '';
    bool isSubmitting = false;

    final mealTypes = [
      'Breakfast',
      'Lunch',
      'Dinner',
      'Snack',
      'Dessert',
      'Drinks',
    ];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: StatefulBuilder(
            builder: (context, setSheetState) {
              final scaledCalories = _scaledNutritionValue(
                recipe['calories_kcal'],
                overrideServings: selectedServings,
              );
              final scaledProtein = _scaledNutritionValue(
                recipe['protein_g'],
                overrideServings: selectedServings,
              );
              final scaledCarbs = _scaledNutritionValue(
                recipe['carbs_g'],
                overrideServings: selectedServings,
              );
              final scaledFat = _scaledNutritionValue(
                recipe['fat_g'],
                overrideServings: selectedServings,
              );

              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD1D1D6),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Add to Food Diary',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Meal type',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6E6E73),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: mealTypes.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(width: 10),
                          itemBuilder: (_, index) {
                            final type = mealTypes[index];
                            final isSelected = selectedMealType == type;
                            return GestureDetector(
                              onTap: () {
                                setSheetState(() {
                                  selectedMealType = type;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF007AFF)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(19),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.transparent
                                        : const Color(0xFFD1D1D6),
                                    width: 0.9,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    type,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : const Color(0xFF1C1C1E),
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Servings eaten',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF6E6E73),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(26),
                                    border: Border.all(
                                      color: const Color(0xFFE5E5EA),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _ServingsIconButton(
                                        icon: CupertinoIcons.minus,
                                        onPressed: () {
                                          setSheetState(() {
                                            selectedServings =
                                                (selectedServings - 0.5).clamp(
                                                  0.5,
                                                  20,
                                                );
                                          });
                                        },
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Text(
                                          selectedServings
                                              .toStringAsFixed(
                                                selectedServings % 1 == 0
                                                    ? 0
                                                    : 1,
                                              )
                                              .replaceFirst(
                                                RegExp(r'\.0$'),
                                                '',
                                              ),
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF1C1C1E),
                                          ),
                                        ),
                                      ),
                                      _ServingsIconButton(
                                        icon: CupertinoIcons.add,
                                        onPressed: () {
                                          setSheetState(() {
                                            selectedServings =
                                                (selectedServings + 0.5).clamp(
                                                  0.5,
                                                  20,
                                                );
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Date',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF6E6E73),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                GestureDetector(
                                  onTap: () async {
                                    final picked =
                                        await showCupertinoModalPopup<DateTime>(
                                          context: sheetContext,
                                          builder: (_) => Container(
                                            height: 300,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.vertical(
                                                    top: Radius.circular(28),
                                                  ),
                                            ),
                                            child: CupertinoDatePicker(
                                              backgroundColor: Colors.white,
                                              initialDateTime: selectedDate,
                                              mode:
                                                  CupertinoDatePickerMode.date,
                                              onDateTimeChanged: (value) {
                                                setSheetState(() {
                                                  selectedDate = value;
                                                });
                                              },
                                            ),
                                          ),
                                        );
                                    if (picked != null) {
                                      setSheetState(() {
                                        selectedDate = picked;
                                      });
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFFD1D1D6),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          DateFormat(
                                            'MMM d, yyyy',
                                          ).format(selectedDate),
                                          style: const TextStyle(
                                            color: Color(0xFF1C1C1E),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const Icon(
                                          CupertinoIcons.chevron_down,
                                          size: 14,
                                          color: Color(0xFFAEAEB2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Notes (optional)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6E6E73),
                        ),
                      ),
                      const SizedBox(height: 8),
                      CupertinoTextField(
                        placeholder: 'Add personal notes, e.g. toppings',
                        placeholderStyle: const TextStyle(
                          color: Color(0xFFC7C7CC),
                          fontSize: 15,
                        ),
                        minLines: 3,
                        maxLines: 5,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFD1D1D6),
                            width: 0.9,
                          ),
                        ),
                        onChanged: (value) {
                          notes = value;
                        },
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFE5E5EA),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _SheetNutritionStat(
                              icon: CupertinoIcons.flame_fill,
                              color: const Color(0xFFFF9F0A),
                              label: '$scaledCalories kcal',
                            ),
                            _SheetNutritionStat(
                              icon: CupertinoIcons.square_list_fill,
                              color: const Color(0xFF5AC8FA),
                              label: '$scaledProtein g Protein',
                            ),
                            _SheetNutritionStat(
                              icon: CupertinoIcons.circle_grid_3x3_fill,
                              color: const Color(0xFF30D158),
                              label: '$scaledCarbs g Carbs',
                            ),
                            _SheetNutritionStat(
                              icon: CupertinoIcons.drop_fill,
                              color: const Color(0xFFBF5AF2),
                              label: '$scaledFat g Fat',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          color: const Color(0xFF007AFF),
                          borderRadius: BorderRadius.circular(14),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  setSheetState(() {
                                    isSubmitting = true;
                                  });
                                  await _addRecipeToDiaryEntry(
                                    recipe: recipe,
                                    mealType: selectedMealType,
                                    date: selectedDate,
                                    servings: selectedServings,
                                    notes: notes,
                                    sheetContext: sheetContext,
                                  );
                                  if (mounted) {
                                    setSheetState(() {
                                      isSubmitting = false;
                                    });
                                  }
                                },
                          child: isSubmitting
                              ? const CupertinoActivityIndicator(
                                  color: Colors.white,
                                )
                              : const Text(
                                  'Add to Diary',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<bool> _updateDiaryEntryServings({
    required double servings,
    required int calories,
    required int protein,
    required int carbs,
    required int fat,
    required BuildContext sheetContext,
  }) async {
    if (widget.diaryEntryId == null || widget.patientId == null) return false;
    try {
      await ApiService.updateFoodDiaryEntry(
        patientId: widget.patientId!,
        entryId: widget.diaryEntryId!,
        servings: servings,
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
      );
      if (!mounted) return true;
      setState(() {
        _diaryServings = servings;
      });
      FoodDiarySync.notifyDiaryChanged();
      Navigator.of(sheetContext).pop();
      CustomDialogs.showSuccessSnackBar(context, 'Diary entry updated');
      return true;
    } catch (e) {
      if (!mounted) return false;
      CustomDialogs.showErrorSnackBar(context, 'Failed to update entry: $e');
      return false;
    }
  }

  Future<void> _saveDiaryServings() async {
    final recipe = _recipe;
    final entryId = widget.diaryEntryId;
    final servings = _diaryServings;
    if (recipe == null || entryId == null || servings == null) return;

    final scaledCalories = _scaledNutritionValue(
      recipe['calories_kcal'],
      overrideServings: servings,
    );
    final scaledProtein = _scaledNutritionValue(
      recipe['protein_g'],
      overrideServings: servings,
    );
    final scaledCarbs = _scaledNutritionValue(
      recipe['carbs_g'],
      overrideServings: servings,
    );
    final scaledFat = _scaledNutritionValue(
      recipe['fat_g'],
      overrideServings: servings,
    );

    setState(() {
      _isSavingDiaryServings = true;
    });

    final success = await _updateDiaryEntryServings(
      servings: servings,
      calories: scaledCalories,
      protein: scaledProtein,
      carbs: scaledCarbs,
      fat: scaledFat,
      sheetContext: context,
    );

    if (!mounted) return;

    setState(() {
      _isSavingDiaryServings = false;
      if (success) {
        _savedDiaryServings = servings;
      }
    });
  }

  Future<void> _addRecipeToDiaryEntry({
    required Map<String, dynamic> recipe,
    required String mealType,
    required DateTime date,
    required double servings,
    String? notes,
    required BuildContext sheetContext,
  }) async {
    final trimmedNotes = (notes ?? '').trim();
    final cleanedNotes = trimmedNotes.isEmpty ? null : trimmedNotes;

    if (widget.patientId == null) return;

    try {
      await ApiService.addFoodDiaryEntry(
        patientId: widget.patientId!,
        recipeId: recipe['id'],
        mealType: mealType,
        date: date,
        title: _capitalizeTitle(recipe['title']),
        photoUrl: recipe['photo_url'],
        calories: _scaledNutritionValue(
          recipe['calories_kcal'],
          overrideServings: servings,
        ),
        protein: _scaledNutritionValue(
          recipe['protein_g'],
          overrideServings: servings,
        ),
        carbs: _scaledNutritionValue(
          recipe['carbs_g'],
          overrideServings: servings,
        ),
        fat: _scaledNutritionValue(recipe['fat_g'], overrideServings: servings),
        servings: servings,
        notes: cleanedNotes,
      );

      FoodDiarySync.notifyDiaryChanged();

      if (!mounted) return;
      Navigator.of(sheetContext).pop();
      CustomDialogs.showSuccessSnackBar(context, 'Meal added to diary');
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(context, 'Failed to add meal: $e');
    }
  }
}

class _ServingsIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  const _ServingsIconButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      onPressed: onPressed,
      minimumSize: Size(0, 0),
      child: Icon(icon, size: 18, color: const Color(0xFF007AFF)),
    );
  }
}

class _SheetNutritionStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  const _SheetNutritionStat({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
          ),
        ),
      ],
    );
  }
}

class _IngredientToggle extends StatelessWidget {
  final bool isChecked;
  const _IngredientToggle({required this.isChecked});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: isChecked ? const Color(0xFF007AFF) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isChecked ? const Color(0xFF007AFF) : const Color(0xFFD1D1D6),
          width: 1,
        ),
        boxShadow: isChecked
            ? [
                BoxShadow(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : [],
      ),
      child: isChecked
          ? const Icon(
              CupertinoIcons.check_mark_circled_solid,
              color: Colors.white,
              size: 18,
            )
          : null,
    );
  }
}
