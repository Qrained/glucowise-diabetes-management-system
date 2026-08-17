import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
//import 'package:cached_network_image/cached_network_image.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/dynamic_date_strip.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/notification_service.dart';

enum GlucoseType {
  fasting,
  after_2h,
  after_3h,
  random,
  bedtime,
  beforeMeal,
  afterMeal,
}

extension GlucoseTypeExtension on GlucoseType {
  String get label {
    switch (this) {
      case GlucoseType.fasting:
        return 'Fasting';
      case GlucoseType.after_2h:
        return 'After Eating (0-2 hours)';
      case GlucoseType.after_3h:
        return 'After Eating (2-3 hours)';
      case GlucoseType.bedtime:
        return 'Bedtime';
      case GlucoseType.beforeMeal:
        return 'Before Meal';
      case GlucoseType.afterMeal:
        return 'After Meal';
      case GlucoseType.random:
        return 'Random';
    }
  }

  String get value {
    switch (this) {
      case GlucoseType.fasting:
        return 'fasting';
      case GlucoseType.after_2h:
        return 'after_2h';
      case GlucoseType.after_3h:
        return 'after_3h';
      case GlucoseType.bedtime:
        return 'bedtime';
      case GlucoseType.beforeMeal:
        return 'before_meal';
      case GlucoseType.afterMeal:
        return 'after_meal';
      case GlucoseType.random:
        return 'random';
    }
  }

  static GlucoseType fromString(String value) {
    switch (value) {
      case 'fasting':
        return GlucoseType.fasting;
      case 'after_2h':
        return GlucoseType.after_2h;
      case 'after_3h':
        return GlucoseType.after_3h;
      case 'bedtime':
        return GlucoseType.bedtime;
      case 'before_meal':
        return GlucoseType.beforeMeal;
      case 'after_meal':
        return GlucoseType.afterMeal;
      case 'random':
        return GlucoseType.random;
      default:
        return GlucoseType.fasting;
    }
  }
}

class GlucoseLogPage extends StatefulWidget {
  final int? patientId;

  const GlucoseLogPage({super.key, this.patientId});

  @override
  State<GlucoseLogPage> createState() => _GlucoseLogPageState();
}

class _GlucoseLogPageState extends State<GlucoseLogPage> {
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  bool _isLoadingHistory = false;
  List<Map<String, dynamic>> _glucoseHistory = [];
  Map<String, dynamic>? _editingEntry;

  // Controllers for glucose input fields
  final TextEditingController _glucoseMgController = TextEditingController();
  final TextEditingController _glucoseMmolController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _customGlucoseTypeController =
      TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  // Time picker
  TimeOfDay? _selectedTime;
  GlucoseType _selectedGlucoseType = GlucoseType.fasting;

  @override
  void initState() {
    super.initState();
    _selectedTime = TimeOfDay.now();
    _timeController.text = _formatTime(_selectedTime!);
    _loadHistory();
    _checkForExistingEntries();

    // Listen to custom glucose type changes to update dropdown display
    _customGlucoseTypeController.addListener(() {
      if (_selectedGlucoseType == GlucoseType.random) {
        setState(() {}); // Rebuild to show custom type in dropdown
      }
    });
  }

  @override
  void dispose() {
    _glucoseMgController.dispose();
    _glucoseMmolController.dispose();
    _timeController.dispose();
    _customGlucoseTypeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _checkForExistingEntries() async {
    // For glucose, we allow multiple entries per day, so we don't auto-fill
    // But we can show existing entries for the selected date in history
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (widget.patientId == null) return;

    setState(() {
      _isLoadingHistory = true;
    });

    try {
      final startDate = DateTime.now().subtract(const Duration(days: 365));

      final entries = await ApiService.getGlucoseEntries(
        widget.patientId!,
        startDate,
        DateTime.now(),
      );

      if (mounted) {
        setState(() {
          _glucoseHistory = entries;
          _isLoadingHistory = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingHistory = false;
        });
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to load history: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _refreshData() async {
    await _loadHistory();
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
    );

    if (picked != null) {
      setState(() {
        _selectedTime = picked;
        _timeController.text = _formatTime(picked);
      });
    }
  }

  void _clearForm() {
    setState(() {
      _glucoseMgController.clear();
      _glucoseMmolController.clear();
      _notesController.clear();
      _customGlucoseTypeController.clear();
      _selectedGlucoseType = GlucoseType.fasting;
      _editingEntry = null;
    });
  }

  Future<void> _saveGlucose() async {
    if (widget.patientId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please sign in again to log glucose.',
      );
      return;
    }

    await _saveGlucoseReading();
  }

  Future<void> _saveGlucoseReading() async {
    // Validate glucose is entered
    if (_glucoseMgController.text.trim().isEmpty &&
        _glucoseMmolController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter your glucose reading in either mg/dL or mmol/L.',
      );
      return;
    }

    // Prioritize mg/dL if both are entered
    String? glucoseValue;
    if (_glucoseMgController.text.trim().isNotEmpty) {
      glucoseValue = _glucoseMgController.text.trim();
    } else if (_glucoseMmolController.text.trim().isNotEmpty) {
      // Convert mmol/L to mg/dL (multiply by 18)
      final mmolValue = double.tryParse(_glucoseMmolController.text.trim());
      if (mmolValue != null) {
        glucoseValue = (mmolValue * 18).toStringAsFixed(1);
      }
    }

    if (glucoseValue == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid glucose value.',
      );
      return;
    }

    final parsedGlucose = double.tryParse(glucoseValue);
    if (parsedGlucose == null || parsedGlucose <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid glucose value.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Combine date and time
      final dateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime?.hour ?? DateTime.now().hour,
        _selectedTime?.minute ?? DateTime.now().minute,
      );

      // If "Random" is selected, use custom type if provided, otherwise use "random"
      String glucoseType = _selectedGlucoseType.value;
      if (_selectedGlucoseType == GlucoseType.random) {
        final customType = _customGlucoseTypeController.text.trim();
        if (customType.isNotEmpty) {
          glucoseType = customType; // Use custom type if provided
        }
        // Otherwise, use "random" as default
      }

      if (_editingEntry != null) {
        // Update existing entry
        await ApiService.updateGlucoseEntry(
          patientId: widget.patientId!,
          glucoseId: _editingEntry!['id'],
          dateTime: dateTime,
          glucose: parsedGlucose,
          glucoseType: glucoseType,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );
      } else {
        // Create new entry
        await ApiService.addGlucoseEntry(
          patientId: widget.patientId!,
          dateTime: dateTime,
          glucose: parsedGlucose,
          glucoseType: glucoseType,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );
      }

      if (mounted) {
        final wasEditing = _editingEntry != null;
        CustomDialogs.showInfoSnackBar(
          context,
          wasEditing
              ? 'Glucose reading updated successfully!'
              : 'Glucose reading saved successfully!',
        );

        // Show progress alert notification if enabled
        if (!wasEditing && widget.patientId != null) {
          final progressAlertsEnabled =
              await NotificationService.getProgressAlertsPreference(
                widget.patientId!,
              );
          if (progressAlertsEnabled) {
            await NotificationService().showProgressAlert(
              title: 'Glucose Reading Logged',
              body: 'Keep up the good work tracking your glucose levels!',
            );
          }
        }

        // Clear form and refresh
        _clearForm();
        await _loadHistory();
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error saving glucose reading: ${e.toString()}',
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

  /* HbA1c functionality removed - keeping glucose only
  Future<void> _saveHbA1cReading() async {
    // Commented out - HbA1c feature removed
  }
  */

  Future<void> _deleteGlucoseEntry(int glucoseId) async {
    setState(() {
      _isLoading = true;
    });

    try {
      await ApiService.deleteGlucoseEntry(
        patientId: widget.patientId!,
        glucoseId: glucoseId,
      );

      if (mounted) {
        CustomDialogs.showInfoSnackBar(
          context,
          'Glucose reading deleted successfully!',
        );
        await _loadHistory();
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error deleting glucose reading: ${e.toString()}',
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

  void _editGlucoseEntry(Map<String, dynamic> entry) {
    setState(() {
      _editingEntry = entry;

      final glucose = _parseDouble(entry['glucose']);
      if (glucose != null) {
        _glucoseMgController.text = glucose.toStringAsFixed(0);
        _glucoseMmolController.text = (glucose / 18).toStringAsFixed(1);
      }

      final dateTime = DateTime.parse(entry['date_time']);
      _selectedDate = dateTime;
      _selectedTime = TimeOfDay.fromDateTime(dateTime);
      _timeController.text = _formatTime(_selectedTime!);

      final glucoseType = entry['glucose_type'] ?? 'fasting';
      final predefinedTypes = GlucoseType.values.map((e) => e.value).toList();
      if (predefinedTypes.contains(glucoseType)) {
        _selectedGlucoseType = GlucoseTypeExtension.fromString(glucoseType);
      } else {
        _selectedGlucoseType = GlucoseType.random;
        _customGlucoseTypeController.text = glucoseType;
      }

      _notesController.text = entry['notes'] ?? '';
    });

    // Scroll to top to show the form
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.0,
        duration: const Duration(milliseconds: 300),
      );
    });
  }

  // HbA1c functionality removed - keeping glucose only
  // void _editHbA1cEntry(Map<String, dynamic> entry) { ... }
  // Future<void> _deleteHbA1cEntry(int hba1cId) async { ... }

  Color _getGlucoseColor(double glucose, String type) {
    // Target ranges (mg/dL) based on reference image
    if (type == 'fasting') {
      if (glucose < 70) return const Color(0xFFFF3B30); // Low
      if (glucose <= 100) return const Color(0xFF34C759); // Normal (green)
      if (glucose <= 125) return const Color(0xFFFF9500); // Elevated (yellow)
      return const Color(0xFFFF3B30); // High (red)
    } else if (type == 'after_2h' ||
        type == 'after_3h' ||
        type == 'after_meal') {
      // After eating ranges based on reference image (with priority for overlapping ranges):
      // High: 220-300 (red) - highest priority
      // Impaired glucose: 190-230 (yellow) - second priority
      // Normal: 170-200 (green) - lowest priority
      if (glucose < 70) return const Color(0xFFFF3B30); // Low (red)
      if (glucose >= 220 && glucose <= 300) {
        return const Color(0xFFFF3B30); // High (red) - priority
      }
      if (glucose >= 190 && glucose <= 230) {
        return const Color(0xFFFF9500); // Impaired glucose (yellow)
      }
      if (glucose >= 170 && glucose <= 200) {
        return const Color(0xFF34C759); // Normal (green)
      }
      if (glucose < 170) {
        return const Color(0xFF34C759); // Below normal range (green)
      }
      if (glucose > 300) return const Color(0xFFFF3B30); // Very high (red)
      return const Color(0xFFFF3B30); // Default to red for safety
    } else {
      // Random/other - use after eating logic as default
      if (glucose < 70) return const Color(0xFFFF3B30); // Low
      if (glucose >= 220 && glucose <= 300) {
        return const Color(0xFFFF3B30); // High (red) - priority
      }
      if (glucose >= 190 && glucose <= 230) {
        return const Color(0xFFFF9500); // Impaired (yellow)
      }
      if (glucose >= 170 && glucose <= 200) {
        return const Color(0xFF34C759); // Normal (green)
      }
      if (glucose < 170) return const Color(0xFF34C759); // Below normal (green)
      if (glucose > 300) return const Color(0xFFFF3B30); // Very high (red)
      return const Color(0xFFFF3B30); // Default to red
    }
  }

  String _getGlucoseStatus(double glucose, String type) {
    if (type == 'fasting') {
      if (glucose < 70) return 'Low';
      if (glucose <= 100) return 'Normal';
      if (glucose <= 125) return 'Elevated';
      return 'High';
    } else if (type == 'after_2h' ||
        type == 'after_3h' ||
        type == 'after_meal') {
      // After eating status based on reference image (with priority)
      if (glucose < 70) return 'Low';
      if (glucose >= 220 && glucose <= 300) return 'High'; // Priority
      if (glucose >= 190 && glucose <= 230) return 'Impaired Glucose';
      if (glucose >= 170 && glucose <= 200) return 'Normal';
      if (glucose < 170) return 'Normal';
      if (glucose > 300) return 'Very High';
      return 'High';
    } else {
      // Random/other
      if (glucose < 70) return 'Low';
      if (glucose >= 220 && glucose <= 300) return 'High'; // Priority
      if (glucose >= 190 && glucose <= 230) return 'Impaired Glucose';
      if (glucose >= 170 && glucose <= 200) return 'Normal';
      if (glucose < 170) return 'Normal';
      if (glucose > 300) return 'Very High';
      return 'High';
    }
  }

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      return parsed;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Glucose Log',
          style: TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: Color(0xFF1C1C1E),
          ),
        ),
        toolbarHeight: 56,
        centerTitle: true,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshData,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 20, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date selector - same style as weight log
                _CustomDateStrip(
                  primaryColor: CupertinoColors.activeBlue,
                  initialDate: _selectedDate,
                  onDateChanged: (date) {
                    setState(() {
                      _selectedDate = date;
                    });
                  },
                ),
                const SizedBox(height: 30),

                // Input Form (glucose only now)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    decoration: _inputDecoration,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              CupertinoIcons.drop_fill,
                              size: 20,
                              color: CupertinoColors.activeBlue,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _editingEntry != null
                                  ? 'Edit Glucose Reading'
                                  : 'Log Glucose Reading',
                              style: const TextStyle(
                                fontFamily: '.SF Pro Display',
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.3,
                                color: Color(0xFF1C1C1E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Glucose input fields only
                        ..._buildGlucoseInputFields(),

                        const SizedBox(height: 20),

                        // Save/Cancel Buttons
                        Row(
                          children: [
                            if (_editingEntry != null) ...[
                              Expanded(
                                child: CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  onPressed: _clearForm,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFFFF3B30,
                                      ).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: const Color(0xFFFF3B30),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: const Center(
                                      child: Text(
                                        'Cancel',
                                        style: TextStyle(
                                          fontFamily: '.SF Pro Text',
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFFFF3B30),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: _isLoading ? null : _saveGlucose,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: CupertinoColors.activeBlue,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: _isLoading
                                        ? const CupertinoActivityIndicator(
                                            color: Colors.white,
                                          )
                                        : Text(
                                            _editingEntry != null
                                                ? 'Update Reading'
                                                : 'Save Reading',
                                            style: const TextStyle(
                                              fontFamily: '.SF Pro Text',
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 26),

                // History Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                          spreadRadius: 0,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Glucose History',
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.4,
                            color: Color(0xFF1C1C1E),
                          ),
                        ),
                        const Divider(
                          color: Color(0x15000000),
                          height: 24,
                          thickness: 0.5,
                        ),
                        const SizedBox(height: 4),
                        if (_isLoadingHistory)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(child: CupertinoActivityIndicator()),
                          )
                        else if (_glucoseHistory.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 40,
                              horizontal: 20,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.drop,
                                    size: 48,
                                    color: CupertinoColors.placeholderText
                                        .withValues(alpha: 0.4),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No glucose entries yet',
                                    style: TextStyle(
                                      fontFamily: '.SF Pro Text',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w400,
                                      color: CupertinoColors.placeholderText
                                          .withValues(alpha: 0.6),
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          // Only show glucose history (HbA1c removed)
                          ..._glucoseHistory.map((entry) {
                            return _SwipeableGlucoseCard(
                              entry: entry,
                              onEdit: () => _editGlucoseEntry(entry),
                              onDelete: () => _deleteGlucoseEntry(entry['id']),
                              getGlucoseColor: _getGlucoseColor,
                              getGlucoseStatus: _getGlucoseStatus,
                            );
                          }),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // HbA1c functionality removed - keeping glucose only
  // Widget _buildMeasurementTypeToggle() { ... }

  List<Widget> _buildGlucoseInputFields() {
    return [
      // Time Selection
      _buildTimeField(),
      const SizedBox(height: 16),

      // Glucose Type
      _buildGlucoseTypeField(),
      const SizedBox(height: 16),

      // Custom Glucose Type (if Random is selected)
      if (_selectedGlucoseType == GlucoseType.random) ...[
        _buildTextField(
          label: 'Custom Type (Optional)',
          controller: _customGlucoseTypeController,
          hint: 'e.g., Post-exercise',
        ),
        const SizedBox(height: 16),
      ],

      // Glucose Value in mg/dL
      _buildTextField(
        label: 'Blood Glucose (mg/dL)',
        controller: _glucoseMgController,
        hint: 'e.g., 120',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      const SizedBox(height: 16),

      // Glucose Value in mmol/L
      _buildTextField(
        label: 'Blood Glucose (mmol/L)',
        controller: _glucoseMmolController,
        hint: 'e.g., 6.7',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        helperText: 'Enter value in either mg/dL or mmol/L',
      ),
      const SizedBox(height: 16),

      // Glucose Reference Card
      _buildGlucoseReferenceCard(),
      const SizedBox(height: 16),

      // Notes
      _buildTextField(
        label: 'Notes (Optional)',
        controller: _notesController,
        hint: 'Add any notes here...',
        maxLines: 3,
      ),
    ];
  }

  Widget _buildGlucoseReferenceCard() {
    // Calculate height to match Notes field (3 lines)
    // Notes field: label (15px) + spacing (8px) + text field (3 lines * ~20px + padding 36px) = ~119px
    const double imageHeight = 120.0;

    return GestureDetector(
      onTap: () => _showImageFullScreen(),
      child: Container(
        height: imageHeight,
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQ_mLZCpzWACJkNbF8UR6TALYDfREKg9OcvvQ&s',
            fit: BoxFit.contain,
            height: imageHeight,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                height: imageHeight,
                alignment: Alignment.center,
                child: const CupertinoActivityIndicator(),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return Container(
                height: imageHeight,
                padding: const EdgeInsets.all(16),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.exclamationmark_triangle,
                      color: Color(0xFF8E8E93),
                      size: 32,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Failed to load image',
                      style: TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 13,
                        color: CupertinoColors.placeholderText,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _showImageFullScreen() {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => Container(
        color: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.network(
                    'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQ_mLZCpzWACJkNbF8UR6TALYDfREKg9OcvvQ&s',
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(
                        child: CupertinoActivityIndicator(color: Colors.white),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Text(
                          'Failed to load image',
                          style: TextStyle(color: Colors.white),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 16,
                right: 16,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).pop(),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      CupertinoIcons.xmark,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // HbA1c functionality removed - keeping glucose only
  // List<Widget> _buildHbA1cInputFields() { ... }

  Widget _buildTimeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Time',
          style: TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
            color: Color(0xFF6E6E73),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _selectTime,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _timeController.text,
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const Icon(
                  CupertinoIcons.time,
                  size: 20,
                  color: Color(0xFF8E8E93),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlucoseTypeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Measurement Type',
          style: TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
            color: Color(0xFF6E6E73),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => _showGlucoseTypePicker(),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _selectedGlucoseType.label,
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const Icon(
                  CupertinoIcons.chevron_down,
                  size: 20,
                  color: Color(0xFF8E8E93),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showGlucoseTypePicker() {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => Container(
        height: 280,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Color(0xFF8E8E93), fontSize: 17),
                    ),
                  ),
                  const Text(
                    'Measurement Type',
                    style: TextStyle(
                      fontFamily: '.SF Pro Display',
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 0),
            Expanded(
              child: CupertinoPicker(
                scrollController: FixedExtentScrollController(
                  initialItem: GlucoseType.values.indexOf(_selectedGlucoseType),
                ),
                itemExtent: 44,
                onSelectedItemChanged: (index) {
                  setState(() {
                    _selectedGlucoseType = GlucoseType.values[index];
                  });
                },
                children: GlucoseType.values.map((type) {
                  return Center(
                    child: Text(
                      type.label,
                      style: const TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 17,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? helperText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
            color: Color(0xFF6E6E73),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: const Color(0xFFF2F2F7),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFE5E5EA),
                width: 0.5,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFE5E5EA),
                width: 0.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: CupertinoColors.activeBlue,
                width: 1.5,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(
            helperText,
            style: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 13,
              color: Color(0xFF8E8E93),
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }

  BoxDecoration get _inputDecoration => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.03),
        blurRadius: 14,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

class _CustomDateStrip extends StatelessWidget {
  final Color primaryColor;
  final DateTime initialDate;
  final ValueChanged<DateTime> onDateChanged;

  const _CustomDateStrip({
    required this.primaryColor,
    required this.initialDate,
    required this.onDateChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: DynamicDateStrip(
          primaryColor: primaryColor,
          initialDate: initialDate,
          wrapInCard: false,
          onDateChanged: onDateChanged,
        ),
      ),
    );
  }
}

class _SwipeableGlucoseCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Color Function(double, String) getGlucoseColor;
  final String Function(double, String) getGlucoseStatus;

  const _SwipeableGlucoseCard({
    required this.entry,
    required this.onEdit,
    required this.onDelete,
    required this.getGlucoseColor,
    required this.getGlucoseStatus,
  });

  String _formatDateTime(String dateTimeStr) {
    final dateTime = DateTime.parse(dateTimeStr);
    final date = DateFormat('d MMM yyyy').format(dateTime);
    final time = DateFormat('HH:mm').format(dateTime);
    return '$date at $time';
  }

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      final parsed = double.tryParse(value);
      return parsed;
    }
    return null;
  }

  String _getGlucoseTypeLabel(String? type) {
    if (type == null || type.isEmpty) return 'Random';

    // Check if it's a predefined type
    final predefinedTypes = GlucoseType.values.map((e) => e.value).toList();
    if (predefinedTypes.contains(type)) {
      return GlucoseTypeExtension.fromString(type).label;
    }

    // It's a custom type, return it as-is
    return type;
  }

  @override
  Widget build(BuildContext context) {
    final glucose = _parseDouble(entry['glucose']);
    if (glucose == null) return const SizedBox.shrink();

    final glucoseType = entry['glucose_type'] ?? 'fasting';
    final glucoseColor = getGlucoseColor(glucose, glucoseType);
    final status = getGlucoseStatus(glucose, glucoseType);
    final glucoseTypeLabel = _getGlucoseTypeLabel(glucoseType);
    final notes = entry['notes'] as String?;

    return Dismissible(
      key: Key('glucose_${entry['id']}'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFF3B30),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(CupertinoIcons.delete, color: Colors.white, size: 24),
      ),
      confirmDismiss: (direction) async {
        final confirmed = await showCupertinoDialog<bool>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Delete Glucose Reading'),
            content: const Text(
              'Are you sure you want to delete this glucose reading? This action cannot be undone.',
            ),
            actions: [
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );

        if (confirmed == true) {
          onDelete();
          return true;
        }
        return false;
      },
      onDismissed: (direction) {
        // onDelete is called from confirmDismiss
      },
      child: GestureDetector(
        onTap: onEdit,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              CupertinoIcons.calendar,
                              size: 16,
                              color: Color(0xFF8E8E93),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _formatDateTime(entry['date_time']),
                                style: const TextStyle(
                                  fontFamily: '.SF Pro Text',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.3,
                                  color: Color(0xFF1C1C1E),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          glucoseTypeLabel,
                          style: const TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF8E8E93),
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${glucose.toStringAsFixed(0)} mg/dL',
                        style: TextStyle(
                          fontFamily: '.SF Pro Text',
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          color: glucoseColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        status,
                        style: TextStyle(
                          fontFamily: '.SF Pro Text',
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: glucoseColor,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (notes != null && notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        CupertinoIcons.doc_text,
                        size: 14,
                        color: Color(0xFF8E8E93),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          notes,
                          style: const TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 13,
                            color: Color(0xFF6E6E73),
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
      ),
    );
  }
}

// HbA1c functionality removed - keeping glucose only
// class _SwipeableHbA1cCard extends StatelessWidget { ... }
