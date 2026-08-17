import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/services/food_diary_sync.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';

/// Direct manual food entry page WITHOUT barcode requirement
/// This allows patients to manually enter meal macronutrients and calories
class DirectManualFoodEntryPage extends StatefulWidget {
  final int? patientId;

  const DirectManualFoodEntryPage({super.key, this.patientId});

  @override
  State<DirectManualFoodEntryPage> createState() =>
      _DirectManualFoodEntryPageState();
}

class _DirectManualFoodEntryPageState extends State<DirectManualFoodEntryPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _servingSizeController = TextEditingController(
    text: '100g',
  );
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _carbsController = TextEditingController();
  final TextEditingController _proteinController = TextEditingController();
  final TextEditingController _fatController = TextEditingController();
  double _servings = 1.0;

  DateTime _selectedDate = DateTime.now();
  String _selectedMealType = 'Breakfast';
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
  void dispose() {
    _nameController.dispose();
    _servingSizeController.dispose();
    _caloriesController.dispose();
    _carbsController.dispose();
    _proteinController.dispose();
    _fatController.dispose();
    super.dispose();
  }

  Future<void> _saveFood() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter a food name.');
      return;
    }

    final servingSize = _servingSizeController.text.trim();
    if (servingSize.isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter a serving size.');
      return;
    }

    final calories = int.tryParse(_caloriesController.text.trim());
    if (calories == null || calories < 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid calorie value.',
      );
      return;
    }

    final carbs = double.tryParse(_carbsController.text.trim());
    if (carbs == null || carbs < 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid carbs value.',
      );
      return;
    }

    final protein = double.tryParse(_proteinController.text.trim());
    if (protein == null || protein < 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid protein value.',
      );
      return;
    }

    final fat = double.tryParse(_fatController.text.trim());
    if (fat == null || fat < 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid fat value.',
      );
      return;
    }

    if (_servings <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid servings value (must be greater than 0).',
      );
      return;
    }

    if (widget.patientId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please sign in again to log food.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Save as manual food without barcode (use timestamp as unique identifier)
      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final food = await ApiService.saveManualFoodWithBarcode(
        barcode:
            'MANUAL_$timestamp', // Generate unique identifier for manual entries
        name: name,
        servingSize: servingSize,
        caloriesPerServing: calories,
        carbsPerServing: carbs,
        proteinPerServing: protein,
        fatPerServing: fat,
      );

      if (!mounted) return;

      // Calculate nutrition values based on servings
      final totalCalories = (_servings * calories).round();
      final totalCarbs = (_servings * carbs).round();
      final totalProtein = (_servings * protein).round();
      final totalFat = (_servings * fat).round();

      // Directly log to food diary
      await ApiService.addFoodDiaryEntry(
        patientId: widget.patientId!,
        recipeId: food['recipe_id'],
        mealType: _selectedMealType,
        date: _selectedDate,
        title: name,
        photoUrl: food['photo_url'],
        calories: totalCalories,
        protein: totalProtein,
        carbs: totalCarbs,
        fat: totalFat,
        servings: _servings,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).clearSnackBars();

      CustomDialogs.showSuccessSnackBar(context, 'Food logged successfully!');

      // Notify that diary changed - this will refresh homepage and calories dashboard
      FoodDiarySync.notifyDiaryChanged();

      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted) return;

      // Navigate back
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(
        context,
        'Failed to save food: ${e.toString()}',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _selectMealType() {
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

  String _formatDate(DateTime date) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    const Color iosBlue = CupertinoColors.activeBlue;
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      navigationBar: CupertinoNavigationBar(
        middle: const Text(
          'Add Food Manually',
          style: TextStyle(decoration: TextDecoration.none),
        ),
        leading: const IOSBackButton(),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Food Name
              _SectionTitle(title: 'Food Name', textTheme: textTheme),
              const SizedBox(height: 10),
              _TextField(
                controller: _nameController,
                placeholder: 'e.g., Chicken Rice, Nasi Lemak',
                keyboardType: TextInputType.text,
              ),
              const SizedBox(height: 20),

              // Serving Size
              _SectionTitle(title: 'Serving Size', textTheme: textTheme),
              const SizedBox(height: 6),
              Text(
                'Enter the serving size from the label (e.g., "33g", "325ml", "86g", "1 can")',
                style: textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF8E8E93),
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 10),
              _TextField(
                controller: _servingSizeController,
                placeholder: 'e.g., 33g, 325ml, 86g',
                keyboardType: TextInputType.text,
              ),
              const SizedBox(height: 20),

              // Date Selection
              _SectionTitle(title: 'Date', textTheme: textTheme),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _selectDate,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDate(_selectedDate),
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF1C1C1E),
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const Icon(
                        CupertinoIcons.calendar,
                        color: Color(0xFF8E8E93),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Meal Type Selection
              _SectionTitle(title: 'Meal Type', textTheme: textTheme),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _selectMealType,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedMealType,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF1C1C1E),
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const Icon(
                        CupertinoIcons.chevron_down,
                        color: Color(0xFF8E8E93),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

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
                      '${_servingSizeController.text.isNotEmpty ? _servingSizeController.text : '100g'} per serving',
                      style: textTheme.bodySmall?.copyWith(
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Nutrition Information
              _SectionTitle(
                title: 'Nutrition Information (Per Serving)',
                textTheme: textTheme,
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF90CAF9), width: 1),
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.info,
                      size: 18,
                      color: Color(0xFF1976D2),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Enter the nutritional values per serving. The system will automatically calculate per-100g values.',
                        style: textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF1565C0),
                          fontSize: 13,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _NutritionInputRow(
                      label: 'Calories',
                      controller: _caloriesController,
                      unit: 'kcal',
                      textTheme: textTheme,
                      keyboardType: TextInputType.number,
                    ),
                    const Divider(height: 24),
                    _NutritionInputRow(
                      label: 'Carbs',
                      controller: _carbsController,
                      unit: 'g',
                      textTheme: textTheme,
                    ),
                    const Divider(height: 24),
                    _NutritionInputRow(
                      label: 'Protein',
                      controller: _proteinController,
                      unit: 'g',
                      textTheme: textTheme,
                    ),
                    const Divider(height: 24),
                    _NutritionInputRow(
                      label: 'Fat',
                      controller: _fatController,
                      unit: 'g',
                      textTheme: textTheme,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Save Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: CupertinoButton(
                  color: iosBlue,
                  borderRadius: BorderRadius.circular(25),
                  padding: EdgeInsets.zero,
                  onPressed: _isLoading ? null : _saveFood,
                  child: _isLoading
                      ? const CupertinoActivityIndicator(color: Colors.white)
                      : const Text(
                          'Save & Log Food',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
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

class _TextField extends StatelessWidget {
  final TextEditingController controller;
  final String placeholder;
  final TextInputType keyboardType;

  const _TextField({
    required this.controller,
    required this.placeholder,
    required this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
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
        placeholderStyle: const TextStyle(
          color: CupertinoColors.placeholderText,
        ),
        style: const TextStyle(
          fontSize: 16,
          color: Color(0xFF1C1C1E),
          decoration: TextDecoration.none,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: const BoxDecoration(),
      ),
    );
  }
}

class _NutritionInputRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String unit;
  final TextTheme textTheme;
  final TextInputType? keyboardType;

  const _NutritionInputRow({
    required this.label,
    required this.controller,
    required this.unit,
    required this.textTheme,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyLarge?.copyWith(
              decoration: TextDecoration.none,
            ),
          ),
        ),
        SizedBox(
          width: 120,
          child: CupertinoTextField(
            controller: controller,
            keyboardType:
                keyboardType ??
                const TextInputType.numberWithOptions(decimal: true),
            placeholder: '0',
            placeholderStyle: const TextStyle(
              color: CupertinoColors.placeholderText,
            ),
            style: textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.none,
            ),
            textAlign: TextAlign.right,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: const BoxDecoration(),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          unit,
          style: textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF8E8E93),
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}
