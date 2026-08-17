import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/nutritionist/nutritionist_chat_detail.dart';
import 'package:glucosewise_new/nutritionist/patients/patient_model.dart';
import 'package:glucosewise_new/nutritionist/patients/patient_service.dart';
import 'package:glucosewise_new/utils/measurement_units.dart';
import 'package:glucosewise_new/services/doctor_record_service.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/config/api.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'package:glucosewise_new/nutritionist/meal_plans/meal_plan_templates_page.dart';
import 'package:glucosewise_new/nutritionist/meal_plans/create_meal_plan_template_page_vertical.dart';

enum ProgressRange { day, week, month, year, all }

class PatientDetailPage extends StatefulWidget {
  final PatientModel patient;
  final int nutritionistId;

  const PatientDetailPage({
    super.key,
    required this.patient,
    PatientModel? client, // legacy parameter name for backward compatibility
    required this.nutritionistId,
  });

  @override
  State<PatientDetailPage> createState() => _PatientDetailPageState();
}

class _PatientDetailPageState extends State<PatientDetailPage>
    with SingleTickerProviderStateMixin {
  int _selectedTab = 0;
  late TabController _tabController;

  // Data
  List<Map<String, dynamic>> _notes = [];
  bool _isLoading = true;

  // Doctor Records
  List<_DoctorRecord> _doctorRecords = <_DoctorRecord>[];
  bool _isLoadingDoctorRecords = false;
  DateTime? _selectedMonth;

  // Meal Plans
  List<Map<String, dynamic>> _mealPlanTemplates = [];
  bool _isLoadingMealPlans = false;
  Map<String, dynamic>? _selectedMealPlanTemplate;
  List<Map<String, dynamic>> _mealPlanEntries = [];

  // Progress tab data
  static const List<_BodyArea> _bodyAreas = [
    _BodyArea(key: 'hips', label: 'Hips', hasSides: false),
    _BodyArea(key: 'upper_arms', label: 'Upper Arms', hasSides: true),
    _BodyArea(key: 'thighs', label: 'Thighs', hasSides: true),
    _BodyArea(key: 'chest', label: 'Chest/Bust', hasSides: false),
    _BodyArea(key: 'waist', label: 'Waist', hasSides: false),
  ];
  static const Map<ProgressRange, String> _rangeLabels = {
    ProgressRange.day: 'Day',
    ProgressRange.week: 'Week',
    ProgressRange.month: 'Month',
    ProgressRange.year: 'Year',
    ProgressRange.all: 'All',
  };
  static const List<ProgressRange> _availableFilters = [
    ProgressRange.day,
    ProgressRange.week,
    ProgressRange.month,
    ProgressRange.year,
    ProgressRange.all,
  ];

  ProgressRange _selectedRange = ProgressRange.week;
  int _selectedBodyMetric = 0;
  late DateTime _anchorDate;
  Map<ProgressRange, _ProgressSnapshot> _progressSnapshots = {};
  bool _isProgressLoading = true;
  MeasurementUnit _currentUnit = MeasurementUnit.cm;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      setState(() => _selectedTab = _tabController.index);
      // Initialize progress tab when it's first accessed
      if (_tabController.index == 2 && _progressSnapshots.isEmpty) {
        _initializeProgressTab();
      }
    });
    _loadPatientData();
  }

  Future<void> _approvePatient() async {
    print('DEBUG: Attempting to approve patient');
    print('DEBUG: Patient ID = ${widget.patient.id}');
    print('DEBUG: Request ID = ${widget.patient.requestId}');
    print('DEBUG: Request Status = ${widget.patient.requestStatus}');
    print('DEBUG: Nutritionist ID = ${widget.nutritionistId}');
    
    if (widget.patient.requestId == null) {
      print('DEBUG: ERROR - requestId is NULL!');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: Invalid request ID (null)')),
      );
      return;
    }

    if (widget.patient.requestStatus == 'approved') {
      print('DEBUG: ERROR - Already approved!');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This patient is already approved')),
      );
      return;
    }

    try {
      print('DEBUG: Calling PatientService.approvePatient...');
      await PatientService.approvePatient(
        widget.nutritionistId,
        widget.patient.requestId!,
      );
      
      print('DEBUG: Approval successful!');
      if (mounted) {
        showCupertinoDialog(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Request Approved'),
            content: Text('${widget.patient.name} is now your patient.'),
            actions: [
              CupertinoDialogAction(
                child: const Text('OK'),
                onPressed: () {
                  Navigator.of(context).pop(); // Close dialog
                  Navigator.of(context).pop(true); // Go back with refresh
                },
              ),
            ],
          ),
        );
      }
    } catch (e) {
      print('DEBUG: ERROR during approval: $e');
      if (mounted) {
        showCupertinoDialog(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Error'),
            content: Text('Failed to approve: $e'),
            actions: [
              CupertinoDialogAction(
                child: const Text('OK'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _rejectPatient() async {
    if (widget.patient.requestId == null) return;

    final reasonController = TextEditingController();
    String? selectedReason;

    // Predefined rejection reasons
    final List<String> predefinedReasons = [
      'Sorry, I am fully booked at the moment',
      'I am not accepting new patients right now',
      'Your health goals are outside my specialization',
      'I recommend finding a nutritionist closer to your location',
      'Other (please specify below)',
    ];

    final result = await showCupertinoModalPopup<Map<String, dynamic>?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Container(
          height: MediaQuery.of(context).size.height * 0.65,
          decoration: const BoxDecoration(
            color: CupertinoColors.systemBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E5EA),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.pop(context, null),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 17,
                          color: Color(0xFF007AFF),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const Text(
                      'Reject Request',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                        fontFamily: '.SF Pro Text',
                        decoration: TextDecoration.none,
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        String finalReason = '';
                        if (selectedReason != null) {
                          if (selectedReason == 'Other (please specify below)') {
                            finalReason = reasonController.text.trim();
                          } else {
                            finalReason = selectedReason!;
                            if (reasonController.text.trim().isNotEmpty) {
                              finalReason += ' - ${reasonController.text.trim()}';
                            }
                          }
                        } else {
                          finalReason = reasonController.text.trim();
                        }

                        if (finalReason.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please select or enter a reason'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                          return;
                        }

                        Navigator.pop(context, {'reason': finalReason});
                      },
                      child: const Text(
                        'Confirm',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.destructiveRed,
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select a reason:',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF8E8E93),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Predefined reasons list
                      ...predefinedReasons.map((reason) => GestureDetector(
                        onTap: () {
                          setDialogState(() {
                            selectedReason = reason;
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: selectedReason == reason
                                ? const Color(0xFFE8F0FE)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selectedReason == reason
                                  ? const Color(0xFF007AFF)
                                  : const Color(0xFFE5E5EA),
                              width: selectedReason == reason ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  reason,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: const Color(0xFF1C1C1E),
                                    fontWeight: selectedReason == reason
                                        ? FontWeight.w500
                                        : FontWeight.normal,
                                    fontFamily: '.SF Pro Text',
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                              if (selectedReason == reason)
                                const Icon(
                                  CupertinoIcons.checkmark_circle_fill,
                                  color: Color(0xFF007AFF),
                                  size: 22,
                                ),
                            ],
                          ),
                        ),
                      )),

                      const SizedBox(height: 20),
                      const Text(
                        'Additional details (optional):',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF8E8E93),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 12),

                      CupertinoTextField(
                        controller: reasonController,
                        placeholder: 'Add more context or a personalized message...',
                        placeholderStyle: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF8E8E93),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                        maxLines: 4,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFE5E5EA)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF1C1C1E),
                          fontFamily: '.SF Pro Text',
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (result != null && result['reason'] != null) {
      try {
        await PatientService.rejectPatient(
          widget.nutritionistId,
          widget.patient.requestId!,
          result['reason'],
        );

        if (mounted) {
          showCupertinoDialog(
            context: context,
            builder: (context) => CupertinoAlertDialog(
              title: const Text('Request Rejected'),
              content: Text('${widget.patient.name} has been notified.'),
              actions: [
                CupertinoDialogAction(
                  child: const Text('OK'),
                  onPressed: () {
                    Navigator.of(context).pop(); // Close dialog
                    Navigator.of(context).pop(true); // Go back with refresh
                  },
                ),
              ],
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          showCupertinoDialog(
            context: context,
            builder: (context) => CupertinoAlertDialog(
              title: const Text('Error'),
              content: Text('Failed to reject: $e'),
              actions: [
                CupertinoDialogAction(
                  child: const Text('OK'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          );
        }
      }
    }
  }

  void _initializeProgressTab() {
    _anchorDate = _normalizedAnchor(DateTime.now(), _selectedRange);
    _initializeProgressSnapshots();
    _loadProgressUnit();
    _loadProgressBodyMeasurements();
    _loadProgressWeightData();
    _loadProgressGlucoseData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPatientData() async {
    setState(() => _isLoading = true);
    try {
      await _loadNotes(silent: true);

      // Load doctor records
      _loadDoctorRecords();

      // Load meal plans
      _loadMealPlans();
    } catch (e) {
      debugPrint('Error loading patient data: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshData() async {
    await _loadPatientData();
  }

  Future<void> _loadMealPlans() async {
    setState(() => _isLoadingMealPlans = true);
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/nutritionists/${widget.nutritionistId}/meal-plan-templates'),
        headers: ApiService.noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        // Filter templates assigned to this patient
        final patientTemplates = data
            .where((t) => t['assigned_patient_id'] == widget.patient.id)
            .map((t) => Map<String, dynamic>.from(t))
            .toList();

        setState(() {
          _mealPlanTemplates = patientTemplates;
          _isLoadingMealPlans = false;
        });
      } else {
        setState(() => _isLoadingMealPlans = false);
      }
    } catch (e) {
      debugPrint('Error loading meal plans: $e');
      setState(() => _isLoadingMealPlans = false);
    }
  }

  Future<void> _loadMealPlanEntries(int templateId) async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/nutritionists/${widget.nutritionistId}/meal-plan-templates/$templateId'),
        headers: ApiService.noCacheHeaders,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _mealPlanEntries = List<Map<String, dynamic>>.from(data['entries'] ?? []);
        });
      }
    } catch (e) {
      debugPrint('Error loading meal plan entries: $e');
    }
  }

  Future<void> _editMealPlanTemplate(Map<String, dynamic> template) async {
    final result = await Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (_) => CreateMealPlanTemplatePageVertical(
          nutritionistId: widget.nutritionistId,
          template: template,
        ),
      ),
    );

    // If template was updated, refresh the meal plans list and reload entries
    if (result == true) {
      await _loadMealPlans();
      // Find the updated template and reload its entries
      final updatedTemplate = _mealPlanTemplates.firstWhere(
        (t) => t['id'] == template['id'],
        orElse: () => template,
      );
      setState(() {
        _selectedMealPlanTemplate = updatedTemplate;
      });
      await _loadMealPlanEntries(template['id']);
    }
  }

  Future<void> _loadDoctorRecords() async {
    setState(() => _isLoadingDoctorRecords = true);
    try {
      final records = await DoctorRecordService.getDoctorRecords(
        widget.patient.id,
      );
      setState(() {
        _doctorRecords = records
            .map<_DoctorRecord>((item) => _DoctorRecord.fromJson(item))
            .toList();
        _isLoadingDoctorRecords = false;
      });
    } catch (e) {
      debugPrint('Error loading doctor records: $e');
      setState(() {
        _doctorRecords = <_DoctorRecord>[];
        _isLoadingDoctorRecords = false;
      });
    }
  }

  List<_DoctorRecord> get _filteredRecords {
    if (_selectedMonth == null) return _doctorRecords;
    return _doctorRecords
        .where(
          (record) =>
              record.date.year == _selectedMonth!.year &&
              record.date.month == _selectedMonth!.month,
        )
        .toList();
  }

  Future<void> _pickMonth(BuildContext context) async {
    final DateTime now = DateTime.now();
    final int currentYear = now.year;
    final int currentMonth = _selectedMonth?.month ?? now.month;
    final int selectedYear = _selectedMonth?.year ?? currentYear;

    final List<String> months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    // Generate years (current year ± 10 years)
    final List<int> years = List.generate(
      21,
      (index) => currentYear - 10 + index,
    );

    int tempMonth = currentMonth - 1; // 0-indexed for picker
    int tempYear = years.indexOf(selectedYear);
    if (tempYear == -1) {
      tempYear = 10; // Default to current year if not in range
    }

    final monthController = FixedExtentScrollController(initialItem: tempMonth);
    final yearController = FixedExtentScrollController(initialItem: tempYear);

    final result = await showCupertinoModalPopup<DateTime>(
      context: context,
      builder: (BuildContext context) {
        return Container(
          height: 250,
          padding: const EdgeInsets.only(top: 6),
          margin: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(color: CupertinoColors.activeBlue),
                        ),
                      ),
                      const Text(
                        'Select Month & Year',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                          letterSpacing: -0.4,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          final selectedMonth = tempMonth + 1;
                          final selectedYear = years[tempYear];
                          Navigator.of(
                            context,
                          ).pop(DateTime(selectedYear, selectedMonth));
                        },
                        child: const Text(
                          'Done',
                          style: TextStyle(
                            color: CupertinoColors.activeBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Pickers
                Expanded(
                  child: Row(
                    children: [
                      // Month Picker
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: monthController,
                          itemExtent: 32,
                          onSelectedItemChanged: (int index) {
                            tempMonth = index;
                          },
                          children: months.map((month) {
                            return Center(
                              child: Text(
                                month.substring(0, 3),
                                style: const TextStyle(fontSize: 18),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      // Year Picker
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: yearController,
                          itemExtent: 32,
                          onSelectedItemChanged: (int index) {
                            tempYear = index;
                          },
                          children: years.map((year) {
                            return Center(
                              child: Text(
                                year.toString(),
                                style: const TextStyle(fontSize: 18),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (result != null) {
      setState(() {
        _selectedMonth = DateTime(result.year, result.month);
      });
    }
  }

  Future<void> _loadNotes({bool silent = false}) async {
    try {
      final fetchedNotes = await ApiService.getPatientNutritionistNotes(
        widget.patient.id,
        widget.nutritionistId,
      );
      fetchedNotes.sort((a, b) {
        final rawA = a['created_at'] as String?;
        final rawB = b['created_at'] as String?;
        if (rawA == null || rawB == null) return 0;
        final dateA = DateTime.tryParse(rawA);
        final dateB = DateTime.tryParse(rawB);
        if (dateA == null || dateB == null) return 0;
        return dateB.compareTo(dateA);
      });
      if (!mounted) return;
      setState(() {
        _notes = fetchedNotes;
      });
    } catch (e) {
      debugPrint(
        'NOTES DEBUG failed to load notes for patient=${widget.patient.id}, nutritionist=${widget.nutritionistId}: $e',
      );
      if (!mounted) return;
      if (!silent) {
        // Could show a toast/snackbar in the future
      }
      setState(() {
        _notes = [];
      });
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return '';
    try {
      final date = DateTime.parse(dateString);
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
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: Colors.transparent,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFF), Color(0xFFF3F6FB)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Custom Header
              _buildHeader(),

              // Profile Section
              _buildProfileSection(),

              // Health Goals Section
              _buildHealthGoalsSection(),

              // Action Buttons
              _buildActionButtons(),

              // Tab Navigation
              _buildTabNavigation(),

              // Tab Content
              Expanded(
                child: widget.patient.requestStatus == 'pending'
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                CupertinoIcons.person_crop_circle_badge_checkmark,
                                size: 80,
                                color: Color(0xFFE5E5EA),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                'Approve Request to View Profile',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1C1C1E),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Patient details, progress, and notes will be available after approving the request.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: 15,
                                  color: const Color(0xFF8E8E93),
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _isLoading
                        ? const Center(child: CupertinoActivityIndicator())
                        : TabBarView(
                            controller: _tabController,
                            children: [
                              _buildOverviewTab(),
                              _buildMealPlansTab(),
                              _buildProgressTab(),
                              _buildNotesTab(),
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
        ),
      ),
      child: Row(
        children: [
          const IOSBackButton(),
          Expanded(
            child: Text(
              'Patient Profile',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1C1C1E),
                decoration: TextDecoration.none,
              ),
            ),
          ),
          // Spacer to balance the back button
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildProfileSection() {
    final statusColor = _parseStatusColor(widget.patient.statusColor);
    return Container(
      padding: const EdgeInsets.all(20),
      color: Colors.white,
      child: Row(
        children: [
          // Profile Picture - reduced size
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFF2F2F7),
            ),
            child:
                widget.patient.profileImage != null &&
                    widget.patient.profileImage!.isNotEmpty
                ? ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: widget.patient.profileImage!,
                      fit: BoxFit.cover,
                      errorWidget: (context, url, error) => const Icon(
                        CupertinoIcons.person_fill,
                        color: Color(0xFF8E8E93),
                        size: 28,
                      ),
                    ),
                  )
                : const Icon(
                    CupertinoIcons.person_fill,
                    color: Color(0xFF8E8E93),
                    size: 28,
                  ),
          ),
          const SizedBox(width: 16),

          // patient Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.patient.name,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1C1C1E),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.patient.email ?? 'No email',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF1C1C1E),
                    decoration: TextDecoration.none,
                  ),
                ),
                if (widget.patient.phone != null &&
                    widget.patient.phone!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    widget.patient.phone!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    // Smaller, lighter status badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            widget.patient.status,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: statusColor,
                                  decoration: TextDecoration.none,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.patient.timeAgo.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        widget.patient.timeAgo,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF8E8E93),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthGoalsSection() {
    // Only show for pending patients so nutritionist can make informed decision
    final bool isPending = widget.patient.requestStatus == 'pending';

    // Hide for non-pending patients (approved/rejected)
    if (!isPending) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  CupertinoIcons.heart_fill,
                  color: Color(0xFF007AFF),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Health Goals',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1C1C1E),
                  fontFamily: '.SF Pro Text',
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Health Goal - always show for pending
          _buildHealthInfoRow(
            icon: CupertinoIcons.flag_fill,
            iconColor: const Color(0xFF34C759),
            label: 'Goal',
            value: (widget.patient.healthGoal != null && widget.patient.healthGoal!.isNotEmpty)
                ? widget.patient.healthGoal!
                : 'Not specified',
          ),

          // Health Condition
          if (widget.patient.healthCondition != null && widget.patient.healthCondition!.isNotEmpty)
            _buildHealthInfoRow(
              icon: CupertinoIcons.bandage_fill,
              iconColor: const Color(0xFFFF9500),
              label: 'Health Condition',
              value: widget.patient.healthCondition!,
            ),

          // Weight Info
          _buildWeightRow(),
        ],
      ),
    );
  }

  Widget _buildHealthInfoRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: iconColor,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF8E8E93),
                    fontFamily: '.SF Pro Text',
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF1C1C1E),
                    fontFamily: '.SF Pro Text',
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeightRow() {
    final currentWeight = widget.patient.currentWeight;
    final targetWeight = widget.patient.targetWeight;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          // Current Weight
          Expanded(
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.person_fill,
                  color: Color(0xFF007AFF),
                  size: 18,
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current Weight',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF8E8E93),
                        fontFamily: '.SF Pro Text',
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      currentWeight != null
                          ? '${currentWeight.toStringAsFixed(1)} kg'
                          : 'Not set',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: currentWeight != null
                            ? const Color(0xFF1C1C1E)
                            : const Color(0xFF8E8E93),
                        fontFamily: '.SF Pro Text',
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Target Weight
          Expanded(
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.arrow_right_circle_fill,
                  color: Color(0xFF34C759),
                  size: 18,
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Target Weight',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF8E8E93),
                        fontFamily: '.SF Pro Text',
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      targetWeight != null
                          ? '${targetWeight.toStringAsFixed(1)} kg'
                          : 'Not set',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: targetWeight != null
                            ? const Color(0xFF34C759)
                            : const Color(0xFF8E8E93),
                        fontFamily: '.SF Pro Text',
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

  Widget _buildActionButtons() {
    final bool isPending = widget.patient.requestStatus == 'pending';

    if (isPending && widget.patient.requestId != null) {
      // Show Approve/Reject buttons for pending requests
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            bottom: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
          ),
        ),
        child: Column(
          children: [
            // Pending status banner
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF9E6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFFFE066),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.clock,
                    color: Color(0xFFFF9500),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'This patient has requested to work with you. Approve or reject the request.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 14,
                        color: const Color(0xFF1C1C1E),
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Action buttons
            Row(
              children: [
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    color: const Color(0xFF34C759),
                    borderRadius: BorderRadius.circular(10),
                    onPressed: _approvePatient,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          CupertinoIcons.checkmark_circle,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Approve',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    color: CupertinoColors.destructiveRed,
                    borderRadius: BorderRadius.circular(10),
                    onPressed: _rejectPatient,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          CupertinoIcons.xmark_circle,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Reject',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    
    // For approved patients - show normal action buttons
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    SwipeablePageRoute.create(
                      builder: (_) => NutritionistChatDetail(
                        nutritionistId: widget.nutritionistId,
                        patientId: widget.patient.id,
                        contactName: widget.patient.name,
                        contactImagePath: widget.patient.profileImage,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Message',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 12),
              color: CupertinoColors.activeBlue,
              borderRadius: BorderRadius.circular(10),
              onPressed: () {
                Navigator.push(
                  context,
                  SwipeablePageRoute.create(
                    builder: (_) => MealPlanTemplatesPage(
                      nutritionistId: widget.nutritionistId,
                      patientId: widget.patient.id,
                      patientName: widget.patient.name,
                    ),
                  ),
                );
              },
              child: Text(
                'Assign Plan',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthInfoSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 30,
            offset: Offset(0, 12),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.heart_fill,
                color: CupertinoColors.systemRed,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Health Information',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1C1C1E),
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          // Health Goal
          if (widget.patient.healthGoal != null && widget.patient.healthGoal!.isNotEmpty)
            _buildHealthInfoRow(
              icon: CupertinoIcons.flag_fill,
              iconColor: CupertinoColors.systemBlue,
              label: 'Health Goal',
              value: widget.patient.healthGoal!,
            ),
          
          if (widget.patient.healthGoal != null && widget.patient.healthGoal!.isNotEmpty)
            const SizedBox(height: 16),
          
          // Current Weight & Goal Weight Row
          Row(
            children: [
              if (widget.patient.currentWeight != null)
                Expanded(
                  child: _buildHealthInfoRow(
                    icon: CupertinoIcons.chart_bar_alt_fill,
                    iconColor: CupertinoColors.systemGreen,
                    label: 'Current Weight',
                    value: '${widget.patient.currentWeight!.toStringAsFixed(1)} kg',
                  ),
                ),
              if (widget.patient.currentWeight != null && widget.patient.targetWeight != null)
                const SizedBox(width: 16),
              if (widget.patient.targetWeight != null)
                Expanded(
                  child: _buildHealthInfoRow(
                    icon: CupertinoIcons.star_fill,
                    iconColor: CupertinoColors.systemOrange,
                    label: 'Goal Weight',
                    value: '${widget.patient.targetWeight!.toStringAsFixed(1)} kg',
                  ),
                ),
            ],
          ),
          
          if (widget.patient.height != null) ...[
            const SizedBox(height: 16),
            _buildHealthInfoRow(
              icon: CupertinoIcons.arrow_up_arrow_down,
              iconColor: CupertinoColors.systemPurple,
              label: 'Height',
              value: '${widget.patient.height!.toStringAsFixed(0)} cm',
            ),
          ],
          
          // Show message if no data
          if (widget.patient.healthGoal == null && 
              widget.patient.currentWeight == null && 
              widget.patient.targetWeight == null &&
              widget.patient.height == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'No health information available yet',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    color: const Color(0xFF8E8E93),
                    fontStyle: FontStyle.italic,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabNavigation() {
    final bool isPending = widget.patient.requestStatus == 'pending';
    
    // Don't show tabs for pending requests
    if (isPending) {
      return const SizedBox.shrink();
    }
    
    final tabs = ['Overview', 'Meal Plans', 'Progress', 'Notes'];
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Row(
            children: tabs.asMap().entries.map((entry) {
              final index = entry.key;
              final tab = entry.value;
              final isSelected = _selectedTab == index;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    _tabController.animateTo(index);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFF8F9FA)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tab,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: const Color(0xFF1C1C1E),
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          // Thin underline for selected tab (iOS style)
          Container(
            height: 0.5,
            color: const Color(0xFFE5E5EA),
            margin: const EdgeInsets.symmetric(horizontal: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          // Health Information Section
          _buildHealthInfoSection(),

          const SizedBox(height: 28),

          // Medical Records Section
          _buildMedicalRecordsSection(),
        ],
      ),
      ),
    );
  }

  Widget _buildMedicalRecordsSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 30,
            offset: Offset(0, 12),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.doc_text_fill,
                    size: 18,
                    color: CupertinoColors.activeBlue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Medical Records',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => _pickMonth(context),
                child: const Icon(
                  CupertinoIcons.calendar,
                  color: CupertinoColors.activeBlue,
                  size: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_isLoadingDoctorRecords)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_filteredRecords.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  _selectedMonth == null
                      ? 'No medical records available'
                      : 'No records for this month.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF8E8E93),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            )
          else
            ..._filteredRecords.take(5).map((record) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _RecordCard(
                  record: record,
                  accent: CupertinoColors.activeBlue,
                ),
              );
            }),
          if (_filteredRecords.length > 5)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  '${_filteredRecords.length - 5} more record${_filteredRecords.length - 5 > 1 ? 's' : ''}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: CupertinoColors.activeBlue,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _parseStatusColor(String hexColor) {
    var hex = hexColor.trim();
    if (hex.isEmpty) return const Color(0xFF2DAA60);
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.length == 6) {
      hex = 'FF$hex';
    }
    try {
      return Color(int.parse(hex, radix: 16));
    } catch (_) {
      return const Color(0xFF2DAA60);
    }
  }

  Widget _buildMealPlansTab() {
    if (_isLoadingMealPlans) {
      return const Center(child: CupertinoActivityIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // If a template is selected, show its details
          if (_selectedMealPlanTemplate != null) ...[
            // Back button to template list
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () {
                setState(() {
                  _selectedMealPlanTemplate = null;
                  _mealPlanEntries = [];
                });
              },
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.chevron_back,
                    size: 18,
                    color: CupertinoColors.activeBlue,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Back to Meal Plans',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 15,
                      color: CupertinoColors.activeBlue,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Template header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 30,
                    offset: Offset(0, 12),
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.doc_text_fill,
                        size: 18,
                        color: CupertinoColors.activeBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectedMealPlanTemplate!['name'] ?? 'Meal Plan',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1C1C1E),
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                      // Edit button
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => _editMealPlanTemplate(_selectedMealPlanTemplate!),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: CupertinoColors.activeBlue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.pencil,
                                size: 14,
                                color: CupertinoColors.activeBlue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Edit',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.activeBlue,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_selectedMealPlanTemplate!['description'] != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _selectedMealPlanTemplate!['description'],
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 14,
                        color: const Color(0xFF8E8E93),
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.calendar,
                        size: 16,
                        color: Color(0xFF8E8E93),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${_selectedMealPlanTemplate!['duration_days'] ?? 7} Days',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          color: const Color(0xFF8E8E93),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                  // Nutritionist Note for selected template
                  if (_selectedMealPlanTemplate!['nutritionist_note'] != null &&
                      _selectedMealPlanTemplate!['nutritionist_note'].toString().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFE0EAFF),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            CupertinoIcons.chat_bubble_text_fill,
                            size: 16,
                            color: CupertinoColors.activeBlue,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _selectedMealPlanTemplate!['nutritionist_note'].toString(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 14,
                                height: 1.4,
                                color: const Color(0xFF1C1C1E),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Daily entries
            if (_mealPlanEntries.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'No entries in this meal plan',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 15,
                      color: const Color(0xFF8E8E93),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              )
            else
              ..._buildMealPlanEntriesByDay(),
          ] else ...[
            // Meal Plans Section Header (matching Medical Records style)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 30,
                    offset: Offset(0, 12),
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.doc_text_fill,
                        size: 18,
                        color: CupertinoColors.activeBlue,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Assigned Meal Plans',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1C1C1E),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_mealPlanTemplates.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              CupertinoIcons.doc_text,
                              size: 48,
                              color: CupertinoColors.systemGrey.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No meal plans assigned',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                color: const Color(0xFF8E8E93),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...List.generate(_mealPlanTemplates.length, (index) {
                      final template = _mealPlanTemplates[index];
                      final hasNote = template['nutritionist_note'] != null &&
                          template['nutritionist_note'].toString().isNotEmpty;
                      return Padding(
                        padding: EdgeInsets.only(bottom: index < _mealPlanTemplates.length - 1 ? 16 : 0),
                        child: GestureDetector(
                          onTap: () async {
                            setState(() {
                              _selectedMealPlanTemplate = template;
                            });
                            await _loadMealPlanEntries(template['id']);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8F9FA),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE5E5EA),
                                width: 0.5,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: CupertinoColors.activeBlue.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        CupertinoIcons.doc_text_fill,
                                        color: CupertinoColors.activeBlue,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            template['name'] ?? 'Meal Plan',
                                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF1C1C1E),
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${template['duration_days'] ?? 7} Days',
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              fontSize: 13,
                                              color: const Color(0xFF8E8E93),
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      CupertinoIcons.chevron_forward,
                                      size: 18,
                                      color: Color(0xFFC7C7CC),
                                    ),
                                  ],
                                ),
                                // Display nutritionist note if exists
                                if (hasNote) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F6FF),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          CupertinoIcons.chat_bubble_text,
                                          size: 14,
                                          color: CupertinoColors.activeBlue,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            template['nutritionist_note'].toString(),
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              fontSize: 13,
                                              height: 1.4,
                                              color: const Color(0xFF1C1C1E),
                                              decoration: TextDecoration.none,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildMealPlanEntriesByDay() {
    // Group entries by day
    final Map<int, List<Map<String, dynamic>>> entriesByDay = {};
    for (final entry in _mealPlanEntries) {
      final dayNumber = entry['day_number'] ?? 1;
      entriesByDay.putIfAbsent(dayNumber, () => []);
      entriesByDay[dayNumber]!.add(entry);
    }

    // Sort by day number
    final sortedDays = entriesByDay.keys.toList()..sort();

    return sortedDays.map((day) {
      final dayEntries = entriesByDay[day]!;
      // Sort entries by meal type order
      const mealOrder = ['Breakfast', 'Snack', 'Lunch', 'Dinner', 'Dessert'];
      dayEntries.sort((a, b) {
        final aIndex = mealOrder.indexOf(a['meal_type'] ?? '');
        final bIndex = mealOrder.indexOf(b['meal_type'] ?? '');
        return aIndex.compareTo(bIndex);
      });

      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 30,
                offset: Offset(0, 12),
                spreadRadius: -4,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Day header with icon
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.calendar,
                    size: 18,
                    color: CupertinoColors.activeBlue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Day $day',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Meal entries
              ...dayEntries.asMap().entries.map((mapEntry) {
                final index = mapEntry.key;
                final entry = mapEntry.value;
                final isLast = index == dayEntries.length - 1;

                return Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFE5E5EA),
                        width: 0.5,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: _getMealTypeColor(entry['meal_type']).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            entry['meal_type'] ?? 'Meal',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _getMealTypeColor(entry['meal_type']),
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry['meal_description'] ?? '',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: const Color(0xFF1C1C1E),
                                  height: 1.4,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              if (entry['calories'] != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '${entry['calories']} kcal',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: const Color(0xFF8E8E93),
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      );
    }).toList();
  }

  Color _getMealTypeColor(String? mealType) {
    switch (mealType) {
      case 'Breakfast':
        return const Color(0xFFFF9500);
      case 'Snack':
        return const Color(0xFF5856D6);
      case 'Lunch':
        return const Color(0xFF34C759);
      case 'Dinner':
        return const Color(0xFF007AFF);
      case 'Dessert':
        return const Color(0xFFFF2D55);
      default:
        return const Color(0xFF8E8E93);
    }
  }

  Widget _buildProgressTab() {
    // Initialize progress tab if not already done
    if (_progressSnapshots.isEmpty) {
      _initializeProgressTab();
      return const Center(child: CupertinoActivityIndicator());
    }

    if (_isProgressLoading) {
      return const Center(child: CupertinoActivityIndicator());
    }

    final snapshot =
        _progressSnapshots[_selectedRange] ??
        _progressSnapshots[ProgressRange.week]!;
    final media = MediaQuery.of(context);
    final filters = _availableFilters;
    final primaryColor = CupertinoColors.activeBlue;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF9FBFD), Color(0xFFF6FEFA), Color(0xFFFDFEFE)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            bottom: media.padding.bottom + 24,
            top: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProgressSegmentedControl(
                labels: filters.map((r) => _rangeLabels[r]!).toList(),
                selectedIndex: filters.indexOf(_selectedRange),
                onChanged: (index) {
                  setState(() {
                    _selectedRange = filters[index];
                    _anchorDate = _normalizedAnchor(
                      DateTime.now(),
                      _selectedRange,
                    );
                  });
                  _loadProgressBodyMeasurements();
                  _loadProgressWeightData();
                  _loadProgressGlucoseData();
                },
              ),
              const SizedBox(height: 16),
              if (_selectedRange == ProgressRange.day ||
                  _selectedRange == ProgressRange.week)
                _ProgressDayWeekNavigator(
                  anchorDate: _anchorDate,
                  primaryColor: primaryColor,
                  onPrevious: () => _shiftProgressAnchor(-1),
                  onNext: () => _shiftProgressAnchor(1),
                  isDayFilter: _selectedRange == ProgressRange.day,
                  onDaySelected: (selected) {
                    setState(() {
                      _anchorDate = _normalizedAnchor(selected, _selectedRange);
                    });
                    if (_selectedRange == ProgressRange.day) {
                      _loadProgressGlucoseData();
                    } else {
                      _loadProgressBodyMeasurements();
                      _loadProgressWeightData();
                      _loadProgressGlucoseData();
                    }
                  },
                  onLabelTap: _openProgressCalendar,
                )
              else
                _ProgressPeriodNavigator(
                  label: _buildProgressDateLabel(),
                  onPrevious: _selectedRange == ProgressRange.all
                      ? null
                      : () => _shiftProgressAnchor(-1),
                  onNext: _selectedRange == ProgressRange.all
                      ? null
                      : () => _shiftProgressAnchor(1),
                  onLabelTap: _openProgressCalendar,
                ),
              const SizedBox(height: 20),
              // Only show Weight and Body Measurements when NOT in Day filter
              if (_selectedRange != ProgressRange.day) ...[
                _ProgressStatCard(
                  title: 'Weight',
                  icon: CupertinoIcons.scope,
                  value: snapshot.weightTrend.isNotEmpty
                      ? '${snapshot.weight.toStringAsFixed(1)} kg'
                      : '-- kg',
                  delta: snapshot.weightChange,
                  deltaLabel: 'This Month',
                  deltaUnit: 'kg',
                  primaryColor: primaryColor,
                  child: SizedBox(
                    height: 130,
                    child: snapshot.weightTrend.isEmpty
                        ? Center(
                            child: Text(
                              'No data available',
                              style: TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                color: Colors.grey[600],
                                decoration: TextDecoration.none,
                              ),
                            ),
                          )
                        : _ProgressSparklineChart(
                            data: snapshot.weightTrend,
                            lineColor: primaryColor,
                            fillColor: primaryColor.withValues(alpha: 0.08),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _ProgressStatCard(
                title: 'Glucose Levels',
                icon: CupertinoIcons.drop,
                value: snapshot.glucoseTrend.isNotEmpty
                    ? '${snapshot.glucoseAvg} mg/dL'
                    : '-- mg/dL',
                delta: snapshot.glucoseChange.toDouble(),
                deltaLabel: _selectedRange == ProgressRange.day
                    ? 'Today'
                    : _selectedRange == ProgressRange.week
                    ? 'This Week'
                    : _selectedRange == ProgressRange.month
                    ? 'This Month'
                    : _selectedRange == ProgressRange.year
                    ? 'This Year'
                    : 'Overall',
                deltaUnit: 'mg/dL',
                primaryColor: primaryColor,
                child: SizedBox(
                  height: 130,
                  child: snapshot.glucoseTrend.isEmpty
                      ? Center(
                          child: Text(
                            'No data available',
                            style: TextStyle(
                              fontFamily: '.SF Pro Text',
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              color: Colors.grey[600],
                              decoration: TextDecoration.none,
                            ),
                          ),
                        )
                      : _ProgressSparklineChart(
                          data: snapshot.glucoseTrend
                              .map((e) => e.toDouble())
                              .toList(),
                          lineColor: primaryColor,
                          fillColor: primaryColor.withValues(alpha: 0.08),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              // Only show Body Measurements when NOT in Day filter
              if (_selectedRange != ProgressRange.day)
                Builder(
                  builder: (context) {
                    final area = _bodyAreas[_selectedBodyMetric];
                    final measurement = snapshot.bodyMeasurements[area.key];
                    final hasSides = measurement?.hasSides ?? false;
                    final hasLeftData =
                        measurement?.trendLeft != null &&
                        measurement!.trendLeft!.isNotEmpty;
                    final hasRightData =
                        measurement?.trendRight != null &&
                        measurement!.trendRight!.isNotEmpty;
                    final chartData = measurement?.sparklineData;
                    final hasChartData =
                        chartData != null && chartData.isNotEmpty;
                    final hasAnyGraphData = hasSides
                        ? (hasLeftData || hasRightData)
                        : hasChartData;

                    // Build custom value widget for items with sides
                    Widget? customValueWidget;
                    if (hasSides && measurement != null) {
                      final leftValue = measurement.left != null
                          ? MeasurementUnits.convertForDisplay(
                              measurement.left!,
                              _currentUnit,
                            )
                          : null;
                      final rightValue = measurement.right != null
                          ? MeasurementUnits.convertForDisplay(
                              measurement.right!,
                              _currentUnit,
                            )
                          : null;
                      final unitString = MeasurementUnits.getUnitString(
                        _currentUnit,
                      );

                      customValueWidget = Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (leftValue != null) ...[
                            Icon(
                              CupertinoIcons.arrow_left,
                              size: 18,
                              color: const Color(0xFF6E6E73),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${leftValue.toStringAsFixed(1)} $unitString',
                              style: const TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                                color: Color(0xFF1C1C1E),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                          if (leftValue != null && rightValue != null) ...[
                            const SizedBox(width: 20),
                            Container(
                              width: 1,
                              height: 24,
                              color: const Color(0xFFE5E5EA),
                            ),
                            const SizedBox(width: 20),
                          ],
                          if (rightValue != null) ...[
                            Icon(
                              CupertinoIcons.arrow_right,
                              size: 18,
                              color: const Color(0xFF6E6E73),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${rightValue.toStringAsFixed(1)} $unitString',
                              style: const TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                                color: Color(0xFF1C1C1E),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                          if (leftValue == null && rightValue == null)
                            const Text(
                              '--',
                              style: TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                                color: Color(0xFF1C1C1E),
                                decoration: TextDecoration.none,
                              ),
                            ),
                        ],
                      );
                    }

                    // Hide Body Measurements when Day filter is selected
                    if (_selectedRange == ProgressRange.day) {
                      return const SizedBox.shrink();
                    }

                    return Column(
                      children: [
                        _ProgressStatCard(
                          title: 'Body Measurements',
                          icon: CupertinoIcons.square_list,
                          value: _formattedProgressBodyValue(measurement),
                          customValue: customValueWidget,
                          delta: measurement?.delta != null
                              ? MeasurementUnits.convertForDisplay(
                                  measurement!.delta,
                                  _currentUnit,
                                )
                              : null,
                          deltaLabel: area.label,
                          deltaUnit: MeasurementUnits.getUnitString(
                            _currentUnit,
                          ),
                          primaryColor: primaryColor,
                          child: Column(
                            children: [
                              _ProgressSegmentedControl(
                                labels: _bodyAreas.map((e) => e.label).toList(),
                                selectedIndex: _selectedBodyMetric,
                                onChanged: (index) {
                                  setState(() => _selectedBodyMetric = index);
                                },
                                compact: true,
                                scrollable: true,
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 120,
                                child: !hasAnyGraphData
                                    ? Center(
                                        child: Text(
                                          'No data available',
                                          style: TextStyle(
                                            fontFamily: '.SF Pro Text',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w400,
                                            color: Colors.grey[600],
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      )
                                    : hasSides
                                    ? _ProgressDualSparkline(
                                        leftLine: measurement?.trendLeft,
                                        rightLine: measurement?.trendRight,
                                        leftColor: primaryColor,
                                        rightColor: const Color(0xFF7C4DFF),
                                      )
                                    : _ProgressSparklineChart(
                                        data: chartData!,
                                        lineColor: primaryColor,
                                        fillColor: primaryColor.withValues(
                                          alpha: 0.08,
                                        ),
                                      ),
                              ),
                              if (measurement?.hasSides ?? false)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const _ProgressLegendDot(
                                        color: Color(0xFF0FD66F),
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'Left',
                                        style: TextStyle(
                                          fontFamily: '.SF Pro Text',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w400,
                                          color: Color(0xFF1C1C1E),
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      const _ProgressLegendDot(
                                        color: Color(0xFF7C4DFF),
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'Right',
                                        style: TextStyle(
                                          fontFamily: '.SF Pro Text',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w400,
                                          color: Color(0xFF1C1C1E),
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotesTab() {
    Widget content;
    if (_isLoading) {
      content = const Center(child: CupertinoActivityIndicator());
    } else if (_notes.isEmpty) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'No notes yet. Add your first note to guide ${widget.patient.name}.',
            textAlign: TextAlign.center,
            style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: CupertinoColors.secondaryLabel,
              height: 1.5,
              letterSpacing: -0.2,
            ),
          ),
        ),
      );
    } else {
      content = ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        itemCount: _notes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 20),
        itemBuilder: (context, index) {
          final note = _notes[index];
          final body = _noteBodyText(note);
          final iconData = (note['type'] as String?) == 'call'
              ? CupertinoIcons.phone_fill
              : CupertinoIcons.doc_text;

          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              // iOS-style soft shadow: very soft, spread out, low opacity
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                  spreadRadius: 0,
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(iconData, color: const Color(0xFF8E8E93), size: 20),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        body.isNotEmpty ? body : 'Note',
                        style: CupertinoTheme.of(context).textTheme.textStyle
                            .copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              color: CupertinoColors.label,
                              letterSpacing: -0.2,
                              height: 1.5,
                            ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _formatDate(note['created_at'] as String?),
                        style: CupertinoTheme.of(context).textTheme.textStyle
                            .copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF8E8E93),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Notes',
                style: CupertinoTheme.of(context).textTheme.textStyle.copyWith(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: CupertinoColors.label,
                  letterSpacing: 0.37,
                ),
              ),
              // iOS-style text button (not filled)
              CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _showAddNoteDialog,
                minimumSize: Size(0, 0),
                child: Text(
                  'Add Note',
                  style: CupertinoTheme.of(context).textTheme.textStyle
                      .copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w400,
                        color: CupertinoColors.activeBlue,
                        letterSpacing: -0.4,
                      ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: content),
      ],
    );
  }

  void _showAddNoteDialog() {
    final controller = TextEditingController();
    String? errorMessage;
    bool isSaving = false;

    showCupertinoDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Future<void> handleSave() async {
              final text = controller.text.trim();
              if (text.isEmpty) {
                setStateDialog(() {
                  errorMessage = 'Please enter a note.';
                });
                return;
              }

              setStateDialog(() {
                isSaving = true;
                errorMessage = null;
              });

              try {
                await ApiService.createPatientNutritionistNote(
                  widget.patient.id,
                  widget.nutritionistId,
                  text,
                );
                if (!mounted) return;
                Navigator.of(dialogContext).pop();
                await _loadNotes();
              } catch (e) {
                setStateDialog(() {
                  errorMessage = 'Failed to save note. Please try again.';
                  isSaving = false;
                });
              }
            }

            return CupertinoAlertDialog(
              title: const Text('Add Note'),
              content: Column(
                children: [
                  const SizedBox(height: 12),
                  CupertinoTextField(
                    controller: controller,
                    maxLines: 5,
                    placeholder: 'Enter guidance for ${widget.patient.name}',
                    placeholderStyle: const TextStyle(color: Color(0xFF8E8E93)),
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: CupertinoColors.destructiveRed,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                CupertinoDialogAction(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                CupertinoDialogAction(
                  isDefaultAction: true,
                  onPressed: isSaving ? null : handleSave,
                  child: isSaving
                      ? const CupertinoActivityIndicator()
                      : const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _noteBodyText(Map<String, dynamic> note) {
    final fields = [note['note_text'], note['description'], note['content']];
    for (final value in fields) {
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return '';
  }

  // Progress tab helper methods
  void _initializeProgressSnapshots() {
    final emptyBodyMeasurements = <String, _MeasurementData>{};
    _progressSnapshots = {
      ProgressRange.day: _ProgressSnapshot(
        weight: 74.8,
        weightChange: 0,
        glucoseAvg: 95,
        glucoseChange: 0,
        caloriesAvg: 1800,
        calorieInTrend: [1.8],
        calorieOutTrend: [1.6],
        glucoseTrend: [],
        weightTrend: [74.8],
        bodyMeasurements: emptyBodyMeasurements,
      ),
      ProgressRange.week: _ProgressSnapshot(
        weight: 74.8,
        weightChange: -0.4,
        glucoseAvg: 96,
        glucoseChange: 2,
        caloriesAvg: 1820,
        calorieInTrend: [1.4, 1.65, 1.55, 1.82, 1.74, 1.9, 1.7],
        calorieOutTrend: [1.25, 1.52, 1.57, 1.6, 1.48, 1.76, 1.62],
        glucoseTrend: [96, 98, 92, 95],
        weightTrend: [74.6, 74.3, 75.0, 74.9, 75.1, 74.8],
        bodyMeasurements: emptyBodyMeasurements,
      ),
      ProgressRange.month: _ProgressSnapshot(
        weight: 75.0,
        weightChange: -1.2,
        glucoseAvg: 98,
        glucoseChange: 3,
        caloriesAvg: 1850,
        calorieInTrend: [1.3, 1.55, 1.48, 1.62, 1.54, 1.95, 1.72, 1.68],
        calorieOutTrend: [1.1, 1.42, 1.33, 1.58, 1.46, 1.84, 1.65, 1.5],
        glucoseTrend: [96, 99, 95, 98],
        weightTrend: [74.2, 74.8, 75.5, 75.1, 74.7, 75.4, 75.0],
        bodyMeasurements: emptyBodyMeasurements,
      ),
      ProgressRange.year: _ProgressSnapshot(
        weight: 76.4,
        weightChange: -2.7,
        glucoseAvg: 101,
        glucoseChange: 5,
        caloriesAvg: 1880,
        calorieInTrend: [1.45, 1.55, 1.7, 1.62, 1.9, 1.85, 1.75, 1.8],
        calorieOutTrend: [1.2, 1.35, 1.4, 1.55, 1.5, 1.65, 1.6, 1.7],
        glucoseTrend: [100, 102, 98, 104],
        weightTrend: [77.2, 76.8, 76.4, 76.1, 75.9, 76.0],
        bodyMeasurements: emptyBodyMeasurements,
      ),
      ProgressRange.all: _ProgressSnapshot(
        weight: 78.1,
        weightChange: -4.3,
        glucoseAvg: 105,
        glucoseChange: 6,
        caloriesAvg: 1905,
        calorieInTrend: [1.35, 1.48, 1.6, 1.7, 1.62, 1.85, 1.95, 1.8],
        calorieOutTrend: [1.1, 1.28, 1.4, 1.45, 1.38, 1.62, 1.68, 1.75],
        glucoseTrend: [107, 102, 103, 105],
        weightTrend: [80.1, 79.3, 78.6, 78.0, 77.4, 78.1],
        bodyMeasurements: emptyBodyMeasurements,
      ),
    };
  }

  Future<void> _loadProgressUnit() async {
    final unit = await MeasurementUnits.getUnit();
    setState(() {
      _currentUnit = unit;
    });
  }

  Future<void> _loadProgressBodyMeasurements() async {
    if (_progressSnapshots.isEmpty) {
      setState(() {
        _isProgressLoading = true;
      });
    }

    try {
      final anchor = _anchorDate;
      final weekStart = _normalizedAnchor(anchor, ProgressRange.week);
      final weekEnd = weekStart
          .add(const Duration(days: 7))
          .subtract(const Duration(seconds: 1));
      final monthStart = _normalizedAnchor(anchor, ProgressRange.month);
      final monthEnd = DateTime(
        monthStart.year,
        monthStart.month + 1,
        1,
      ).subtract(const Duration(seconds: 1));
      final yearStart = _normalizedAnchor(anchor, ProgressRange.year);
      final yearEnd = DateTime(
        yearStart.year + 1,
        1,
        1,
      ).subtract(const Duration(seconds: 1));
      final dayStart = DateTime(anchor.year, anchor.month, anchor.day);
      final dayEnd = dayStart
          .add(const Duration(days: 1))
          .subtract(const Duration(seconds: 1));
      final allStart = DateTime(2020, 1, 1);
      final allEnd = DateTime.now();

      final results = await Future.wait([
        ApiService.getBodyMeasurements(widget.patient.id, dayStart, dayEnd),
        ApiService.getBodyMeasurements(widget.patient.id, weekStart, weekEnd),
        ApiService.getBodyMeasurements(widget.patient.id, monthStart, monthEnd),
        ApiService.getBodyMeasurements(widget.patient.id, yearStart, yearEnd),
        ApiService.getBodyMeasurements(widget.patient.id, allStart, allEnd),
      ]);

      if (mounted) {
        setState(() {
          _progressSnapshots[ProgressRange.day] =
              _updateProgressSnapshotWithMeasurements(
                _progressSnapshots[ProgressRange.day]!,
                results[0],
              );
          _progressSnapshots[ProgressRange.week] =
              _updateProgressSnapshotWithMeasurements(
                _progressSnapshots[ProgressRange.week]!,
                results[1],
              );
          _progressSnapshots[ProgressRange.month] =
              _updateProgressSnapshotWithMeasurements(
                _progressSnapshots[ProgressRange.month]!,
                results[2],
              );
          _progressSnapshots[ProgressRange.year] =
              _updateProgressSnapshotWithMeasurements(
                _progressSnapshots[ProgressRange.year]!,
                results[3],
              );
          _progressSnapshots[ProgressRange.all] =
              _updateProgressSnapshotWithMeasurements(
                _progressSnapshots[ProgressRange.all]!,
                results[4],
              );
          _isProgressLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProgressLoading = false;
        });
      }
      debugPrint('Error loading body measurements: $e');
    }
  }

  Future<void> _loadProgressWeightData() async {
    try {
      final anchor = _anchorDate;
      final dayStart = DateTime(anchor.year, anchor.month, anchor.day);
      final dayEnd = dayStart
          .add(const Duration(days: 1))
          .subtract(const Duration(seconds: 1));
      final weekStart = _normalizedAnchor(anchor, ProgressRange.week);
      final weekEnd = weekStart
          .add(const Duration(days: 7))
          .subtract(const Duration(seconds: 1));
      final monthStart = _normalizedAnchor(anchor, ProgressRange.month);
      final monthEnd = DateTime(
        monthStart.year,
        monthStart.month + 1,
        1,
      ).subtract(const Duration(seconds: 1));
      final yearStart = _normalizedAnchor(anchor, ProgressRange.year);
      final yearEnd = DateTime(
        yearStart.year + 1,
        1,
        1,
      ).subtract(const Duration(seconds: 1));
      final allStart = DateTime(2020, 1, 1);
      final allEnd = DateTime.now();

      final results = await Future.wait([
        ApiService.getWeightEntries(widget.patient.id, dayStart, dayEnd),
        ApiService.getWeightEntries(widget.patient.id, weekStart, weekEnd),
        ApiService.getWeightEntries(widget.patient.id, monthStart, monthEnd),
        ApiService.getWeightEntries(widget.patient.id, yearStart, yearEnd),
        ApiService.getWeightEntries(widget.patient.id, allStart, allEnd),
      ]);

      if (mounted) {
        setState(() {
          _progressSnapshots[ProgressRange.day] =
              _updateProgressSnapshotWithWeight(
                _progressSnapshots[ProgressRange.day]!,
                results[0],
              );
          _progressSnapshots[ProgressRange.week] =
              _updateProgressSnapshotWithWeight(
                _progressSnapshots[ProgressRange.week]!,
                results[1],
              );
          _progressSnapshots[ProgressRange.month] =
              _updateProgressSnapshotWithWeight(
                _progressSnapshots[ProgressRange.month]!,
                results[2],
              );
          _progressSnapshots[ProgressRange.year] =
              _updateProgressSnapshotWithWeight(
                _progressSnapshots[ProgressRange.year]!,
                results[3],
              );
          _progressSnapshots[ProgressRange.all] =
              _updateProgressSnapshotWithWeight(
                _progressSnapshots[ProgressRange.all]!,
                results[4],
              );
        });
      }
    } catch (e) {
      debugPrint('Error loading weight data: $e');
    }
  }

  Future<void> _loadProgressGlucoseData() async {
    try {
      final anchor = _anchorDate;
      final weekStart = _normalizedAnchor(anchor, ProgressRange.week);
      final weekEnd = weekStart
          .add(const Duration(days: 7))
          .subtract(const Duration(seconds: 1));
      final monthStart = _normalizedAnchor(anchor, ProgressRange.month);
      final monthEnd = DateTime(
        monthStart.year,
        monthStart.month + 1,
        1,
      ).subtract(const Duration(seconds: 1));
      final yearStart = _normalizedAnchor(anchor, ProgressRange.year);
      final yearEnd = DateTime(
        yearStart.year + 1,
        1,
        1,
      ).subtract(const Duration(seconds: 1));
      final dayStart = DateTime(anchor.year, anchor.month, anchor.day);
      final dayEnd = dayStart
          .add(const Duration(days: 1))
          .subtract(const Duration(seconds: 1));
      final allStart = DateTime(2020, 1, 1);
      final allEnd = DateTime.now();

      final results = await Future.wait([
        ApiService.getGlucoseEntries(widget.patient.id, dayStart, dayEnd),
        ApiService.getGlucoseEntries(widget.patient.id, weekStart, weekEnd),
        ApiService.getGlucoseEntries(widget.patient.id, monthStart, monthEnd),
        ApiService.getGlucoseEntries(widget.patient.id, yearStart, yearEnd),
        ApiService.getGlucoseEntries(widget.patient.id, allStart, allEnd),
      ]);

      if (mounted) {
        setState(() {
          _progressSnapshots[ProgressRange.day] =
              _updateProgressSnapshotWithGlucose(
                _progressSnapshots[ProgressRange.day]!,
                results[0],
              );
          _progressSnapshots[ProgressRange.week] =
              _updateProgressSnapshotWithGlucose(
                _progressSnapshots[ProgressRange.week]!,
                results[1],
              );
          _progressSnapshots[ProgressRange.month] =
              _updateProgressSnapshotWithGlucose(
                _progressSnapshots[ProgressRange.month]!,
                results[2],
              );
          _progressSnapshots[ProgressRange.year] =
              _updateProgressSnapshotWithGlucose(
                _progressSnapshots[ProgressRange.year]!,
                results[3],
              );
          _progressSnapshots[ProgressRange.all] =
              _updateProgressSnapshotWithGlucose(
                _progressSnapshots[ProgressRange.all]!,
                results[4],
              );
        });
      }
    } catch (e) {
      debugPrint('Error loading glucose data: $e');
    }
  }

  _ProgressSnapshot _updateProgressSnapshotWithGlucose(
    _ProgressSnapshot original,
    List<Map<String, dynamic>> glucoseEntries,
  ) {
    if (glucoseEntries.isEmpty) {
      return _ProgressSnapshot(
        weight: original.weight,
        weightChange: original.weightChange,
        weightTrend: original.weightTrend,
        glucoseAvg: 0,
        glucoseChange: 0,
        glucoseTrend: [],
        caloriesAvg: original.caloriesAvg,
        calorieInTrend: original.calorieInTrend,
        calorieOutTrend: original.calorieOutTrend,
        bodyMeasurements: original.bodyMeasurements,
      );
    }

    glucoseEntries.sort((a, b) {
      final dateA = DateTime.parse(a['date_time']);
      final dateB = DateTime.parse(b['date_time']);
      return dateA.compareTo(dateB);
    });

    final List<double> glucoseTrend = glucoseEntries
        .map((e) => _parseProgressDouble(e['glucose']))
        .where((g) => g != null)
        .cast<double>()
        .toList();

    final avgGlucose = glucoseTrend.isNotEmpty
        ? (glucoseTrend.reduce((a, b) => a + b) / glucoseTrend.length).round()
        : 0;

    int glucoseChange = 0;
    if (glucoseTrend.length >= 2) {
      glucoseChange = (glucoseTrend.last - glucoseTrend.first).round();
    }

    return _ProgressSnapshot(
      weight: original.weight,
      weightChange: original.weightChange,
      weightTrend: original.weightTrend,
      glucoseAvg: avgGlucose,
      glucoseChange: glucoseChange,
      glucoseTrend: glucoseTrend,
      caloriesAvg: original.caloriesAvg,
      calorieInTrend: original.calorieInTrend,
      calorieOutTrend: original.calorieOutTrend,
      bodyMeasurements: original.bodyMeasurements,
    );
  }

  _ProgressSnapshot _updateProgressSnapshotWithWeight(
    _ProgressSnapshot original,
    List<Map<String, dynamic>> weightEntries,
  ) {
    if (weightEntries.isEmpty) {
      return _ProgressSnapshot(
        weight: 0.0,
        weightChange: 0.0,
        weightTrend: [],
        glucoseAvg: original.glucoseAvg,
        glucoseChange: original.glucoseChange,
        caloriesAvg: original.caloriesAvg,
        calorieInTrend: original.calorieInTrend,
        calorieOutTrend: original.calorieOutTrend,
        glucoseTrend: original.glucoseTrend,
        bodyMeasurements: original.bodyMeasurements,
      );
    }

    weightEntries.sort((a, b) {
      final dateA = DateTime.parse(a['date']);
      final dateB = DateTime.parse(b['date']);
      return dateA.compareTo(dateB);
    });

    final List<double> weightTrend = weightEntries
        .map((e) => _parseProgressDouble(e['weight']))
        .where((w) => w != null)
        .cast<double>()
        .toList();

    final latestWeight = weightTrend.isNotEmpty ? weightTrend.last : 0.0;
    double weightChange = 0;
    if (weightTrend.length >= 2) {
      weightChange = weightTrend.last - weightTrend.first;
    }

    return _ProgressSnapshot(
      weight: latestWeight,
      weightChange: weightChange,
      weightTrend: weightTrend,
      glucoseAvg: original.glucoseAvg,
      glucoseChange: original.glucoseChange,
      caloriesAvg: original.caloriesAvg,
      calorieInTrend: original.calorieInTrend,
      calorieOutTrend: original.calorieOutTrend,
      glucoseTrend: original.glucoseTrend,
      bodyMeasurements: original.bodyMeasurements,
    );
  }

  double? _parseProgressDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value);
    }
    return null;
  }

  _ProgressSnapshot _updateProgressSnapshotWithMeasurements(
    _ProgressSnapshot original,
    List<Map<String, dynamic>> measurements,
  ) {
    final Map<String, _MeasurementData> bodyMeasurements = {};

    if (measurements.isEmpty) {
      return _ProgressSnapshot(
        weight: original.weight,
        weightChange: original.weightChange,
        glucoseAvg: original.glucoseAvg,
        glucoseChange: original.glucoseChange,
        caloriesAvg: original.caloriesAvg,
        weightTrend: original.weightTrend,
        glucoseTrend: original.glucoseTrend,
        calorieInTrend: original.calorieInTrend,
        calorieOutTrend: original.calorieOutTrend,
        bodyMeasurements: bodyMeasurements,
      );
    }

    measurements.sort((a, b) {
      final dateA = DateTime.parse(a['date']);
      final dateB = DateTime.parse(b['date']);
      return dateA.compareTo(dateB);
    });

    for (final area in _bodyAreas) {
      final List<double> trendSingle = [];
      final List<double> trendLeft = [];
      final List<double> trendRight = [];
      double? latestValue;
      double? latestLeft;
      double? latestRight;
      double delta = 0;

      for (final measurement in measurements) {
        switch (area.key) {
          case 'waist':
            final waistValue = _parseProgressDouble(measurement['waist']);
            if (waistValue != null) {
              trendSingle.add(waistValue);
              latestValue = waistValue;
            }
            break;
          case 'hips':
            final hipsValue = _parseProgressDouble(measurement['hips']);
            if (hipsValue != null) {
              trendSingle.add(hipsValue);
              latestValue = hipsValue;
            }
            break;
          case 'chest':
            final chestValue = _parseProgressDouble(measurement['chest']);
            if (chestValue != null) {
              trendSingle.add(chestValue);
              latestValue = chestValue;
            }
            break;
          case 'upper_arms':
            final leftValue = _parseProgressDouble(
              measurement['upper_arms_left'],
            );
            if (leftValue != null) {
              trendLeft.add(leftValue);
              latestLeft = leftValue;
            }
            final rightValue = _parseProgressDouble(
              measurement['upper_arms_right'],
            );
            if (rightValue != null) {
              trendRight.add(rightValue);
              latestRight = rightValue;
            }
            break;
          case 'thighs':
            final leftValue = _parseProgressDouble(measurement['thighs_left']);
            if (leftValue != null) {
              trendLeft.add(leftValue);
              latestLeft = leftValue;
            }
            final rightValue = _parseProgressDouble(
              measurement['thighs_right'],
            );
            if (rightValue != null) {
              trendRight.add(rightValue);
              latestRight = rightValue;
            }
            break;
        }
      }

      if (area.hasSides) {
        if (trendLeft.isNotEmpty && trendRight.isNotEmpty) {
          final firstAvg = (trendLeft.first + trendRight.first) / 2;
          final lastAvg = (trendLeft.last + trendRight.last) / 2;
          delta = lastAvg - firstAvg;
        }
      } else {
        if (trendSingle.length >= 2) {
          delta = trendSingle.last - trendSingle.first;
        }
      }

      if (area.hasSides) {
        bodyMeasurements[area.key] = _MeasurementData(
          hasSides: true,
          left: latestLeft,
          right: latestRight,
          delta: delta,
          trendLeft: trendLeft.isNotEmpty ? trendLeft : null,
          trendRight: trendRight.isNotEmpty ? trendRight : null,
        );
      } else {
        bodyMeasurements[area.key] = _MeasurementData(
          value: latestValue,
          delta: delta,
          trendSingle: trendSingle.isNotEmpty ? trendSingle : null,
        );
      }
    }

    return _ProgressSnapshot(
      weight: original.weight,
      weightChange: original.weightChange,
      glucoseAvg: original.glucoseAvg,
      glucoseChange: original.glucoseChange,
      caloriesAvg: original.caloriesAvg,
      weightTrend: original.weightTrend,
      glucoseTrend: original.glucoseTrend,
      calorieInTrend: original.calorieInTrend,
      calorieOutTrend: original.calorieOutTrend,
      bodyMeasurements: bodyMeasurements,
    );
  }

  void _shiftProgressAnchor(int direction) {
    setState(() {
      switch (_selectedRange) {
        case ProgressRange.week:
          _anchorDate = _anchorDate.add(Duration(days: 7 * direction));
          break;
        case ProgressRange.month:
          _anchorDate = DateTime(
            _anchorDate.year,
            _anchorDate.month + direction,
            1,
          );
          break;
        case ProgressRange.year:
          _anchorDate = DateTime(_anchorDate.year + direction, 1, 1);
          break;
        case ProgressRange.all:
          break;
        case ProgressRange.day:
          _anchorDate = _anchorDate.add(Duration(days: direction));
          break;
      }
    });
    if (_selectedRange == ProgressRange.day) {
      _loadProgressGlucoseData();
    } else {
      _loadProgressBodyMeasurements();
      _loadProgressWeightData();
      _loadProgressGlucoseData();
    }
  }

  DateTime _normalizedAnchor(DateTime date, ProgressRange range) {
    switch (range) {
      case ProgressRange.week:
        final weekday = date.weekday;
        final start = date.subtract(Duration(days: weekday - 1));
        return DateTime(start.year, start.month, start.day);
      case ProgressRange.month:
        return DateTime(date.year, date.month, 1);
      case ProgressRange.year:
        return DateTime(date.year, 1, 1);
      case ProgressRange.all:
        return DateTime.now();
      case ProgressRange.day:
        return DateTime(date.year, date.month, date.day);
    }
  }

  String _buildProgressDateLabel() {
    final formatter = DateFormat('MMM d, yyyy');
    switch (_selectedRange) {
      case ProgressRange.week:
        final end = _anchorDate.add(const Duration(days: 6));
        return '${formatter.format(_anchorDate)} - ${formatter.format(end)}';
      case ProgressRange.month:
        return DateFormat('MMMM yyyy').format(_anchorDate);
      case ProgressRange.year:
        return DateFormat('yyyy').format(_anchorDate);
      case ProgressRange.all:
        return 'All Records';
      case ProgressRange.day:
        return formatter.format(_anchorDate);
    }
  }

  String _formattedProgressBodyValue(_MeasurementData? measurement) {
    if (measurement == null) return '--';
    if (measurement.hasSides) {
      final leftValue = measurement.left != null
          ? MeasurementUnits.convertForDisplay(measurement.left!, _currentUnit)
          : null;
      final rightValue = measurement.right != null
          ? MeasurementUnits.convertForDisplay(measurement.right!, _currentUnit)
          : null;
      final unitString = MeasurementUnits.getUnitString(_currentUnit);
      if (leftValue != null && rightValue != null) {
        return 'L: ${leftValue.toStringAsFixed(1)} $unitString · R: ${rightValue.toStringAsFixed(1)} $unitString';
      } else if (leftValue != null) {
        return 'L: ${leftValue.toStringAsFixed(1)} $unitString';
      } else if (rightValue != null) {
        return 'R: ${rightValue.toStringAsFixed(1)} $unitString';
      }
      return '--';
    } else {
      final value = measurement.value;
      if (value == null) return '--';
      final displayValue = MeasurementUnits.convertForDisplay(
        value,
        _currentUnit,
      );
      final unitString = MeasurementUnits.getUnitString(_currentUnit);
      return '${displayValue?.toStringAsFixed(1) ?? '--'} $unitString';
    }
  }

  Future<void> _openProgressCalendar() async {
    switch (_selectedRange) {
      case ProgressRange.day:
        final picked = await showDatePicker(
          context: context,
          initialDate: _anchorDate,
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
        );
        if (picked != null) {
          setState(() {
            _anchorDate = _normalizedAnchor(picked, ProgressRange.day);
          });
          _loadProgressBodyMeasurements();
          _loadProgressWeightData();
          _loadProgressGlucoseData();
        }
        break;
      case ProgressRange.week:
        final picked = await showDatePicker(
          context: context,
          initialDate: _anchorDate,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 365)),
        );
        if (picked != null) {
          setState(() {
            _anchorDate = _normalizedAnchor(picked, _selectedRange);
          });
          _loadProgressBodyMeasurements();
          _loadProgressWeightData();
          _loadProgressGlucoseData();
        }
        break;
      case ProgressRange.month:
        final month = await _showProgressMonthPicker(_anchorDate);
        if (month != null) {
          setState(() {
            _anchorDate = _normalizedAnchor(month, ProgressRange.month);
          });
          _loadProgressBodyMeasurements();
          _loadProgressWeightData();
          _loadProgressGlucoseData();
        }
        break;
      case ProgressRange.year:
        final year = await _showProgressYearPicker(_anchorDate);
        if (year != null) {
          setState(() {
            _anchorDate = _normalizedAnchor(year, ProgressRange.year);
          });
          _loadProgressBodyMeasurements();
          _loadProgressWeightData();
          _loadProgressGlucoseData();
        }
        break;
      case ProgressRange.all:
        break;
    }
  }

  Future<DateTime?> _showProgressMonthPicker(DateTime initial) async {
    return showDialog<DateTime>(
      context: context,
      builder: (context) {
        int tempYear = initial.year;
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(CupertinoIcons.chevron_left),
                    onPressed: () =>
                        setStateDialog(() => tempYear = tempYear - 1),
                  ),
                  Text(
                    '$tempYear',
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      letterSpacing: -0.3,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(CupertinoIcons.chevron_right),
                    onPressed: () =>
                        setStateDialog(() => tempYear = tempYear + 1),
                  ),
                ],
              ),
              content: SizedBox(
                width: 320,
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  children: List.generate(12, (index) {
                    final month = index + 1;
                    final isSelected =
                        tempYear == initial.year && month == initial.month;
                    return ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop(DateTime(tempYear, month, 1));
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSelected
                            ? CupertinoColors.activeBlue
                            : Colors.white,
                        foregroundColor: isSelected
                            ? Colors.white
                            : Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: isSelected ? 3 : 0,
                      ),
                      child: Text(
                        DateFormat('MMM').format(DateTime(0, month, 1)),
                      ),
                    );
                  }),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<DateTime?> _showProgressYearPicker(DateTime initial) async {
    return showDialog<DateTime>(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: SizedBox(
            height: 320,
            width: 300,
            child: YearPicker(
              firstDate: DateTime(2020),
              lastDate: DateTime(DateTime.now().year + 5),
              selectedDate: initial,
              onChanged: (date) {
                Navigator.of(context).pop(DateTime(date.year, 1, 1));
              },
            ),
          ),
        );
      },
    );
  }
}

// Progress tab data classes and widgets
class _ProgressSnapshot {
  final double weight;
  final double weightChange;
  final int glucoseAvg;
  final int glucoseChange;
  final double caloriesAvg;
  final List<double> weightTrend;
  final List<double> glucoseTrend;
  final List<double> calorieInTrend;
  final List<double> calorieOutTrend;
  final Map<String, _MeasurementData> bodyMeasurements;

  const _ProgressSnapshot({
    required this.weight,
    required this.weightChange,
    required this.glucoseAvg,
    required this.glucoseChange,
    required this.caloriesAvg,
    required this.weightTrend,
    required this.glucoseTrend,
    required this.calorieInTrend,
    required this.calorieOutTrend,
    required this.bodyMeasurements,
  });
}

class _BodyArea {
  final String key;
  final String label;
  final bool hasSides;
  const _BodyArea({
    required this.key,
    required this.label,
    this.hasSides = false,
  });
}

class _MeasurementData {
  final bool hasSides;
  final double? value;
  final double? left;
  final double? right;
  final double delta;
  final List<double>? trendSingle;
  final List<double>? trendLeft;
  final List<double>? trendRight;

  const _MeasurementData({
    this.hasSides = false,
    this.value,
    this.left,
    this.right,
    this.delta = 0,
    this.trendSingle,
    this.trendLeft,
    this.trendRight,
  });

  double? get primaryValue {
    if (hasSides) {
      final values = [if (left != null) left!, if (right != null) right!];
      if (values.isEmpty) return null;
      return values.reduce((a, b) => a + b) / values.length;
    }
    return value;
  }

  List<double>? get sparklineData {
    if (trendSingle != null && trendSingle!.isNotEmpty) {
      return trendSingle;
    }
    if (hasSides) {
      if (trendLeft != null && trendRight != null) {
        final length = math.min(trendLeft!.length, trendRight!.length);
        if (length == 0) return null;
        return List.generate(
          length,
          (index) => (trendLeft![index] + trendRight![index]) / 2,
        );
      }
      if (trendLeft != null && trendLeft!.isNotEmpty) return trendLeft;
      if (trendRight != null && trendRight!.isNotEmpty) return trendRight;
    }
    return null;
  }
}

class _ProgressSegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool compact;
  final bool scrollable;

  const _ProgressSegmentedControl({
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.compact = false,
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(labels.length, (index) {
        final selected = index == selectedIndex;
        final chip = AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: EdgeInsets.symmetric(horizontal: compact ? 3 : 4),
          padding: EdgeInsets.symmetric(
            horizontal: scrollable ? 16 : 0,
            vertical: compact ? 8 : 12,
          ),
          decoration: BoxDecoration(
            color: selected ? CupertinoColors.activeBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: GestureDetector(
            onTap: () => onChanged(index),
            child: Center(
              child: Text(
                labels[index],
                style: TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : const Color(0xFF1C1C1E),
                  fontSize: compact ? 13 : 15,
                  letterSpacing: -0.2,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        );
        return scrollable
            ? Padding(
                padding: EdgeInsets.only(
                  left: index == 0 ? 0 : 2,
                  right: index == labels.length - 1 ? 0 : 2,
                ),
                child: chip,
              )
            : Expanded(child: chip);
      }),
    );

    final decorated = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: scrollable
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: content,
            )
          : content,
    );

    return decorated;
  }
}

class _ProgressPeriodNavigator extends StatelessWidget {
  final String label;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onLabelTap;

  const _ProgressPeriodNavigator({
    required this.label,
    this.onPrevious,
    this.onNext,
    this.onLabelTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _ProgressArrowButton(
            icon: CupertinoIcons.chevron_left,
            enabled: onPrevious != null,
            onTap: onPrevious,
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: onLabelTap,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: '.SF Pro Text',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: Color(0xFF1C1C1E),
                decoration: TextDecoration.none,
              ),
            ),
          ),
          const SizedBox(width: 12),
          _ProgressArrowButton(
            icon: CupertinoIcons.chevron_right,
            enabled: onNext != null,
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _ProgressArrowButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _ProgressArrowButton({
    required this.icon,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: enabled ? const Color(0xFFEFF3F6) : const Color(0xFFF5F6F8),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? Colors.black : const Color(0xFFB8BFCC),
        ),
      ),
    );
  }
}

class _ProgressDateStripArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ProgressDateStripArrowButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E5EA)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF6F6F73)),
      ),
    );
  }
}

class _ProgressDayWeekNavigator extends StatelessWidget {
  final DateTime anchorDate;
  final Color primaryColor;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<DateTime>? onDaySelected;
  final VoidCallback? onLabelTap;
  final bool isDayFilter;

  const _ProgressDayWeekNavigator({
    required this.anchorDate,
    required this.primaryColor,
    required this.onPrevious,
    required this.onNext,
    this.onDaySelected,
    this.onLabelTap,
    this.isDayFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    final weekDates = _weekDates(anchorDate);
    final title = DateFormat('MMMM yyyy').format(anchorDate);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ProgressDateStripArrowButton(
                icon: CupertinoIcons.chevron_left,
                onTap: onPrevious,
              ),
              Expanded(
                child: GestureDetector(
                  onTap: onLabelTap,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: Colors.black,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
              _ProgressDateStripArrowButton(
                icon: CupertinoIcons.chevron_right,
                onTap: onNext,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: weekDates.map((date) {
              final isSelected = _isSameDay(date, anchorDate);
              return Expanded(
                child: GestureDetector(
                  onTap: onDaySelected != null
                      ? () => onDaySelected!(date)
                      : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          DateFormat('EEE').format(date).toUpperCase(),
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.black
                                : const Color(0xFF9BA4B5),
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white
                                : Colors.transparent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFFD1D1D6)
                                  : Colors.transparent,
                              width: 1.2,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 14,
                                      offset: const Offset(0, 6),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              DateFormat('d').format(date),
                              style: TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? primaryColor
                                    : Colors.black87,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  static List<DateTime> _weekDates(DateTime reference) {
    final start = reference.subtract(Duration(days: reference.weekday - 1));
    return List.generate(7, (index) => start.add(Duration(days: index)));
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

class _ProgressStatCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String value;
  final Widget? customValue;
  final double? delta;
  final String deltaLabel;
  final String? deltaUnit;
  final Widget child;
  final Color primaryColor;

  const _ProgressStatCard({
    required this.title,
    required this.icon,
    required this.value,
    this.customValue,
    required this.delta,
    required this.deltaLabel,
    this.deltaUnit,
    required this.child,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasDelta = delta != null;
    final bool isNegative = (delta ?? 0) < 0;
    final bool isNeutral = (delta ?? 0) == 0;
    final deltaColor = isNeutral
        ? const Color(0xFF6E6E73)
        : (isNegative ? const Color(0xFFFF3B30) : const Color(0xFF007AFF));
    final deltaPrefix = !hasDelta || isNeutral
        ? ''
        : isNegative
        ? ''
        : '+';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: const Color(0xFF007AFF), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: Color(0xFF1C1C1E),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              customValue ??
                  Text(
                    value,
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                  ),
              const SizedBox(width: 12),
              Expanded(
                child: hasDelta
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isNeutral
                                ? '— ${deltaUnit ?? ''}'.trim()
                                : '$deltaPrefix${delta!.abs().toStringAsFixed(1)} ${deltaUnit ?? ''}'
                                      .trim(),
                            style: TextStyle(
                              fontFamily: '.SF Pro Text',
                              color: deltaColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          Text(
                            deltaLabel,
                            style: const TextStyle(
                              fontFamily: '.SF Pro Text',
                              color: Color(0xFF6E6E73),
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              letterSpacing: -0.1,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      )
                    : Align(
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          deltaLabel,
                          style: const TextStyle(
                            fontFamily: '.SF Pro Text',
                            color: Color(0xFF6E6E73),
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.1,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

class _ProgressSparklineChart extends StatelessWidget {
  final List<double> data;
  final Color lineColor;
  final Color fillColor;

  const _ProgressSparklineChart({
    required this.data,
    required this.lineColor,
    required this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ProgressSparklinePainter(
        data: data,
        lineColor: lineColor,
        fillColor: fillColor,
      ),
      child: Container(),
    );
  }
}

class _ProgressLegendDot extends StatelessWidget {
  final Color color;
  const _ProgressLegendDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _ProgressSparklinePainter extends CustomPainter {
  final List<double> data;
  final Color lineColor;
  final Color fillColor;

  _ProgressSparklinePainter({
    required this.data,
    required this.lineColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final paint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final double minY = data.reduce((a, b) => a < b ? a : b);
    final double maxY = data.reduce((a, b) => a > b ? a : b);
    final double range = (maxY - minY) == 0 ? 1 : (maxY - minY);

    final Path path = Path();
    for (int i = 0; i < data.length; i++) {
      final x = i / (data.length - 1) * size.width;
      final y = size.height - ((data[i] - minY) / range * size.height);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevX = (i - 1) / (data.length - 1) * size.width;
        final prevY =
            size.height - ((data[i - 1] - minY) / range * size.height);
        final controlX = (prevX + x) / 2;
        path.cubicTo(controlX, prevY, controlX, y, x, y);
      }
    }

    final Path fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _ProgressDualSparkline extends StatelessWidget {
  final List<double>? leftLine;
  final List<double>? rightLine;
  final Color leftColor;
  final Color rightColor;

  const _ProgressDualSparkline({
    required this.leftLine,
    required this.rightLine,
    required this.leftColor,
    required this.rightColor,
  });

  @override
  Widget build(BuildContext context) {
    final left = leftLine ?? [];
    final right = rightLine ?? [];
    if (left.isEmpty && right.isEmpty) {
      return _ProgressSparklineChart(
        data: [0],
        lineColor: leftColor,
        fillColor: leftColor.withValues(alpha: 0.08),
      );
    }
    final dataLeft = left.isNotEmpty ? left : right;
    final dataRight = right.isNotEmpty ? right : left;
    return CustomPaint(
      painter: _ProgressDualSparklinePainter(
        leftLine: dataLeft,
        rightLine: dataRight,
        leftColor: leftColor,
        rightColor: rightColor,
      ),
      child: Container(),
    );
  }
}

class _ProgressDualSparklinePainter extends CustomPainter {
  final List<double> leftLine;
  final List<double> rightLine;
  final Color leftColor;
  final Color rightColor;

  _ProgressDualSparklinePainter({
    required this.leftLine,
    required this.rightLine,
    required this.leftColor,
    required this.rightColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final List<double> combined = [...leftLine, ...rightLine];
    final double minY = combined.reduce((a, b) => a < b ? a : b);
    final double maxY = combined.reduce((a, b) => a > b ? a : b);
    final double range = (maxY - minY) == 0 ? 1 : (maxY - minY);

    void drawLine(List<double> data, Color color) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;

      final Path path = Path();
      for (int i = 0; i < data.length; i++) {
        final x = i / (data.length - 1) * size.width;
        final y = size.height - ((data[i] - minY) / range * size.height);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          final prevX = (i - 1) / (data.length - 1) * size.width;
          final prevY =
              size.height - ((data[i - 1] - minY) / range * size.height);
          final controlX = (prevX + x) / 2;
          path.cubicTo(controlX, prevY, controlX, y, x, y);
        }
      }
      canvas.drawPath(path, paint);
    }

    drawLine(leftLine, leftColor);
    drawLine(rightLine, rightColor);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// Doctor Records Widgets (matching patient view)
class _RecordCard extends StatefulWidget {
  final _DoctorRecord record;
  final Color accent;

  const _RecordCard({required this.record, required this.accent});

  @override
  State<_RecordCard> createState() => _RecordCardState();
}

class _RecordCardState extends State<_RecordCard> {
  bool _isExpanded = false;
  bool _isUrineTestExpanded = false;
  bool _isMedicationsExpanded = false;
  bool _isHba1cExpanded = false;
  bool _isLipidExpanded = false;
  bool _isKidneyExpanded = false;
  bool _isLiverExpanded = false;

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('d MMMM, yyyy').format(widget.record.date);
    final glucoseDisplay = _glucoseDisplayValue();
    final hasUrineData =
        _hasValue(widget.record.urineKetone) ||
        _hasValue(widget.record.urineProtein) ||
        _hasValue(widget.record.urineGlucose);
    final hasMedications = widget.record.medications.isNotEmpty;
    return DefaultTextStyle(
      style: const TextStyle(
        fontFamily: null,
      ), // Use system default font like patient view
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date Header with Arrow
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  _isExpanded = !_isExpanded;
                });
              },
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      formattedDate,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Icon(
                      _isExpanded
                          ? CupertinoIcons.chevron_up
                          : CupertinoIcons.chevron_down,
                      color: const Color(0xFFC7C7CC),
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Metrics Grid (2x2)
            Row(
              children: [
                // Left Column
                Expanded(
                  child: Column(
                    children: [
                      _MetricItem(
                        icon: Icons.water_drop,
                        iconColor: const Color(0xFF34C759),
                        label: 'Blood Glucose',
                        value: glucoseDisplay,
                        unit: _glucoseUnit(),
                      ),
                      const SizedBox(height: 12),
                      _MetricItem(
                        icon: Icons.favorite,
                        iconColor: const Color(0xFFFF3B30),
                        label: 'Blood Pressure',
                        value: _bpValue(),
                        unit: 'mmHg',
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Right Column
                Expanded(
                  child: Column(
                    children: [
                      _MetricItem(
                        icon: Icons.percent,
                        iconColor: const Color(0xFF34C759),
                        label: 'HbA1c',
                        value: _hba1cValue(),
                        unit: '%',
                      ),
                      const SizedBox(height: 12),
                      _MetricItem(
                        icon: Icons.monitor_weight,
                        iconColor: const Color(0xFF007AFF),
                        label: 'Weight',
                        value: _weightValue(),
                        unit: 'kg',
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (_hasBloodTests) ...[
              const SizedBox(height: 20),
              _buildBloodTestSections(),
            ],

            if (hasUrineData) ...[
              const SizedBox(height: 20),
              // Urine Test Section Header
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _isUrineTestExpanded = !_isUrineTestExpanded;
                    });
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD700).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.science_rounded,
                            color: Color(0xFFFFAB00),
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Urine Test',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                        ),
                        Icon(
                          _isUrineTestExpanded
                              ? CupertinoIcons.chevron_up
                              : CupertinoIcons.chevron_down,
                          color: const Color(0xFFC7C7CC),
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_isUrineTestExpanded) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _UrineTestRow(
                        label: 'Ketone',
                        value: _valueOrPlaceholder(widget.record.urineKetone),
                        icon: Icons.biotech_rounded,
                        iconColor: const Color(0xFF9B59B6),
                      ),
                      const SizedBox(height: 12),
                      _UrineTestRow(
                        label: 'Protein',
                        value: _valueOrPlaceholder(widget.record.urineProtein),
                        icon: Icons.water_drop_rounded,
                        iconColor: const Color(0xFF5DADE2),
                      ),
                      const SizedBox(height: 12),
                      _UrineTestRow(
                        label: 'Glucose',
                        value: _valueOrPlaceholder(widget.record.urineGlucose),
                        icon: Icons.bloodtype_rounded,
                        iconColor: const Color(0xFFFF9800),
                      ),
                    ],
                  ),
                ),
              ],
            ],

            if (hasMedications) ...[
              const SizedBox(height: 20),
              // Medications Section Header
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _isMedicationsExpanded = !_isMedicationsExpanded;
                    });
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: const Color(0xFFBA68C8).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.medication_rounded,
                            color: Color(0xFFBA68C8),
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Medications',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                        ),
                        Icon(
                          _isMedicationsExpanded
                              ? CupertinoIcons.chevron_up
                              : CupertinoIcons.chevron_down,
                          color: const Color(0xFFC7C7CC),
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_isMedicationsExpanded) ...[
                const SizedBox(height: 14),
                ...widget.record.medications.map(
                  (med) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MedicationDetailCard(medication: med),
                  ),
                ),
              ],
            ],

            // Doctor's Notes Section (Expandable)
            if (_isExpanded) ...[
              const SizedBox(height: 20),
              // Doctor's Notes Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFE8E8ED),
                    width: 0.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            CupertinoIcons.doc_text,
                            color: Color(0xFF007AFF),
                            size: 14,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Doctor\'s Notes',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF8E8E93),
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.record.notes?.isNotEmpty == true
                          ? widget.record.notes!
                          : 'No notes provided.',
                      style: TextStyle(
                        fontSize: 15,
                        color: widget.record.notes?.isNotEmpty == true
                            ? const Color(0xFF1C1C1E)
                            : const Color(0xFF8E8E93),
                        height: 1.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),

              // File/Photo Display Section
              if (widget.record.filePath != null) ...[
                const SizedBox(height: 16),
                _buildFileDisplay(context),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFileDisplay(BuildContext context) {
    final filePath = widget.record.filePath!;
    final isImage =
        filePath.toLowerCase().endsWith('.png') ||
        filePath.toLowerCase().endsWith('.jpg') ||
        filePath.toLowerCase().endsWith('.jpeg');
    final isPdf = filePath.toLowerCase().endsWith('.pdf');
    final fileName = filePath.split('/').last;
    final baseUrl = ApiConfig.baseUrl.replaceAll('/api', '');
    final fullPath = filePath.startsWith('http')
        ? filePath
        : '$baseUrl/$filePath';

    // File attachment card wrapper
    Widget buildFileCard({required Widget child, VoidCallback? onTap}) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(padding: const EdgeInsets.all(14), child: child),
          ),
        ),
      );
    }

    // Graceful error placeholder
    Widget buildErrorPlaceholder() {
      return buildFileCard(
        onTap: () => _openFile(fullPath),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F0F5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                CupertinoIcons.doc,
                color: Color(0xFF8E8E93),
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fileName.length > 25
                        ? '${fileName.substring(0, 22)}...'
                        : fileName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1C1C1E),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Tap to view attachment',
                    style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
                  ),
                ],
              ),
            ),
            const Icon(
              CupertinoIcons.chevron_right,
              color: Color(0xFFC7C7CC),
              size: 18,
            ),
          ],
        ),
      );
    }

    if (isImage) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF34C759).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    CupertinoIcons.paperclip,
                    color: Color(0xFF34C759),
                    size: 14,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Attachment',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF8E8E93),
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _showFullScreenImage(context, fullPath),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: CachedNetworkImage(
                  imageUrl: fullPath,
                  width: double.infinity,
                  height: 180,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    width: double.infinity,
                    height: 180,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Center(child: CupertinoActivityIndicator()),
                  ),
                  errorWidget: (context, url, error) => buildErrorPlaceholder(),
                ),
              ),
            ),
          ),
        ],
      );
    } else if (isPdf) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3B30).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    CupertinoIcons.doc,
                    color: Color(0xFFFF3B30),
                    size: 14,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Document',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF8E8E93),
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
          buildFileCard(
            onTap: () => _openFile(fullPath),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3B30).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Color(0xFFFF3B30),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName.length > 25
                            ? '${fileName.substring(0, 22)}...'
                            : fileName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1C1C1E),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'PDF Document • Tap to view',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8E8E93),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  CupertinoIcons.chevron_right,
                  color: Color(0xFFC7C7CC),
                  size: 18,
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      return buildErrorPlaceholder();
    }
  }

  void _showFullScreenImage(BuildContext context, String filePath) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Stack(
            children: [
              Center(child: CachedNetworkImage(imageUrl: filePath)),
              Positioned(
                top: 40,
                right: 20,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).pop(),
                  minimumSize: Size(0, 0),
                  child: const Icon(
                    CupertinoIcons.xmark_circle_fill,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openFile(String filePath) async {
    try {
      if (mounted) {
        CustomDialogs.showInfoSnackBar(
          context,
          'Downloading file...',
          duration: const Duration(seconds: 2),
        );
      }

      File fileToOpen;

      if (filePath.startsWith('http://') || filePath.startsWith('https://')) {
        final uri = Uri.parse(filePath);
        final response = await http
            .get(uri)
            .timeout(
              const Duration(seconds: 30),
              onTimeout: () => throw Exception('Download timeout'),
            );

        if (response.statusCode == 200) {
          final tempDir = await getTemporaryDirectory();
          final fileName = filePath.split('/').last;
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final localFile = File('${tempDir.path}/${timestamp}_$fileName');
          await localFile.writeAsBytes(response.bodyBytes);
          fileToOpen = localFile;
        } else {
          throw Exception('Failed to download file: ${response.statusCode}');
        }
      } else {
        fileToOpen = File(filePath);
        if (!await fileToOpen.exists()) {
          throw Exception('File not found');
        }
      }

      if (mounted) {
        CustomDialogs.showInfoSnackBar(
          context,
          'Opening file...',
          duration: const Duration(seconds: 1),
        );
      }

      final result = await OpenFile.open(fileToOpen.path);

      if (mounted) {
        if (result.type != ResultType.done) {
          String message = result.message.isNotEmpty
              ? result.message
              : 'Unable to open file. Please install a PDF viewer app.';
          CustomDialogs.showErrorSnackBar(context, message);
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error opening file: ${e.toString().replaceAll('Exception: ', '')}',
        );
      }
    }
  }

  bool _hasValue(String? value) {
    return value != null && value.trim().isNotEmpty;
  }

  String _valueOrPlaceholder(String? value) {
    return _hasValue(value) ? value!.trim() : 'Not recorded';
  }

  String _glucoseDisplayValue() {
    final mgDl = widget.record.glucoseMgDl?.trim();
    final mmolL = widget.record.glucoseMmolL?.trim();

    if (_hasValue(mgDl) && _hasValue(mmolL)) {
      return '$mgDl';
    } else if (_hasValue(mgDl)) {
      return '$mgDl';
    } else if (_hasValue(mmolL)) {
      return '$mmolL';
    }
    return 'N/A';
  }

  String _glucoseUnit() {
    final mgDl = widget.record.glucoseMgDl?.trim();
    final mmolL = widget.record.glucoseMmolL?.trim();

    if (_hasValue(mgDl) && _hasValue(mmolL)) {
      return 'mg/dL • $mmolL mmol/L';
    } else if (_hasValue(mgDl)) {
      return 'mg/dL';
    } else if (_hasValue(mmolL)) {
      return 'mmol/L';
    }
    return '';
  }

  String _hba1cValue() {
    // Use the new HbA1c NGSP value if available, otherwise show N/A
    if (widget.record.hba1cNgsp != null) {
      return '${widget.record.hba1cNgsp!.toStringAsFixed(1)}%';
    }
    return 'N/A';
  }

  String _weightValue() {
    final weight = widget.record.weight?.trim();
    return _hasValue(weight) ? weight! : 'N/A';
  }

  String _bpValue() {
    final bp = widget.record.bloodPressure?.trim();
    return _hasValue(bp) ? bp! : 'N/A';
  }

  bool get _hasBloodTests {
    return widget.record.hba1cNgsp != null ||
        widget.record.hba1cIfcc != null ||
        widget.record.totalCholesterol != null ||
        widget.record.hdlCholesterol != null ||
        widget.record.ldlCholesterol != null ||
        widget.record.triglycerides != null ||
        widget.record.creatinine != null ||
        widget.record.egfr != null ||
        widget.record.urea != null ||
        widget.record.alt != null ||
        widget.record.ast != null;
  }

  Widget _buildBloodTestSections() {
    return Column(
      children: [
        // HbA1c Section
        if (widget.record.hba1cNgsp != null || widget.record.hba1cIfcc != null) ...[
          _buildExpandableSection(
            title: 'HbA1c Measurements',
            icon: Icons.trending_up,
            iconColor: const Color(0xFF34C759),
            expanded: _isHba1cExpanded,
            onToggle: () => setState(() => _isHba1cExpanded = !_isHba1cExpanded),
            children: [
              if (widget.record.hba1cNgsp != null)
                _buildBloodTestRow(
                  label: 'HbA1c (NGSP)',
                  value: '${widget.record.hba1cNgsp!.toStringAsFixed(1)}%',
                  isNormal: widget.record.hba1cNgsp! < 5.7,
                ),
              if (widget.record.hba1cIfcc != null)
                _buildBloodTestRow(
                  label: 'HbA1c (IFCC)',
                  value: '${widget.record.hba1cIfcc} mmol/mol',
                  isNormal: widget.record.hba1cIfcc! < 39,
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // Lipid Profile Section
        if (widget.record.totalCholesterol != null ||
            widget.record.hdlCholesterol != null ||
            widget.record.ldlCholesterol != null ||
            widget.record.triglycerides != null) ...[
          _buildExpandableSection(
            title: 'Lipid Profile',
            icon: Icons.favorite_border,
            iconColor: const Color(0xFFFF3B30),
            expanded: _isLipidExpanded,
            onToggle: () => setState(() => _isLipidExpanded = !_isLipidExpanded),
            children: [
              if (widget.record.totalCholesterol != null)
                _buildBloodTestRow(
                  label: 'Total Cholesterol',
                  value: '${widget.record.totalCholesterol!.toStringAsFixed(1)} mmol/L',
                  isNormal: widget.record.totalCholesterol! < 5.2,
                ),
              if (widget.record.hdlCholesterol != null)
                _buildBloodTestRow(
                  label: 'HDL (Good)',
                  value: '${widget.record.hdlCholesterol!.toStringAsFixed(1)} mmol/L',
                  isNormal: widget.record.hdlCholesterol! >= 1.0,
                ),
              if (widget.record.ldlCholesterol != null)
                _buildBloodTestRow(
                  label: 'LDL (Bad)',
                  value: '${widget.record.ldlCholesterol!.toStringAsFixed(1)} mmol/L',
                  isNormal: widget.record.ldlCholesterol! < 2.6,
                ),
              if (widget.record.triglycerides != null)
                _buildBloodTestRow(
                  label: 'Triglycerides',
                  value: '${widget.record.triglycerides!.toStringAsFixed(1)} mmol/L',
                  isNormal: widget.record.triglycerides! < 1.7,
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // Kidney Function Section
        if (widget.record.creatinine != null ||
            widget.record.egfr != null ||
            widget.record.urea != null) ...[
          _buildExpandableSection(
            title: 'Kidney Function',
            icon: Icons.water,
            iconColor: const Color(0xFF5AC8FA),
            expanded: _isKidneyExpanded,
            onToggle: () => setState(() => _isKidneyExpanded = !_isKidneyExpanded),
            children: [
              if (widget.record.creatinine != null)
                _buildBloodTestRow(
                  label: 'Creatinine',
                  value: '${widget.record.creatinine!.toStringAsFixed(0)} μmol/L',
                  isNormal: widget.record.creatinine! >= 60 && widget.record.creatinine! <= 110,
                ),
              if (widget.record.egfr != null)
                _buildBloodTestRow(
                  label: 'eGFR',
                  value: '${widget.record.egfr!.toStringAsFixed(0)} mL/min/1.73m²',
                  isNormal: widget.record.egfr! > 60,
                ),
              if (widget.record.urea != null)
                _buildBloodTestRow(
                  label: 'Urea',
                  value: '${widget.record.urea!.toStringAsFixed(1)} mmol/L',
                  isNormal: widget.record.urea! >= 2.5 && widget.record.urea! <= 7.1,
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // Liver Function Section
        if (widget.record.alt != null || widget.record.ast != null) ...[
          _buildExpandableSection(
            title: 'Liver Function',
            icon: Icons.healing,
            iconColor: const Color(0xFFFF9500),
            expanded: _isLiverExpanded,
            onToggle: () => setState(() => _isLiverExpanded = !_isLiverExpanded),
            children: [
              if (widget.record.alt != null)
                _buildBloodTestRow(
                  label: 'ALT',
                  value: '${widget.record.alt!.toStringAsFixed(0)} U/L',
                  isNormal: widget.record.alt! < 40,
                ),
              if (widget.record.ast != null)
                _buildBloodTestRow(
                  label: 'AST',
                  value: '${widget.record.ast!.toStringAsFixed(0)} U/L',
                  isNormal: widget.record.ast! < 40,
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildExpandableSection({
    required String title,
    required IconData icon,
    required Color iconColor,
    required bool expanded,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: iconColor, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                  ),
                  Icon(
                    expanded ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
                    color: const Color(0xFFC7C7CC),
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: children,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBloodTestRow({
    required String label,
    required String value,
    required bool isNormal,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF3C3C43),
            ),
          ),
          Row(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isNormal ? const Color(0xFF34C759) : const Color(0xFFFF3B30),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                isNormal ? Icons.check_circle : Icons.warning,
                size: 16,
                color: isNormal ? const Color(0xFF34C759) : const Color(0xFFFF3B30),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String? unit;

  const _MetricItem({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.unit,
  });

  @override
  Widget build(BuildContext context) {
    String mainValue = value;
    String? displayUnit = unit;

    if (displayUnit == null && value != 'N/A') {
      final parts = value.split(' ');
      if (parts.length > 1) {
        mainValue = parts[0];
        displayUnit = parts.sublist(1).join(' ');
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF8E8E93),
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            mainValue,
            style: const TextStyle(
              fontSize: 24,
              color: Color(0xFF1C1C1E),
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          if (displayUnit != null &&
              displayUnit.isNotEmpty &&
              mainValue != 'N/A')
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                displayUnit,
                style: TextStyle(
                  fontSize: 12,
                  color: const Color(0xFF8E8E93).withValues(alpha: 0.8),
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.1,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UrineTestRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  const _UrineTestRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final isNormal =
        value.toLowerCase() == 'normal' ||
        value.toLowerCase() == 'negative' ||
        value.toLowerCase() == 'not recorded';
    final resultColor = isNormal
        ? const Color(0xFF34C759)
        : const Color(0xFFFF3B30);

    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: iconColor, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF1C1C1E),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isNormal
                ? resultColor.withValues(alpha: 0.1)
                : resultColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: isNormal ? const Color(0xFF1C1C1E) : resultColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MedicationDetailCard extends StatelessWidget {
  final _DoctorMedication medication;

  const _MedicationDetailCard({required this.medication});

  String? _formatDate(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    try {
      return DateFormat('d MMM yyyy').format(DateTime.parse(value));
    } catch (_) {
      return value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final medicationName =
        (medication.name != null && medication.name!.trim().isNotEmpty)
        ? medication.name!.trim()
        : 'Medication';
    final startDate = _formatDate(medication.startDate);
    final dosage = medication.dosage?.trim();
    final frequency = medication.frequency?.trim();
    final notes = medication.notes?.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
          // Top row: Medication name + Date
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Medication',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8E8E93),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      medicationName,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF1C1C1E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (startDate != null)
                Text(
                  startDate,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF8E8E93),
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),

          // Dosage and Frequency row
          if (dosage != null || frequency != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (dosage != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Dosage',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF8E8E93),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dosage,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Color(0xFF1C1C1E),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (frequency != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Frequency',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF8E8E93),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          frequency,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Color(0xFF1C1C1E),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],

          // Notes row
          if (notes != null && notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Notes',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8E8E93),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notes,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF1C1C1E),
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DoctorRecord {
  final int id;
  final DateTime date;
  // HbA1c measurements
  final double? hba1cNgsp;
  final int? hba1cIfcc;
  // Lipid profile
  final double? totalCholesterol;
  final double? hdlCholesterol;
  final double? ldlCholesterol;
  final double? triglycerides;
  // Kidney function
  final double? creatinine;
  final double? egfr;
  final double? urea;
  // Liver function
  final double? alt;
  final double? ast;
  // Other measurements
  final String? glucoseMgDl;
  final String? glucoseMmolL;
  final String? bloodPressure;
  final String? weight;
  final String? urineKetone;
  final String? urineProtein;
  final String? urineGlucose;
  final String? notes;
  final String? filePath;
  final List<_DoctorMedication> medications;

  _DoctorRecord({
    required this.id,
    required this.date,
    this.hba1cNgsp,
    this.hba1cIfcc,
    this.totalCholesterol,
    this.hdlCholesterol,
    this.ldlCholesterol,
    this.triglycerides,
    this.creatinine,
    this.egfr,
    this.urea,
    this.alt,
    this.ast,
    this.glucoseMgDl,
    this.glucoseMmolL,
    this.bloodPressure,
    this.weight,
    this.urineKetone,
    this.urineProtein,
    this.urineGlucose,
    this.notes,
    this.filePath,
    this.medications = const [],
  });

  factory _DoctorRecord.fromJson(Map<String, dynamic> json) {
    final medList =
        (json['medications'] as List?)
            ?.map((item) => _DoctorMedication.fromJson(item))
            .toList() ??
        const <_DoctorMedication>[];

    // Helper function to safely parse numbers from strings or nums
    double? parseDouble(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }

    int? parseInt(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value);
      return null;
    }

    return _DoctorRecord(
      id: json['id'] as int,
      date: DateTime.parse(json['visit_date'] as String),
      hba1cNgsp: parseDouble(json['hba1c_ngsp']),
      hba1cIfcc: parseInt(json['hba1c_ifcc']),
      totalCholesterol: parseDouble(json['total_cholesterol']),
      hdlCholesterol: parseDouble(json['hdl_cholesterol']),
      ldlCholesterol: parseDouble(json['ldl_cholesterol']),
      triglycerides: parseDouble(json['triglycerides']),
      creatinine: parseDouble(json['creatinine']),
      egfr: parseDouble(json['egfr']),
      urea: parseDouble(json['urea']),
      alt: parseDouble(json['alt']),
      ast: parseDouble(json['ast']),
      glucoseMgDl: json['blood_glucose_mg_dl'] as String?,
      glucoseMmolL: json['blood_glucose_mmol_l'] as String?,
      bloodPressure: json['blood_pressure'] as String?,
      weight: json['weight'] as String?,
      urineKetone: json['urine_ketone'] as String?,
      urineProtein: json['urine_protein'] as String?,
      urineGlucose: json['urine_glucose'] as String?,
      notes: json['notes'] as String?,
      filePath: json['file_path'] as String?,
      medications: medList,
    );
  }
}

class _DoctorMedication {
  final String? name;
  final String? dosage;
  final String? frequency;
  final String? startDate;
  final String? notes;

  const _DoctorMedication({
    this.name,
    this.dosage,
    this.frequency,
    this.startDate,
    this.notes,
  });

  factory _DoctorMedication.fromJson(Map<String, dynamic> json) {
    return _DoctorMedication(
      name: json['medication_name'] as String?,
      dosage: json['dosage'] as String?,
      frequency: json['frequency'] as String?,
      startDate: json['start_date'] as String?,
      notes: json['notes'] as String?,
    );
  }
}

