import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api.dart';

/// Service to manage onboarding data and completion status
class OnboardingService {
  static const String _onboardingCompletedKey = 'onboarding_completed';
  static const String _onboardingDataKey = 'onboarding_data';
  static const String _onboardingUserIdKey = 'onboarding_user_id';

  /// Check if onboarding has been completed
  static Future<bool> isOnboardingCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingCompletedKey) ?? false;
  }

  /// Mark onboarding as completed
  static Future<void> setOnboardingCompleted(bool completed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingCompletedKey, completed);
  }

  /// Get the user ID associated with onboarding
  static Future<int?> getOnboardingUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_onboardingUserIdKey);
  }

  /// Set the user ID for onboarding
  static Future<void> setOnboardingUserId(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_onboardingUserIdKey, userId);
  }

  /// Save onboarding data locally (for persistence if app closes)
  static Future<void> saveOnboardingDataLocally(
    Map<String, dynamic> data,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_onboardingDataKey, jsonEncode(data));
  }

  /// Get locally saved onboarding data
  static Future<Map<String, dynamic>?> getOnboardingDataLocally() async {
    final prefs = await SharedPreferences.getInstance();
    final dataString = prefs.getString(_onboardingDataKey);
    if (dataString == null) return null;
    try {
      return jsonDecode(dataString) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// Clear local onboarding data
  static Future<void> clearOnboardingData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_onboardingDataKey);
    await prefs.remove(_onboardingUserIdKey);
  }

  /// Save onboarding data to backend
  static Future<void> saveOnboardingDataToBackend({
    required int userId,
    required String healthGoal,
    required String gender,
    required String? dateOfBirth, // YYYY-MM-DD format
    required double? height, // in cm
    required double? currentWeight, // in kg
    required double? goalWeight, // in kg
    required String activityLevel,
  }) async {
    try {
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse('$apiBaseUrl/api/patient/onboarding');

      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'user_id': userId,
              'health_goal': healthGoal,
              'gender': gender,
              'date_of_birth': dateOfBirth,
              'height': height,
              'current_weight': currentWeight,
              'goal_weight': goalWeight,
              'activity_level': activityLevel,
            }),
          )
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw Exception('Connection timeout');
            },
          );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Success - mark onboarding as completed
        await setOnboardingCompleted(true);
        await clearOnboardingData(); // Clear local cache
      } else {
        final errorBody = jsonDecode(response.body);
        throw Exception(errorBody['error'] ?? 'Failed to save onboarding data');
      }
    } catch (e) {
      // Save locally as backup if backend fails
      await saveOnboardingDataLocally({
        'user_id': userId,
        'health_goal': healthGoal,
        'gender': gender,
        'date_of_birth': dateOfBirth,
        'height': height,
        'current_weight': currentWeight,
        'goal_weight': goalWeight,
        'activity_level': activityLevel,
      });
      rethrow;
    }
  }

  /// Calculate BMI from weight (kg) and height (cm)
  static double? calculateBMI(double? weight, double? height) {
    if (weight == null || height == null || height == 0) return null;
    // Convert height from cm to meters
    final heightInMeters = height / 100;
    return weight / (heightInMeters * heightInMeters);
  }

  /// Get BMI category based on standard WHO guidelines
  static String getBMICategory(double bmi) {
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25) return 'Normal';
    if (bmi < 30) return 'Overweight';
    return 'Obese';
  }

  /// Get age-and-gender specific BMI category with more detailed interpretation
  /// This provides more accurate health assessment
  static String getBMICategoryDetailed({
    required double bmi,
    required String gender,
    required int age,
  }) {
    // For adults (18+), use standard WHO categories with gender considerations
    if (age >= 18) {
      // Women naturally have higher body fat percentage, so adjust slightly
      final adjustedThreshold = gender.toLowerCase() == 'female' ? 0.5 : 0.0;

      if (bmi < 18.5) return 'Underweight';
      if (bmi < 25 + adjustedThreshold) return 'Normal';
      if (bmi < 30 + adjustedThreshold) return 'Overweight';
      return 'Obese';
    }
    // For children and adolescents (under 18), BMI percentiles are used
    // This is a simplified version - in practice, you'd use CDC growth charts
    else {
      if (bmi < 16) return 'Underweight';
      if (bmi < 21) return 'Normal';
      if (bmi < 26) return 'Overweight';
      return 'Obese';
    }
  }

  /// Get detailed BMI interpretation message
  static String getBMIInterpretation({
    required double bmi,
    required String gender,
    required int age,
  }) {
    final category = getBMICategoryDetailed(bmi: bmi, gender: gender, age: age);

    if (age < 18) {
      return '$category (Youth BMI)';
    }

    return category;
  }

  /// Calculate age from date of birth
  static int calculateAge(DateTime dateOfBirth) {
    final now = DateTime.now();
    int age = now.year - dateOfBirth.year;
    if (now.month < dateOfBirth.month ||
        (now.month == dateOfBirth.month && now.day < dateOfBirth.day)) {
      age--;
    }
    return age;
  }

  /// Calculate BMR (Basal Metabolic Rate) using Mifflin-St Jeor Equation
  /// This is the most accurate equation for modern populations
  /// BMR = calories burned at complete rest
  static double calculateBMR({
    required double weight, // in kg
    required double height, // in cm
    required int age, // in years
    required String gender, // 'Male' or 'Female'
  }) {
    // Mifflin-St Jeor Equation:
    // Men: BMR = (10 × weight in kg) + (6.25 × height in cm) - (5 × age in years) + 5
    // Women: BMR = (10 × weight in kg) + (6.25 × height in cm) - (5 × age in years) - 161

    final baseBMR = (10 * weight) + (6.25 * height) - (5 * age);

    if (gender.toLowerCase() == 'male') {
      return baseBMR + 5;
    } else {
      return baseBMR - 161;
    }
  }

  /// Get activity level multiplier for TDEE calculation
  static double getActivityMultiplier(String activityLevel) {
    switch (activityLevel) {
      case 'Sedentary':
        return 1.2; // Little or no exercise
      case 'Lightly Active':
        return 1.375; // Light exercise 1-3 days/week
      case 'Moderately Active':
        return 1.55; // Moderate exercise 3-5 days/week
      case 'Very Active':
        return 1.725; // Hard exercise 6-7 days/week
      case 'Extra Active':
        return 1.9; // Very hard exercise & physical job
      default:
        return 1.2; // Default to sedentary
    }
  }

  /// Calculate TDEE (Total Daily Energy Expenditure)
  /// TDEE = BMR × Activity Level
  static double calculateTDEE({
    required double weight,
    required double height,
    required int age,
    required String gender,
    required String activityLevel,
  }) {
    final bmr = calculateBMR(
      weight: weight,
      height: height,
      age: age,
      gender: gender,
    );
    final activityMultiplier = getActivityMultiplier(activityLevel);
    return bmr * activityMultiplier;
  }

  /// Calculate daily calorie goal based on weight goal and timeframe
  /// Uses safe weight loss/gain rates: 0.5-1 kg per week
  static double calculateDailyCalorieGoal({
    required double currentWeight,
    required double goalWeight,
    required double height,
    required int age,
    required String gender,
    required String activityLevel,
    required String healthGoal,
  }) {
    // Calculate TDEE (maintenance calories)
    final tdee = calculateTDEE(
      weight: currentWeight,
      height: height,
      age: age,
      gender: gender,
      activityLevel: activityLevel,
    );

    // Determine calorie adjustment based on goal
    final weightDifference = goalWeight - currentWeight;

    // Safe weight change: 0.5-1 kg per week
    // 1 kg fat ≈ 7700 calories
    // For 0.5 kg/week loss: -550 cal/day (7700 ÷ 2 ÷ 7)
    // For 1 kg/week loss: -1100 cal/day (7700 ÷ 7)

    double calorieAdjustment = 0;

    if (healthGoal.contains('Lose weight') || weightDifference < -2) {
      // Weight loss: deficit of 500-700 calories
      calorieAdjustment = -600;
    } else if (healthGoal.contains('Gain weight') ||
        healthGoal.contains('Build muscle') ||
        weightDifference > 2) {
      // Weight gain: surplus of 300-500 calories
      calorieAdjustment = 400;
    } else {
      // Maintenance or slight adjustment
      calorieAdjustment = 0;
    }

    final goalCalories = tdee + calorieAdjustment;

    // Safety checks: never go below 1200 (women) or 1500 (men) calories
    final minimumCalories = gender.toLowerCase() == 'female' ? 1200.0 : 1500.0;
    final maximumCalories = tdee + 800; // Cap surplus at +800

    return goalCalories.clamp(minimumCalories, maximumCalories);
  }

  /// Calculate macronutrient goals based on calorie goal, health goal, and body weight
  /// Returns: {carbs: g, protein: g, fat: g}
  /// Uses evidence-based recommendations from sports nutrition and medical guidelines
  static Map<String, double> calculateMacroGoals({
    required double dailyCalories,
    required String healthGoal,
    required double currentWeight,
  }) {
    double proteinGrams;
    double fatGrams;
    double carbGrams;

    // PROTEIN: Calculate based on body weight (most important for preservation)
    if (healthGoal.contains('Build muscle')) {
      // High protein for muscle synthesis: 2.0g per kg
      proteinGrams = currentWeight * 2.0;
    } else if (healthGoal.contains('Very Active') ||
        healthGoal.contains('Extra Active')) {
      // Active individuals need more protein: 1.6g per kg
      proteinGrams = currentWeight * 1.6;
    } else if (healthGoal.contains('Lose weight')) {
      // Higher protein to preserve muscle during deficit: 2.2g per kg
      proteinGrams = currentWeight * 2.2;
    } else if (healthGoal.contains('Manage diabetes')) {
      // Moderate protein for blood sugar stability: 1.2g per kg
      proteinGrams = currentWeight * 1.2;
    } else {
      // Standard recommendation: 1.0g per kg (RDA is 0.8, this is safer)
      proteinGrams = currentWeight * 1.0;
    }

    // FAT: Calculate essential fats first (20-35% of calories)
    double fatPercent;
    if (healthGoal.contains('Build muscle') ||
        healthGoal.contains('Very Active')) {
      // Moderate fat to allow more carbs for energy: 25%
      fatPercent = 0.25;
    } else if (healthGoal.contains('Lose weight')) {
      // Higher fat for satiety and hormone health: 30%
      fatPercent = 0.30;
    } else if (healthGoal.contains('Manage diabetes')) {
      // Moderate fat for blood sugar control: 30%
      fatPercent = 0.30;
    } else {
      // Balanced: 30%
      fatPercent = 0.30;
    }

    fatGrams = (dailyCalories * fatPercent) / 9;

    // CARBS: Fill the rest with carbohydrates
    // Calculate remaining calories after protein and fat
    final proteinCalories = proteinGrams * 4;
    final fatCalories = fatGrams * 9;
    final remainingCalories = dailyCalories - proteinCalories - fatCalories;

    // Ensure minimum carbs for brain function (130g minimum)
    carbGrams = (remainingCalories / 4).clamp(130.0, double.infinity);

    // Special case for diabetes: ensure carbs don't exceed 50% of calories
    if (healthGoal.contains('Manage diabetes')) {
      final maxCarbCalories = dailyCalories * 0.50;
      final maxCarbGrams = maxCarbCalories / 4;
      if (carbGrams > maxCarbGrams) {
        carbGrams = maxCarbGrams;
        // Adjust fat upward to meet calorie target
        final adjustedFatCalories =
            dailyCalories - proteinCalories - (carbGrams * 4);
        fatGrams = adjustedFatCalories / 9;
      }
    }

    return {
      'carbs': carbGrams.roundToDouble(),
      'protein': proteinGrams.roundToDouble(),
      'fat': fatGrams.roundToDouble(),
    };
  }
}
