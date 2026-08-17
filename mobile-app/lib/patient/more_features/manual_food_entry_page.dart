import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'food_log_page.dart';

class ManualFoodEntryPage extends StatefulWidget {
  final String barcode;
  final int? patientId;

  const ManualFoodEntryPage({super.key, required this.barcode, this.patientId});

  @override
  State<ManualFoodEntryPage> createState() => _ManualFoodEntryPageState();
}

class _ManualFoodEntryPageState extends State<ManualFoodEntryPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _servingSizeController = TextEditingController(
    text: '100g',
  );
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _carbsController = TextEditingController();
  final TextEditingController _proteinController = TextEditingController();
  final TextEditingController _fatController = TextEditingController();
  bool _isLoading = false;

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

    setState(() {
      _isLoading = true;
    });

    try {
      // First check if food with this barcode already exists
      final existingFood = await ApiService.getFoodByBarcode(widget.barcode);

      if (existingFood != null) {
        // Food already exists - use the existing one
        if (!mounted) return;

        ScaffoldMessenger.of(context).clearSnackBars();
        CustomDialogs.showInfoSnackBar(
          context,
          'Food information found! Loading saved data...',
        );

        await Future.delayed(const Duration(milliseconds: 500));

        if (!mounted) return;

        // Navigate to FoodLogPage with the existing food
        Navigator.of(context).pushReplacement(
          SwipeablePageRoute.create(
            builder: (_) =>
                FoodLogPage(food: existingFood, patientId: widget.patientId),
          ),
        );
        return;
      }

      // Food doesn't exist - save new entry
      final food = await ApiService.saveManualFoodWithBarcode(
        barcode: widget.barcode,
        name: name,
        servingSize: servingSize,
        caloriesPerServing: calories,
        carbsPerServing: carbs,
        proteinPerServing: protein,
        fatPerServing: fat,
      );

      if (!mounted) return;

      // Dismiss any existing snackbars to avoid GlobalKey conflicts
      ScaffoldMessenger.of(context).clearSnackBars();

      CustomDialogs.showSuccessSnackBar(context, 'Food saved successfully!');

      // Add a small delay before navigation to let snackbar display
      // This prevents GlobalKey conflicts with overlay entries
      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted) return;

      // Navigate to FoodLogPage with the saved food
      Navigator.of(context).pushReplacement(
        SwipeablePageRoute.create(
          builder: (_) => FoodLogPage(food: food, patientId: widget.patientId),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      // Check if error is about existing barcode
      final errorMessage = e.toString().toLowerCase();
      if (errorMessage.contains('already exists') ||
          errorMessage.contains('barcode already')) {
        // Try to fetch the existing food
        try {
          final existingFood = await ApiService.getFoodByBarcode(
            widget.barcode,
          );
          if (existingFood != null) {
            ScaffoldMessenger.of(context).clearSnackBars();
            CustomDialogs.showInfoSnackBar(
              context,
              'Food information found! Loading saved data...',
            );

            await Future.delayed(const Duration(milliseconds: 500));

            if (!mounted) return;

            Navigator.of(context).pushReplacement(
              SwipeablePageRoute.create(
                builder: (_) => FoodLogPage(
                  food: existingFood,
                  patientId: widget.patientId,
                ),
              ),
            );
            return;
          }
        } catch (_) {
          // If fetching fails, show error
        }
      }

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
              // Barcode display
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E5EA)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Barcode',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8E8E93),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.barcode,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Food Name
              _SectionTitle(title: 'Food Name', textTheme: textTheme),
              const SizedBox(height: 10),
              _TextField(
                controller: _nameController,
                placeholder: 'e.g., Chocolate Chip Cookies',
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
                        'Enter values from the "Per Serving" column on the label. The system will automatically calculate per-100g values.',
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

  const _NutritionInputRow({
    required this.label,
    required this.controller,
    required this.unit,
    required this.textTheme,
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
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
