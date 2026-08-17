import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/dynamic_date_strip.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/food_diary_sync.dart';
import 'package:glucosewise_new/services/notification_service.dart';

enum ExerciseType { cardio, strength, hiit, walking, swimming, other }

extension ExerciseTypeExtension on ExerciseType {
  String get label {
    switch (this) {
      case ExerciseType.cardio:
        return 'Cardio';
      case ExerciseType.strength:
        return 'Strength Training';
      case ExerciseType.hiit:
        return 'HIIT';
      case ExerciseType.walking:
        return 'Walking';
      case ExerciseType.swimming:
        return 'Swimming';
      case ExerciseType.other:
        return 'Other';
    }
  }

  String get value {
    switch (this) {
      case ExerciseType.cardio:
        return 'cardio';
      case ExerciseType.strength:
        return 'strength';
      case ExerciseType.hiit:
        return 'hiit';
      case ExerciseType.walking:
        return 'walking';
      case ExerciseType.swimming:
        return 'swimming';
      case ExerciseType.other:
        return 'other';
    }
  }

  static ExerciseType fromString(String value) {
    switch (value) {
      case 'cardio':
        return ExerciseType.cardio;
      case 'strength':
        return ExerciseType.strength;
      case 'hiit':
        return ExerciseType.hiit;
      case 'walking':
        return ExerciseType.walking;
      case 'swimming':
        return ExerciseType.swimming;
      case 'other':
        return ExerciseType.other;
      default:
        return ExerciseType.other;
    }
  }
}

class ExerciseLogPage extends StatefulWidget {
  final int? patientId;

  const ExerciseLogPage({super.key, this.patientId});

  @override
  State<ExerciseLogPage> createState() => _ExerciseLogPageState();
}

class _ExerciseLogPageState extends State<ExerciseLogPage> {
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  bool _isLoadingHistory = false;
  List<Map<String, dynamic>> _exerciseHistory = [];
  Map<String, dynamic>? _editingEntry;

  // Controllers for input fields
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();
  final TextEditingController _caloriesController = TextEditingController();
  final TextEditingController _customTypeController = TextEditingController();

  ExerciseType _selectedExerciseType = ExerciseType.cardio;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _checkForExistingEntries();

    // Listen to custom type changes to update dropdown display
    _customTypeController.addListener(() {
      if (_selectedExerciseType == ExerciseType.other) {
        setState(() {}); // Rebuild to show custom type in dropdown
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _durationController.dispose();
    _caloriesController.dispose();
    _customTypeController.dispose();
    super.dispose();
  }

  Future<void> _checkForExistingEntries() async {
    // For exercises, we allow multiple entries per day, so we don't auto-fill
    // But we can show existing entries for the selected date in history
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (widget.patientId == null) return;

    setState(() {
      _isLoadingHistory = true;
    });

    try {
      // Load history for the last 30 days
      final endDate = DateTime.now();
      final startDate = endDate.subtract(const Duration(days: 30));

      final entries = await ApiService.getExerciseEntries(
        widget.patientId!,
        startDate,
        endDate,
      );

      if (mounted) {
        setState(() {
          _exerciseHistory = entries;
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
          'Failed to load exercise history: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _refreshData() async {
    await Future.wait([
      _loadHistory(),
      _checkForExistingEntries(),
    ]);
  }

  Future<void> _saveExercise() async {
    if (widget.patientId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please sign in again to log exercise.',
      );
      return;
    }

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter an exercise name.',
      );
      return;
    }

    final durationStr = _durationController.text.trim();
    if (durationStr.isEmpty) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter duration in minutes.',
      );
      return;
    }

    final duration = int.tryParse(durationStr);
    if (duration == null || duration <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid duration (positive number).',
      );
      return;
    }

    final caloriesStr = _caloriesController.text.trim();
    if (caloriesStr.isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter calories burned.');
      return;
    }

    final calories = double.tryParse(caloriesStr);
    if (calories == null || calories <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid calories burned (positive number).',
      );
      return;
    }

    // If "Other" is selected, use custom type if provided, otherwise use "other"
    String exerciseType = _selectedExerciseType.value;
    if (_selectedExerciseType == ExerciseType.other) {
      final customType = _customTypeController.text.trim();
      if (customType.isNotEmpty) {
        exerciseType = customType; // Use custom type if provided
      }
      // Otherwise, use "other" as default
    }

    setState(() {
      _isLoading = true;
    });

    try {
      if (_editingEntry != null) {
        // Update existing entry
        await ApiService.updateExerciseEntry(
          patientId: widget.patientId!,
          exerciseId: _editingEntry!['id'],
          date: _selectedDate,
          name: name,
          type: exerciseType,
          durationMinutes: duration,
          caloriesBurned: calories,
        );
        if (!mounted) return;
        CustomDialogs.showSuccessSnackBar(
          context,
          'Exercise updated successfully!',
        );
      } else {
        // Add new entry
        await ApiService.addExerciseEntry(
          patientId: widget.patientId!,
          date: _selectedDate,
          name: name,
          type: exerciseType,
          durationMinutes: duration,
          caloriesBurned: calories,
        );
        if (!mounted) return;
        CustomDialogs.showSuccessSnackBar(
          context,
          'Exercise logged successfully!',
        );

        // Show progress alert notification if enabled
        if (widget.patientId != null) {
          final progressAlertsEnabled = await NotificationService
              .getProgressAlertsPreference(widget.patientId!);
          if (progressAlertsEnabled) {
            await NotificationService().showProgressAlert(
              title: 'Exercise Logged',
              body: 'Great job! You logged $name for $duration minutes, burning ${calories.toStringAsFixed(0)} calories.',
              type: 'exercise',
            );
          }
        }
      }

      // Notify homepage to refresh
      FoodDiarySync.notifyDiaryChanged();

      if (mounted) {
        await _loadHistory();
        _clearForm();
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to save exercise: ${e.toString()}',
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

  void _clearForm() {
    _nameController.clear();
    _durationController.clear();
    _caloriesController.clear();
    _customTypeController.clear();
    _selectedExerciseType = ExerciseType.cardio;
    _editingEntry = null;
  }

  void _editEntry(Map<String, dynamic> entry) {
    setState(() {
      _editingEntry = entry;
      _nameController.text = entry['name'] ?? '';
      _durationController.text = (entry['duration_minutes'] ?? 0).toString();
      _caloriesController.text = (entry['calories_burned'] ?? 0).toString();

      final entryType = entry['type'] ?? 'other';
      _selectedExerciseType = ExerciseTypeExtension.fromString(entryType);

      // If the type is not one of the predefined types, it's a custom type
      final predefinedTypes = ExerciseType.values.map((e) => e.value).toList();
      if (!predefinedTypes.contains(entryType)) {
        _selectedExerciseType = ExerciseType.other;
        _customTypeController.text = entryType;
      } else {
        _customTypeController.clear();
      }
    });
  }

  Future<void> _deleteEntry(Map<String, dynamic> entry) async {
    if (widget.patientId == null) return;

    try {
      await ApiService.deleteExerciseEntry(widget.patientId!, entry['id']);

      // Notify homepage to refresh
      FoodDiarySync.notifyDiaryChanged();

      if (mounted) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'Exercise deleted successfully!',
        );
        _loadHistory();
        if (_editingEntry != null && _editingEntry!['id'] == entry['id']) {
          _clearForm();
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to delete exercise: ${e.toString()}',
        );
      }
    }
  }

  void _showExerciseTypePicker() {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text(
          'Select Exercise Type',
          style: TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 13,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.1,
            color: Color(0xFF8E8E93),
          ),
        ),
        actions: ExerciseType.values.map((type) {
          return CupertinoActionSheetAction(
            onPressed: () {
              setState(() {
                _selectedExerciseType = type;
              });
              Navigator.of(context).pop();
            },
            child: Text(
              type.label,
              style: TextStyle(
                fontFamily: '.SF Pro Text',
                fontSize: 17,
                fontWeight: _selectedExerciseType == type
                    ? FontWeight.w600
                    : FontWeight.w400,
                color: _selectedExerciseType == type
                    ? Color(0xFF007AFF)
                    : Color(0xFF1C1C1E),
              ),
            ),
          );
        }).toList(),
        cancelButton: CupertinoActionSheetAction(
          isDestructiveAction: false,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color iosBlue = CupertinoColors.activeBlue;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Log Exercise',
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
              // Date Selector
              _CustomDateStrip(
                primaryColor: iosBlue,
                initialDate: _selectedDate,
                onDateChanged: (date) {
                  // Prevent future dates
                  final now = DateTime.now();
                  final today = DateTime(now.year, now.month, now.day);
                  final selectedDay = DateTime(date.year, date.month, date.day);

                  if (selectedDay.isAfter(today)) {
                    CustomDialogs.showErrorSnackBar(
                      context,
                      'Cannot log exercise for future dates.',
                    );
                    return;
                  }

                  setState(() {
                    _selectedDate = date;
                  });
                  _checkForExistingEntries();
                },
              ),
              const SizedBox(height: 26),

              // Enter Exercise Section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Enter Exercise',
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
                      _ExerciseNameInputField(
                        label: 'Exercise Name',
                        controller: _nameController,
                      ),
                      const SizedBox(height: 22),
                      // Exercise Type Dropdown
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Exercise Type',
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
                            onTap: _showExerciseTypePicker,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F7),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE5E5EA),
                                  width: 0.5,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _selectedExerciseType ==
                                                  ExerciseType.other &&
                                              _customTypeController
                                                  .text
                                                  .isNotEmpty
                                          ? _customTypeController.text
                                          : _selectedExerciseType.label,
                                      style: const TextStyle(
                                        fontFamily: '.SF Pro Text',
                                        fontSize: 17,
                                        fontWeight: FontWeight.w400,
                                        letterSpacing: -0.2,
                                        color: Color(0xFF1C1C1E),
                                      ),
                                      overflow: TextOverflow.ellipsis,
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
                          // Show custom type input when "Other" is selected
                          if (_selectedExerciseType == ExerciseType.other) ...[
                            const SizedBox(height: 16),
                            _CustomTypeInputField(
                              label: 'Custom Exercise Type',
                              controller: _customTypeController,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 22),
                      _DurationInputField(
                        label: 'Duration',
                        controller: _durationController,
                      ),
                      const SizedBox(height: 22),
                      _CaloriesInputField(
                        label: 'Calories Burned',
                        controller: _caloriesController,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: CupertinoButton(
                          color: iosBlue,
                          borderRadius: BorderRadius.circular(12),
                          padding: EdgeInsets.zero,
                          onPressed: _isLoading ? null : _saveExercise,
                          child: _isLoading
                              ? const CupertinoActivityIndicator(
                                  color: Colors.white,
                                )
                              : Text(
                                  _editingEntry != null
                                      ? 'Update Exercise'
                                      : 'Save Exercise',
                                  style: const TextStyle(
                                    fontFamily: '.SF Pro Text',
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.4,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),

              // Exercise History Section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Exercise History',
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
                      else if (_exerciseHistory.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 40,
                            horizontal: 20,
                          ),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(
                                  CupertinoIcons.sportscourt,
                                  size: 48,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No exercises logged yet',
                                  style: TextStyle(
                                    fontFamily: '.SF Pro Text',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w400,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._exerciseHistory.map((entry) {
                          return _SwipeableExerciseCard(
                            entry: entry,
                            onEdit: () => _editEntry(entry),
                            onDelete: () => _deleteEntry(entry),
                          );
                        }),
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
}

// Custom Date Strip that prevents future dates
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
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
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
        child: DynamicDateStrip(
          primaryColor: primaryColor,
          initialDate: initialDate,
          onDateChanged: (date) {
            final selectedDay = DateTime(date.year, date.month, date.day);
            if (!selectedDay.isAfter(today)) {
              onDateChanged(date);
            }
          },
          wrapInCard: false,
        ),
      ),
    );
  }
}

// Input Field Widgets
class _ExerciseNameInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _ExerciseNameInputField({
    required this.label,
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
            fontFamily: '.SF Pro Text',
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
            color: Color(0xFF6E6E73),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
          ),
          child: CupertinoTextField(
            controller: controller,
            placeholder: 'e.g., Running, Cycling, Yoga',
            placeholderStyle: TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              color: CupertinoColors.placeholderText,
            ),
            style: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w400,
              color: Color(0xFF1C1C1E),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: const BoxDecoration(),
          ),
        ),
      ],
    );
  }
}

class _DurationInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _DurationInputField({required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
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
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: CupertinoTextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: false,
                  ),
                  placeholder: 'Duration in minutes',
                  placeholderStyle: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    color: CupertinoColors.placeholderText,
                  ),
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1C1C1E),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  decoration: const BoxDecoration(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  'min',
                  style: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomTypeInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _CustomTypeInputField({required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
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
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
          ),
          child: CupertinoTextField(
            controller: controller,
            placeholder: 'e.g., Pilates, CrossFit, Dancing',
            placeholderStyle: TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              color: CupertinoColors.placeholderText,
            ),
            style: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w400,
              color: Color(0xFF1C1C1E),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: const BoxDecoration(),
          ),
        ),
      ],
    );
  }
}

class _CaloriesInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _CaloriesInputField({required this.label, required this.controller});

  @override
  Widget build(BuildContext context) {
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
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: CupertinoTextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  placeholder: 'e.g., 250',
                  placeholderStyle: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    color: CupertinoColors.placeholderText,
                  ),
                  style: const TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1C1C1E),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  decoration: const BoxDecoration(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  'kcal',
                  style: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Swipeable Exercise Card
class _SwipeableExerciseCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SwipeableExerciseCard({
    required this.entry,
    required this.onEdit,
    required this.onDelete,
  });

  String _formatDate(String dateStr) {
    final date = DateTime.parse(dateStr);
    final dateFormatted = DateFormat('d MMM yyyy').format(date);
    return dateFormatted;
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

  String _getExerciseTypeLabel(String? type) {
    if (type == null || type.isEmpty) return 'Other';

    // Check if it's a predefined type
    final predefinedTypes = ExerciseType.values.map((e) => e.value).toList();
    if (predefinedTypes.contains(type)) {
      return ExerciseTypeExtension.fromString(type).label;
    }

    // It's a custom type, return it as-is
    return type;
  }

  @override
  Widget build(BuildContext context) {
    final calories = _parseDouble(entry['calories_burned']);
    final duration = entry['duration_minutes'] ?? 0;
    final exerciseTypeLabel = _getExerciseTypeLabel(entry['type']);

    return Dismissible(
      key: Key('exercise_${entry['id']}'),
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
            title: const Text('Delete Exercise'),
            content: const Text(
              'Are you sure you want to delete this exercise entry? This action cannot be undone.',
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
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          CupertinoIcons.sportscourt,
                          size: 16,
                          color: Color(0xFF8E8E93),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry['name'] ?? 'Exercise',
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
                      '$exerciseTypeLabel • $duration min',
                      style: const TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF8E8E93),
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(entry['date']),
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
                    calories != null
                        ? '${calories.toStringAsFixed(0)} kcal'
                        : '-- kcal',
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: Color(0xFF34C759),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'burned',
                    style: TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF8E8E93),
                      letterSpacing: -0.1,
                    ),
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
