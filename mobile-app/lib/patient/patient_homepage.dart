import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:glucosewise_new/patient/meal_plan/patient_meal_plan_list_page.dart';
import 'package:glucosewise_new/patient/patient_progress_page.dart';
import 'package:glucosewise_new/patient/setting/patient_settings.dart';
import 'package:glucosewise_new/patient/more_features/log_page.dart';
import 'package:glucosewise_new/patient/patient_favorites_page.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/services/favorites_sync.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/services/food_diary_sync.dart';
import 'package:glucosewise_new/services/food_search_service.dart';
import 'package:glucosewise_new/services/notification_service.dart';
import 'package:glucosewise_new/widgets/dynamic_date_strip.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/patient/more_features/recipe_detail_page.dart';
import 'package:glucosewise_new/patient/more_features/food_log_page.dart';
import 'package:glucosewise_new/patient/patient_notifications.dart';
import 'package:glucosewise_new/patient/patient_message_thread_page.dart';
import 'package:glucosewise_new/patient/setting/patient_edit_profile_page.dart';
import '../utils/swipeable_page_route.dart';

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

class PatientHomepage extends StatefulWidget {
  final String? userName;
  final int? userId;
  final String? userEmail;
  const PatientHomepage({
    super.key,
    this.userName,
    this.userId,
    this.userEmail,
  });

  @override
  State<PatientHomepage> createState() => _PatientHomepageState();
}

class _PatientHomepageState extends State<PatientHomepage> {
  int _currentTab = 0;
  int _previousTab = 0;
  int _mealPlanReloadKey = 0;
  String? _profileImageUrl;
  bool _isLoadingProfile = true;
  bool _isNutritionLoading = true;
  double _caloriesConsumed = 0;
  double _calorieGoal = 2000;
  double _burnedCalories = 0;
  double _carbsConsumed = 0;
  double _carbGoal = 250;
  double _proteinConsumed = 0;
  double _proteinGoal = 120;
  double _fatConsumed = 0;
  double _fatGoal = 60;
  late final VoidCallback _diaryListener;
  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _diaryEntriesForDay = [];
  int _summaryRequestId = 0;

  // Notifications state
  bool _showNotificationsPanel = false;
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoadingNotifications = false;

  // Local notification tap listener
  StreamSubscription<NotificationTapEvent>? _notificationTapSubscription;

  @override
  void initState() {
    super.initState();
    _diaryListener = () {
      _loadNutritionSummary();
    };
    FoodDiarySync.diaryChangeNotifier.addListener(_diaryListener);
    _loadProfile();
    _loadNutritionTargets();
    _loadNutritionSummary(date: _selectedDate);
    _loadNotifications();
    _initializeNotificationService();
    _checkMissedLogsPeriodically();
    _setupLocalNotificationListener();
  }

  void _setupLocalNotificationListener() {
    _notificationTapSubscription = NotificationService.onNotificationTap.listen(
      _handleLocalNotificationTap,
    );
  }

  void _handleLocalNotificationTap(NotificationTapEvent event) {
    if (!mounted || widget.userId == null) return;

    debugPrint('🔔 Local notification tapped: type=${event.type}');

    switch (event.type) {
      case 'task':
        // Navigate to progress page for tasks
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) => PatientProgressPage(
              primaryGreen: const Color(0xFF007AFF),
              textGrey: const Color(0xFF8A8F98),
              patientId: widget.userId,
            ),
          ),
        );
        break;

      case 'meal_reminder':
      case 'missed_meal_log':
        // Switch to the Log tab (index 4) for meal-related notifications
        setState(() {
          _currentTab = 4;
        });
        break;

      case 'progress':
      case 'reminder':
        // Navigate to progress page
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) => PatientProgressPage(
              primaryGreen: const Color(0xFF007AFF),
              textGrey: const Color(0xFF8A8F98),
              patientId: widget.userId,
            ),
          ),
        );
        break;

      case 'approval':
      case 'rejection':
      case 'meal_plan':
        // Navigate to meal plan list page
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) =>
                PatientMealPlanListPage(patientId: widget.userId!),
          ),
        );
        break;

      default:
        // For unknown types, navigate to notifications page
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) => PatientNotifications(
              patientId: widget.userId!,
            ),
          ),
        );
        break;
    }
  }

  Future<void> _initializeNotificationService() async {
    if (widget.userId != null) {
      await NotificationService().initialize();
    }
  }

  void _checkMissedLogsPeriodically() {
    if (widget.userId == null) return;

    // Check for missed logs every hour
    Future.delayed(const Duration(hours: 1), () {
      if (mounted && widget.userId != null) {
        NotificationService().checkMissedLogs(widget.userId!);
        _checkMissedLogsPeriodically(); // Schedule next check
      }
    });
  }

  Future<void> _loadNotifications() async {
    if (!mounted || widget.userId == null) return;

    setState(() {
      _isLoadingNotifications = true;
    });

    try {
      final notifications = await ApiService.getNotifications(
        userId: widget.userId!,
        role: 'patient',
        unreadOnly: true, // Only show unread in dropdown
      );
      if (mounted) {
        setState(() {
          // Limit to 5 most recent for dropdown
          _notifications = notifications.take(5).toList();
          _isLoadingNotifications = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _notifications = [];
          _isLoadingNotifications = false;
        });
      }
    }
  }

  @override
  void dispose() {
    FoodDiarySync.diaryChangeNotifier.removeListener(_diaryListener);
    _notificationTapSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    if (widget.userId == null) {
      setState(() {
        _isLoadingProfile = false;
      });
      return;
    }

    try {
      final String apiBaseUrl = ApiConfig.baseUrl;
      final uri = Uri.parse('$apiBaseUrl/api/patient/profile/${widget.userId}');

      final response = await http
          .get(uri, headers: ApiService.noCacheHeaders)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Connection timeout');
            },
          );

      if (mounted) {
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final profileImage = decoded['profile_image'];
            debugPrint(
              'Patient Homepage: Loaded profile image URL: "$profileImage"',
            );
            setState(() {
              _profileImageUrl = profileImage;
              _isLoadingProfile = false;
            });
          } else {
            debugPrint('Patient Homepage: Invalid response format');
            setState(() {
              _isLoadingProfile = false;
            });
          }
        } else {
          debugPrint(
            'Patient Homepage: Failed to load profile - Status code: ${response.statusCode}',
          );
          setState(() {
            _isLoadingProfile = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) {
        setState(() {
          _isLoadingProfile = false;
        });
      }
    }
  }

  String _nutritionPrefsKey(String suffix) {
    final id = widget.userId;
    return 'patient_${id ?? 'guest'}_$suffix';
  }

  Future<void> _loadNutritionTargets() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _calorieGoal =
          prefs.getDouble(_nutritionPrefsKey('calorie_goal')) ?? _calorieGoal;
      _carbGoal = prefs.getDouble(_nutritionPrefsKey('carb_goal')) ?? _carbGoal;
      _proteinGoal =
          prefs.getDouble(_nutritionPrefsKey('protein_goal')) ?? _proteinGoal;
      _fatGoal = prefs.getDouble(_nutritionPrefsKey('fat_goal')) ?? _fatGoal;
    });
  }

  Future<void> _saveNutritionTargets({
    required double calories,
    required double carbs,
    required double protein,
    required double fats,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_nutritionPrefsKey('calorie_goal'), calories);
    await prefs.setDouble(_nutritionPrefsKey('carb_goal'), carbs);
    await prefs.setDouble(_nutritionPrefsKey('protein_goal'), protein);
    await prefs.setDouble(_nutritionPrefsKey('fat_goal'), fats);
    if (!mounted) return;
    setState(() {
      _calorieGoal = calories;
      _carbGoal = carbs;
      _proteinGoal = protein;
      _fatGoal = fats;
    });
  }

  void _onProfileImageUpdated(String? imageUrl) {
    setState(() {
      _profileImageUrl = imageUrl;
    });
  }

  Future<void> _loadNutritionSummary({DateTime? date}) async {
    final targetDate = date ?? _selectedDate;
    final int requestId = ++_summaryRequestId;
    if (widget.userId == null) {
      setState(() {
        _selectedDate = targetDate;
        _isNutritionLoading = false;
        _caloriesConsumed = 0;
        _carbsConsumed = 0;
        _proteinConsumed = 0;
        _fatConsumed = 0;
        _burnedCalories = 0;
        _diaryEntriesForDay = [];
      });
      return;
    }

    setState(() {
      _selectedDate = targetDate;
      _isNutritionLoading = true;
    });
    try {
      // Load food diary entries
      final entries = await ApiService.getFoodDiaryEntries(
        widget.userId!,
        targetDate,
      );

      double calories = 0;
      double carbs = 0;
      double protein = 0;
      double fats = 0;

      for (final entry in entries) {
        calories += _asDouble(entry['calories_kcal']);
        carbs += _asDouble(entry['carbs_g']);
        protein += _asDouble(entry['protein_g']);
        fats += _asDouble(entry['fat_g']);
      }

      // Load exercise entries for the same date
      double burnedCalories = 0;
      try {
        final dayStart = DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day,
        );
        final dayEnd = dayStart
            .add(const Duration(days: 1))
            .subtract(const Duration(seconds: 1));

        final exerciseEntries = await ApiService.getExerciseEntries(
          widget.userId!,
          dayStart,
          dayEnd,
        );

        for (final entry in exerciseEntries) {
          final caloriesBurned = _asDouble(entry['calories_burned']);
          burnedCalories += caloriesBurned;
        }
      } catch (e) {
        // If exercise loading fails, just continue with 0 burned calories
        debugPrint('Error loading exercise entries: $e');
      }

      if (!mounted || requestId != _summaryRequestId) return;
      setState(() {
        _diaryEntriesForDay = entries;
        _caloriesConsumed = calories;
        _carbsConsumed = carbs;
        _proteinConsumed = protein;
        _fatConsumed = fats;
        _burnedCalories = burnedCalories;
        _isNutritionLoading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _summaryRequestId) return;
      setState(() => _isNutritionLoading = false);
    }
  }

  double _asDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  Future<void> _refreshHomeData() async {
    await Future.wait([
      _loadProfile(),
      _loadNutritionSummary(date: _selectedDate),
      _loadNotifications(),
    ]);
  }

  Future<void> _showEditNutritionTargetsSheet() async {
    final caloriesController = TextEditingController(
      text: _calorieGoal.toStringAsFixed(0),
    );
    final carbsController = TextEditingController(
      text: _carbGoal.toStringAsFixed(0),
    );
    final proteinController = TextEditingController(
      text: _proteinGoal.toStringAsFixed(0),
    );
    final fatsController = TextEditingController(
      text: _fatGoal.toStringAsFixed(0),
    );

    String? errorText;
    bool isSaving = false;

    double? parseValue(String input) {
      final cleaned = input.replaceAll(',', '').trim();
      if (cleaned.isEmpty) return null;
      return double.tryParse(cleaned);
    }

    try {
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
                return Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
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
                        Text(
                          'Edit Daily Targets',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(sheetContext).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap a value to edit it. These targets power your calorie and macro rings.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(
                              sheetContext,
                            ).colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _TargetInputField(
                          label: 'Calories',
                          suffix: 'kcal',
                          controller: caloriesController,
                        ),
                        const SizedBox(height: 12),
                        _TargetInputField(
                          label: 'Protein',
                          suffix: 'g',
                          controller: proteinController,
                        ),
                        const SizedBox(height: 12),
                        _TargetInputField(
                          label: 'Carbs',
                          suffix: 'g',
                          controller: carbsController,
                        ),
                        const SizedBox(height: 12),
                        _TargetInputField(
                          label: 'Fat',
                          suffix: 'g',
                          controller: fatsController,
                        ),
                        if (errorText != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            errorText!,
                            style: const TextStyle(
                              color: CupertinoColors.systemRed,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: CupertinoButton(
                            color: CupertinoColors.activeBlue,
                            borderRadius: BorderRadius.circular(14),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            onPressed: isSaving
                                ? null
                                : () async {
                                    final calories = parseValue(
                                      caloriesController.text,
                                    );
                                    final protein = parseValue(
                                      proteinController.text,
                                    );
                                    final carbs = parseValue(
                                      carbsController.text,
                                    );
                                    final fats = parseValue(
                                      fatsController.text,
                                    );

                                    if (calories == null ||
                                        protein == null ||
                                        carbs == null ||
                                        fats == null ||
                                        calories <= 0 ||
                                        protein <= 0 ||
                                        carbs <= 0 ||
                                        fats <= 0) {
                                      setSheetState(() {
                                        errorText =
                                            'Please enter positive numbers for all targets.';
                                      });
                                      return;
                                    }

                                    setSheetState(() {
                                      errorText = null;
                                      isSaving = true;
                                    });

                                    await _saveNutritionTargets(
                                      calories: calories,
                                      carbs: carbs,
                                      protein: protein,
                                      fats: fats,
                                    );
                                    if (!mounted) return;
                                    Navigator.of(sheetContext).pop();
                                  },
                            child: isSaving
                                ? const CupertinoActivityIndicator(
                                    color: Colors.white,
                                  )
                                : const Text(
                                    'Save Targets',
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
    } finally {
      caloriesController.dispose();
      carbsController.dispose();
      proteinController.dispose();
      fatsController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    const Color iosBlue = CupertinoColors.activeBlue;
    const Color primaryGreen = Color(0xFF6AB4F7); // Patient primary color
    final Color softGrey = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFF4F6F8);
    final Color textGrey = isDark
        ? const Color(0xFF8E8E93)
        : const Color(0xFF8A8F98);

    return PopScope(
      canPop: false, // Prevent back button from going back to login/role page
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(0),
          child: AppBar(
            backgroundColor: theme.scaffoldBackgroundColor,
            elevation: 0,
        ),
      ),
      body: Stack(
        children: [
          Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: isDark
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFEFEFF),
                        Color(0xFFF8FBFF),
                        Color(0xFFFAFEFB),
                        Colors.white,
                      ],
                      stops: [0.0, 0.35, 0.65, 1.0],
                    ),
              color: isDark ? theme.scaffoldBackgroundColor : null,
            ),
            child: SafeArea(
              bottom:
                  false, // Don't add bottom padding, let content extend to nav bar
              left: false, // Don't add left padding
              right: false, // Don't add right padding
              child: IndexedStack(
                index: _currentTab,
                children: [
                  // Home Tab (0)
                  RefreshIndicator(
                    onRefresh: _refreshHomeData,
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        top: 16,
                        bottom:
                            16, // Just regular padding, no extra safe area padding
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                        _Header(
                          textGrey: textGrey,
                          primaryGreen: primaryGreen,
                          userName: widget.userName,
                          profileImageUrl: _profileImageUrl,
                          isLoadingProfile: _isLoadingProfile,
                          colorScheme: colorScheme,
                          userId: widget.userId,
                          userEmail: widget.userEmail,
                          notificationBadgeCount: _notifications.length,
                        ),
                        const SizedBox(height: 12),
                        DynamicDateStrip(
                          primaryColor: iosBlue,
                          initialDate: _selectedDate,
                          onDateChanged: (date) =>
                              _loadNutritionSummary(date: date),
                        ),
                        const SizedBox(height: 20),
                        _NutritionOverviewCard(
                          accentColor: iosBlue,
                          textGrey: textGrey,
                          consumedCalories: _caloriesConsumed,
                          burnedCalories: _burnedCalories,
                          calorieGoal: _calorieGoal,
                          carbs: _carbsConsumed,
                          carbsGoal: _carbGoal,
                          protein: _proteinConsumed,
                          proteinGoal: _proteinGoal,
                          fats: _fatConsumed,
                          fatsGoal: _fatGoal,
                          isLoading: _isNutritionLoading,
                          onEditTargets: _showEditNutritionTargetsSheet,
                          colorScheme: colorScheme,
                          theme: theme,
                        ),
                        const SizedBox(height: 36),
                        _MealTracker(
                          entries: _diaryEntriesForDay,
                          accentColor: iosBlue,
                          patientId: widget.userId,
                          colorScheme: colorScheme,
                          theme: theme,
                        ),
                        const SizedBox(height: 28),
                        _HealthTips(
                          softGrey: softGrey,
                          textGrey: textGrey,
                          colorScheme: colorScheme,
                          theme: theme,
                        ),
                      ],
                    ),
                  ),
                  ),
                  // Meal Plan Tab (1)
                  PatientMealPlanListPage(
                    key: ValueKey(_mealPlanReloadKey),
                    patientId: widget.userId,
                  ),
                  // Progress Tab (2)
                  PatientProgressPage(
                    primaryGreen: iosBlue,
                    textGrey: textGrey,
                    patientId: widget.userId,
                    onBackToHome: () => setState(() => _currentTab = 0),
                  ),
                  // Settings Tab (3)
                  GestureDetector(
                    onHorizontalDragEnd: (details) {
                      // Swipe right to go back (velocity > 0 means right swipe)
                      if (details.velocity.pixelsPerSecond.dx > 300) {
                        setState(() {
                          _currentTab = _previousTab;
                        });
                        // Reload nutrition targets in case they were updated
                        _loadNutritionTargets();
                      }
                    },
                    child: PatientSettingsPage(
                      userName: widget.userName,
                      userId: widget.userId,
                      userEmail: widget.userEmail,
                      primaryGreen: iosBlue,
                      onBackToHome: () {
                        setState(() {
                          _currentTab = _previousTab;
                        });
                        // Reload nutrition targets in case they were updated
                        _loadNutritionTargets();
                      },
                      onProfileImageUpdated: _onProfileImageUpdated,
                    ),
                  ),
                  // Log Page Tab (4)
                  LogPage(
                    onBackToHome: () => setState(() => _currentTab = 0),
                    patientId: widget.userId,
                  ),
                ],
              ),
            ),
          ),
          // Notifications Dropdown Panel
          if (_showNotificationsPanel)
            Stack(
              children: [
                // Backdrop with blur
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _showNotificationsPanel = false;
                    });
                  },
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.2),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(color: Colors.transparent),
                    ),
                  ),
                ),
                // Panel
                SafeArea(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 60, right: 20),
                      child: GestureDetector(
                        onTap:
                            () {}, // Stop propagation when clicking inside panel
                        child: _NotificationsPanel(
                          notifications: _notifications
                              .map(
                                (n) => NotificationItem(
                                  title:
                                      n['title'] as String? ?? 'Notification',
                                  timeAgo:
                                      n['timeAgo'] as String? ?? 'Recently',
                                  isRead: n['isRead'] as bool? ?? false,
                                  type: n['type'] as String?,
                                  relatedId: n['related_id'] as int?,
                                  relatedType: n['related_type'] as String?,
                                ),
                              )
                              .toList(),
                          patientId: widget.userId!,
                          isLoading: _isLoadingNotifications,
                          onMarkAllRead: () async {
                            try {
                              await ApiService.markAllNotificationsAsRead(
                                userId: widget.userId!,
                                role: 'patient',
                              );
                              await _loadNotifications();
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Failed to mark all as read: $e',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          onViewAll: () {
                            // Navigate to full notifications page
                            setState(() {
                              _showNotificationsPanel = false;
                            });
                            Navigator.push(
                              context,
                              SwipeablePageRoute.create(
                                builder: (context) => PatientNotifications(
                                  patientId: widget.userId!,
                                ),
                              ),
                            ).then((_) {
                              // Reload notifications when returning from full page
                              _loadNotifications();
                            });
                          },
                          onClose: () {
                            setState(() {
                              _showNotificationsPanel = false;
                            });
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
      extendBody: true, // Extend body behind the bottom navigation bar
      bottomNavigationBar: _currentTab == 3
          ? null // Hide bottom nav bar on Settings tab
          : BottomAppBar(
              color: theme.cardTheme.color ?? theme.scaffoldBackgroundColor,
              elevation: 0,
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 80,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Row(
                        children: [
                          _NavItem(
                            icon: Icons.home_outlined,
                            label: 'Home',
                            selected: _currentTab == 0,
                            selectedColor: iosBlue,
                            unselectedColor: textGrey,
                            onTap: () => setState(() => _currentTab = 0),
                          ),
                          const SizedBox(width: 32),
                          _NavItem(
                            icon: Icons.restaurant_menu,
                            label: 'Meal Plan',
                            selected: _currentTab == 1,
                            selectedColor: iosBlue,
                            unselectedColor: textGrey,
                            onTap: () => setState(() {
                              _currentTab = 1;
                              _mealPlanReloadKey++;
                            }),
                          ),
                        ],
                      ),

                      // STATIC center button
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: iosBlue,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: iosBlue.withValues(alpha: 0.2),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() => _currentTab = 4);
                            },
                            borderRadius: BorderRadius.circular(32),
                            child: const Center(
                              child: Icon(
                                Icons.add,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),

                      Row(
                        children: [
                          _NavItem(
                            icon: Icons.bar_chart_rounded,
                            label: 'Progress',
                            selected: _currentTab == 2,
                            selectedColor: iosBlue,
                            unselectedColor: textGrey,
                            onTap: () => setState(() => _currentTab = 2),
                          ),
                          const SizedBox(width: 32),
                          _NavItem(
                            icon: Icons.settings_outlined,
                            label: 'Settings',
                            selected: _currentTab == 3,
                            selectedColor: iosBlue,
                            unselectedColor: textGrey,
                            onTap: () {
                              setState(() {
                                _previousTab = _currentTab;
                                _currentTab = 3;
                              });
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ), // PopScope
    );
  }
}

class _Header extends StatefulWidget {
  final Color textGrey;
  final Color primaryGreen;
  final String? userName;
  final String? profileImageUrl;
  final bool isLoadingProfile;
  final ColorScheme colorScheme;
  final int? userId;
  final String? userEmail;
  final int notificationBadgeCount;

  const _Header({
    required this.textGrey,
    required this.primaryGreen,
    this.userName,
    this.profileImageUrl,
    this.isLoadingProfile = false,
    required this.colorScheme,
    this.userId,
    this.userEmail,
    this.notificationBadgeCount = 0,
  });

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> with SingleTickerProviderStateMixin {
  late final AnimationController _handController;

  @override
  void initState() {
    super.initState();
    _handController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
      lowerBound: -0.3,
      upperBound: 0.3,
    )..repeat(reverse: true);

    Future.delayed(const Duration(seconds: 3), () async {
      if (!mounted) return;
      _handController.stop();
      await _handController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _handController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // ↓ FIX: Remove large top padding
      padding: const EdgeInsets.only(left: 20, right: 20, top: 4, bottom: 4),

      child: SizedBox(
        height: 60, // ↓ FIX: Consistent header height

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Profile Image
            GestureDetector(
              onTap: widget.userId != null
                  ? () {
                      Navigator.of(context).push(
                        SwipeablePageRoute.create(
                          builder: (_) => PatientEditProfilePage(
                            userId: widget.userId,
                            currentName: widget.userName,
                            currentEmail: widget.userEmail,
                          ),
                        ),
                      );
                    }
                  : null,
              child: widget.isLoadingProfile
                  ? const CircleAvatar(
                      radius: 24,
                      backgroundColor: Color(0xFFFFE5D9),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.primaryGreen.withValues(alpha: 0.1),
                        border: Border.all(
                          color: widget.primaryGreen,
                          width: 2,
                        ),
                      ),
                      child: ClipOval(
                        child: widget.profileImageUrl != null &&
                                widget.profileImageUrl!.isNotEmpty
                            ? Image.network(
                                widget.profileImageUrl!,
                                fit: BoxFit.cover,
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return const Center(
                                    child: CupertinoActivityIndicator(),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) {
                                  return Icon(
                                    CupertinoIcons.person_fill,
                                    size: 24,
                                    color: widget.primaryGreen,
                                  );
                                },
                              )
                            : Icon(
                                CupertinoIcons.person_fill,
                                size: 24,
                                color: widget.primaryGreen,
                              ),
                      ),
                    ),
            ),

            const SizedBox(width: 14),

            // Text Block
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SmartGreeting(
                    name: (widget.userName?.isNotEmpty ?? false)
                        ? widget.userName!
                        : 'Aina',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: widget.colorScheme.onSurface,
                    ),
                    handController: _handController,
                  ),

                  const SizedBox(height: 2),

                  Text(
                    "Here's your progress today.",
                    style: TextStyle(color: widget.textGrey, fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            _HeaderIconButton(
              icon: Icons.notifications_none,
              badgeCount: widget.notificationBadgeCount,
              onTap: () {
                final scaffoldState = context
                    .findAncestorStateOfType<_PatientHomepageState>();
                if (scaffoldState != null) {
                  scaffoldState.setState(() {
                    scaffoldState._showNotificationsPanel =
                        !scaffoldState._showNotificationsPanel;
                  });
                  if (scaffoldState._showNotificationsPanel) {
                    scaffoldState._loadNotifications();
                  }
                }
              },
            ),
            const SizedBox(width: 4),
            _HeaderIconButton(
              icon: Icons.favorite_border,
              onTap: () {
                final scaffoldState = context
                    .findAncestorStateOfType<_PatientHomepageState>();
                final patientId = scaffoldState?.widget.userId;
                Navigator.of(context).push(
                  SwipeablePageRoute.create(
                    builder: (context) => PatientFavoritesPage(patientId: patientId),
                  ),
                );
              },
            ),
            const SizedBox(width: 4),
            _HeaderIconButton(
              icon: Icons.chat_bubble_outline,
              onTap: () async {
                final scaffoldState = context
                    .findAncestorStateOfType<_PatientHomepageState>();
                final patientId = scaffoldState?.widget.userId;
                if (patientId == null) return;

                // Show loading indicator
                showCupertinoDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext context) {
                    return const Center(
                      child: CupertinoActivityIndicator(radius: 20),
                    );
                  },
                );

                try {
                  // Fetch patient's selected nutritionist
                  final response = await http.get(
                    Uri.parse('${ApiConfig.baseUrl}/api/patients/$patientId/selected-nutritionist'),
                  );

                  if (!context.mounted) return;

                  // Close loading indicator
                  Navigator.of(context).pop();

                  if (response.statusCode == 200) {
                    final data = jsonDecode(response.body);
                    final nutritionist = data['selectedNutritionist'];
                    final requestStatus = data['requestStatus'];

                    if (nutritionist != null && requestStatus == 'approved') {
                      // Navigate directly to message thread with the nutritionist
                      Navigator.of(context).push(
                        SwipeablePageRoute.create(
                          builder: (context) => PatientMessageThreadPage(
                            patientId: patientId,
                            nutritionistId: nutritionist['id'] as int,
                            nutritionistName: nutritionist['name'] ?? 'Nutritionist',
                            nutritionistProfileImage: nutritionist['profile_image'],
                          ),
                        ),
                      );
                    } else if (requestStatus == 'pending') {
                      // Show pending message
                      CustomDialogs.showErrorSnackBar(
                        context,
                        'Your nutritionist request is pending approval. You can message them once approved.',
                      );
                    } else {
                      // No nutritionist assigned
                      CustomDialogs.showErrorSnackBar(
                        context,
                        'Please select a nutritionist first to send messages.',
                      );
                    }
                  } else {
                    CustomDialogs.showErrorSnackBar(
                      context,
                      'Unable to load your nutritionist. Please try again.',
                    );
                  }
                } catch (e) {
                  if (!context.mounted) return;
                  Navigator.of(context).pop(); // Close loading if still open
                  CustomDialogs.showErrorSnackBar(
                    context,
                    'Failed to open messages: ${e.toString()}',
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final int? badgeCount;

  const _HeaderIconButton({required this.icon, this.onTap, this.badgeCount});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap ?? () {},
              child: Icon(icon, color: colorScheme.onSurface),
            ),
          ),
          if (badgeCount != null && badgeCount! > 0)
            Positioned(
              top: -4,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3B30),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Center(
                    child: Text(
                      badgeCount! > 99 ? '99+' : badgeCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1.0,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NutritionOverviewCard extends StatelessWidget {
  final Color accentColor;
  final Color textGrey;
  final double consumedCalories;
  final double burnedCalories;
  final double calorieGoal;
  final double carbs;
  final double carbsGoal;
  final double protein;
  final double proteinGoal;
  final double fats;
  final double fatsGoal;
  final bool isLoading;
  final VoidCallback onEditTargets;
  final ColorScheme colorScheme;
  final ThemeData theme;
  const _NutritionOverviewCard({
    required this.accentColor,
    required this.textGrey,
    required this.consumedCalories,
    required this.burnedCalories,
    required this.calorieGoal,
    required this.carbs,
    required this.carbsGoal,
    required this.protein,
    required this.proteinGoal,
    required this.fats,
    required this.fatsGoal,
    required this.isLoading,
    required this.onEditTargets,
    required this.colorScheme,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate remaining calories: Goal - Consumed + Burned
    final double netCalories = consumedCalories - burnedCalories;
    final double progress = calorieGoal <= 0
        ? 0
        : (netCalories / calorieGoal).clamp(0.0, 1.0);
    final double remaining = (calorieGoal - netCalories).clamp(
      0,
      double.infinity,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onEditTargets,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: theme.cardTheme.color ?? theme.scaffoldBackgroundColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.2 : 0.03,
                  ),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: isLoading
                ? const SizedBox(
                    height: 160,
                    child: Center(child: CupertinoActivityIndicator()),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Calories',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            'Goal: ${calorieGoal.toStringAsFixed(0)} kcal',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textGrey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Calories left = Goal - Food + Exercise',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8A8F98),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _miniStat(
                              label: 'Food',
                              value: consumedCalories.toStringAsFixed(0),
                              subtitle: 'kcal',
                            ),
                          ),
                          SizedBox(
                            width: 140,
                            height: 140,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 140,
                                  height: 140,
                                  child: CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 8,
                                    valueColor: AlwaysStoppedAnimation(
                                      accentColor,
                                    ),
                                    backgroundColor: const Color(0xFFE8EDF2),
                                  ),
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      remaining.toStringAsFixed(0),
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Calories left',
                                      style: TextStyle(
                                        color: Colors.black45,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _miniStat(
                              label: 'Exercised',
                              value: burnedCalories.toStringAsFixed(0),
                              subtitle: 'kcal',
                              alignRight: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Expanded(
                            child: _macroRow(
                              'Carbs',
                              carbs,
                              carbsGoal,
                              baseColor: const Color(0xFF5AC8FA),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: _macroRow(
                              'Protein',
                              protein,
                              proteinGoal,
                              baseColor: const Color(0xFF34C759),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: _macroRow(
                              'Fat',
                              fats,
                              fatsGoal,
                              baseColor: const Color(0xFFFFB347),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _miniStat({
    required String label,
    required String value,
    required String subtitle,
    bool alignRight = false,
  }) {
    return Column(
      crossAxisAlignment: alignRight
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(color: Colors.black.withValues(alpha: 0.4), fontSize: 12),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(color: Colors.black.withValues(alpha: 0.6), fontSize: 12),
        ),
      ],
    );
  }

  Widget _macroRow(
    String label,
    double value,
    double goal, {
    required Color baseColor,
  }) {
    final pastelBase = Color.lerp(baseColor, Colors.white, 0.18)!;
    final statusColor = _statusColor(value, goal, pastelBase);
    final ratio = goal <= 0 ? 0.0 : (value / goal).clamp(0.0, 1.0).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: Color(0xFF8E8E93),
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: const Color(0xFFE7EDF4),
            valueColor: AlwaysStoppedAnimation(statusColor),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${value.toStringAsFixed(0)} / ${goal.toStringAsFixed(0)} g',
          style: TextStyle(
            color: statusColor,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Color _statusColor(double value, double total, Color fallback) {
    if (total <= 0) return fallback;
    final ratio = value / total;
    if (ratio >= 1.0) {
      return const Color(0xFFFF3B30);
    } else if (ratio >= 0.85) {
      return const Color(0xFFFF9500);
    }
    return fallback;
  }
}

class _TargetInputField extends StatelessWidget {
  final String label;
  final String suffix;
  final TextEditingController controller;

  const _TargetInputField({
    required this.label,
    required this.suffix,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF6E6E73),
          ),
        ),
        const SizedBox(height: 6),
        CupertinoTextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F7),
            borderRadius: BorderRadius.circular(12),
          ),
          suffix: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(
              suffix,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF6E6E73),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MealTracker extends StatelessWidget {
  final List<Map<String, dynamic>> entries;
  final Color accentColor;
  final int? patientId;
  final ColorScheme colorScheme;
  final ThemeData theme;
  static const List<String> _mealTypes = [
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
    'Dessert',
    'Drinks',
  ];

  const _MealTracker({
    required this.entries,
    required this.accentColor,
    required this.patientId,
    required this.colorScheme,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Icon(
                CupertinoIcons.square_list,
                size: 18,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 6),
              Text(
                'Meal Tracker',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          for (final meal in _mealTypes) ...[
            _mealSectionTitle(
              context,
              meal,
              showAddIcon: true,
              iconColor: accentColor,
            ),
            const SizedBox(height: 8),
            _MealEntriesList(
              entries: entries
                  .where(
                    (entry) =>
                        (entry['meal_type'] ?? '').toString().toLowerCase() ==
                        meal.toLowerCase(),
                  )
                  .toList(),
              patientId: patientId,
              colorScheme: colorScheme,
            ),
            const SizedBox(height: 22),
          ],
        ],
      ),
    );
  }

  // 🔹 Title Row Widget (with optional + icon)
  Widget _mealSectionTitle(
    BuildContext context,
    String title, {
    bool showAddIcon = false,
    Color? iconColor,
  }) {
    const Color defaultBlue = CupertinoColors.activeBlue;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            color: Color(0xFF1C1C1E),
          ),
        ),
        if (showAddIcon)
          GestureDetector(
            onTap: () {
              // Navigate to LogPage to add food
              Navigator.of(context).push(
                SwipeablePageRoute.create(
                  builder: (_) => LogPage(patientId: patientId),
                ),
              );
            },
            child: CircleAvatar(
              radius: 14,
              backgroundColor: Colors.white,
              child: Icon(
                CupertinoIcons.add,
                size: 18,
                color: iconColor ?? defaultBlue,
              ),
            ),
          ),
      ],
    );
  }

  // 🔹 Meal Card Widget (unchanged)
}

class _MealEntriesList extends StatelessWidget {
  final List<Map<String, dynamic>> entries;
  final int? patientId;
  final ColorScheme colorScheme;
  const _MealEntriesList({
    required this.entries,
    required this.patientId,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.035),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.book,
              color: colorScheme.onSurface.withValues(alpha: 0.4),
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              'No entries yet',
              style: TextStyle(
                color: colorScheme.onSurface.withValues(alpha: 0.6),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: entries
          .map((entry) => _MealTrackerCard(entry: entry, patientId: patientId))
          .toList(),
    );
  }
}

class _MealTrackerCard extends StatefulWidget {
  final Map<String, dynamic> entry;
  final int? patientId;
  const _MealTrackerCard({required this.entry, required this.patientId});

  @override
  State<_MealTrackerCard> createState() => _MealTrackerCardState();
}

class _MealTrackerCardState extends State<_MealTrackerCard> {
  Future<void> _openEditPage() async {
    if (widget.patientId == null) return;

    final recipeId = widget.entry['recipe_id'];
    final entryId = widget.entry['id'];
    final servingsValue = widget.entry['servings'];
    final double? diaryServings = servingsValue is num
        ? servingsValue.toDouble()
        : double.tryParse(servingsValue?.toString() ?? '');

    if (recipeId is int && recipeId > 0) {
      // Open recipe detail page for recipe entries
      Navigator.of(context).push(
        SwipeablePageRoute.create(
          builder: (_) => RecipeDetailPage(
            patientId: widget.patientId!,
            recipeId: recipeId,
            mode: RecipeDetailMode.tracking,
            diaryEntryId: entryId is int ? entryId : null,
            diaryServings: diaryServings,
          ),
        ),
      );
    } else {
      // For non-recipe entries, look up the original food to get correct serving_size
      await _openEditWithFoodLookup(diaryServings);
    }
  }

  Future<void> _openEditWithFoodLookup(double? diaryServings) async {
    // Try to find the original food by searching for it by name
    // This will get us the correct serving_size (e.g., "325ml" instead of default "100g")
    String? servingSize;
    Map<String, dynamic>? originalFood;

    try {
      // Search for the food by name to get original serving_size
      final foodName = widget.entry['title']?.toString() ?? '';
      if (foodName.isNotEmpty) {
        final searchResults = await FoodSearchService.searchFoods(foodName);
        // Try to find exact match or first result
        if (searchResults.isNotEmpty) {
          // Look for exact name match first
          try {
            originalFood = searchResults.firstWhere(
              (food) =>
                  food['name']?.toString().toLowerCase() ==
                  foodName.toLowerCase(),
            );
          } catch (_) {
            // No exact match, use first result
            originalFood = searchResults.first;
          }
          servingSize = originalFood['serving_size']?.toString();
        }
      }
    } catch (e) {
      // If lookup fails, we'll use default values
      debugPrint('Could not lookup food: $e');
    }

    // Build food data with correct serving_size if found, otherwise use calculated values
    final foodData = {
      'name': widget.entry['title'],
      'photo_url': widget.entry['photo_url'],
      'serving_size':
          servingSize ?? '100g', // Use found serving_size or default
      'calories_per_serving':
          originalFood?['calories_per_serving'] ??
          ((widget.entry['calories_kcal'] ?? 0) / (diaryServings ?? 1.0)),
      'carbs_per_serving':
          originalFood?['carbs_per_serving'] ??
          ((widget.entry['carbs_g'] ?? 0) / (diaryServings ?? 1.0)),
      'protein_per_serving':
          originalFood?['protein_per_serving'] ??
          ((widget.entry['protein_g'] ?? 0) / (diaryServings ?? 1.0)),
      'fat_per_serving':
          originalFood?['fat_per_serving'] ??
          ((widget.entry['fat_g'] ?? 0) / (diaryServings ?? 1.0)),
      // Include per-100g values if available from original food
      if (originalFood != null) ...{
        'calories_per_100g': originalFood['calories_per_100g'],
        'carbs_per_100g': originalFood['carbs_per_100g'],
        'protein_per_100g': originalFood['protein_per_100g'],
        'fat_per_100g': originalFood['fat_per_100g'],
      },
    };

    if (!mounted) return;

    Navigator.of(context).push(
      SwipeablePageRoute.create(
        builder: (_) => FoodLogPage(
          food: foodData,
          patientId: widget.patientId,
          entry: widget.entry,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final title = _capitalizeTitle(
      widget.entry['title']?.toString() ?? 'Food Entry',
    );
    final calories = widget.entry['calories_kcal'] ?? 0;
    final protein = widget.entry['protein_g'] ?? 0;
    final carbs = widget.entry['carbs_g'] ?? 0;
    final fat = widget.entry['fat_g'] ?? 0;
    final imageUrl = _resolveImageUrl(widget.entry['photo_url']) ?? '';
    final hasImage = imageUrl.isNotEmpty;

    return GestureDetector(
      onTap: widget.patientId != null ? _openEditPage : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
          color: theme.cardTheme.color ?? theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.3 : 0.04,
              ),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 160,
                    color: colorScheme.surface.withValues(alpha: 0.5),
                    child: const Center(child: CupertinoActivityIndicator()),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 160,
                    color: colorScheme.surface.withValues(alpha: 0.5),
                    child: Center(
                      child: Icon(
                        CupertinoIcons.photo,
                        color: colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$calories kcal • ${protein}g Protein • ${carbs}g Carbs • ${fat}g Fat',
                          style: TextStyle(
                            fontSize: 13,
                            color: colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.patientId != null)
                    const Icon(
                      CupertinoIcons.chevron_right,
                      color: Color(0xFFAEAEB2),
                      size: 18,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? _resolveImageUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('http://') || url.startsWith('https://')) {
    return url;
  }
  return '${ApiConfig.baseUrl}/uploads/recipe_images/$url';
}

class _HealthTips extends StatefulWidget {
  final Color softGrey;
  final Color textGrey;
  final ColorScheme colorScheme;
  final ThemeData theme;
  const _HealthTips({
    required this.softGrey,
    required this.textGrey,
    required this.colorScheme,
    required this.theme,
  });

  @override
  State<_HealthTips> createState() => _HealthTipsState();
}

class _HealthTipsState extends State<_HealthTips> {
  int _selectedTab = 0; // 0 for Articles, 1 for Videos
  Set<String> _favoriteArticles = {};
  Set<String> _favoriteVideos = {};
  final Set<String> _selectedArticleCategories =
      {}; // Diet, Monitoring, Lifestyle, Medical, Cultural
  late final VoidCallback _articleFavoritesListener;
  late final VoidCallback _videoFavoritesListener;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _articleFavoritesListener = () {
      final updated = FavoritesSync.articleFavoritesNotifier.value;
      if (!setEquals(updated, _favoriteArticles)) {
        setState(() {
          _favoriteArticles = Set<String>.from(updated);
        });
      }
    };
    _videoFavoritesListener = () {
      final updated = FavoritesSync.videoFavoritesNotifier.value;
      if (!setEquals(updated, _favoriteVideos)) {
        setState(() {
          _favoriteVideos = Set<String>.from(updated);
        });
      }
    };
    FavoritesSync.articleFavoritesNotifier.addListener(
      _articleFavoritesListener,
    );
    FavoritesSync.videoFavoritesNotifier.addListener(_videoFavoritesListener);
  }

  @override
  void dispose() {
    FavoritesSync.articleFavoritesNotifier.removeListener(
      _articleFavoritesListener,
    );
    FavoritesSync.videoFavoritesNotifier.removeListener(
      _videoFavoritesListener,
    );
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _favoriteArticles = (prefs.getStringList('favorite_articles') ?? [])
          .toSet();
      _favoriteVideos = (prefs.getStringList('favorite_videos') ?? []).toSet();
    });
    FavoritesSync.updateArticleFavorites(_favoriteArticles);
    FavoritesSync.updateVideoFavorites(_favoriteVideos);
  }

  Future<void> _toggleArticleFavorite(String title) async {
    setState(() {
      if (_favoriteArticles.contains(title)) {
        _favoriteArticles.remove(title);
      } else {
        _favoriteArticles.add(title);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_articles', _favoriteArticles.toList());
    FavoritesSync.updateArticleFavorites(_favoriteArticles);
  }

  Future<void> _toggleVideoFavorite(String title) async {
    setState(() {
      if (_favoriteVideos.contains(title)) {
        _favoriteVideos.remove(title);
      } else {
        _favoriteVideos.add(title);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_videos', _favoriteVideos.toList());
    FavoritesSync.updateVideoFavorites(_favoriteVideos);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          const Text(
            'Health Tips',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 16),

          // Tab Selector
          Container(
            decoration: BoxDecoration(
              color: widget.softGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TabButton(
                    label: 'Articles & Infographics',
                    isSelected: _selectedTab == 0,
                    onTap: () => setState(() => _selectedTab = 0),
                    textGrey: widget.textGrey,
                  ),
                ),
                Expanded(
                  child: _TabButton(
                    label: 'Video Tips',
                    isSelected: _selectedTab == 1,
                    onTap: () => setState(() => _selectedTab = 1),
                    textGrey: widget.textGrey,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Content based on selected tab
          LayoutBuilder(
            builder: (context, constraints) {
              final screenHeight = MediaQuery.of(context).size.height;
              final availableHeight = (screenHeight * 0.65).clamp(500.0, 900.0);

              return SizedBox(
                height: availableHeight,
                child: IndexedStack(
                  index: _selectedTab,
                  children: [
                    // Articles Tab - Vertical scrolling
                    _buildArticlesTab(availableHeight),
                    // Videos Tab - Vertical scrolling
                    _buildVideosTab(availableHeight),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildArticlesTab(double height) {
    // Sample articles data with detailed descriptions
    final articles = <Map<String, String>>[
      {
        'title': 'Stay Hydrated',
        'tip':
            'Tip: Drink a glass of water before each meal to aid digestion and feel fuller.',
        'description':
            'Staying hydrated is essential for overall health, especially for people managing diabetes. Drinking water before meals can help you feel fuller, which may prevent overeating and help maintain stable blood sugar levels. Water also aids in digestion and helps your body process nutrients more effectively. Aim to drink at least 8 glasses of water per day, and remember that water is the best choice for hydration without adding calories or affecting blood sugar.',
        'image':
            'https://s.abcnews.com/images/Health/gty_drinking_water_mi_130719_16x9_992.jpg',
        'category': 'Lifestyle',
      },
      {
        'title': 'Mindful Eating',
        'tip':
            'Eat slower and more consciously to improve digestion and satisfaction.',
        'description':
            'Mindful eating involves paying full attention to your eating experience, from the taste and texture of food to your body\'s hunger and fullness cues. When you eat slowly and consciously, you give your brain time to register that you\'re full, which can help prevent overeating. This practice can be particularly beneficial for diabetes management, as it helps you make better food choices and maintain portion control. Try to eat without distractions, chew your food thoroughly, and savor each bite.',
        'image':
            'https://images.onlymyhealth.com/imported/images/2023/August/26_Aug_2023/Main-mindful-eating.jpg',
        'category': 'Diet',
      },
      {
        'title': 'Balanced Breakfast',
        'tip':
            'Start your day with protein and fiber to maintain steady blood sugar levels.',
        'description':
            'A balanced breakfast that includes protein and fiber is crucial for starting your day on the right foot, especially for diabetes management. Protein helps you feel full longer and has minimal impact on blood sugar, while fiber slows down the absorption of carbohydrates, preventing blood sugar spikes. Good breakfast options include eggs with whole-grain toast, Greek yogurt with berries, or oatmeal with nuts and seeds. This combination helps maintain steady blood sugar levels throughout the morning and prevents mid-morning cravings.',
        'image':
            'https://images.unsplash.com/photo-1533089860892-a7c6f0a88666?w=800',
        'category': 'Diet',
      },
      {
        'title': 'Regular Exercise',
        'tip':
            'Aim for at least 30 minutes of moderate exercise daily to improve insulin sensitivity.',
        'description':
            'Regular physical activity is one of the most important factors in diabetes management. Exercise helps your muscles use glucose more effectively, which can lower blood sugar levels and improve insulin sensitivity. Aim for at least 30 minutes of moderate-intensity exercise most days of the week. This can include activities like brisk walking, swimming, cycling, or dancing. Exercise also helps with weight management, reduces stress, and improves overall cardiovascular health. Always consult with your healthcare provider before starting a new exercise routine.',
        'image':
            'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?w=800',
        'category': 'Lifestyle',
      },
      {
        'title': 'Understanding HbA1c',
        'tip':
            'HbA1c measures your average blood sugar over 2-3 months. Learn how to read and interpret your results.',
        'description':
            'HbA1c (Hemoglobin A1c) is a crucial blood test that shows your average blood glucose levels over the past 2-3 months. It measures how much glucose has attached to your red blood cells. Understanding your HbA1c results is essential for diabetes management.\n\nHow to Read HbA1c Results:\n• Normal: Below 5.7% (below 39 mmol/mol)\n• Prediabetes: 5.7% to 6.4% (39-47 mmol/mol)\n• Diabetes: 6.5% or higher (48 mmol/mol or higher)\n\nFor people with diabetes, the target is typically:\n• Well-controlled: Below 7.0% (below 53 mmol/mol)\n• Needs improvement: 7.0% to 8.0% (53-64 mmol/mol)\n• Poorly controlled: Above 8.0% (above 64 mmol/mol)\n\nYour doctor will help you set a personalized target based on your age, health conditions, and diabetes type. Lower HbA1c reduces the risk of diabetes complications like heart disease, kidney problems, and nerve damage. Regular monitoring every 3-6 months helps track your progress and adjust treatment as needed.',
        'image':
            'https://www.fitterfly.com/blog/wp-content/uploads/2022/04/HbA1c-Test-Chart-Hemoglobin-A1c.webp',
        'category': 'Monitoring',
      },
      {
        'title': 'Protein in Urine (Proteinuria)',
        'tip':
            'Protein leakage in urine can indicate kidney damage. Early detection and management are crucial.',
        'description':
            'Proteinuria, or protein in urine, occurs when your kidneys allow protein to leak into your urine instead of keeping it in your blood. This is a serious concern, especially for people with diabetes, as it can indicate kidney damage (diabetic nephropathy).\n\nWhat Happens When You Have Protein in Urine:\n• Early stage: Small amounts of protein (microalbuminuria) may not cause symptoms but indicate kidney stress\n• Progressive stage: As kidney function declines, more protein leaks out\n• Advanced stage: Can lead to kidney disease, swelling (edema), high blood pressure, and eventually kidney failure\n\nRisk Factors:\n• Poorly controlled diabetes\n• High blood pressure\n• Long duration of diabetes\n• Family history of kidney disease\n\nPrevention and Management:\n• Keep blood sugar well-controlled (HbA1c below 7%)\n• Manage blood pressure (target: below 130/80 mmHg)\n• Take prescribed medications (ACE inhibitors or ARBs)\n• Regular urine tests to monitor protein levels\n• Maintain a healthy diet low in sodium and protein\n• Avoid smoking and limit alcohol\n\nEarly detection through regular urine tests allows for timely treatment to slow or prevent kidney damage. If you notice foamy urine or swelling, consult your doctor immediately.',
        'image': 'https://i.ytimg.com/vi/BnWEYLJVc4Q/hqdefault.jpg',
        'category': 'Medical',
      },
      {
        'title': 'Fasting During Ramadan',
        'tip':
            'Safe fasting during Ramadan requires careful planning, monitoring, and consultation with your healthcare team.',
        'description':
            'Fasting during Ramadan can be challenging for people with diabetes, but with proper planning and medical guidance, it can be done safely. The key is to balance religious observance with diabetes management.\n\nBefore Fasting:\n• Consult your doctor or diabetes care team at least 1-2 months before Ramadan\n• Discuss medication adjustments (timing and dosages may need changes)\n• Get a comprehensive health check-up\n• Learn to recognize signs of dangerously low or high blood sugar\n\nDuring Fasting:\n• Monitor blood glucose levels regularly (this does not break the fast)\n• Break your fast immediately if blood sugar drops below 70 mg/dL (3.9 mmol/L) or rises above 300 mg/dL (16.7 mmol/L)\n• Stay hydrated during non-fasting hours (drink plenty of water)\n• Eat balanced meals at Suhoor (pre-dawn meal) and Iftar (evening meal)\n• Include complex carbohydrates, protein, and healthy fats\n• Avoid sugary and fried foods\n• Get adequate sleep\n\nSuhoor (Pre-Dawn Meal) Tips:\n• Eat slowly digesting foods (whole grains, oats, beans)\n• Include protein (eggs, yogurt, nuts)\n• Drink plenty of water\n• Avoid simple sugars\n\nIftar (Evening Meal) Tips:\n• Break fast with dates and water (in moderation)\n• Start with a balanced meal including vegetables, lean protein, and whole grains\n• Avoid overeating\n• Stay active with light exercise after Iftar\n\nWho Should Not Fast:\n• People with poorly controlled diabetes\n• Those with severe complications (kidney disease, heart problems)\n• Pregnant women with diabetes\n• Elderly with multiple health conditions\n• Those who have had recent episodes of severe hypoglycemia or diabetic ketoacidosis\n\nRemember: Your health comes first. If fasting poses serious risks, religious exemptions may apply. Always prioritize your wellbeing and work closely with your healthcare team.',
        'image':
            'https://diahome.com/wp-content/uploads/2021/04/ramadan-diabetes.jpg',
        'category': 'Cultural',
      },
    ];

    // Filter articles by selected categories
    final filteredArticles = _selectedArticleCategories.isEmpty
        ? articles
        : articles.where((article) {
            final category = article['category'] ?? '';
            return category.isNotEmpty &&
                _selectedArticleCategories.contains(category);
          }).toList();

    return SizedBox(
      height: height, // Dynamic height to fill available space
      child: Column(
        children: [
          // Category Filter Chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _ArticleCategoryChip(
                    label: 'Diet',
                    isSelected: _selectedArticleCategories.contains('Diet'),
                    onTap: () {
                      setState(() {
                        if (_selectedArticleCategories.contains('Diet')) {
                          _selectedArticleCategories.remove('Diet');
                        } else {
                          _selectedArticleCategories.add('Diet');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _ArticleCategoryChip(
                    label: 'Monitoring',
                    isSelected: _selectedArticleCategories.contains(
                      'Monitoring',
                    ),
                    onTap: () {
                      setState(() {
                        if (_selectedArticleCategories.contains('Monitoring')) {
                          _selectedArticleCategories.remove('Monitoring');
                        } else {
                          _selectedArticleCategories.add('Monitoring');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _ArticleCategoryChip(
                    label: 'Lifestyle',
                    isSelected: _selectedArticleCategories.contains(
                      'Lifestyle',
                    ),
                    onTap: () {
                      setState(() {
                        if (_selectedArticleCategories.contains('Lifestyle')) {
                          _selectedArticleCategories.remove('Lifestyle');
                        } else {
                          _selectedArticleCategories.add('Lifestyle');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _ArticleCategoryChip(
                    label: 'Medical',
                    isSelected: _selectedArticleCategories.contains('Medical'),
                    onTap: () {
                      setState(() {
                        if (_selectedArticleCategories.contains('Medical')) {
                          _selectedArticleCategories.remove('Medical');
                        } else {
                          _selectedArticleCategories.add('Medical');
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _ArticleCategoryChip(
                    label: 'Cultural',
                    isSelected: _selectedArticleCategories.contains('Cultural'),
                    onTap: () {
                      setState(() {
                        if (_selectedArticleCategories.contains('Cultural')) {
                          _selectedArticleCategories.remove('Cultural');
                        } else {
                          _selectedArticleCategories.add('Cultural');
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          // Articles List
          Expanded(
            child: filteredArticles.isEmpty
                ? Center(
                    child: Text(
                      _selectedArticleCategories.isEmpty
                          ? 'No articles available'
                          : 'No articles found for selected categories',
                      style: TextStyle(
                        color: widget.textGrey,
                        fontSize: 15,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.vertical,
                    itemCount: filteredArticles.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final article = filteredArticles[index];
                      return GestureDetector(
                        onTap: () => _showArticleDetailDialog(
                          context,
                          title: article['title']!,
                          description: article['description']!,
                          image: article['image']!,
                        ),
                        child: _tipCard(
                          title: article['title']!,
                          tip: article['tip']!,
                          image: article['image']!,
                          softGrey: widget.softGrey,
                          textGrey: widget.textGrey,
                          isFavorite: _favoriteArticles.contains(
                            article['title']!,
                          ),
                          onFavoriteToggle: () =>
                              _toggleArticleFavorite(article['title']!),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormattedDescription(String description) {
    final List<TextSpan> spans = [];
    final lines = description.split('\n');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      // Check for section headers (lines ending with :)
      if (line.trim().endsWith(':') &&
          line.length < 50 &&
          !line.startsWith('•')) {
        spans.add(
          TextSpan(
            text: '$line\n',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2196F3), // Blue for headers
              height: 1.6,
            ),
          ),
        );
        continue;
      }

      // Check for bullet points
      if (line.trim().startsWith('•')) {
        final parts = line.split(':');
        if (parts.length > 1) {
          // Bold the part before colon
          spans.add(
            TextSpan(
              text: '• ',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '${parts[0].substring(1).trim()}: ',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF4CAF50), // Green for important terms
                height: 1.6,
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '${parts.sublist(1).join(':')}\n',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
        } else {
          spans.add(
            TextSpan(
              text: '$line\n',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
        }
        continue;
      }

      // Process regular text with special formatting
      final text = line;

      // Check for warning phrases first (multi-word)
      final warningPhrases = [
        r'kidney failure',
        r'kidney disease',
        r'severe complications',
        r'serious concern',
        r'dangerously low',
        r'dangerously high',
        r'break your fast immediately',
        r'consult your doctor immediately',
        r'religious exemptions',
        r'health comes first',
      ];

      // Check for important phrases
      final importantPhrases = [
        r'early detection',
        r'regular monitoring',
        r'comprehensive health check',
        r'medication adjustments',
        r'personalized target',
        r'blood sugar well-controlled',
        r'manage blood pressure',
      ];

      int lastMatchEnd = 0;
      List<
        ({
          int start,
          int end,
          String text,
          Color color,
          FontWeight? weight,
          bool isWarning,
        })
      >
      matches = [];

      // Find all warning phrases
      for (final phrase in warningPhrases) {
        final regex = RegExp(phrase, caseSensitive: false);
        for (final match in regex.allMatches(text)) {
          matches.add((
            start: match.start,
            end: match.end,
            text: match.group(0)!,
            color: Colors.red,
            weight: FontWeight.bold,
            isWarning: true,
          ));
        }
      }

      // Find all important phrases
      for (final phrase in importantPhrases) {
        final regex = RegExp(phrase, caseSensitive: false);
        for (final match in regex.allMatches(text)) {
          // Don't add if already matched as warning
          if (!matches.any(
            (m) => m.start <= match.start && m.end >= match.end,
          )) {
            matches.add((
              start: match.start,
              end: match.end,
              text: match.group(0)!,
              color: const Color(0xFFFF9800),
              weight: FontWeight.bold,
              isWarning: false,
            ));
          }
        }
      }

      // Find numbers and measurements
      final numberRegex = RegExp(
        r'\d+\.?\d*\s*(%|mg/dL|mmol/mol|mmHg)',
        caseSensitive: false,
      );
      for (final match in numberRegex.allMatches(text)) {
        if (!matches.any((m) => m.start <= match.start && m.end >= match.end)) {
          matches.add((
            start: match.start,
            end: match.end,
            text: match.group(0)!,
            color: const Color(0xFF2196F3),
            weight: FontWeight.bold,
            isWarning: false,
          ));
        }
      }

      // Find single warning/important words
      final wordRegex = RegExp(
        r'\b(serious|severe|dangerously|immediately|failure|consult|important|target|below|above|critical|urgent)\b',
        caseSensitive: false,
      );
      for (final match in wordRegex.allMatches(text)) {
        if (!matches.any((m) => m.start <= match.start && m.end >= match.end)) {
          final word = match.group(0)!.toLowerCase();
          final isWarning =
              word.contains('serious') ||
              word.contains('severe') ||
              word.contains('dangerously') ||
              word.contains('failure') ||
              word.contains('immediately') ||
              word.contains('critical') ||
              word.contains('urgent');

          matches.add((
            start: match.start,
            end: match.end,
            text: match.group(0)!,
            color: isWarning ? Colors.red : const Color(0xFFFF9800),
            weight: FontWeight.bold,
            isWarning: isWarning,
          ));
        }
      }

      // Sort matches by start position
      matches.sort((a, b) => a.start.compareTo(b.start));

      // Remove overlapping matches (keep warnings first)
      final filteredMatches =
          <
            ({
              int start,
              int end,
              String text,
              Color color,
              FontWeight? weight,
              bool isWarning,
            })
          >[];
      for (final match in matches) {
        if (filteredMatches.isEmpty ||
            match.start >= filteredMatches.last.end) {
          filteredMatches.add(match);
        } else if (match.isWarning && !filteredMatches.last.isWarning) {
          // Replace non-warning with warning if they overlap
          filteredMatches.removeLast();
          filteredMatches.add(match);
        }
      }

      // Build text spans
      for (final match in filteredMatches) {
        // Add text before match
        if (match.start > lastMatchEnd) {
          spans.add(
            TextSpan(
              text: text.substring(lastMatchEnd, match.start),
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.6,
              ),
            ),
          );
        }

        // Add highlighted match
        spans.add(
          TextSpan(
            text: match.text,
            style: TextStyle(
              fontSize: 15,
              color: match.color,
              fontWeight: match.weight,
              backgroundColor: match.isWarning
                  ? Colors.red.withValues(alpha: 0.15)
                  : match.color == const Color(0xFFFF9800)
                  ? const Color(0xFFFF9800).withValues(alpha: 0.1)
                  : null,
              height: 1.6,
            ),
          ),
        );

        lastMatchEnd = match.end;
      }

      // Add remaining text
      if (lastMatchEnd < text.length) {
        spans.add(
          TextSpan(
            text: text.substring(lastMatchEnd),
            style: TextStyle(
              fontSize: 15,
              color: Colors.grey[700],
              height: 1.6,
            ),
          ),
        );
      }

      // Add newline if not last line
      if (i < lines.length - 1) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return RichText(
      textAlign: TextAlign.justify,
      text: TextSpan(children: spans),
    );
  }

  void _showFullImageDialog(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.black,
                        child: Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                : null,
                            color: Colors.white,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: Colors.black,
                        child: const Center(
                          child: Icon(
                            Icons.broken_image,
                            size: 100,
                            color: Colors.white,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              // Close button
              Positioned(
                top: 40,
                right: 20,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      size: 24,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showArticleDetailDialog(
    BuildContext context, {
    required String title,
    required String description,
    required String image,
  }) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxDialogHeight = screenHeight * 0.85; // Max 85% of screen height

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxDialogHeight),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image with close button overlay
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    child: Stack(
                      children: [
                        GestureDetector(
                          onTap: () => _showFullImageDialog(context, image),
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Image.network(
                              image,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              loadingBuilder:
                                  (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      color: Colors.grey[200],
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          value:
                                              loadingProgress
                                                      .expectedTotalBytes !=
                                                  null
                                              ? loadingProgress
                                                        .cumulativeBytesLoaded /
                                                    loadingProgress
                                                        .expectedTotalBytes!
                                              : null,
                                        ),
                                      ),
                                    );
                                  },
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: Colors.grey[200],
                                  child: const Icon(
                                    Icons.broken_image,
                                    size: 50,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        // Close button overlay on image
                        Positioned(
                          top: 12,
                          right: 12,
                          child: GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Content (scrollable)
                  Flexible(
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Title
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 16),
                            // Description with formatting
                            _buildFormattedDescription(description),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildVideosTab(double height) {
    final videos = <Map<String, dynamic>>[
      {
        'title': 'Healthy Eating Tips',
        'description': 'Learn to manage portion sizes for a balanced diet.',
        'thumbnail':
            'https://www.verywellfit.com/thmb/DmfPZY2OPUSn3TfhCq8uB0Lw9y0=/1500x0/filters:no_upscale():max_bytes(150000):strip_icc()/VWFit-Meal-Plan-Journey-1-Week-Healthy-and-Balance-Meal-Plan-6ee43578918947a4b687922d614f2be3.jpg',
        'source': const _VideoSource.asset('assets/videos/healthy_eating.mp4'),
      },
      {
        'title': 'Types of Diabetes',
        'description': 'Discover healthy tweaks for your favorite meals.',
        'thumbnail':
            'https://uploads-ssl.webflow.com/61a0875915332c1fd8109f03/63035a8cccff5c5246811939_difference-between-type-1-and-type-2-diabetes.jpg',
        'source': const _VideoSource.asset(
          'assets/videos/types_of_diabetes.mp4',
        ),
      },
      {
        'title': 'Why do you get diabetes?',
        'description': 'Simple ideas to slow down and enjoy meals.',
        'thumbnail':
            'https://www.creativefabrica.com/wp-content/uploads/2020/12/30/Portrait-people-thinking-problem-solving-Graphics-6929766-1.jpg',
        'source': const _VideoSource.asset(
          'assets/videos/why_do_you_get_diabetes.mp4',
        ),
      },
      {
        'title': '36-Hour Fasting Journey',
        'description':
            'See how your body responds and what to watch during prolonged fasting.',
        'thumbnail': 'https://i.ytimg.com/vi/URSwRHb4Uv0/maxresdefault.jpg',
        'source': const _VideoSource.asset(
          'assets/videos/36_hours_fasting.mp4',
        ),
      },
      {
        'title': 'Panduan Mengurangkan Gula untuk Kesihatan',
        'description':
            'Langkah mudah untuk membantu pesakit diabetes mengawal pengambilan gula, mengurus paras glukosa darah, dan meningkatkan kesedaran kesihatan harian.',
        'thumbnail': 'https://vitameal.co.id/wp-content/uploads/2024/07/08-Infografis-Vitameal-Buah-untuk-penderita-diabetes-1024x762.png',
        'source': const _VideoSource.asset(
          'assets/videos/cutting_sugar_tips.mp4',
        ),
      },
    ];

    return SizedBox(
      height: height, // Dynamic height to fill available space
      child: ListView.separated(
        scrollDirection: Axis.vertical,
        itemCount: videos.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final video = videos[index];
          return _VideoCard(
            title: video['title'] as String,
            description: video['description'] as String,
            thumbnail: video['thumbnail'] as String,
            source: video['source'] as _VideoSource,
            textGrey: widget.textGrey,
            index: index,
            isFavorite: _favoriteVideos.contains(video['title'] as String),
            onFavoriteToggle: () =>
                _toggleVideoFavorite(video['title'] as String),
          );
        },
      ),
    );
  }

  Widget _tipCard({
    required String title,
    required String tip,
    required String image,
    required Color softGrey,
    required Color textGrey,
    required bool isFavorite,
    required VoidCallback onFavoriteToggle,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    image,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.grey[200],
                        child: Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                : null,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.broken_image, size: 50),
                      );
                    },
                  ),
                ),
                // Heart icon
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: () {
                      onFavoriteToggle();
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                        color: isFavorite ? Colors.red : Colors.grey[600],
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 6),
                Text(tip, style: TextStyle(color: textGrey, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Tab Button Widget
class _TabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color textGrey;

  const _TabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.textGrey,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? CupertinoColors.activeBlue : textGrey,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _ArticleCategoryChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ArticleCategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF007AFF) // iOS blue
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF007AFF) // iOS blue
                : const Color(0xFFE5E5EA),
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? Colors.white : const Color(0xFF8E8E93),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _VideoSource {
  final String path;
  final bool isNetwork;
  const _VideoSource._(this.path, this.isNetwork);
  const _VideoSource.asset(String path) : this._(path, false);
}

class _VideoPlayerScreen extends StatefulWidget {
  final String title;
  final _VideoSource source;
  const _VideoPlayerScreen({required this.title, required this.source});

  @override
  State<_VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerDialog extends StatefulWidget {
  final _VideoSource source;
  const _VideoPlayerDialog({required this.source});

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerScreenState extends State<_VideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _ready = false;
  double _overlayOpacity = 0.0;
  IconData? _overlayIcon;
  Timer? _overlayTimer;
  bool _wasPlayingBeforeBoost = false;
  final bool _isDragging = false;
  Timer? _progressTimer;
  double _progressBarOpacity = 1.0; // Always visible
  Timer? _progressBarHideTimer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = widget.source.isNetwork
        ? VideoPlayerController.networkUrl(Uri.parse(widget.source.path))
        : VideoPlayerController.asset(widget.source.path);
    await c.initialize();
    if (!mounted) {
      c.dispose();
      return;
    }
    setState(() {
      _controller = c;
      _ready = true;
    });

    // Add listener to update progress
    _controller!.addListener(_updateProgress);

    // Add a delay to ensure audio system and buffers are ready before playing
    // This prevents audio glitching at the start of playback
    await Future.delayed(const Duration(milliseconds: 150));
    if (mounted && _controller != null && _controller!.value.isInitialized) {
      // Ensure video is ready and then play
      await _controller!.play();
      // Progress bar is always visible
      setState(() {
        _progressBarOpacity = 1.0;
      });
    }

    // Start progress timer
    _startProgressTimer();
  }

  void _updateProgress() {
    if (!mounted || _controller == null || !_controller!.value.isInitialized) {
      return;
    }
    if (!_isDragging) {
      setState(() {
        // Update progress when not dragging
      });
    }
  }

  void _startProgressTimer() {
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted ||
          _controller == null ||
          !_controller!.value.isInitialized) {
        timer.cancel();
        return;
      }
      if (!_isDragging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _controller?.removeListener(_updateProgress);
    _controller?.dispose();
    _overlayTimer?.cancel();
    _progressTimer?.cancel();
    _progressBarHideTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  void _showOverlay(IconData icon) {
    _overlayTimer?.cancel();
    setState(() {
      _overlayIcon = icon;
      _overlayOpacity = 1.0;
    });
    _overlayTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _overlayOpacity = 0.0;
      });
    });
  }

  void _showProgressBar({bool allowAutoHide = true}) {
    // Progress bar is always visible, no need to hide
    setState(() {
      _progressBarOpacity = 1.0;
    });
    // Auto-hide disabled - progress bar stays visible
  }

  void _togglePlayPause() {
    if (!(_controller?.value.isInitialized ?? false)) return;
    _showProgressBar();
    if (_controller!.value.isPlaying) {
      _controller!.pause();
      _showOverlay(Icons.pause);
    } else {
      _controller!.play();
      _showOverlay(Icons.play_arrow);
    }
  }

  void _seekRelative(Duration delta) {
    if (!(_controller?.value.isInitialized ?? false)) return;
    // Show progress bar when user fast-forwards/rewinds
    _showProgressBar(allowAutoHide: true);
    final total = _controller!.value.duration;
    var newPos = _controller!.value.position + delta;
    if (newPos < Duration.zero) newPos = Duration.zero;
    if (newPos > total) newPos = total;
    _controller!.seekTo(newPos);
    _showOverlay(delta.isNegative ? Icons.replay_10 : Icons.forward_10);
  }

  void _setSpeed(double speed) {
    if (!(_controller?.value.isInitialized ?? false)) return;
    if (speed > 1.0) {
      _wasPlayingBeforeBoost = _controller!.value.isPlaying;
      if (!_controller!.value.isPlaying) {
        _controller!.play();
      }
    } else {
      if (!_wasPlayingBeforeBoost) {
        _controller!.pause();
      }
      _wasPlayingBeforeBoost = false;
    }
    // Set playback speed with a small delay to prevent audio glitching
    Future.microtask(() {
      if (mounted && _controller != null && _controller!.value.isInitialized) {
        _controller!.setPlaybackSpeed(speed);
      }
    });
    _showOverlay(
      speed > 1.0
          ? Icons.speed
          : (_controller!.value.isPlaying ? Icons.play_arrow : Icons.pause),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _ready && _controller != null
          ? Stack(
              fit: StackFit.expand,
              children: [
                // Video player - fill entire screen
                Center(
                  child: AspectRatio(
                    aspectRatio: _controller!.value.aspectRatio,
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _controller!.value.size.width,
                        height: _controller!.value.size.height,
                        child: VideoPlayer(_controller!),
                      ),
                    ),
                  ),
                ),
                // Overlay controls on top of video
                Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _overlayOpacity,
                      child: Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _overlayIcon ?? Icons.play_arrow,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                    // Progress bar with time display - Instagram/TikTok style
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        top: false,
                        child: AnimatedOpacity(
                          opacity: _progressBarOpacity,
                          duration: const Duration(milliseconds: 300),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final progress =
                                  _controller!.value.duration.inMilliseconds > 0
                                  ? (_controller!
                                                .value
                                                .position
                                                .inMilliseconds /
                                            _controller!
                                                .value
                                                .duration
                                                .inMilliseconds)
                                        .clamp(0.0, 1.0)
                                  : 0.0;
                              return GestureDetector(
                                onTapDown: (details) {
                                  // Show progress bar when tapping
                                  _showProgressBar(allowAutoHide: true);
                                  // Allow seeking by tapping on progress bar
                                  final width = constraints.maxWidth;
                                  final tapPosition = details.localPosition.dx
                                      .clamp(0.0, width);
                                  final tapProgress = tapPosition / width;
                                  final duration = _controller!.value.duration;
                                  if (duration.inMilliseconds > 0) {
                                    final position = Duration(
                                      milliseconds:
                                          (tapProgress *
                                                  duration.inMilliseconds)
                                              .round(),
                                    );
                                    _controller!.seekTo(position);
                                  }
                                },
                                child: Container(
                                  padding: EdgeInsets.only(
                                    left: 16,
                                    right: 16,
                                    bottom:
                                        MediaQuery.of(context).padding.bottom +
                                        8,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Time display
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            _controller!
                                                        .value
                                                        .duration
                                                        .inMilliseconds >
                                                    0
                                                ? _formatDuration(
                                                    _controller!.value.position,
                                                  )
                                                : '00:00',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            _controller!
                                                        .value
                                                        .duration
                                                        .inMilliseconds >
                                                    0
                                                ? _formatDuration(
                                                    _controller!.value.duration,
                                                  )
                                                : '00:00',
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.6,
                                              ),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      // Progress bar
                                      LayoutBuilder(
                                        builder: (context, stackConstraints) {
                                          final barWidth =
                                              stackConstraints.maxWidth;
                                          return Stack(
                                            children: [
                                              // Background track (inactive)
                                              Container(
                                                width: double.infinity,
                                                height: 3.0,
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.3),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        1.5,
                                                      ),
                                                ),
                                              ),
                                              // Progress track (active)
                                              FractionallySizedBox(
                                                widthFactor: progress,
                                                child: Container(
                                                  height: 3.0,
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          1.5,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              // Thumb indicator
                                              Positioned(
                                                left: (barWidth * progress) - 4,
                                                top: -2.5,
                                                child: Container(
                                                  width: 8.0,
                                                  height: 8.0,
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    // Gesture detector for play/pause and seeking (only for video area, not progress bar)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      bottom:
                          50, // Start above the progress bar with time display
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              // Show progress bar on tap
                              _showProgressBar(allowAutoHide: true);
                              _togglePlayPause();
                            },
                            onDoubleTap: () {},
                            onDoubleTapDown: (details) {
                              final dx = details.localPosition.dx;
                              const seekStep = Duration(seconds: 10);
                              if (dx < width / 2) {
                                _seekRelative(-seekStep);
                              } else {
                                _seekRelative(seekStep);
                              }
                            },
                            onLongPressStart: (_) {
                              _showProgressBar(allowAutoHide: true);
                              _setSpeed(2.0);
                            },
                            onLongPressEnd: (_) => _setSpeed(1.0),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  VideoPlayerController? _controller;
  bool _ready = false;
  double _overlayOpacity = 0.0;
  IconData? _overlayIcon;
  Timer? _overlayTimer;
  bool _wasPlayingBeforeBoost = false;
  final bool _isDragging = false;
  Timer? _progressTimer;
  double _progressBarOpacity = 1.0; // Always visible
  Timer? _progressBarHideTimer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = widget.source.isNetwork
        ? VideoPlayerController.networkUrl(Uri.parse(widget.source.path))
        : VideoPlayerController.asset(widget.source.path);
    await c.initialize();
    if (!mounted) {
      c.dispose();
      return;
    }
    setState(() {
      _controller = c;
      _ready = true;
    });

    _controller!.addListener(_updateProgress);

    await Future.delayed(const Duration(milliseconds: 150));
    if (mounted && _controller != null && _controller!.value.isInitialized) {
      await _controller!.play();
      // Progress bar is always visible
      setState(() {
        _progressBarOpacity = 1.0;
      });
    }

    _startProgressTimer();
  }

  void _updateProgress() {
    if (!mounted || _controller == null || !_controller!.value.isInitialized) {
      return;
    }
    if (!_isDragging) {
      setState(() {});
    }
  }

  void _startProgressTimer() {
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted ||
          _controller == null ||
          !_controller!.value.isInitialized) {
        timer.cancel();
        return;
      }
      if (!_isDragging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _controller?.removeListener(_updateProgress);
    _controller?.dispose();
    _overlayTimer?.cancel();
    _progressTimer?.cancel();
    _progressBarHideTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  void _showOverlay(IconData icon) {
    _overlayTimer?.cancel();
    setState(() {
      _overlayIcon = icon;
      _overlayOpacity = 1.0;
    });
    _overlayTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _overlayOpacity = 0.0;
      });
    });
  }

  void _showProgressBar({bool allowAutoHide = true}) {
    // Progress bar is always visible, no need to hide
    setState(() {
      _progressBarOpacity = 1.0;
    });
    // Auto-hide disabled - progress bar stays visible
  }

  void _togglePlayPause() {
    if (!(_controller?.value.isInitialized ?? false)) return;
    _showProgressBar();
    if (_controller!.value.isPlaying) {
      _controller!.pause();
      _showOverlay(Icons.pause);
    } else {
      _controller!.play();
      _showOverlay(Icons.play_arrow);
    }
  }

  void _seekRelative(Duration delta) {
    if (!(_controller?.value.isInitialized ?? false)) return;
    // Show progress bar when user fast-forwards/rewinds
    _showProgressBar(allowAutoHide: true);
    final total = _controller!.value.duration;
    var newPos = _controller!.value.position + delta;
    if (newPos < Duration.zero) newPos = Duration.zero;
    if (newPos > total) newPos = total;
    _controller!.seekTo(newPos);
    _showOverlay(delta.isNegative ? Icons.replay_10 : Icons.forward_10);
  }

  void _setSpeed(double speed) {
    if (!(_controller?.value.isInitialized ?? false)) return;
    if (speed > 1.0) {
      _wasPlayingBeforeBoost = _controller!.value.isPlaying;
      if (!_controller!.value.isPlaying) {
        _controller!.play();
      }
    } else {
      if (!_wasPlayingBeforeBoost) {
        _controller!.pause();
      }
      _wasPlayingBeforeBoost = false;
    }
    Future.microtask(() {
      if (mounted && _controller != null && _controller!.value.isInitialized) {
        _controller!.setPlaybackSpeed(speed);
      }
    });
    _showOverlay(
      speed > 1.0
          ? Icons.speed
          : (_controller!.value.isPlaying ? Icons.play_arrow : Icons.pause),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: _ready && _controller != null
          ? LayoutBuilder(
              builder: (context, constraints) {
                final aspectRatio = _controller!.value.aspectRatio;
                final isHorizontal = aspectRatio > 1.0;

                double dialogWidth;
                double dialogHeight;

                if (isHorizontal) {
                  dialogWidth = screenWidth * 0.95;
                  dialogHeight = dialogWidth / aspectRatio;
                  if (dialogHeight > screenHeight * 0.85) {
                    dialogHeight = screenHeight * 0.85;
                    dialogWidth = dialogHeight * aspectRatio;
                  }
                } else {
                  dialogHeight = screenHeight * 0.7;
                  dialogWidth = dialogHeight * aspectRatio;
                  if (dialogWidth > screenWidth * 0.95) {
                    dialogWidth = screenWidth * 0.95;
                    dialogHeight = dialogWidth / aspectRatio;
                  }
                }

                return Container(
                  width: dialogWidth,
                  height: dialogHeight,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AspectRatio(
                          aspectRatio: aspectRatio,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              VideoPlayer(_controller!),
                              AnimatedOpacity(
                                duration: const Duration(milliseconds: 200),
                                opacity: _overlayOpacity,
                                child: Center(
                                  child: Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.6),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _overlayIcon ?? Icons.play_arrow,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),
                                ),
                              ),
                              // Progress bar with time display - Instagram/TikTok style
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: AnimatedOpacity(
                                  opacity: _progressBarOpacity,
                                  duration: const Duration(milliseconds: 300),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      final progress =
                                          _controller!
                                                  .value
                                                  .duration
                                                  .inMilliseconds >
                                              0
                                          ? (_controller!
                                                        .value
                                                        .position
                                                        .inMilliseconds /
                                                    _controller!
                                                        .value
                                                        .duration
                                                        .inMilliseconds)
                                                .clamp(0.0, 1.0)
                                          : 0.0;
                                      return GestureDetector(
                                        onTapDown: (details) {
                                          // Show progress bar when tapping
                                          _showProgressBar(allowAutoHide: true);
                                          // Allow seeking by tapping on progress bar
                                          final width = constraints.maxWidth;
                                          final tapPosition = details
                                              .localPosition
                                              .dx
                                              .clamp(0.0, width);
                                          final tapProgress =
                                              tapPosition / width;
                                          final duration =
                                              _controller!.value.duration;
                                          if (duration.inMilliseconds > 0) {
                                            final position = Duration(
                                              milliseconds:
                                                  (tapProgress *
                                                          duration
                                                              .inMilliseconds)
                                                      .round(),
                                            );
                                            _controller!.seekTo(position);
                                          }
                                        },
                                        child: Container(
                                          padding: EdgeInsets.only(
                                            left: 16,
                                            right: 16,
                                            bottom: 8,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Time display
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    _controller!
                                                                .value
                                                                .duration
                                                                .inMilliseconds >
                                                            0
                                                        ? _formatDuration(
                                                            _controller!
                                                                .value
                                                                .position,
                                                          )
                                                        : '00:00',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  Text(
                                                    _controller!
                                                                .value
                                                                .duration
                                                                .inMilliseconds >
                                                            0
                                                        ? _formatDuration(
                                                            _controller!
                                                                .value
                                                                .duration,
                                                          )
                                                        : '00:00',
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(alpha: 0.6),
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w400,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              // Progress bar
                                              Stack(
                                                children: [
                                                  // Background track (inactive)
                                                  Container(
                                                    width: double.infinity,
                                                    height: 3.0,
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withValues(alpha: 0.3),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            1.5,
                                                          ),
                                                    ),
                                                  ),
                                                  // Progress track (active)
                                                  FractionallySizedBox(
                                                    widthFactor: progress,
                                                    child: Container(
                                                      height: 3.0,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              1.5,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                  // Thumb indicator
                                                  Positioned(
                                                    left:
                                                        (constraints.maxWidth -
                                                                32) *
                                                            progress -
                                                        4,
                                                    top: -2.5,
                                                    child: Container(
                                                      width: 8.0,
                                                      height: 8.0,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                bottom:
                                    50, // Start above the progress bar with time display
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final width = constraints.maxWidth;
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        // Show progress bar on tap
                                        _showProgressBar(allowAutoHide: true);
                                        _togglePlayPause();
                                      },
                                      onDoubleTap: () {},
                                      onDoubleTapDown: (details) {
                                        final dx = details.localPosition.dx;
                                        const seekStep = Duration(seconds: 10);
                                        if (dx < width / 2) {
                                          _seekRelative(-seekStep);
                                        } else {
                                          _seekRelative(seekStep);
                                        }
                                      },
                                      onLongPressStart: (_) {
                                        _showProgressBar(allowAutoHide: true);
                                        _setSpeed(2.0);
                                      },
                                      onLongPressEnd: (_) => _setSpeed(1.0),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            )
          : const Center(child: CircularProgressIndicator(color: Colors.white)),
    );
  }
}

// legacy helper removed

class _VideoCard extends StatefulWidget {
  final String title;
  final String description;
  final String thumbnail;
  final _VideoSource source;
  final Color textGrey;
  final int? index; // For staggered initialization
  final bool isFavorite;
  final VoidCallback onFavoriteToggle;
  const _VideoCard({
    required this.title,
    required this.description,
    required this.thumbnail,
    required this.source,
    required this.textGrey,
    this.index,
    required this.isFavorite,
    required this.onFavoriteToggle,
  });

  @override
  State<_VideoCard> createState() => _VideoCardState();
}

class _VideoCardState extends State<_VideoCard> {
  VideoPlayerController? _controller;
  Duration? _duration;
  bool _isInitializing = false;

  @override
  void initState() {
    super.initState();
    // Stagger initialization to prevent all videos from loading at once
    // This reduces main thread blocking and audio glitching
    final delay = Duration(milliseconds: 200 + (widget.index ?? 0) * 300);
    Future.delayed(delay, () {
      if (mounted && !_isInitializing) {
        _init();
      }
    });
  }

  Future<void> _init() async {
    if (_isInitializing) return;
    _isInitializing = true;
    try {
      final c = widget.source.isNetwork
          ? VideoPlayerController.networkUrl(Uri.parse(widget.source.path))
          : VideoPlayerController.asset(widget.source.path);
      await c.initialize();
      if (!mounted) {
        c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _duration = c.value.duration;
      });
    } catch (_) {
      // ignore failures; badge will stay hidden
    } finally {
      _isInitializing = false;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    final h = d.inHours;
    return h > 0 ? '${two(h)}:$m:$s' : '$m:$s';
  }

  void _showVideoDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.8),
      barrierDismissible: true, // Allow tapping outside to close
      builder: (BuildContext context) {
        return _VideoPlayerDialog(source: widget.source);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showVideoDialog(context),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      widget.thumbnail,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: Colors.grey[200],
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[200],
                          child: const Icon(Icons.broken_image, size: 50),
                        );
                      },
                    ),
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black45],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 12,
                      left: 12,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.black87,
                          size: 28,
                        ),
                      ),
                    ),
                    if (_duration != null)
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _fmt(_duration!),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    // Heart icon
                    Positioned(
                      top: 12,
                      right: 12,
                      child: GestureDetector(
                        onTap: () {
                          widget.onFavoriteToggle();
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            widget.isFavorite
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: widget.isFavorite
                                ? Colors.red
                                : Colors.grey[600],
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.description,
                    style: TextStyle(color: widget.textGrey, fontSize: 14),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ignore: unused_element
Widget _tipCard({
  required String title,
  required String tip,
  required String image,
  required Color softGrey,
  required Color textGrey,
}) {
  return Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 12,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
          ),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.network(image, fit: BoxFit.cover),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.favorite_border, size: 18, color: textGrey),
                ],
              ),
              const SizedBox(height: 6),
              Text(tip, style: TextStyle(color: textGrey, fontSize: 12)),
            ],
          ),
        ),
      ],
    ),
  );
}

// =======================
// Legacy embedded Favorites Page (no longer used)
// Kept temporarily for reference; navigation now uses
// `PatientFavoritesPage` from `patient_favorites_page.dart`.
// =======================

enum _EmbeddedFavoritesFilter { all, recipes, articles, videos }

class _EmbeddedPatientFavoritesPage extends StatefulWidget {
  const _EmbeddedPatientFavoritesPage();

  @override
  State<_EmbeddedPatientFavoritesPage> createState() =>
      _EmbeddedPatientFavoritesPageState();
}

class _EmbeddedPatientFavoritesPageState
    extends State<_EmbeddedPatientFavoritesPage> {
  _EmbeddedFavoritesFilter _filter = _EmbeddedFavoritesFilter.all;
  Set<String> _favoriteArticles = {};
  Set<String> _favoriteVideos = {};

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _favoriteArticles = (prefs.getStringList('favorite_articles') ?? [])
          .toSet();
      _favoriteVideos = (prefs.getStringList('favorite_videos') ?? []).toSet();
    });
  }

  Future<void> _toggleArticle(String title) async {
    setState(() {
      if (_favoriteArticles.contains(title)) {
        _favoriteArticles.remove(title);
      } else {
        _favoriteArticles.add(title);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_articles', _favoriteArticles.toList());
  }

  Future<void> _toggleVideo(String title) async {
    setState(() {
      if (_favoriteVideos.contains(title)) {
        _favoriteVideos.remove(title);
      } else {
        _favoriteVideos.add(title);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_videos', _favoriteVideos.toList());
  }

  // Simple catalogs to look up metadata by title
  List<Map<String, String>> get _articleCatalog => [
    {
      'title': 'Stay Hydrated',
      'subtitle': 'Drink water regularly to support digestion and blood sugar.',
      'image':
          'https://empoweringhealthoptions.com/wp-content/uploads/2024/08/Benefits-of-staying-hydrated.jpg',
    },
    {
      'title': 'Mindful Eating',
      'subtitle': 'Slow down, enjoy each bite, and listen to your hunger cues.',
      'image':
          'https://images.onlymyhealth.com/imported/images/2023/August/26_Aug_2023/Main-mindful-eating.jpg',
    },
    {
      'title': 'Balanced Breakfast',
      'subtitle': 'Start your day with protein and fibre for steady energy.',
      'image':
          'https://images.unsplash.com/photo-1533089860892-a7c6f0a88666?w=800',
    },
    {
      'title': 'Regular Exercise',
      'subtitle': 'Move your body daily to improve insulin sensitivity.',
      'image':
          'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?w=800',
    },
    {
      'title': 'Understanding HbA1c',
      'subtitle': 'Learn how to read and understand your HbA1c results.',
      'image':
          'https://www.fitterfly.com/blog/wp-content/uploads/2022/04/HbA1c-Test-Chart-Hemoglobin-A1c.webp',
    },
    {
      'title': 'Protein in Urine (Proteinuria)',
      'subtitle':
          'Why protein in urine matters and how to protect your kidneys.',
      'image': 'https://i.ytimg.com/vi/BnWEYLJVc4Q/hqdefault.jpg',
    },
    {
      'title': 'Fasting During Ramadan',
      'subtitle': 'Tips to fast safely with diabetes during Ramadan.',
      'image':
          'https://diahome.com/wp-content/uploads/2021/04/ramadan-diabetes.jpg',
    },
  ];

  List<Map<String, String>> get _videoCatalog => [
    {
      'title': 'Healthy Eating Tips',
      'subtitle': 'Portion tips for balanced, diabetes-friendly meals.',
      'thumbnail':
          'https://www.verywellfit.com/thmb/DmfPZY2OPUSn3TfhCq8uB0Lw9y0=/1500x0/filters:no_upscale():max_bytes(150000):strip_icc()/VWFit-Meal-Plan-Journey-1-Week-Healthy-and-Balance-Meal-Plan-6ee43578918947a4b687922d614f2be3.jpg',
    },
    {
      'title': 'Types of Diabetes',
      'subtitle': 'Understand the differences between diabetes types.',
      'thumbnail':
          'https://uploads-ssl.webflow.com/61a0875915332c1fd8109f03/63035a8cccff5c5246811939_difference-between-type-1-and-type-2-diabetes.jpg',
    },
    {
      'title': 'Why do you get diabetes?',
      'subtitle': 'Simple explanation of risk factors for diabetes.',
      'thumbnail':
          'https://www.creativefabrica.com/wp-content/uploads/2020/12/30/Portrait-people-thinking-problem-solving-Graphics-6929766-1.jpg',
    },
    {
      'title': '36-Hour Fasting Journey',
      'subtitle': 'Follow a fasting journey and learn key safety reminders.',
      'thumbnail': 'https://i.ytimg.com/vi/URSwRHb4Uv0/maxresdefault.jpg',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final favoriteArticleItems = _articleCatalog
        .where((a) => _favoriteArticles.contains(a['title']))
        .toList();
    final favoriteVideoItems = _videoCatalog
        .where((v) => _favoriteVideos.contains(v['title']))
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: const Text(
          'Favorites',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _buildFilterChip('All Favorites', _EmbeddedFavoritesFilter.all),
                const SizedBox(width: 8),
                _buildFilterChip('Recipes', _EmbeddedFavoritesFilter.recipes),
                const SizedBox(width: 8),
                _buildFilterChip('Articles', _EmbeddedFavoritesFilter.articles),
                const SizedBox(width: 8),
                _buildFilterChip('Video Tips', _EmbeddedFavoritesFilter.videos),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                if (_filter == _EmbeddedFavoritesFilter.all ||
                    _filter == _EmbeddedFavoritesFilter.recipes) ...[
                  const Text(
                    'Recipes',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildComingSoonCard('Favorite recipes are coming soon.'),
                  const SizedBox(height: 24),
                ],
                if ((_filter == _EmbeddedFavoritesFilter.all ||
                        _filter == _EmbeddedFavoritesFilter.articles) &&
                    favoriteArticleItems.isNotEmpty) ...[
                  const Text(
                    'Articles',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...favoriteArticleItems.map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _FavoritesCard(
                        title: a['title']!,
                        subtitle: a['subtitle']!,
                        imageUrl: a['image']!,
                        onFavoriteToggle: () => _toggleArticle(a['title']!),
                        isFavorite: _favoriteArticles.contains(a['title']),
                        typeLabel: 'Article',
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                if ((_filter == _EmbeddedFavoritesFilter.all ||
                        _filter == _EmbeddedFavoritesFilter.videos) &&
                    favoriteVideoItems.isNotEmpty) ...[
                  const Text(
                    'Video Tips',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...favoriteVideoItems.map(
                    (v) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _FavoritesCard(
                        title: v['title']!,
                        subtitle: v['subtitle']!,
                        imageUrl: v['thumbnail']!,
                        onFavoriteToggle: () => _toggleVideo(v['title']!),
                        isFavorite: _favoriteVideos.contains(v['title']),
                        typeLabel: 'Video',
                      ),
                    ),
                  ),
                ],
                if ((_filter == _EmbeddedFavoritesFilter.articles &&
                        favoriteArticleItems.isEmpty) ||
                    (_filter == _EmbeddedFavoritesFilter.videos &&
                        favoriteVideoItems.isEmpty))
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Center(
                      child: Text(
                        'No favorites yet in this category.',
                        style: TextStyle(color: Colors.grey[600], fontSize: 14),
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

  Widget _buildFilterChip(String label, _EmbeddedFavoritesFilter value) {
    final bool selected = _filter == value;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : Colors.black87,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      selected: selected,
      selectedColor: const Color(0xFF4CAF50),
      backgroundColor: Colors.white,
      onSelected: (_) {
        setState(() {
          _filter = value;
        });
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    );
  }

  Widget _buildComingSoonCard(String message) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF4CAF50).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.restaurant_menu, color: Color(0xFF4CAF50)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoritesCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String imageUrl;
  final bool isFavorite;
  final String typeLabel;
  final VoidCallback onFavoriteToggle;

  const _FavoritesCard({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.isFavorite,
    required this.typeLabel,
    required this.onFavoriteToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: Colors.grey[200],
                    child: const Icon(Icons.broken_image, size: 50),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        typeLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF4CAF50),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: onFavoriteToggle,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.red : Colors.grey[600],
                      size: 20,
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
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = selected ? selectedColor : unselectedColor;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SmartGreeting extends StatefulWidget {
  final String name;
  final TextStyle style;
  final AnimationController handController;

  const _SmartGreeting({
    required this.name,
    required this.style,
    required this.handController,
  });

  @override
  State<_SmartGreeting> createState() => _SmartGreetingState();
}

class _SmartGreetingState extends State<_SmartGreeting>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  double _offset = 0;
  double _textBlockWidth = 0;
  static const double _gap = 48.0;
  static const double _scrollSpeed = 30.0; // pixels per second

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  void _onTick(Duration elapsed) {
    if (_textBlockWidth <= 0) return;
    setState(() {
      // Continuous offset based on elapsed time
      _offset =
          (elapsed.inMicroseconds / 1000000.0 * _scrollSpeed) % _textBlockWidth;
    });
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fullText = 'Hi, ${widget.name}';
    final textStyle = widget.style;

    return LayoutBuilder(
      builder: (context, constraints) {
        final textPainter = TextPainter(
          text: TextSpan(text: fullText, style: textStyle),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: double.infinity);

        final totalWidth = textPainter.width;
        // Add 20px buffer to trigger scrolling when text is close to edge
        final hasOverflow = totalWidth > (constraints.maxWidth - 20);

        if (!hasOverflow) {
          if (_ticker?.isActive ?? false) {
            _ticker?.stop();
            _offset = 0;
          }
          return Text(fullText, style: textStyle, softWrap: false);
        }

        // Calculate the width of one text block (text + gap)
        _textBlockWidth = totalWidth + _gap;

        if (!(_ticker?.isActive ?? false)) {
          _ticker?.start();
        }

        return SizedBox(
          width: constraints.maxWidth,
          height: textPainter.height,
          child: ClipRect(
            child: UnconstrainedBox(
              alignment: Alignment.centerLeft,
              clipBehavior: Clip.hardEdge,
              child: Transform.translate(
                offset: Offset(-_offset, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(fullText, style: textStyle, softWrap: false),
                    SizedBox(width: _gap),
                    Text(fullText, style: textStyle, softWrap: false),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// Notification item data model
class NotificationItem {
  String title;
  String timeAgo;
  bool isRead;
  String? type;
  int? relatedId;
  String? relatedType;

  NotificationItem({
    required this.title,
    required this.timeAgo,
    required this.isRead,
    this.type,
    this.relatedId,
    this.relatedType,
  });
}

// Notifications Dropdown Panel
class _NotificationsPanel extends StatelessWidget {
  final List<NotificationItem> notifications;
  final bool isLoading;
  final int patientId;
  final VoidCallback onMarkAllRead;
  final VoidCallback onViewAll;
  final VoidCallback onClose;

  const _NotificationsPanel({
    required this.notifications,
    this.isLoading = false,
    required this.patientId,
    required this.onMarkAllRead,
    required this.onViewAll,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      constraints: const BoxConstraints(maxHeight: 500),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 40,
            offset: const Offset(0, 8),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Row(
              children: [
                Text(
                  'Notifications',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1C1C1E),
                    decoration: TextDecoration.none,
                  ),
                ),
                const Spacer(),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: onMarkAllRead,
                  minimumSize: Size(0, 0),
                  child: Text(
                    'Mark all read',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF007AFF),
                      fontWeight: FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.5,
            color: const Color(0xFFE8E8E8).withValues(alpha: 0.2),
          ),
          // Notification List
          Flexible(
            child: isLoading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CupertinoActivityIndicator()),
                  )
                : notifications.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No unread notifications',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF8A8F98),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: notifications.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      thickness: 0.5,
                      indent: 20,
                      endIndent: 20,
                      color: const Color(0xFFE8E8E8).withValues(alpha: 0.2),
                    ),
                    itemBuilder: (context, index) {
                      final notification = notifications[index];
                      return _NotificationItem(
                        notification: notification,
                        patientId: patientId,
                        onTap: () {
                          // Close the panel first
                          onClose();

                          // Navigate based on notification type
                          switch (notification.type) {
                            case 'messages':
                              if (notification.relatedId != null) {
                                // Extract nutritionist name from title
                                final title = notification.title;
                                String? nutritionistName;
                                if (title.startsWith('New message from ')) {
                                  nutritionistName = title.substring(
                                    'New message from '.length,
                                  );
                                } else {
                                  nutritionistName = 'Your Nutritionist';
                                }
                                Navigator.push(
                                  context,
                                  SwipeablePageRoute.create(
                                    builder: (context) => PatientMessageThreadPage(
                                      patientId: patientId,
                                      nutritionistId: notification.relatedId!,
                                      nutritionistName:
                                          nutritionistName ?? 'Your Nutritionist',
                                      nutritionistProfileImage: null,
                                    ),
                                  ),
                                );
                              }
                              break;

                            case 'approval':
                            case 'rejection':
                            case 'meal_plan':
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) =>
                                      PatientMealPlanListPage(patientId: patientId),
                                ),
                              );
                              break;

                            case 'progress':
                            case 'task':
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) => PatientProgressPage(
                                    primaryGreen: const Color(0xFF007AFF),
                                    textGrey: const Color(0xFF8A8F98),
                                    patientId: patientId,
                                  ),
                                ),
                              );
                              break;

                            case 'note':
                              // For notes, navigate to notifications page to see details
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) => PatientNotifications(
                                    patientId: patientId,
                                  ),
                                ),
                              );
                              break;

                            default:
                              // For unknown types, navigate to notifications page
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) => PatientNotifications(
                                    patientId: patientId,
                                  ),
                                ),
                              );
                              break;
                          }
                        },
                      );
                    },
                  ),
          ),
          // Footer
          Divider(
            height: 1,
            thickness: 0.5,
            color: const Color(0xFFE8E8E8).withValues(alpha: 0.2),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: InkWell(
              onTap: onViewAll,
              child: Center(
                child: Text(
                  'View all notifications',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF007AFF),
                    fontWeight: FontWeight.w400,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Notification Item Widget
class _NotificationItem extends StatelessWidget {
  final NotificationItem notification;
  final int patientId;
  final VoidCallback onTap;

  const _NotificationItem({
    required this.notification,
    required this.patientId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Blue dot indicator for unread
            if (!notification.isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 6, right: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
              )
            else
              const SizedBox(width: 20),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: notification.isRead
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: notification.isRead
                          ? const Color(0xFF6E6E73)
                          : const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.timeAgo,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF8E8E93).withValues(alpha: 0.6),
                      fontWeight: FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
