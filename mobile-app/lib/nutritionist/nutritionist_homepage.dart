import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:http/http.dart' as http;
import 'package:glucosewise_new/config/api.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'nutritionist_messages.dart';
import 'nutritionist_settings.dart';
import 'nutritionist_notifications.dart';
import 'nutritionist_tasks.dart';
import 'nutritionist_add_task.dart';
// NOTE: NutritionistNewRecipe import removed - nutritionists now create meal plan templates instead
import 'meal_plans/meal_plan_templates_page.dart';
import 'more_features/nutritionist_more_features_page.dart';
import 'more_features/nutritionist_nutritional_resources_page.dart';
import 'state/nutritionist_task_store.dart';
import 'package:glucosewise_new/models/nutritionist_task.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/services/notification_service.dart';
import 'patients/nutritionist_patient_page.dart';
import 'patients/nutritionist_patient_detail_page.dart';
import 'patients/patient_model.dart';
import '../utils/swipeable_page_route.dart';
import 'patients/patient_service.dart';
import 'nutritionist_chat_detail.dart';

class NutritionistHomepage extends StatefulWidget {
  final String nutritionistName;
  final int nutritionistId;

  const NutritionistHomepage({
    super.key,
    required this.nutritionistName,
    required this.nutritionistId,
  });

  @override
  State<NutritionistHomepage> createState() => _NutritionistHomepageState();
}

class _NutritionistHomepageState extends State<NutritionistHomepage>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  // Search state for patient Management container only
  final TextEditingController _clientManagementSearchController =
      TextEditingController();
  String _clientManagementSearchQuery = '';

  // Patient Progress Overview state
  List<PatientProgressData> _patientProgressList = [];

  // Tasks & Reminders state
  late final NutritionistTaskStore _taskStore;

  // Notifications state
  bool _showNotificationsPanel = false;
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoadingNotifications = false;

  // Local notification tap listener
  StreamSubscription<NotificationTapEvent>? _notificationTapSubscription;

  // Waving hand animation
  late AnimationController _handController;

  // Profile image
  String? _profileImageUrl;

  void _onProfileImageUpdated(String? imageUrl) {
    setState(() {
      _profileImageUrl = imageUrl;
    });
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;

    setState(() {
      _isLoadingNotifications = true;
    });

    try {
      debugPrint(
        '🔔 Loading notifications for dropdown - nutritionist ID: ${widget.nutritionistId}',
      );
      final notifications = await ApiService.getNotifications(
        userId: widget.nutritionistId,
        role: 'nutritionist',
        unreadOnly: true, // Only show unread in dropdown
      );
      debugPrint('🔔 Received ${notifications.length} notifications from API');
      if (notifications.isNotEmpty) {
        debugPrint('🔔 First notification: ${notifications[0]}');
      }
      if (mounted) {
        setState(() {
          // Limit to 5 most recent for dropdown
          _notifications = notifications.take(5).toList();
          _isLoadingNotifications = false;
        });
        debugPrint('🔔 Set state with ${_notifications.length} notifications');
      }
    } catch (e) {
      debugPrint('🔔 Error loading notifications: $e');
      if (mounted) {
        setState(() {
          _notifications = [];
          _isLoadingNotifications = false;
        });
      }
    }
  }

  // patient Management data - loaded from backend
  List<PatientModel> _dashboardClients = [];
  bool _isClientsLoading = false;
  String? _clientsError;

  // Filters patients only within the patient Management container
  List<PatientModel> get _filteredClients {
    if (_clientManagementSearchQuery.isEmpty) {
      return List<PatientModel>.from(_dashboardClients);
    }
    return _dashboardClients
        .where(
          (patient) => patient.name.toLowerCase().contains(
            _clientManagementSearchQuery.toLowerCase(),
          ),
        )
        .toList();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) {
      return 'Good Morning';
    } else if (hour >= 12 && hour < 18) {
      return 'Good Afternoon';
    } else {
      return 'Good Evening';
    }
  }

  String _capitalizeName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1))
        .join(' ');
  }

  void _onTaskStoreChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _navigateToTasks() {
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) =>
            NutritionistTasks(nutritionistId: widget.nutritionistId),
      ),
    );
  }

  void _navigateToAddTask() {
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) =>
            NutritionistAddTask(nutritionistId: widget.nutritionistId),
      ),
    );
  }

  Future<void> _toggleTaskCompletion(NutritionistTask task) async {
    final newStatus = !task.isCompleted;
    try {
      await _taskStore.toggleCompletion(
        nutritionistId: widget.nutritionistId,
        taskId: task.id,
        isCompleted: newStatus,
      );
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(context, 'Failed to update task: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _taskStore = NutritionistTaskStore.instance;
    _taskStore.addListener(_onTaskStoreChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _taskStore.loadTasks(nutritionistId: widget.nutritionistId);
      _loadProfileImage();
      _loadClientsForDashboard();
      _loadNotifications();
      _loadPatientProgress();
    });
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });

    // Initialize waving hand animation
    _handController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);

    // Setup local notification listener
    _setupLocalNotificationListener();
  }

  void _setupLocalNotificationListener() {
    _notificationTapSubscription = NotificationService.onNotificationTap.listen(
      _handleLocalNotificationTap,
    );
  }

  void _handleLocalNotificationTap(NotificationTapEvent event) {
    if (!mounted) return;

    debugPrint('🔔 Local notification tapped: type=${event.type}');

    switch (event.type) {
      case 'task':
        // Navigate to tasks page
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) =>
                NutritionistTasks(nutritionistId: widget.nutritionistId),
          ),
        );
        break;

      default:
        // For other types, navigate to notifications page
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) => NutritionistNotifications(
              nutritionistId: widget.nutritionistId,
            ),
          ),
        );
        break;
    }
  }

  Future<void> _loadClientsForDashboard() async {
    setState(() {
      _isClientsLoading = true;
      _clientsError = null;
    });
    try {
      // Show PENDING patients on dashboard (patients waiting for approval)
      final patients = await PatientService.getPatients(
        widget.nutritionistId,
        filter: 'pending', // ✅ Show pending patients
      );
      // Show only the first few in the dashboard (full list available via "View All")
      setState(() {
        _dashboardClients = patients.length > 5
            ? patients.sublist(0, 5)
            : patients;
        _isClientsLoading = false;
        _clientsError = null;
      });
    } catch (e) {
      debugPrint('Error loading patients for dashboard: $e');
      setState(() {
        _isClientsLoading = false;
        _clientsError = e.toString();
      });
    }
  }

  Future<void> _loadProfileImage() async {
    try {
      // Fetch nutritionist profile directly by ID
      final profile = await ApiService.getNutritionistProfile(
        widget.nutritionistId,
      );

      if (profile != null) {
        // Get profile_image from the response (should already be full URL from backend)
        var imageUrl = profile['profile_image'] as String?;

        // If imageUrl exists but is just a filename (doesn't start with http), construct full URL
        if (imageUrl != null &&
            imageUrl.isNotEmpty &&
            !imageUrl.startsWith('http')) {
          // Get base URL from ApiService and construct full URL
          final baseUrl = ApiService.baseUrl.replaceAll('/api', '');
          imageUrl = '$baseUrl/uploads/profile_images/$imageUrl';
        }

        // Only update if we have a valid URL
        if (imageUrl != null && imageUrl.isNotEmpty) {
          // Add cache-busting parameter to force refresh
          final cacheBustingUrl = imageUrl.contains('?')
              ? '$imageUrl&t=${DateTime.now().millisecondsSinceEpoch}'
              : '$imageUrl?t=${DateTime.now().millisecondsSinceEpoch}';

          if (mounted) {
            setState(() {
              _profileImageUrl = cacheBustingUrl;
            });
          }
        } else {
          // Only clear if we explicitly got null/empty from API
          if (mounted) {
            setState(() {
              _profileImageUrl = null;
            });
          }
        }
      }
      // If profile not found, keep existing image (don't clear it)
    } catch (e) {
      debugPrint('Error loading profile image: $e');
    }
  }

  Future<void> _loadPatientProgress() async {
    if (!mounted) return;

    try {
      final url =
          '${ApiConfig.baseUrl}/api/nutritionist/${widget.nutritionistId}/patients-progress';
      debugPrint('📊 Loading patient progress from: $url');

      final response = await http.get(Uri.parse(url), headers: ApiService.noCacheHeaders);
      debugPrint('📊 Response status: ${response.statusCode}');
      debugPrint('📊 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        debugPrint('📊 Parsed ${data.length} patients');
        if (mounted) {
          setState(() {
            _patientProgressList = data
                .map(
                  (p) => PatientProgressData(
                    patientName: p['name'] ?? 'Unknown',
                    plan: p['plan'] ?? 'No plan',
                    goal: p['goal'] ?? 'Not set',
                    weeklyProgress: p['weeklyProgress'] ?? 'No data',
                    status: p['status'] ?? 'Unknown',
                    statusColor: _parseColor(p['statusColor']),
                    statusBackgroundColor: _parseColor(p['statusBgColor']),
                  ),
                )
                .toList();
          });
          debugPrint(
            '📊 Successfully loaded ${_patientProgressList.length} patients',
          );
        }
      } else {
        debugPrint('📊 Error: Status ${response.statusCode} - ${response.body}');
        throw Exception(
          'Failed to load patient progress: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('📊 Error loading patient progress: $e');
    }
  }

  Future<void> _refreshHomeData() async {
    await Future.wait([
      _loadClientsForDashboard(),
      _loadProfileImage(),
      _loadPatientProgress(),
      _loadNotifications(),
    ]);
  }

  Color _parseColor(String? colorStr) {
    if (colorStr == null || colorStr.isEmpty) return const Color(0xFF2DAA60);
    try {
      return Color(int.parse(colorStr.replaceFirst('#', '0xFF')));
    } catch (e) {
      return const Color(0xFF2DAA60);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _taskStore.removeListener(_onTaskStoreChanged);
    _clientManagementSearchController.dispose();
    _handController.dispose();
    _notificationTapSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tasks = _taskStore.tasks;
    final isTaskLoading = _taskStore.isLoading && tasks.isEmpty;
    final taskError = _taskStore.error;
    final topTasks = tasks.take(3).toList();

    return PopScope(
      canPop: false, // Prevent back button from going back to login/role page
      child: Scaffold(
        body: Stack(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF2F2F7), // iOS system background
              ),
              child: SafeArea(
                child: RefreshIndicator(
                  onRefresh: _refreshHomeData,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    // Header
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: const Color(0xFF6AB4F7),
                          backgroundImage: _profileImageUrl != null
                              ? NetworkImage(_profileImageUrl!)
                              : null,
                          child: _profileImageUrl == null
                              ? const Icon(
                                  CupertinoIcons.person_fill,
                                  color: Colors.white,
                                  size: 24,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _AnimatedMarqueeGreeting(
                            greeting: _greeting(),
                            name:
                                'Dr. ${_capitalizeName(widget.nutritionistName)}',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1C1C1E),
                              decoration: TextDecoration.none,
                            ),
                            handController: _handController,
                          ),
                        ),
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () {
                                    setState(() {
                                      _showNotificationsPanel =
                                          !_showNotificationsPanel;
                                    });
                                    if (_showNotificationsPanel) {
                                      _loadNotifications();
                                    }
                                  },
                                  child: Icon(
                                    Icons.notifications_none,
                                    color: theme.colorScheme.onSurface,
                                    size: 26,
                                  ),
                                ),
                              ),
                              if (_notifications.isNotEmpty)
                                Positioned(
                                  top: 3,
                                  right: 3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF3B30),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 18,
                                      minHeight: 18,
                                    ),
                                    child: Center(
                                      child: Text(
                                        _notifications.length > 99
                                            ? '99+'
                                            : _notifications.length.toString(),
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
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // patient Management
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 30,
                            offset: const Offset(0, 10),
                            spreadRadius: 0,
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionHeader(
                            title: 'Pending Approvals',
                            actionText: 'View All',
                            onAction: () {
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) => PatientPage(
                                    nutritionistId: widget.nutritionistId,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          _SearchBar(
                            placeholder: 'Search patient...',
                            controller: _clientManagementSearchController,
                            onChanged: (value) {
                              setState(() {
                                _clientManagementSearchQuery = value;
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          if (_isClientsLoading)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: CupertinoActivityIndicator(),
                              ),
                            )
                          else if (_clientsError != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  'Failed to load patients',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: const Color(0xFF8E8E93),
                                        decoration: TextDecoration.none,
                                      ),
                                ),
                              ),
                            )
                          else if (_filteredClients.isEmpty &&
                              _clientManagementSearchQuery.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: Text(
                                  'No patients found',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: const Color(0xFF8E8E93),
                                        decoration: TextDecoration.none,
                                      ),
                                ),
                              ),
                            )
                          else if (_filteredClients.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Center(
                                child: Column(
                                  children: [
                                    Icon(
                                      CupertinoIcons.checkmark_circle,
                                      size: 48,
                                      color: const Color(0xFF34C759),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No pending requests',
                                      style: Theme.of(context).textTheme.bodyMedium
                                          ?.copyWith(
                                            color: const Color(0xFF1C1C1E),
                                            fontWeight: FontWeight.w600,
                                            decoration: TextDecoration.none,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'All patient requests have been processed',
                                      style: Theme.of(context).textTheme.bodySmall
                                          ?.copyWith(
                                            color: const Color(0xFF8E8E93),
                                            decoration: TextDecoration.none,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            Column(
                              children: _filteredClients.asMap().entries.map((
                                entry,
                              ) {
                                final index = entry.key;
                                final patient = entry.value;
                                return Column(
                                  children: [
                                    _ClientSlidableCard(
                                      patient: patient,
                                      onMessage: () {
                                        Navigator.push(
                                          context,
                                          SwipeablePageRoute.create(
                                            builder: (_) =>
                                                NutritionistChatDetail(
                                                  nutritionistId:
                                                      widget.nutritionistId,
                                                  patientId: patient.id,
                                                  contactName: patient.name,
                                                  contactImagePath:
                                                      patient.profileImage,
                                                ),
                                          ),
                                        );
                                      },
                                      onAssignPlan: () {
                                        Navigator.push(
                                          context,
                                          SwipeablePageRoute.create(
                                            builder: (_) => PatientDetailPage(
                                              patient: patient,
                                              nutritionistId:
                                                  widget.nutritionistId,
                                            ),
                                          ),
                                        );
                                      },
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          SwipeablePageRoute.create(
                                            builder: (_) => PatientDetailPage(
                                              patient: patient,
                                              nutritionistId:
                                                  widget.nutritionistId,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    if (index < _filteredClients.length - 1)
                                      const SizedBox(height: 12),
                                  ],
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 30),

                    // Patient Progress Overview - REMOVED FOR DEMO
                    // Column(
                    //   crossAxisAlignment: CrossAxisAlignment.start,
                    //   children: [
                    //     Row(
                    //       mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    //       children: [
                    //         Text(
                    //           'Patient Progress Overview',
                    //           style: Theme.of(context).textTheme.titleLarge
                    //               ?.copyWith(
                    //                 fontWeight: FontWeight.w600,
                    //                 color: const Color(0xFF1C1C1E),
                    //                 decoration: TextDecoration.none,
                    //               ),
                    //         ),
                    //       ],
                    //     ),
                    //     const SizedBox(height: 16),
                    //     // Patient Progress Table
                    //     Container(
                    //       constraints: const BoxConstraints(maxHeight: 400),
                    //       decoration: BoxDecoration(
                    //         color: Colors.white,
                    //         borderRadius: BorderRadius.circular(24),
                    //         boxShadow: [
                    //           BoxShadow(
                    //             color: Colors.black.withValues(alpha: 0.08),
                    //             blurRadius: 30,
                    //             offset: const Offset(0, 10),
                    //             spreadRadius: 0,
                    //           ),
                    //         ],
                    //       ),
                    //       child: ClipRRect(
                    //         borderRadius: BorderRadius.circular(20),
                    //         child: _PatientProgressTable(
                    //           patients: _patientProgressList,
                    //           isLoading: _isLoadingProgress,
                    //         ),
                    //       ),
                    //     ),
                    //   ],
                    // ),

                    const SizedBox(height: 30),

                    // Tasks & Reminders
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Tasks & Reminders',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1C1C1E),
                                    decoration: TextDecoration.none,
                                  ),
                            ),
                            // Add Task Button with circular icon
                            InkWell(
                              onTap: _navigateToAddTask,
                              borderRadius: BorderRadius.circular(8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6AB4F7),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      CupertinoIcons.add,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Add Task',
                                    style: TextStyle(
                                      color: Color(0xFF007AFF),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Task List Card
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 30,
                                offset: const Offset(0, 10),
                                spreadRadius: 0,
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              if (isTaskLoading)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: CupertinoActivityIndicator(),
                                )
                              else if (taskError != null && tasks.isEmpty)
                                _TaskErrorState(
                                  message: taskError,
                                  onRetry: () => _taskStore.loadTasks(
                                    nutritionistId: widget.nutritionistId,
                                    force: true,
                                  ),
                                )
                              else if (tasks.isEmpty)
                                _TaskEmptyState(onAddTask: _navigateToAddTask)
                              else
                                ...topTasks.map((task) {
                                  return _TaskListTile(
                                    task: task,
                                    onToggle: () => _toggleTaskCompletion(task),
                                    onTap: _navigateToTasks,
                                  );
                                }),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 36),

                    // Quick Access
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(title: 'Quick Access'),
                        const SizedBox(height: 17),
                        // Two cards side by side
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left column - Meal Plan Templates card
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    SwipeablePageRoute.create(
                                      builder: (context) =>
                                          MealPlanTemplatesPage(
                                            nutritionistId:
                                                widget.nutritionistId,
                                          ),
                                    ),
                                  );
                                },
                                child: _QuickAccessTallCard(
                                  title: 'Meal Plan Templates',
                                  description:
                                      'Create and manage meal plan templates.',
                                  backgroundColor: const Color(
                                    0xFFFFF4E6,
                                  ), // Warm peach/cream
                                  textColor: const Color(
                                    0xFF1C1C1E,
                                  ), // iOS dark text
                                  descriptionColor: const Color(
                                    0xFF8E8E93,
                                  ), // iOS secondary text
                                  icon: CupertinoIcons.book_fill,
                                  iconColor: const Color(
                                    0xFFFF9500,
                                  ), // iOS orange
                                  buttonColor: const Color(
                                    0xFFFF9500,
                                  ), // iOS orange
                                  buttonIcon: CupertinoIcons.arrow_right,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Right column - Nutritional Resources card
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    SwipeablePageRoute.create(
                                      builder: (context) =>
                                          NutritionistNutritionalResourcesPage(
                                            nutritionistId:
                                                widget.nutritionistId,
                                          ),
                                    ),
                                  );
                                },
                                child: _QuickAccessTallCard(
                                  title: 'Nutritional Resources',
                                  description:
                                      'Manage educational resources and content.',
                                  backgroundColor: const Color(
                                    0xFFE8F4FF,
                                  ), // Soft blue
                                  textColor: const Color(
                                    0xFF1C1C1E,
                                  ), // iOS dark text
                                  descriptionColor: const Color(
                                    0xFF8E8E93,
                                  ), // iOS secondary text
                                  icon: CupertinoIcons.doc_text_fill,
                                  iconColor: CupertinoColors.systemBlue,
                                  buttonColor: CupertinoColors.systemBlue,
                                  buttonIcon: CupertinoIcons.arrow_right,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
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
                          notifications: _notifications.map((n) {
                            debugPrint('🔔 Mapping notification: ${n['title']}');
                            return NotificationItem(
                              title: n['title'] as String? ?? 'Notification',
                              timeAgo: n['timeAgo'] as String? ?? 'Recently',
                              isRead: n['isRead'] as bool? ?? false,
                              type: n['type'] as String?,
                              relatedId: n['related_id'] as int?,
                              relatedType: n['related_type'] as String?,
                            );
                          }).toList(),
                          nutritionistId: widget.nutritionistId,
                          isLoading: _isLoadingNotifications,
                          onMarkAllRead: () async {
                            try {
                              await ApiService.markAllNotificationsAsRead(
                                userId: widget.nutritionistId,
                                role: 'nutritionist',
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
                                builder: (context) => NutritionistNotifications(
                                  nutritionistId: widget.nutritionistId,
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
      extendBody: true,
      bottomNavigationBar: _BottomNavBar(
        nutritionistId: widget.nutritionistId,
        nutritionistName: widget.nutritionistName,
        onProfileImageUpdated: _onProfileImageUpdated,
      ),
      ), // PopScope
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionText;
  final VoidCallback? onAction;
  const _SectionHeader({required this.title, this.actionText, this.onAction});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.none,
          ),
        ),
        if (actionText != null)
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: onAction,
            minimumSize: Size(0, 0),
            child: Text(
              actionText!,
              style: textTheme.bodyLarge?.copyWith(
                color: const Color(0xFF007AFF),
                fontWeight: FontWeight.w400,
                decoration: TextDecoration.none,
              ),
            ),
          ),
      ],
    );
  }
}

class _SearchBar extends StatelessWidget {
  final String placeholder;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  const _SearchBar({
    required this.placeholder,
    this.controller,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(CupertinoIcons.search, color: Color(0xFF8E8E93), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: CupertinoTextField(
              controller: controller,
              onChanged: onChanged,
              placeholder: placeholder,
              placeholderStyle: textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF8E8E93),
                decoration: TextDecoration.none,
              ),
              style: textTheme.bodyMedium?.copyWith(
                decoration: TextDecoration.none,
              ),
              decoration: const BoxDecoration(),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientSlidableCard extends StatelessWidget {
  final PatientModel patient;
  final VoidCallback onMessage;
  final VoidCallback onAssignPlan;
  final VoidCallback? onTap;

  const _ClientSlidableCard({
    required this.patient,
    required this.onMessage,
    required this.onAssignPlan,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color parseStatusColor(String hex) {
      try {
        return Color(int.parse(hex.replaceFirst('#', '0xFF')));
      } catch (_) {
        return const Color(0xFF2DAA60);
      }
    }

    final statusColor = parseStatusColor(patient.statusColor);

    return Slidable(
      key: ValueKey(patient.id),
      endActionPane: ActionPane(
        motion: const StretchMotion(),
        extentRatio: 0.6,
        children: [
          SlidableAction(
            onPressed: (_) => onMessage(),
            backgroundColor: const Color(0xFF3A86FF),
            foregroundColor: Colors.white,
            icon: CupertinoIcons.bubble_left_bubble_right,
            label: 'Message',
            borderRadius: BorderRadius.circular(12),
          ),
          SlidableAction(
            onPressed: (_) => onAssignPlan(),
            backgroundColor: const Color(0xFF2ECC71),
            foregroundColor: Colors.white,
            icon: CupertinoIcons.checkmark_circle,
            label: 'Assign Plan',
            borderRadius: BorderRadius.circular(12),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                offset: const Offset(0, 4),
                blurRadius: 20,
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFE5E5EA),
                ),
                child: ClipOval(
                  child:
                      patient.profileImage != null &&
                          patient.profileImage!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: patient.profileImage!,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: const Color(0xFFE5E5EA),
                            child: const Center(
                              child: CupertinoActivityIndicator(),
                            ),
                          ),
                          errorWidget: (context, url, error) => const Icon(
                            CupertinoIcons.person_fill,
                            color: Color(0xFF8E8E93),
                            size: 22,
                          ),
                        )
                      : const Icon(
                          CupertinoIcons.person_fill,
                          color: Color(0xFF8E8E93),
                          size: 22,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            patient.name,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1C1C1E),
                                  decoration: TextDecoration.none,
                                ),
                          ),
                        ),
                        const Icon(
                          CupertinoIcons.chevron_right,
                          color: Color(0xFFC7C7CC),
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          patient.status,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w400,
                                fontSize: 13,
                                decoration: TextDecoration.none,
                              ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          '·',
                          style: TextStyle(color: Color(0xFFC7C7CC)),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          CupertinoIcons.time,
                          size: 12,
                          color: Color(0xFF8E8E93),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          patient.timeAgo,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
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
        ),
      ),
    );
  }
}

// Tall Quick Access Card (Meal Plan Templates)
class _QuickAccessTallCard extends StatelessWidget {
  final String title;
  final String description;
  final Color backgroundColor;
  final Color textColor;
  final Color descriptionColor;
  final IconData icon;
  final Color iconColor;
  final Color buttonColor;
  final IconData buttonIcon;

  const _QuickAccessTallCard({
    required this.title,
    required this.description,
    required this.backgroundColor,
    required this.textColor,
    required this.descriptionColor,
    required this.icon,
    required this.iconColor,
    required this.buttonColor,
    required this.buttonIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 296, // Height of two small cards (140 + 140) + spacing (16)
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 30,
            offset: const Offset(0, 10),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Stack(
        children: [
          // Faint background icon
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.15,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Icon(icon, size: 80, color: iconColor),
                  ),
                ),
              ),
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: textColor,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: descriptionColor,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
          // Circular button at bottom-right
          Positioned(
            bottom: 12,
            right: 12,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: buttonColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: buttonColor.withValues(alpha: 0.20),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: Icon(buttonIcon, color: Colors.white, size: 22),
            ),
          ),
        ],
      ),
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
  final int nutritionistId;
  final VoidCallback onMarkAllRead;
  final VoidCallback onViewAll;
  final VoidCallback onClose;

  const _NotificationsPanel({
    required this.notifications,
    this.isLoading = false,
    required this.nutritionistId,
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
                        nutritionistId: nutritionistId,
                        onTap: () {
                          // Close the panel first
                          onClose();

                          // Navigate based on notification type
                          switch (notification.type) {
                            case 'messages':
                              if (notification.relatedId != null) {
                                // Extract patient name from title
                                final title = notification.title;
                                String? patientName;
                                if (title.startsWith('New message from ')) {
                                  patientName = title.substring(
                                    'New message from '.length,
                                  );
                                } else {
                                  patientName = 'Patient';
                                }
                                Navigator.push(
                                  context,
                                  SwipeablePageRoute.create(
                                    builder: (context) => NutritionistChatDetail(
                                      nutritionistId: nutritionistId,
                                      patientId: notification.relatedId!,
                                      contactName: patientName ?? 'Patient',
                                      contactImagePath: null,
                                    ),
                                  ),
                                );
                              }
                              break;

                            case 'progress':
                            case 'note':
                              // Navigate to patient detail if we have a related patient ID
                              if (notification.relatedId != null) {
                                // Capture navigator before async operation
                                final navigator = Navigator.of(context);
                                // Navigate to patient detail page
                                PatientService.getPatients(nutritionistId).then((patients) {
                                  final patient = patients.firstWhere(
                                    (c) => c.id == notification.relatedId,
                                    orElse: () => PatientModel(
                                      id: notification.relatedId!,
                                      name: 'Patient',
                                      email: '',
                                      profileImage: null,
                                      status: 'Active',
                                      statusColor: '#2DAA60',
                                      timeAgo: 'Recently',
                                    ),
                                  );
                                  navigator.push(
                                    SwipeablePageRoute.create(
                                      builder: (ctx) => PatientDetailPage(
                                        patient: patient,
                                        nutritionistId: nutritionistId,
                                      ),
                                    ),
                                  );
                                }).catchError((e) {
                                  // Fallback to notifications page
                                  navigator.push(
                                    SwipeablePageRoute.create(
                                      builder: (ctx) => NutritionistNotifications(
                                        nutritionistId: nutritionistId,
                                      ),
                                    ),
                                  );
                                });
                              } else {
                                Navigator.push(
                                  context,
                                  SwipeablePageRoute.create(
                                    builder: (context) => NutritionistNotifications(
                                      nutritionistId: nutritionistId,
                                    ),
                                  ),
                                );
                              }
                              break;

                            case 'task':
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) =>
                                      NutritionistTasks(nutritionistId: nutritionistId),
                                ),
                              );
                              break;

                            case 'meal_plan':
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) =>
                                      MealPlanTemplatesPage(nutritionistId: nutritionistId),
                                ),
                              );
                              break;

                            default:
                              // For unknown types, navigate to notifications page
                              Navigator.push(
                                context,
                                SwipeablePageRoute.create(
                                  builder: (context) => NutritionistNotifications(
                                    nutritionistId: nutritionistId,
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
  final int nutritionistId;
  final VoidCallback onTap;

  const _NotificationItem({
    required this.notification,
    required this.nutritionistId,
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

class _BottomNavBar extends StatelessWidget {
  final int nutritionistId;
  final String nutritionistName;
  final ValueChanged<String?>? onProfileImageUpdated;

  const _BottomNavBar({
    required this.nutritionistId,
    required this.nutritionistName,
    this.onProfileImageUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const Color iosBlue = CupertinoColors.activeBlue;
    final Color textGrey = isDark
        ? const Color(0xFF8E8E93)
        : const Color(0xFF8A8F98);

    return BottomAppBar(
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
                    icon: CupertinoIcons.house_fill,
                    label: 'Home',
                    selected: true,
                    selectedColor: iosBlue,
                    unselectedColor: textGrey,
                    onTap: () {},
                  ),
                  const SizedBox(width: 32),
                  _NavItem(
                    icon: CupertinoIcons.person_2_fill,
                    label: 'Patients',
                    selected: false,
                    selectedColor: iosBlue,
                    unselectedColor: textGrey,
                    onTap: () {
                      Navigator.push(
                        context,
                        SwipeablePageRoute.create(
                          builder: (context) =>
                              PatientPage(nutritionistId: nutritionistId),
                        ),
                      );
                    },
                  ),
                ],
              ),

              // STATIC center button
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: iosBlue,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: iosBlue.withValues(alpha: 0.15),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        SwipeablePageRoute.create(
                          builder: (context) => NutritionistMoreFeaturesPage(
                            nutritionistId: nutritionistId,
                          ),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(28),
                    child: const Center(
                      child: Icon(
                        CupertinoIcons.add,
                        size: 22,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),

              Row(
                children: [
                  _NavItem(
                    icon: CupertinoIcons.bubble_left_bubble_right_fill,
                    label: 'Messages',
                    selected: false,
                    selectedColor: iosBlue,
                    unselectedColor: textGrey,
                    onTap: () {
                      Navigator.push(
                        context,
                        SwipeablePageRoute.create(
                          builder: (context) => NutritionistMessages(
                            nutritionistId: nutritionistId,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 32),
                  _NavItem(
                    icon: CupertinoIcons.gear_solid,
                    label: 'Settings',
                    selected: false,
                    selectedColor: iosBlue,
                    unselectedColor: textGrey,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        SwipeablePageRoute.create(
                          builder: (context) => NutritionistSettings(
                            nutritionistName: nutritionistName,
                            nutritionistId: nutritionistId,
                            onProfileImageUpdated: onProfileImageUpdated,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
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
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              decoration: TextDecoration.none,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// Patient Progress Data Model
class PatientProgressData {
  final String patientName;
  final String plan;
  final String goal;
  final String weeklyProgress;
  final String status;
  final Color statusColor;
  final Color statusBackgroundColor;
  final double progressPercentage;

  PatientProgressData({
    required this.patientName,
    required this.plan,
    required this.goal,
    required this.weeklyProgress,
    required this.status,
    required this.statusColor,
    required this.statusBackgroundColor,
    this.progressPercentage = 0.5,
  });
}

// Patient Progress Table - Modern Table Design
class _PatientProgressTable extends StatefulWidget {
  final List<PatientProgressData> patients;

  const _PatientProgressTable({
    required this.patients,
  });

  @override
  State<_PatientProgressTable> createState() => _PatientProgressTableState();
}

class _PatientProgressTableState extends State<_PatientProgressTable> {
  @override
  Widget build(BuildContext context) {
    final patients = widget.patients;

    if (patients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.person_2, size: 48, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'No patients assigned yet',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Patients who select you as their nutritionist will appear here',
                style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // Table Header (Fixed)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          decoration: const BoxDecoration(
            color: Color(0xFFF2F2F7),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  'Patient',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1C1C1E),
                    decoration: TextDecoration.none,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(
                    'Plan',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(
                    'Goal',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(
                    'Status',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Scrollable Table Body
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: patients.asMap().entries.map((entry) {
                final index = entry.key;
                final patient = entry.value;
                final isLast = index == patients.length - 1;
                return Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: isLast
                            ? Colors.transparent
                            : const Color(0xFFE5E5EA),
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: _PatientProgressTableRow(
                    patient: patient,
                    isLast: isLast,
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}

// Status Badge Widget
class _StatusBadge extends StatelessWidget {
  final String status;
  final Color statusColor;
  final Color statusBackgroundColor;

  const _StatusBadge({
    required this.status,
    required this.statusColor,
    required this.statusBackgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: statusBackgroundColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        status,
        style: textTheme.bodySmall?.copyWith(
          fontSize: 13,
          color: statusColor,
          fontWeight: FontWeight.w400,
          decoration: TextDecoration.none,
        ),
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        maxLines: 2,
      ),
    );
  }
}

// Individual Table Row
class _PatientProgressTableRow extends StatelessWidget {
  final PatientProgressData patient;
  final bool isLast;

  const _PatientProgressTableRow({
    required this.patient,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: isLast
            ? const BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              )
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Patient Name with Avatar
          Flexible(
            flex: 2,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: patient.statusBackgroundColor,
                  child: Text(
                    patient.patientName[0].toUpperCase(),
                    style: TextStyle(
                      color: patient.statusColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    patient.patientName,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              ],
            ),
          ),
          // Plan
          Flexible(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                patient.plan,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF6E6E73),
                  decoration: TextDecoration.none,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ),
          ),
          // Goal
          Flexible(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                patient.goal,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF6E6E73),
                  decoration: TextDecoration.none,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ),
          ),
          // Status Badge
          Flexible(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: _StatusBadge(
                status: patient.status,
                statusColor: patient.statusColor,
                statusBackgroundColor: patient.statusBackgroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedMarqueeGreeting extends StatefulWidget {
  final String greeting;
  final String name;
  final TextStyle? style;
  final AnimationController handController;
  const _AnimatedMarqueeGreeting({
    required this.greeting,
    required this.name,
    this.style,
    required this.handController,
  });

  @override
  State<_AnimatedMarqueeGreeting> createState() =>
      _AnimatedMarqueeGreetingState();
}

class _AnimatedMarqueeGreetingState extends State<_AnimatedMarqueeGreeting>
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
    final fullText = '${widget.greeting}, ${widget.name}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final textPainter = TextPainter(
          text: TextSpan(text: fullText, style: widget.style),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: double.infinity);

        final totalWidth = textPainter.width;
        // Add 10px buffer to account for edge clipping
        // Add 20px buffer to trigger scrolling when text is close to edge
        final hasOverflow = totalWidth > (constraints.maxWidth - 20);

        if (!hasOverflow) {
          if (_ticker?.isActive ?? false) {
            _ticker?.stop();
            _offset = 0;
          }
          return Text(fullText, style: widget.style, softWrap: false);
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
                    Text(fullText, style: widget.style, softWrap: false),
                    SizedBox(width: _gap),
                    Text(fullText, style: widget.style, softWrap: false),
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

class _TaskListTile extends StatelessWidget {
  final NutritionistTask task;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  const _TaskListTile({
    required this.task,
    required this.onToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = task.isCompleted
        ? const Color(0xFF8E8E93)
        : task.priorityColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: onToggle,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: task.isCompleted
                        ? const Color(0xFF6AB4F7)
                        : const Color(0xFF6AB4F7),
                    width: 2,
                  ),
                  color: task.isCompleted
                      ? const Color(0xFF6AB4F7)
                      : Colors.transparent,
                ),
                child: task.isCompleted
                    ? const Icon(
                        CupertinoIcons.check_mark,
                        size: 16,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                task.title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                  decoration: task.isCompleted
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskEmptyState extends StatelessWidget {
  final VoidCallback onAddTask;

  const _TaskEmptyState({required this.onAddTask});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onAddTask,
      child: Column(
        children: [
          const Icon(
            CupertinoIcons.square_list,
            size: 32,
            color: Color(0xFFAEAEB2),
          ),
          const SizedBox(height: 20),
          Text(
            'No tasks yet',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1C1C1E),
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap to create one.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF6E6E73),
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _TaskErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Icon(
          CupertinoIcons.exclamationmark_triangle,
          size: 32,
          color: Color(0xFFFF3B30),
        ),
        const SizedBox(height: 12),
        Text(
          'Something went wrong',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1C1C1E),
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF6E6E73),
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 12),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          onPressed: onRetry,
          child: const Text('Try Again'),
        ),
      ],
    );
  }
}



