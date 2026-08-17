import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/onboarding_service.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:glucosewise_new/config/api.dart';

class PatientHealthGoalsPage extends StatefulWidget {
  final int? patientId;

  const PatientHealthGoalsPage({super.key, required this.patientId});

  @override
  State<PatientHealthGoalsPage> createState() => _PatientHealthGoalsPageState();
}

class _PatientHealthGoalsPageState extends State<PatientHealthGoalsPage> {
  final _calorieController = TextEditingController();
  final _carbController = TextEditingController();
  final _proteinController = TextEditingController();
  final _fatController = TextEditingController();
  final _weightGoalController = TextEditingController();
  final _heightController = TextEditingController();
  final _currentWeightController = TextEditingController();

  bool _isLoading = false;
  bool _isLoadingData = true;

  // Store full health data for calculations
  String? _gender;
  String? _dateOfBirth;
  String? _activityLevel;
  String? _healthGoal;

  // Dropdown options
  final List<String> _healthGoalOptions = [
    'Stay fit & healthy',
    'Lose weight',
    'Gain weight',
    'Build muscle',
    'Manage diabetes',
    'Improve nutrition',
  ];

  final List<String> _activityLevelOptions = [
    'Sedentary',
    'Lightly Active',
    'Moderately Active',
    'Very Active',
    'Extra Active',
  ];

  String _nutritionPrefsKey(String suffix) {
    final id = widget.patientId;
    return 'patient_${id ?? 'guest'}_$suffix';
  }

  @override
  void initState() {
    super.initState();
    _loadGoals();
  }

  @override
  void dispose() {
    _calorieController.dispose();
    _carbController.dispose();
    _proteinController.dispose();
    _fatController.dispose();
    _weightGoalController.dispose();
    _heightController.dispose();
    _currentWeightController.dispose();
    super.dispose();
  }

  Future<void> _loadGoals() async {
    if (widget.patientId == null) {
      setState(() {
        _isLoadingData = false;
      });
      return;
    }

    try {
      // Fetch from backend
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse(
        '$apiBaseUrl/api/patient/${widget.patientId}/health-data',
      );

      final response = await http
          .get(uri)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Connection timeout');
            },
          );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (mounted) {
          setState(() {
            // Store all health data for calculations
            _gender = data['gender'] as String?;
            _dateOfBirth = data['date_of_birth'] as String?;
            _activityLevel = data['activity_level'] as String?;
            _healthGoal = data['health_goal'] as String?;

            // Set height
            if (data['height'] != null) {
              final height = data['height'];
              if (height is num) {
                _heightController.text = height.toStringAsFixed(1);
              } else if (height is String) {
                _heightController.text = height;
              }
            }

            // Set current weight
            if (data['current_weight'] != null) {
              final weight = data['current_weight'];
              if (weight is num) {
                _currentWeightController.text = weight.toStringAsFixed(1);
              } else if (weight is String) {
                _currentWeightController.text = weight;
              }
            }

            // Set goal weight
            if (data['goal_weight'] != null) {
              final goalWeight = data['goal_weight'];
              if (goalWeight is num) {
                _weightGoalController.text = goalWeight.toStringAsFixed(1);
              } else if (goalWeight is String) {
                _weightGoalController.text = goalWeight;
              }
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching health data: $e');
    }

    // Load nutrition goals from SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _calorieController.text =
            (prefs.getDouble(_nutritionPrefsKey('calorie_goal')) ?? 2000)
                .toStringAsFixed(0);
        _carbController.text =
            (prefs.getDouble(_nutritionPrefsKey('carb_goal')) ?? 250)
                .toStringAsFixed(0);
        _proteinController.text =
            (prefs.getDouble(_nutritionPrefsKey('protein_goal')) ?? 120)
                .toStringAsFixed(0);
        _fatController.text =
            (prefs.getDouble(_nutritionPrefsKey('fat_goal')) ?? 60)
                .toStringAsFixed(0);
        _isLoadingData = false;
      });
    }
  }

  Future<void> _autoCalculateGoals() async {
    // Validate we have all required data
    final height = double.tryParse(_heightController.text);
    final currentWeight = double.tryParse(_currentWeightController.text);
    final goalWeight = double.tryParse(_weightGoalController.text);

    if (height == null || height <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter your height first',
      );
      return;
    }
    if (currentWeight == null || currentWeight <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter your current weight first',
      );
      return;
    }
    if (goalWeight == null || goalWeight <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter your goal weight first',
      );
      return;
    }
    if (_gender == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Gender data not found. Please update your profile.',
      );
      return;
    }
    if (_dateOfBirth == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Date of birth not found. Please update your profile.',
      );
      return;
    }
    if (_activityLevel == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Activity level not found. Please update your profile.',
      );
      return;
    }
    if (_healthGoal == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Health goal not found. Please update your profile.',
      );
      return;
    }

    try {
      // Calculate age
      final dob = DateTime.parse(_dateOfBirth!);
      final age = OnboardingService.calculateAge(dob);

      // Calculate daily calorie goal
      final dailyCalories = OnboardingService.calculateDailyCalorieGoal(
        currentWeight: currentWeight,
        goalWeight: goalWeight,
        height: height,
        age: age,
        gender: _gender!,
        activityLevel: _activityLevel!,
        healthGoal: _healthGoal!,
      );

      // Calculate macros
      final macros = OnboardingService.calculateMacroGoals(
        dailyCalories: dailyCalories,
        healthGoal: _healthGoal!,
        currentWeight: currentWeight,
      );

      // Update controllers
      setState(() {
        _calorieController.text = dailyCalories.toStringAsFixed(0);
        _carbController.text = macros['carbs']!.toStringAsFixed(0);
        _proteinController.text = macros['protein']!.toStringAsFixed(0);
        _fatController.text = macros['fat']!.toStringAsFixed(0);
      });

      CustomDialogs.showSuccessSnackBar(
        context,
        'Goals recalculated for "$_healthGoal" with "$_activityLevel" activity!',
      );
    } catch (e) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Error calculating goals: ${e.toString()}',
      );
    }
  }

  Future<void> _saveGoals() async {
    final calorieGoal = double.tryParse(_calorieController.text);
    final carbGoal = double.tryParse(_carbController.text);
    final proteinGoal = double.tryParse(_proteinController.text);
    final fatGoal = double.tryParse(_fatController.text);
    final weightGoal = _weightGoalController.text.isNotEmpty
        ? double.tryParse(_weightGoalController.text)
        : null;
    final height = _heightController.text.isNotEmpty
        ? double.tryParse(_heightController.text)
        : null;
    final currentWeight = _currentWeightController.text.isNotEmpty
        ? double.tryParse(_currentWeightController.text)
        : null;

    // Validation
    if (calorieGoal == null || calorieGoal <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid calorie goal',
      );
      return;
    }
    if (carbGoal == null || carbGoal <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid carb goal',
      );
      return;
    }
    if (proteinGoal == null || proteinGoal <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid protein goal',
      );
      return;
    }
    if (fatGoal == null || fatGoal <= 0) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter a valid fat goal');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_nutritionPrefsKey('calorie_goal'), calorieGoal);
      await prefs.setDouble(_nutritionPrefsKey('carb_goal'), carbGoal);
      await prefs.setDouble(_nutritionPrefsKey('protein_goal'), proteinGoal);
      await prefs.setDouble(_nutritionPrefsKey('fat_goal'), fatGoal);
      if (weightGoal != null) {
        await prefs.setDouble(_nutritionPrefsKey('weight_goal'), weightGoal);
      } else {
        await prefs.remove(_nutritionPrefsKey('weight_goal'));
      }

      // Save height, weight, and goal weight to backend
      if (widget.patientId != null) {
        try {
          final String apiBaseUrl = ApiConfig.baseUrl;
          final uri = Uri.parse(
            '$apiBaseUrl/api/patient/${widget.patientId}/health-data',
          );

          await http
              .put(
                uri,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'height': height,
                  'current_weight': currentWeight,
                  'goal_weight': weightGoal,
                  'health_goal': _healthGoal,
                  'activity_level': _activityLevel,
                }),
              )
              .timeout(
                const Duration(seconds: 10),
                onTimeout: () {
                  throw Exception('Connection timeout');
                },
              );
        } catch (e) {
          debugPrint('Error saving health data to backend: $e');
          // Continue anyway - local data is saved
        }
      }

      if (mounted) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'Health goals saved successfully!',
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error saving goals: ${e.toString()}',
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

    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      navigationBar: CupertinoNavigationBar(
        middle: Text(
          'Health Goals',
          style: textTheme.titleLarge?.copyWith(
            decoration: TextDecoration.none,
          ),
        ),
        leading: const IOSBackButton(),
      ),
      child: SafeArea(
        child: _isLoadingData
            ? const Center(child: CupertinoActivityIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Info Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: CupertinoColors.activeBlue.withValues(
                          alpha: 0.1,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: CupertinoColors.activeBlue.withValues(
                            alpha: 0.3,
                          ),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.info,
                            color: CupertinoColors.activeBlue,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Set your daily nutrition targets to track your progress',
                              style: textTheme.bodySmall?.copyWith(
                                color: CupertinoColors.activeBlue,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Nutrition Goals Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Daily Nutrition Goals',
                          style: textTheme.titleLarge?.copyWith(
                            decoration: TextDecoration.none,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          color: CupertinoColors.activeBlue,
                          borderRadius: BorderRadius.circular(8),
                          onPressed: _autoCalculateGoals,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.sparkles,
                                size: 16,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Auto',
                                style: textTheme.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Calories Goal
                    _GoalField(
                      label: 'Calories',
                      unit: 'kcal',
                      controller: _calorieController,
                      icon: CupertinoIcons.flame,
                      iconColor: const Color(0xFFFF9500),
                      textTheme: textTheme,
                    ),
                    const SizedBox(height: 16),

                    // Carbs Goal
                    _GoalField(
                      label: 'Carbohydrates',
                      unit: 'g',
                      controller: _carbController,
                      icon: CupertinoIcons.circle_grid_3x3,
                      iconColor: const Color(0xFF34C759),
                      textTheme: textTheme,
                    ),
                    const SizedBox(height: 16),

                    // Protein Goal
                    _GoalField(
                      label: 'Protein',
                      unit: 'g',
                      controller: _proteinController,
                      icon: CupertinoIcons.star,
                      iconColor: const Color(0xFF007AFF),
                      textTheme: textTheme,
                    ),
                    const SizedBox(height: 16),

                    // Fat Goal
                    _GoalField(
                      label: 'Fat',
                      unit: 'g',
                      controller: _fatController,
                      icon: CupertinoIcons.drop,
                      iconColor: const Color(0xFFFF3B30),
                      textTheme: textTheme,
                    ),
                    const SizedBox(height: 32),

                    // Profile Settings Section
                    Text(
                      'Profile Settings',
                      style: textTheme.titleLarge?.copyWith(
                        decoration: TextDecoration.none,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Health Goal Dropdown
                    _DropdownField(
                      label: 'Health Goal',
                      value: _healthGoal,
                      options: _healthGoalOptions,
                      icon: CupertinoIcons.flag_fill,
                      iconColor: const Color(0xFFFF9500),
                      textTheme: textTheme,
                      onChanged: (value) {
                        setState(() {
                          _healthGoal = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Activity Level Dropdown
                    _DropdownField(
                      label: 'Activity Level',
                      value: _activityLevel,
                      options: _activityLevelOptions,
                      icon: CupertinoIcons.bolt_fill,
                      iconColor: const Color(0xFFFFCC00),
                      textTheme: textTheme,
                      onChanged: (value) {
                        setState(() {
                          _activityLevel = value;
                        });
                      },
                    ),
                    const SizedBox(height: 32),

                    // Weight Goal Section
                    Text(
                      'Body Measurements',
                      style: textTheme.titleLarge?.copyWith(
                        decoration: TextDecoration.none,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Height
                    _GoalField(
                      label: 'Height',
                      unit: 'cm',
                      controller: _heightController,
                      icon: CupertinoIcons.arrow_up_down,
                      iconColor: const Color(0xFF5AC8FA),
                      textTheme: textTheme,
                      isOptional: false,
                    ),
                    const SizedBox(height: 16),

                    // Current Weight
                    _GoalField(
                      label: 'Current Weight',
                      unit: 'kg',
                      controller: _currentWeightController,
                      icon: CupertinoIcons.gauge,
                      iconColor: const Color(0xFFFF9500),
                      textTheme: textTheme,
                      isOptional: false,
                    ),
                    const SizedBox(height: 16),

                    // Target Weight
                    _GoalField(
                      label: 'Target Weight',
                      unit: 'kg',
                      controller: _weightGoalController,
                      icon: CupertinoIcons.chart_bar,
                      iconColor: const Color(0xFF8E8E93),
                      textTheme: textTheme,
                      isOptional: true,
                    ),
                    const SizedBox(height: 32),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: CupertinoButton(
                        color: CupertinoColors.activeBlue,
                        borderRadius: BorderRadius.circular(25),
                        padding: EdgeInsets.zero,
                        onPressed: _isLoading ? null : _saveGoals,
                        child: _isLoading
                            ? const CupertinoActivityIndicator(
                                color: Colors.white,
                              )
                            : Text(
                                'Save Goals',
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

class _GoalField extends StatelessWidget {
  final String label;
  final String unit;
  final TextEditingController controller;
  final IconData icon;
  final Color iconColor;
  final TextTheme textTheme;
  final bool isOptional;

  const _GoalField({
    required this.label,
    required this.unit,
    required this.controller,
    required this.icon,
    required this.iconColor,
    required this.textTheme,
    this.isOptional = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF8E8E93),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: CupertinoTextField(
                        controller: controller,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        placeholder: isOptional ? 'Optional' : 'Enter goal',
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        style: textTheme.titleMedium?.copyWith(
                          decoration: TextDecoration.none,
                        ),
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
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Dropdown Field Widget
class _DropdownField extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> options;
  final IconData icon;
  final Color iconColor;
  final TextTheme textTheme;
  final Function(String?) onChanged;

  const _DropdownField({
    required this.label,
    required this.value,
    required this.options,
    required this.icon,
    required this.iconColor,
    required this.textTheme,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF8E8E93),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () => _showPicker(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            value ?? 'Select $label',
                            style: textTheme.titleMedium?.copyWith(
                              decoration: TextDecoration.none,
                              color: value == null
                                  ? const Color(0xFF8E8E93)
                                  : Colors.black,
                            ),
                          ),
                        ),
                        const Icon(
                          CupertinoIcons.chevron_down,
                          size: 18,
                          color: Color(0xFF8E8E93),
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
    );
  }

  void _showPicker(BuildContext context) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext context) => Container(
        height: 250,
        color: CupertinoColors.systemBackground.resolveFrom(context),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: CupertinoColors.systemBackground.resolveFrom(context),
                  border: const Border(
                    bottom: BorderSide(color: Color(0xFFE5E5EA), width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Done',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoPicker(
                  backgroundColor: CupertinoColors.systemBackground.resolveFrom(
                    context,
                  ),
                  itemExtent: 40,
                  scrollController: FixedExtentScrollController(
                    initialItem: value != null ? options.indexOf(value!) : 0,
                  ),
                  onSelectedItemChanged: (int index) {
                    onChanged(options[index]);
                  },
                  children: options
                      .map((option) => Center(child: Text(option)))
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
