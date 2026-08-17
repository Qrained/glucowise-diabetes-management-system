import 'dart:typed_data';
import 'dart:convert';
import 'package:csv/csv.dart';

class CsvImportService {
  /// Import meal plan data from CSV file
  /// Returns: Map with dayNumber as key, Map with mealType as key, and meal data as value
  static Future<Map<int, Map<String, Map<String, dynamic>>>> importMealPlan(
    Uint8List bytes,
  ) async {
    try {
      print('═══════════════════════════════════════');
      print('📥 CSV IMPORT SERVICE: Starting...');
      print('═══════════════════════════════════════');
      print('File size: ${bytes.length} bytes');

      // Decode bytes to string
      print('\n🔓 Step 1: Decoding CSV...');
      final csvString = utf8.decode(bytes);
      print('✅ CSV decoded successfully');
      print('Content length: ${csvString.length} characters');

      // Parse CSV
      print('\n📊 Step 2: Parsing CSV...');
      final List<List<dynamic>> rows = const CsvToListConverter().convert(
        csvString,
        eol: '\n',
        fieldDelimiter: ',',
      );
      print('✅ CSV parsed successfully');
      print('Total rows: ${rows.length}');

      if (rows.isEmpty) {
        throw Exception('CSV file is empty');
      }

      // Show header
      print('\n📋 Step 3: Header row:');
      if (rows.isNotEmpty) {
        final headerRow = rows[0];
        for (var i = 0; i < headerRow.length; i++) {
          print('  Column $i: ${headerRow[i]}');
        }
      }

      // Result structure
      final Map<int, Map<String, Map<String, dynamic>>> mealEntries = {};

      print('\n🔄 Step 4: Processing data rows...');
      int successCount = 0;
      int skipCount = 0;

      // Skip header row (index 0) and start from index 1
      for (var i = 1; i < rows.length; i++) {
        final row = rows[i];

        // Check if row has enough columns
        if (row.length < 4) {
          print('⚠️ Row $i: Skipped (only ${row.length} columns)');
          skipCount++;
          continue;
        }

        // Extract data from columns
        final dayText = row[0].toString().trim();
        final mealTypeText = row[1].toString().trim();
        final description = row[2].toString().trim();
        final caloriesText = row[3].toString().trim();

        // Debug: Show first few rows
        if (i <= 3) {
          print('Row $i data:');
          print('  Day: "$dayText"');
          print('  Meal Type: "$mealTypeText"');
          print('  Description: "$description"');
          print('  Calories: "$caloriesText"');
        }

        // Skip if essential data is missing
        if (dayText.isEmpty || mealTypeText.isEmpty || description.isEmpty) {
          print('⚠️ Row $i: Skipped (empty day/meal/description)');
          skipCount++;
          continue;
        }

        // Convert day name to day number
        final dayNumber = _dayNameToNumber(dayText);
        if (dayNumber == -1) {
          print('⚠️ Row $i: Invalid day name: "$dayText"');
          skipCount++;
          continue;
        }

        // Normalize meal type
        final mealType = _normalizeMealType(mealTypeText);
        if (mealType.isEmpty) {
          print('⚠️ Row $i: Invalid meal type: "$mealTypeText"');
          skipCount++;
          continue;
        }

        // Parse calories
        int? calories;
        try {
          if (caloriesText.isNotEmpty) {
            final cleanCalories = caloriesText.replaceAll(RegExp(r'[^\d]'), '');
            calories = int.tryParse(cleanCalories);
          }
        } catch (e) {
          print('⚠️ Row $i: Could not parse calories: "$caloriesText"');
          calories = null;
        }

        // Initialize day map if not exists
        if (!mealEntries.containsKey(dayNumber)) {
          mealEntries[dayNumber] = {};
        }

        // Store meal data
        mealEntries[dayNumber]![mealType] = {
          'description': description,
          'calories': calories,
        };

        successCount++;
        if (i <= 3) {
          print('✅ Row $i: Stored as Day $dayNumber - $mealType');
        }
      }

      print('\n═══════════════════════════════════════');
      print('📊 IMPORT SUMMARY');
      print('═══════════════════════════════════════');
      print('Total rows processed: ${rows.length - 1}');
      print('Successfully imported: $successCount');
      print('Skipped: $skipCount');
      print('Days found: ${mealEntries.keys.length}');
      print('═══════════════════════════════════════\n');

      if (mealEntries.isEmpty) {
        throw Exception('No valid meal data found in CSV file');
      }

      return mealEntries;
    } catch (e, stackTrace) {
      print('\n❌ FATAL ERROR in CsvImportService:');
      print('Error: ${e.toString()}');
      print('Stack trace:');
      print(stackTrace.toString());
      print('═══════════════════════════════════════\n');
      throw Exception('Failed to import CSV file: ${e.toString()}');
    }
  }

  /// Convert day name to day number (1-7)
  static int _dayNameToNumber(String dayName) {
    final day = dayName.toLowerCase();

    // Full names
    if (day.contains('monday') || day.contains('mon')) return 1;
    if (day.contains('tuesday') || day.contains('tue')) return 2;
    if (day.contains('wednesday') || day.contains('wed')) return 3;
    if (day.contains('thursday') || day.contains('thu')) return 4;
    if (day.contains('friday') || day.contains('fri')) return 5;
    if (day.contains('saturday') || day.contains('sat')) return 6;
    if (day.contains('sunday') || day.contains('sun')) return 7;

    // Try to parse as number (Day 1, Day 2, etc.)
    final numMatch = RegExp(r'\d+').firstMatch(day);
    if (numMatch != null) {
      final num = int.tryParse(numMatch.group(0)!);
      if (num != null && num >= 1 && num <= 7) {
        return num;
      }
    }

    return -1; // Invalid day
  }

  /// Normalize meal type to standard format
  static String _normalizeMealType(String mealType) {
    final meal = mealType.toLowerCase().trim();

    if (meal.contains('breakfast') || meal.contains('brkfst')) {
      return 'Breakfast';
    }
    if (meal.contains('snack') || meal.contains('snk')) {
      return 'Snack';
    }
    if (meal.contains('lunch') || meal.contains('lnch')) {
      return 'Lunch';
    }
    if (meal.contains('dinner') || meal.contains('dnnr')) {
      return 'Dinner';
    }
    if (meal.contains('dessert') || meal.contains('dsrt')) {
      return 'Dessert';
    }

    return ''; // Invalid meal type
  }

  /// Validate imported data
  static Map<String, dynamic> validateImportedData(
    Map<int, Map<String, Map<String, dynamic>>> mealEntries,
  ) {
    int totalMeals = 0;
    int mealsWithCalories = 0;
    final List<String> warnings = [];
    final List<String> errors = [];

    // Check each day
    for (int day = 1; day <= 7; day++) {
      if (!mealEntries.containsKey(day)) {
        warnings.add('Day $day (${_dayNumberToName(day)}) has no meals');
        continue;
      }

      final dayMeals = mealEntries[day]!;

      // Check each meal type
      const expectedMeals = [
        'Breakfast',
        'Snack',
        'Lunch',
        'Dinner',
        'Dessert',
      ];
      for (var mealType in expectedMeals) {
        if (!dayMeals.containsKey(mealType)) {
          warnings.add('${_dayNumberToName(day)} is missing $mealType');
        } else {
          totalMeals++;
          final meal = dayMeals[mealType]!;

          if (meal['calories'] != null) {
            mealsWithCalories++;
          } else {
            warnings.add('${_dayNumberToName(day)} $mealType has no calories');
          }

          if (meal['description'] == null ||
              meal['description'].toString().isEmpty) {
            errors.add('${_dayNumberToName(day)} $mealType has no description');
          }
        }
      }
    }

    return {
      'totalMeals': totalMeals,
      'mealsWithCalories': mealsWithCalories,
      'warnings': warnings,
      'errors': errors,
      'isValid': errors.isEmpty && totalMeals > 0,
    };
  }

  /// Convert day number to day name
  static String _dayNumberToName(int dayNumber) {
    switch (dayNumber) {
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      case 7:
        return 'Sunday';
      default:
        return 'Day $dayNumber';
    }
  }

  /// Create a sample CSV template string
  static String createSampleTemplate() {
    return '''Day,Meal Type,Description,Calories
Monday,Breakfast,Oatmeal with berries and honey,350
Monday,Snack,Apple with 10 almonds,150
Monday,Lunch,Grilled chicken breast with brown rice,500
Monday,Dinner,Baked salmon with quinoa and vegetables,450
Monday,Dessert,Greek yogurt with honey,120
Tuesday,Breakfast,Scrambled eggs with whole wheat toast,400
Tuesday,Snack,Banana with peanut butter,180
Tuesday,Lunch,Tuna salad with mixed greens,520
Tuesday,Dinner,Grilled tofu with vegetables,480
Tuesday,Dessert,Mixed berries,80
Wednesday,Breakfast,Greek yogurt with granola,380
Wednesday,Snack,Carrot sticks with hummus,120
Wednesday,Lunch,Turkey sandwich on whole grain,550
Wednesday,Dinner,Grilled chicken with sweet potato,520
Wednesday,Dessert,Dark chocolate squares,100''';
  }
}