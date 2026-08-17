import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../config/api.dart';
import '../../widgets/custom_dialogs.dart';
import '../../services/meal_plan_pdf_service.dart';

class PatientMealPlanDetailPageVertical extends StatefulWidget {
  final int patientId;
  final Map<String, dynamic> template;

  const PatientMealPlanDetailPageVertical({
    super.key,
    required this.patientId,
    required this.template,
  });

  @override
  State<PatientMealPlanDetailPageVertical> createState() =>
      _PatientMealPlanDetailPageVerticalState();
}

class _PatientMealPlanDetailPageVerticalState
    extends State<PatientMealPlanDetailPageVertical> {
  
  late PageController _pageController;
  int _currentDay = 0; // 0-indexed (0 = Monday)
  bool _isGeneratingPdf = false;

  // Meal completion tracking
  Map<String, bool> _mealCompletions = {};
  Map<String, dynamic>? _weekSummary;
  final int _currentWeek = 1;

  // Organized meal data
  final Map<int, Map<String, Map<String, dynamic>>> _organizedEntries = {};

  static const List<String> _mealTypes = [
    'Breakfast',
    'Snack',
    'Lunch',
    'Dinner',
    'Dessert',
  ];

  static const List<String> _dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  // Desaturated iOS-style colors
  final Map<String, Color> _mealColors = {
    'Breakfast': const Color(0xFFFF9F0A), // Softer orange
    'Snack': const Color(0xFF32ADE6),     // Softer blue
    'Lunch': const Color(0xFF34C759),     // Softer green
    'Dinner': const Color(0xFFAF52DE),    // Softer purple
    'Dessert': const Color(0xFFFF375F),   // Softer red
  };

  final Map<String, IconData> _mealIconsData = {
    'Breakfast': CupertinoIcons.sunrise_fill,
    'Snack': CupertinoIcons.heart_fill,
    'Lunch': CupertinoIcons.sun_max_fill,
    'Dinner': CupertinoIcons.moon_stars_fill,
    'Dessert': CupertinoIcons.sparkles,
  };

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentDay);
    _organizeEntries();
    _loadMealCompletions();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _organizeEntries() {
    final entries = (widget.template['entries'] as List?) ?? [];
    _organizedEntries.clear();
    
    for (var entry in entries) {
      final dayNumber = entry['day_number'] as int;
      final mealType = entry['meal_type'] as String;
      
      if (!_organizedEntries.containsKey(dayNumber)) {
        _organizedEntries[dayNumber] = {};
      }
      
      _organizedEntries[dayNumber]![mealType] = {
        'description': entry['meal_description'] ?? '',
        'calories': entry['calories'],
      };
    }
  }

  Future<void> _loadMealCompletions() async {
    try {
      final templateId = widget.template['id'];
      final response = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/patients/${widget.patientId}/meal-completion/$templateId?week_number=$_currentWeek',
        ),
      );

      if (response.statusCode == 200) {
        final List<dynamic> completions = json.decode(response.body);
        final Map<String, bool> completionMap = {};
        
        for (var completion in completions) {
          final key = '${completion['day_number']}_${completion['meal_type']}';
          completionMap[key] = completion['is_completed'] == 1;
        }

        if (mounted) {
          setState(() {
            _mealCompletions = completionMap;
          });
        }

        _loadWeeklySummary();
      }
    } catch (e) {
      debugPrint('Error loading meal completions: $e');
    }
  }

  Future<void> _loadWeeklySummary() async {
    try {
      final templateId = widget.template['id'];
      final response = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/patients/${widget.patientId}/meal-completion/$templateId/summary?week_number=$_currentWeek',
        ),
      );

      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _weekSummary = json.decode(response.body);
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading weekly summary: $e');
    }
  }

  Future<void> _toggleMealCompletion(int dayNumber, String mealType) async {
    final key = '${dayNumber}_$mealType';
    final currentStatus = _mealCompletions[key] ?? false;

    // Optimistic update
    setState(() {
      _mealCompletions[key] = !currentStatus;
    });

    try {
      final templateId = widget.template['id'];
      final response = await http.post(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/patients/${widget.patientId}/meal-completion/toggle',
        ),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'template_id': templateId,
          'day_number': dayNumber,
          'meal_type': mealType,
          'week_number': _currentWeek,
        }),
      );

      if (response.statusCode == 200) {
        _loadWeeklySummary();
      } else {
        // Revert on error
        if (mounted) {
          setState(() {
            _mealCompletions[key] = currentStatus;
          });
        }
      }
    } catch (e) {
      // Revert on error
      if (mounted) {
        setState(() {
          _mealCompletions[key] = currentStatus;
        });
      }
    }
  }

  Future<void> _generatePdf() async {
    setState(() => _isGeneratingPdf = true);

    try {
      final templateName = widget.template['name'] ?? 'Meal Plan';
      final durationDays = widget.template['duration_days'] ?? 7;
      
      await MealPlanPdfService.generateAndSharePdf(
        templateName: templateName,
        durationDays: durationDays,
        patientName: 'Patient',
        organizedEntries: _organizedEntries,
        targetCalories: widget.template['target_calories'] ?? 0,
        targetCarbs: widget.template['target_carbs'] ?? 0,
        targetProtein: widget.template['target_protein'] ?? 0,
        targetFat: widget.template['target_fat'] ?? 0,
        nutritionistNote: widget.template['nutritionist_note'],
        nutritionistName: widget.template['nutritionist_name'],
        weekNumber: _currentWeek,
      );

      if (mounted) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'PDF generated successfully!',
        );
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to generate PDF: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGeneratingPdf = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final templateName = widget.template['name'] ?? 'Meal Plan';
    final description = widget.template['description'] ?? '';

    // Calculate progress
    final totalMeals = _weekSummary?['total_meals'] ?? 0;
    final completedMeals = _weekSummary?['completed_meals'] ?? 0;
    final completionPercentage = totalMeals > 0
        ? ((completedMeals / totalMeals) * 100).toInt()
        : 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      // NO APPBAR - removes the back button completely
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Header Section (replaces AppBar) - iOS REDESIGN
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(
                  // Softer blue gradient
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF4A90E2), // Softer blue
                      Color(0xFF2F80ED), // Lighter gradient end
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Template name and description
                          Text(
                            templateName,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w600, // Semibold instead of bold
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                          if (description.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              description,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w400, // Regular
                                color: Colors.white.withValues(alpha: 0.9),
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),

                          // Week Progress Card - REDESIGNED
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(24), // Larger corner radius
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08), // Very soft shadow
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Week $_currentWeek Progress',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w500, // Medium
                                            color: Colors.white.withValues(alpha: 0.85),
                                            letterSpacing: -0.2,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '$completionPercentage%',
                                          style: const TextStyle(
                                            fontSize: 42,
                                            fontWeight: FontWeight.w700, // Bold for emphasis
                                            color: Colors.white,
                                            height: 1.1,
                                            letterSpacing: -1,
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Inline meals completed badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            '$completedMeals/$totalMeals',
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                              height: 1,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'meals',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.white.withValues(alpha: 0.8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                // Slimmer progress bar
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: completionPercentage / 100,
                                    backgroundColor: Colors.white.withValues(alpha: 0.3),
                                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                    minHeight: 6, // Slimmer (was 12)
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Day Selector - POLISHED iOS STYLE
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.only(top: 20, bottom: 16),
                height: 64, // Reduced height (was 70)
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: 7,
                  itemBuilder: (context, index) {
                    final isSelected = _currentDay == index;
                    final dayNumber = index + 1;

                    // Check if all meals are completed for this day
                    bool isDayComplete = true;
                    for (var mealType in _mealTypes) {
                      final entry = _organizedEntries[dayNumber]?[mealType];
                      if (entry != null && entry['description'].toString().isNotEmpty) {
                        final key = '${dayNumber}_$mealType';
                        if (_mealCompletions[key] != true) {
                          isDayComplete = false;
                          break;
                        }
                      }
                    }

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _currentDay = index;
                        });
                        _pageController.animateToPage(
                          index,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      },
                      child: Container(
                        width: 58, // Slightly narrower
                        margin: const EdgeInsets.only(right: 14), // Increased spacing
                        decoration: BoxDecoration(
                          // Solid blue for selected (no gradient)
                          color: isSelected
                              ? const Color(0xFF007AFF)
                              : const Color(0xFFF2F2F7), // Light gray background (no border)
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : [],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _dayNames[index].substring(0, 3),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF8E8E93),
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600, // Semibold instead of bold
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF1C1C1E),
                                letterSpacing: -0.5,
                              ),
                            ),
                            if (isDayComplete) ...[
                              const SizedBox(height: 2),
                              Icon(
                                CupertinoIcons.checkmark_circle_fill,
                                size: 13,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF34C759),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // PageView for days
            SliverToBoxAdapter(
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.6, // Fixed height
                child: PageView.builder(
                  controller: _pageController,
                  onPageChanged: (index) {
                    setState(() {
                      _currentDay = index;
                    });
                  },
                  itemCount: 7,
                  itemBuilder: (context, index) {
                    final dayNumber = index + 1;
                    return _buildDayContent(dayNumber);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildDayContent(int dayNumber) {
    final targetCalories = widget.template['target_calories'] ?? 0;
    final consumedCalories = _calculateConsumedCalories(dayNumber); // ✅ Use consumed, not total!
    final remaining = targetCalories - consumedCalories;
    final percentage = targetCalories > 0 
        ? ((consumedCalories / targetCalories) * 100).clamp(0, 150).toInt() 
        : 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Meal cards
          ..._mealTypes.map((mealType) {
            return _buildMealCard(dayNumber, mealType);
          }),

          const SizedBox(height: 16),

          // Daily Nutrition - COMPACT iOS REDESIGN
          Container(
            padding: const EdgeInsets.all(16), // Reduced from 20
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7), // Very light gray (neutral)
              borderRadius: BorderRadius.circular(16),
              // No thick border
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with small subtle icon
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.chart_pie_fill,
                      size: 18, // Small icon
                      color: const Color(0xFF8E8E93).withValues(alpha: 0.8), // Subtle color
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Daily Nutrition',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600, // Semibold
                        color: Color(0xFF1C1C1E),
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Compact calories display
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF1C1C1E),
                      letterSpacing: -0.2,
                    ),
                    children: [
                      const TextSpan(text: 'Calories eaten: '),
                      TextSpan(
                        text: '$consumedCalories kcal',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                        ),
                      ),
                    ],
                  ),
                ),

                if (targetCalories > 0) ...[
                  const SizedBox(height: 4),
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF8E8E93),
                        letterSpacing: -0.2,
                      ),
                      children: [
                        const TextSpan(text: 'Target: '),
                        TextSpan(
                          text: '$targetCalories kcal',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF8E8E93),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Slim progress bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (percentage / 100).clamp(0.0, 1.0),
                      backgroundColor: const Color(0xFFD1D1D6),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        percentage > 110
                            ? const Color(0xFFFF3B30)
                            : percentage > 100
                                ? const Color(0xFFFF9F0A)
                                : const Color(0xFF007AFF),
                      ),
                      minHeight: 5, // Very slim
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Remaining/over indicator
                  Text(
                    remaining >= 0
                        ? '${remaining.abs()} kcal remaining'
                        : '${remaining.abs()} kcal over target',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: remaining >= 0
                          ? const Color(0xFF34C759)
                          : const Color(0xFFFF3B30),
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Export PDF button - FLOATING iOS STYLE
          Container(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 16),
                color: const Color.fromARGB(255, 255, 255, 255),
                borderRadius: BorderRadius.circular(28), // Larger corner radius
                onPressed: _isGeneratingPdf ? null : _generatePdf,
                child: _isGeneratingPdf
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CupertinoActivityIndicator(color: Colors.white),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.doc_fill, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Export PDF',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),

          const SizedBox(height: 24), // Bottom safe area padding
        ],
      ),
    );
  }

  // Calculate CONSUMED calories (only ticked meals)
  int _calculateConsumedCalories(int dayNumber) {
    int total = 0;
    final dayMeals = _organizedEntries[dayNumber];
    if (dayMeals != null) {
      for (var mealType in _mealTypes) {
        final entry = dayMeals[mealType];
        final isCompleted = _mealCompletions['${dayNumber}_$mealType'] == true;

        if (isCompleted && entry != null && entry['calories'] != null) {
          total += entry['calories'] as int;
        }
      }
    }
    return total;
  }

  Widget _buildMealCard(int dayNumber, String mealType) {
    final entry = _organizedEntries[dayNumber]?[mealType];
    final description = entry?['description'] ?? '';
    final calories = entry?['calories'];

    if (description.isEmpty) {
      return const SizedBox.shrink();
    }

    final isCompleted = _mealCompletions['${dayNumber}_$mealType'] == true;
    final color = _mealColors[mealType]!;
    final icon = _mealIconsData[mealType]!;

    // iOS REDESIGN - Reduced padding, cleaner look
    return Container(
      margin: const EdgeInsets.only(bottom: 10), // Reduced from 12
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16), // Slightly smaller radius
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04), // Softer shadow
            blurRadius: 8,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _toggleMealCompletion(dayNumber, mealType),
          child: Padding(
            padding: const EdgeInsets.all(14), // Reduced from 20
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Rounded checkbox with tick (iOS Reminders style)
                Container(
                  width: 28, // Slightly smaller
                  height: 28,
                  decoration: BoxDecoration(
                    color: isCompleted ? color : Colors.transparent,
                    border: Border.all(
                      color: isCompleted ? color : const Color(0xFFD1D1D6),
                      width: 2,
                    ),
                    shape: BoxShape.circle, // Circular like iOS
                  ),
                  child: isCompleted
                      ? const Icon(
                          CupertinoIcons.checkmark,
                          color: Colors.white,
                          size: 16,
                        )
                      : null,
                ),

                const SizedBox(width: 14), // Reduced spacing

                // Meal info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Meal type with icon
                      Row(
                        children: [
                          Icon(
                            icon,
                            size: 15, // Smaller icon
                            color: color.withValues(alpha: 0.8), // Desaturated
                          ),
                          const SizedBox(width: 6),
                          Text(
                            mealType, // Normal case, not uppercase
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600, // Semibold
                              color: color.withValues(alpha: 0.85),
                              letterSpacing: -0.2,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 6),

                      // Description
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400, // Regular
                          color: const Color(0xFF1C1C1E),
                          height: 1.4,
                          letterSpacing: -0.3,
                          decoration: isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: const Color(0xFF8E8E93),
                          decorationThickness: 1.5,
                        ),
                      ),

                      if (calories != null) ...[
                        const SizedBox(height: 6),
                        // Calories - smaller, secondary text
                        Text(
                          '$calories kcal',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF8E8E93), // Secondary gray
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
