import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/services/food_diary_sync.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/services/notification_service.dart';

class FoodLogPage extends StatefulWidget {
  final Map<String, dynamic> food;
  final int? patientId;
  final Map<String, dynamic>? entry; // For editing existing entries

  const FoodLogPage({
    super.key,
    required this.food,
    this.patientId,
    this.entry,
  });

  @override
  State<FoodLogPage> createState() => _FoodLogPageState();
}

class _FoodLogPageState extends State<FoodLogPage> {
  late DateTime _selectedDate;
  late String _selectedMealType;
  late double _servings;
  bool _isLoading = false;

  final List<String> _mealTypes = [
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
    'Dessert',
    'Drinks',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.entry != null) {
      // Editing mode
      _selectedDate = DateTime.parse(widget.entry!['date']);
      _selectedMealType = widget.entry!['meal_type'] ?? 'Breakfast';
      final servingsValue = widget.entry!['servings'];
      if (servingsValue == null) {
        _servings = 1.0;
      } else if (servingsValue is num) {
        _servings = servingsValue.toDouble();
      } else if (servingsValue is String) {
        _servings = double.tryParse(servingsValue) ?? 1.0;
      } else {
        _servings = 1.0;
      }
    } else {
      // New entry
      _selectedDate = DateTime.now();
      _selectedMealType = 'Breakfast';
      _servings = 1.0;
    }
  }

  // Parse serving size to extract numeric value (e.g., "325ml" -> 325, "100g" -> 100)
  double? _parseServingSizeNumeric(String? servingSize) {
    if (servingSize == null || servingSize.isEmpty) return null;

    // Remove common units and extract number
    final cleaned = servingSize.toLowerCase().replaceAll(
      RegExp(r'[^0-9.]'),
      '',
    );

    return double.tryParse(cleaned);
  }

  // Calculate nutrition based on servings
  // If per-100g values exist, use them for flexible calculations
  // Otherwise, fall back to per-serving multiplier
  int get _calories {
    final per100g = _asDouble(widget.food['calories_per_100g']);
    final perServing = _asDouble(widget.food['calories_per_serving']);

    if (per100g > 0) {
      // Use per-100g calculation for flexibility
      final servingSizeNumeric = _parseServingSizeNumeric(
        widget.food['serving_size'],
      );
      if (servingSizeNumeric != null && servingSizeNumeric > 0) {
        // Calculate: (servings * serving_size_numeric / 100) * per_100g
        final actualAmount = _servings * servingSizeNumeric;
        return ((actualAmount / 100) * per100g).round();
      }
    }

    // Fallback to per-serving multiplier
    return (_servings * perServing).round();
  }

  int get _carbs {
    final per100g = _asDouble(widget.food['carbs_per_100g']);
    final perServing = _asDouble(widget.food['carbs_per_serving']);

    if (per100g > 0) {
      final servingSizeNumeric = _parseServingSizeNumeric(
        widget.food['serving_size'],
      );
      if (servingSizeNumeric != null && servingSizeNumeric > 0) {
        final actualAmount = _servings * servingSizeNumeric;
        return ((actualAmount / 100) * per100g).round();
      }
    }

    return (_servings * perServing).round();
  }

  int get _protein {
    final per100g = _asDouble(widget.food['protein_per_100g']);
    final perServing = _asDouble(widget.food['protein_per_serving']);

    if (per100g > 0) {
      final servingSizeNumeric = _parseServingSizeNumeric(
        widget.food['serving_size'],
      );
      if (servingSizeNumeric != null && servingSizeNumeric > 0) {
        final actualAmount = _servings * servingSizeNumeric;
        return ((actualAmount / 100) * per100g).round();
      }
    }

    return (_servings * perServing).round();
  }

  int get _fat {
    final per100g = _asDouble(widget.food['fat_per_100g']);
    final perServing = _asDouble(widget.food['fat_per_serving']);

    if (per100g > 0) {
      final servingSizeNumeric = _parseServingSizeNumeric(
        widget.food['serving_size'],
      );
      if (servingSizeNumeric != null && servingSizeNumeric > 0) {
        final actualAmount = _servings * servingSizeNumeric;
        return ((actualAmount / 100) * per100g).round();
      }
    }

    return (_servings * perServing).round();
  }

  double _asDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  // Get the actual amount consumed (e.g., "50ml", "162.5ml", "33g")
  String? _getActualAmountConsumed() {
    final servingSize = widget.food['serving_size']?.toString();
    if (servingSize == null || servingSize.isEmpty) return null;

    final servingSizeNumeric = _parseServingSizeNumeric(servingSize);
    if (servingSizeNumeric == null || servingSizeNumeric <= 0) return null;

    // Calculate actual amount
    final actualAmount = _servings * servingSizeNumeric;

    // Extract unit from serving size (e.g., "325ml" -> "ml", "33g" -> "g")
    final unitMatch = RegExp(r'[a-zA-Z]+').firstMatch(servingSize);
    final unit = unitMatch?.group(0) ?? '';

    // Format the amount nicely
    if (actualAmount < 1) {
      // For very small amounts, show with more precision
      return '${actualAmount.toStringAsFixed(1)}$unit';
    } else if (actualAmount == actualAmount.roundToDouble()) {
      // Whole number
      return '${actualAmount.toInt()}$unit';
    } else {
      // Decimal
      return '${actualAmount.toStringAsFixed(1)}$unit';
    }
  }

  String _getImageUrl(String? photoUrl) {
    if (photoUrl == null || photoUrl.isEmpty) return '';
    if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
      return photoUrl;
    }
    return '${ApiConfig.baseUrl}/uploads/recipe_images/$photoUrl';
  }

  void _showMealTypePicker() {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Select Meal Type'),
        actions: _mealTypes.map((type) {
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
  }

  Future<void> _selectDate() async {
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
            initialDateTime: _selectedDate,
            mode: CupertinoDatePickerMode.date,
            maximumDate: DateTime.now().add(const Duration(days: 365)),
            minimumDate: DateTime(2020),
            use24hFormat: true,
            onDateTimeChanged: (DateTime newDate) {
              setState(() {
                _selectedDate = newDate;
              });
            },
          ),
        ),
      ),
    );
  }

  Future<void> _logFood() async {
    if (widget.patientId == null) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Please sign in again to log food.',
        );
      }
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      if (widget.entry != null) {
        // Update existing entry
        await ApiService.updateFoodDiaryEntry(
          patientId: widget.patientId!,
          entryId: widget.entry!['id'],
          servings: _servings,
          calories: _calories,
          protein: _protein,
          carbs: _carbs,
          fat: _fat,
          mealType: _selectedMealType,
          date: _selectedDate,
        );
        if (mounted) {
          CustomDialogs.showInfoSnackBar(
            context,
            'Entry updated successfully!',
          );
        }
      } else {
        // Create new entry
        await ApiService.addFoodDiaryEntry(
          patientId: widget.patientId!,
          recipeId: widget.food['recipe_id'],
          mealType: _selectedMealType,
          date: _selectedDate,
          title: widget.food['name'] ?? 'Unknown Food',
          photoUrl: widget.food['photo_url'],
          calories: _calories,
          protein: _protein,
          carbs: _carbs,
          fat: _fat,
          servings: _servings,
        );
        if (mounted) {
          CustomDialogs.showInfoSnackBar(context, 'Food logged successfully!');
        }

        // Show progress alert notification if enabled
        if (widget.patientId != null) {
          final progressAlertsEnabled = await NotificationService
              .getProgressAlertsPreference(widget.patientId!);
          if (progressAlertsEnabled) {
            await NotificationService().showProgressAlert(
              title: 'Meal Logged',
              body: 'Your $_selectedMealType has been logged. ${_calories.toStringAsFixed(0)} calories recorded.',
              type: 'food',
            );
          }

          // Cancel missed log notification for this meal type
          final mealTypeLower = _selectedMealType.toLowerCase();
          if (mealTypeLower == 'breakfast' ||
              mealTypeLower == 'lunch' ||
              mealTypeLower == 'dinner') {
            await NotificationService().cancelMissedMealLogNotification(
              widget.patientId!,
              mealTypeLower,
            );
          }
        }
      }

      // Notify that diary changed
      FoodDiarySync.notifyDiaryChanged();

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          widget.entry != null
              ? 'Failed to update entry: ${e.toString()}'
              : 'Failed to log food: ${e.toString()}',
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
    const Color iosBlue = CupertinoColors.activeBlue;
    final imageUrl = _getImageUrl(widget.food['photo_url']);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: Text(
          widget.entry != null ? 'Edit Entry' : 'Log Food',
          style: const TextStyle(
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Food Card with Image - iOS Style
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Food Image
                    if (imageUrl.isNotEmpty)
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            placeholder: (context, url) => Container(
                              color: const Color(0xFFF2F2F7),
                              child: const Center(
                                child: CupertinoActivityIndicator(),
                              ),
                            ),
                            errorWidget: (context, url, error) => Container(
                              color: const Color(0xFFF2F2F7),
                              child: const Icon(
                                CupertinoIcons.photo,
                                color: Color(0xFF8E8E93),
                                size: 48,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.food['name'] ?? 'Unknown Food',
                            style: textTheme.headlineMedium?.copyWith(
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.food['serving_size'] ?? '100g',
                            style: textTheme.bodySmall?.copyWith(
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Date Selection - iOS Style
              _SectionTitle(title: 'Date', textTheme: textTheme),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: _selectDate,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF1C1C1E),
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const Icon(
                        CupertinoIcons.calendar,
                        color: Color(0xFFC7C7CC),
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Meal Type Selection - iOS Dropdown Style
              _SectionTitle(title: 'Meal Type', textTheme: textTheme),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => _showMealTypePicker(),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedMealType,
                        style: TextStyle(
                          fontSize: 16,
                          color: _selectedMealType.isNotEmpty
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFF8E8E93),
                          decoration: TextDecoration.none,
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
              ),
              const SizedBox(height: 16),

              // Servings Selection - iOS Stepper Style
              _SectionTitle(title: 'Servings', textTheme: textTheme),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Minus Button
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            // Allow finer control: 0.05 increments for small amounts, 0.25 for larger
                            final decrement = _servings <= 0.5 ? 0.05 : 0.25;
                            if (_servings > decrement) {
                              setState(() {
                                _servings -= decrement;
                              });
                            } else if (_servings > 0) {
                              // Allow going to 0.05 minimum
                              setState(() {
                                _servings = 0.05;
                              });
                            }
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F2F7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              CupertinoIcons.minus,
                              color: CupertinoColors.activeBlue,
                              size: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 32),
                        // Servings Display
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _servings.toStringAsFixed(2),
                              style: textTheme.displayLarge?.copyWith(
                                decoration: TextDecoration.none,
                              ),
                            ),
                            // Show actual amount consumed
                            if (_getActualAmountConsumed() != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                _getActualAmountConsumed()!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFF8E8E93),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(width: 32),
                        // Plus Button
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            // Allow finer control: 0.05 increments for small amounts, 0.25 for larger
                            final increment = _servings < 0.5 ? 0.05 : 0.25;
                            setState(() {
                              _servings += increment;
                            });
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F2F7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              CupertinoIcons.plus,
                              color: CupertinoColors.activeBlue,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${widget.food['serving_size'] ?? '100g'} per serving',
                      style: textTheme.bodySmall?.copyWith(
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Nutrition Information - iOS Style
              _SectionTitle(
                title: 'Nutrition Information',
                textTheme: textTheme,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _NutritionRow(
                      label: 'Calories',
                      value: '$_calories kcal',
                      color: const Color(0xFF007AFF),
                      textTheme: textTheme,
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.5,
                      color: const Color(0xFFE5E5EA).withValues(alpha: 0.5),
                      indent: 20,
                      endIndent: 20,
                    ),
                    _NutritionRow(
                      label: 'Carbs',
                      value: '$_carbs g',
                      color: const Color(0xFF34C759),
                      textTheme: textTheme,
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.5,
                      color: const Color(0xFFE5E5EA).withValues(alpha: 0.5),
                      indent: 20,
                      endIndent: 20,
                    ),
                    _NutritionRow(
                      label: 'Protein',
                      value: '$_protein g',
                      color: const Color(0xFFFF9500),
                      textTheme: textTheme,
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.5,
                      color: const Color(0xFFE5E5EA).withValues(alpha: 0.5),
                      indent: 20,
                      endIndent: 20,
                    ),
                    _NutritionRow(
                      label: 'Fat',
                      value: '$_fat g',
                      color: const Color(0xFFFF3B30),
                      textTheme: textTheme,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Log Button - iOS Style
              SizedBox(
                width: double.infinity,
                height: 50,
                child: CupertinoButton(
                  color: iosBlue,
                  borderRadius: BorderRadius.circular(25),
                  padding: EdgeInsets.zero,
                  onPressed: _isLoading ? null : _logFood,
                  child: _isLoading
                      ? const CupertinoActivityIndicator(color: Colors.white)
                      : Text(
                          widget.entry != null ? 'Update Entry' : 'Log Food',
                          style: textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            decoration: TextDecoration.none,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 20),
            ],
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
      style: textTheme.titleMedium?.copyWith(decoration: TextDecoration.none),
    );
  }
}

class _NutritionRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final TextTheme textTheme;

  const _NutritionRow({
    required this.label,
    required this.value,
    required this.color,
    required this.textTheme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: textTheme.bodyLarge?.copyWith(
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
          Text(
            value,
            style: textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}
