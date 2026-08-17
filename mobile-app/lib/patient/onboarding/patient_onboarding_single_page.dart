import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/onboarding_service.dart';
import '../../widgets/custom_dialogs.dart';
import '../patient_homepage.dart';

class PatientOnboardingSinglePage extends StatefulWidget {
  final int userId;
  final String userName;
  final String? userEmail;

  const PatientOnboardingSinglePage({
    super.key,
    required this.userId,
    required this.userName,
    this.userEmail,
  });

  @override
  State<PatientOnboardingSinglePage> createState() =>
      _PatientOnboardingSinglePageState();
}

class _PatientOnboardingSinglePageState
    extends State<PatientOnboardingSinglePage> {
  final _formKey = GlobalKey<FormState>();

  // Form controllers and values
  String? _selectedHealthGoal;
  String? _selectedGender;
  DateTime? _selectedDateOfBirth;
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _currentWeightController =
      TextEditingController();
  final TextEditingController _goalWeightController = TextEditingController();
  String? _selectedActivityLevel;

  final TextEditingController _dobController = TextEditingController();

  // BMI tracking
  double? _currentBMI;
  double? _goalBMI;

  final List<String> _healthGoals = [
    'Stay fit & healthy',
    'Lose weight',
    'Gain weight',
    'Build muscle',
    'Manage diabetes',
    'Improve nutrition',
  ];

  final List<String> _genders = ['Male', 'Female'];

  final List<Map<String, String>> _activityLevels = [
    {'title': 'Sedentary', 'subtitle': 'Little or no exercise'},
    {'title': 'Lightly Active', 'subtitle': 'Light exercise 1-3 days/week'},
    {
      'title': 'Moderately Active',
      'subtitle': 'Moderate exercise 3-5 days/week',
    },
    {'title': 'Very Active', 'subtitle': 'Hard exercise 6-7 days/week'},
    {'title': 'Extra Active', 'subtitle': 'Very hard exercise & physical job'},
  ];

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadSavedProgress();
  }

  @override
  void dispose() {
    _heightController.dispose();
    _currentWeightController.dispose();
    _goalWeightController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedProgress() async {
    final savedData = await OnboardingService.getOnboardingDataLocally();
    if (savedData != null && mounted) {
      setState(() {
        _selectedHealthGoal = savedData['health_goal'] as String?;
        _selectedGender = savedData['gender'] as String?;

        if (savedData['date_of_birth'] != null) {
          try {
            _selectedDateOfBirth = DateTime.parse(
              savedData['date_of_birth'] as String,
            );
            _dobController.text = DateFormat(
              'MMM dd, yyyy',
            ).format(_selectedDateOfBirth!);
          } catch (e) {
            debugPrint('Error parsing saved date: $e');
          }
        }

        if (savedData['height'] != null) {
          final height = savedData['height'];
          if (height is num) {
            _heightController.text = height.toStringAsFixed(1);
          } else if (height is String) {
            _heightController.text = height;
          }
        }
        if (savedData['current_weight'] != null) {
          final weight = savedData['current_weight'];
          if (weight is num) {
            _currentWeightController.text = weight.toStringAsFixed(1);
          } else if (weight is String) {
            _currentWeightController.text = weight;
          }
        }
        if (savedData['goal_weight'] != null) {
          final goalWeight = savedData['goal_weight'];
          if (goalWeight is num) {
            _goalWeightController.text = goalWeight.toStringAsFixed(1);
          } else if (goalWeight is String) {
            _goalWeightController.text = goalWeight;
          }
        }
        _selectedActivityLevel = savedData['activity_level'] as String?;
      });

      // Calculate BMI after loading data
      _calculateBMI();
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final now = DateTime.now();
    final initialDate =
        _selectedDateOfBirth ?? DateTime(now.year - 25, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF007AFF),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDateOfBirth = picked;
        _dobController.text = DateFormat('MMM dd, yyyy').format(picked);
      });
      _calculateBMI(); // Recalculate BMI with new age
    }
  }

  void _calculateBMI() {
    final height = double.tryParse(_heightController.text);
    final currentWeight = double.tryParse(_currentWeightController.text);
    final goalWeight = double.tryParse(_goalWeightController.text);

    if (height != null && height > 0) {
      setState(() {
        if (currentWeight != null && currentWeight > 0) {
          _currentBMI = OnboardingService.calculateBMI(currentWeight, height);
        } else {
          _currentBMI = null;
        }

        if (goalWeight != null && goalWeight > 0) {
          _goalBMI = OnboardingService.calculateBMI(goalWeight, height);
        } else {
          _goalBMI = null;
        }
      });
    }
  }

  String _getBMICategory(double bmi) {
    // Use age and gender-specific interpretation if available
    if (_selectedGender != null && _selectedDateOfBirth != null) {
      final age = OnboardingService.calculateAge(_selectedDateOfBirth!);
      return OnboardingService.getBMICategoryDetailed(
        bmi: bmi,
        gender: _selectedGender!,
        age: age,
      );
    }
    // Fallback to standard BMI category
    return OnboardingService.getBMICategory(bmi);
  }

  Color _getBMIColor(double bmi) {
    final category = _getBMICategory(bmi);
    if (category.contains('Underweight')) {
      return const Color(0xFFFF9800); // Orange
    }
    if (category.contains('Normal')) {
      return const Color(0xFF4CAF50); // Green
    }
    if (category.contains('Overweight')) {
      return const Color(0xFFFF9800); // Orange
    }
    return const Color(0xFFF44336); // Red (Obese)
  }

  String _getAgeText() {
    if (_selectedDateOfBirth == null) return '';

    final now = DateTime.now();
    final birthDate = _selectedDateOfBirth!;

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

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please fill in all required fields',
      );
      return;
    }

    if (_selectedHealthGoal == null) {
      CustomDialogs.showErrorSnackBar(context, 'Please select a health goal');
      return;
    }
    if (_selectedGender == null) {
      CustomDialogs.showErrorSnackBar(context, 'Please select your gender');
      return;
    }
    if (_selectedDateOfBirth == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please select your date of birth',
      );
      return;
    }
    if (_selectedActivityLevel == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please select your activity level',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final height = double.parse(_heightController.text);
      final currentWeight = double.parse(_currentWeightController.text);
      final goalWeight = double.parse(_goalWeightController.text);
      final dateOfBirth = DateFormat(
        'yyyy-MM-dd',
      ).format(_selectedDateOfBirth!);

      await OnboardingService.saveOnboardingDataToBackend(
        userId: widget.userId,
        healthGoal: _selectedHealthGoal!,
        gender: _selectedGender!,
        dateOfBirth: dateOfBirth,
        height: height,
        currentWeight: currentWeight,
        goalWeight: goalWeight,
        activityLevel: _selectedActivityLevel!,
      );

      // Calculate and save nutrition goals based on user data
      final age = OnboardingService.calculateAge(_selectedDateOfBirth!);
      final dailyCalories = OnboardingService.calculateDailyCalorieGoal(
        currentWeight: currentWeight,
        goalWeight: goalWeight,
        height: height,
        age: age,
        gender: _selectedGender!,
        activityLevel: _selectedActivityLevel!,
        healthGoal: _selectedHealthGoal!,
      );

      final macros = OnboardingService.calculateMacroGoals(
        dailyCalories: dailyCalories,
        healthGoal: _selectedHealthGoal!,
        currentWeight: currentWeight,
      );

      // Save nutrition goals to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final userId = widget.userId;
      // Use same key format as homepage: patient_{userId}_{suffix}
      await prefs.setDouble('patient_${userId}_calorie_goal', dailyCalories);
      await prefs.setDouble('patient_${userId}_carb_goal', macros['carbs']!);
      await prefs.setDouble(
        'patient_${userId}_protein_goal',
        macros['protein']!,
      );
      await prefs.setDouble('patient_${userId}_fat_goal', macros['fat']!);

      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        CustomDialogs.showSuccessSnackBar(
          context,
          'Profile completed successfully!',
        );

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PatientHomepage(
              userName: widget.userName,
              userId: widget.userId,
              userEmail: widget.userEmail,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        CustomDialogs.showErrorSnackBar(
          context,
          'Error saving data: ${e.toString()}',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color iosBlue = Color(0xFF007AFF);
    const Color textGrey = Color(0xFF8E8E93);
    const Color fieldBackground = Color(0xFFF2F2F7);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE3F2FD), Color(0xFFFAFAFA), Color(0xFFFFF5F0)],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Logo
                  Center(
                    child: SizedBox(
                      width: 100,
                      height: 100,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          'assets/images/glucowise_logo.png',
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Title
                  const Text(
                    'Complete Your Profile',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Help us personalize your health journey',
                    style: TextStyle(fontSize: 15, color: textGrey),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 32),

                  // Health Goal Section
                  _buildSectionTitle('Health Goal'),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _healthGoals.map((goal) {
                        final isSelected = _selectedHealthGoal == goal;
                        return InkWell(
                          onTap: () =>
                              setState(() => _selectedHealthGoal = goal),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected ? iosBlue : fieldBackground,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              goal,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : Colors.black87,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Gender Section
                  _buildSectionTitle('Gender'),
                  const SizedBox(height: 12),
                  Row(
                    children: _genders.map((gender) {
                      final isSelected = _selectedGender == gender;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: gender == _genders.first ? 8 : 0,
                            left: gender == _genders.last ? 8 : 0,
                          ),
                          child: InkWell(
                            onTap: () {
                              setState(() => _selectedGender = gender);
                              _calculateBMI(); // Recalculate BMI with new gender
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color: isSelected ? iosBlue : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? iosBlue
                                      : const Color(0xFFE5E5EA),
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  gender,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 24),

                  // Date of Birth
                  _buildSectionTitle('Date of Birth'),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: TextFormField(
                      controller: _dobController,
                      readOnly: true,
                      onTap: () => _selectDate(context),
                      decoration: const InputDecoration(
                        hintText: 'Select your date of birth',
                        hintStyle: TextStyle(color: textGrey, fontSize: 15),
                        border: InputBorder.none,
                        isDense: true,
                        suffixIcon: Icon(Icons.calendar_today, color: iosBlue),
                      ),
                      style: const TextStyle(fontSize: 16, color: Colors.black),
                      validator: (value) {
                        if (_selectedDateOfBirth == null) {
                          return 'Please select your date of birth';
                        }
                        return null;
                      },
                    ),
                  ),

                  // Age Display
                  if (_selectedDateOfBirth != null) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cake,
                            size: 16,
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

                  const SizedBox(height: 24),

                  // Physical Stats Section
                  _buildSectionTitle('Physical Stats'),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Height (cm)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _heightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (value) => _calculateBMI(),
                          decoration: const InputDecoration(
                            hintText: 'Enter your height',
                            hintStyle: TextStyle(color: textGrey, fontSize: 15),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.black,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter your height';
                            }
                            final height = double.tryParse(value);
                            if (height == null || height <= 0 || height > 300) {
                              return 'Please enter a valid height';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 16),

                        const Text(
                          'Current Weight (kg)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _currentWeightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (value) => _calculateBMI(),
                          decoration: const InputDecoration(
                            hintText: 'Enter your current weight',
                            hintStyle: TextStyle(color: textGrey, fontSize: 15),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.black,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter your current weight';
                            }
                            final weight = double.tryParse(value);
                            if (weight == null || weight <= 0 || weight > 500) {
                              return 'Please enter a valid weight';
                            }
                            return null;
                          },
                        ),

                        // Current BMI Display
                        if (_currentBMI != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _getBMIColor(
                                _currentBMI!,
                              ).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _getBMIColor(_currentBMI!),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.monitor_weight,
                                  size: 16,
                                  color: _getBMIColor(_currentBMI!),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'BMI: ${_currentBMI!.toStringAsFixed(1)} - ${_getBMICategory(_currentBMI!)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _getBMIColor(_currentBMI!),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 16),

                        const Text(
                          'Goal Weight (kg)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _goalWeightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (value) => _calculateBMI(),
                          decoration: const InputDecoration(
                            hintText: 'Enter your goal weight',
                            hintStyle: TextStyle(color: textGrey, fontSize: 15),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.black,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter your goal weight';
                            }
                            final weight = double.tryParse(value);
                            if (weight == null || weight <= 0 || weight > 500) {
                              return 'Please enter a valid weight';
                            }
                            return null;
                          },
                        ),

                        // Goal BMI Display
                        if (_goalBMI != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _getBMIColor(_goalBMI!).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _getBMIColor(_goalBMI!),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.flag,
                                  size: 16,
                                  color: _getBMIColor(_goalBMI!),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Goal BMI: ${_goalBMI!.toStringAsFixed(1)} - ${_getBMICategory(_goalBMI!)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _getBMIColor(_goalBMI!),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // BMI Info Note
                  if (_currentBMI != null || _goalBMI != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF007AFF).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF007AFF).withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 20,
                            color: Color(0xFF007AFF),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedGender != null &&
                                      _selectedDateOfBirth != null
                                  ? 'BMI is personalized based on your age and gender'
                                  : 'Complete gender & age for personalized BMI',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF007AFF),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Activity Level Section
                  _buildSectionTitle('Activity Level'),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: _activityLevels.asMap().entries.map((entry) {
                        final index = entry.key;
                        final activity = entry.value;
                        final isSelected =
                            _selectedActivityLevel == activity['title'];
                        final isLast = index == _activityLevels.length - 1;

                        return Column(
                          children: [
                            InkWell(
                              onTap: () => setState(
                                () =>
                                    _selectedActivityLevel = activity['title'],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? iosBlue.withOpacity(0.1)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            activity['title']!,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: isSelected
                                                  ? iosBlue
                                                  : Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            activity['subtitle']!,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: textGrey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected)
                                      const Icon(
                                        Icons.check_circle,
                                        color: iosBlue,
                                        size: 24,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            if (!isLast)
                              const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: iosBlue,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFE5E5EA),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : const Text('Complete Profile'),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
      ),
    );
  }
}
