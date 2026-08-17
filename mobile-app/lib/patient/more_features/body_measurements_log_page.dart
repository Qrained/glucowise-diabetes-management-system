import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/dynamic_date_strip.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/utils/measurement_units.dart';

class BodyMeasurementsLogPage extends StatefulWidget {
  final int? patientId;

  const BodyMeasurementsLogPage({super.key, this.patientId});

  @override
  State<BodyMeasurementsLogPage> createState() =>
      _BodyMeasurementsLogPageState();
}

class _BodyMeasurementsLogPageState extends State<BodyMeasurementsLogPage> {
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  bool _isLoadingHistory = false;
  List<Map<String, dynamic>> _measurementHistory = [];
  Map<String, dynamic>? _editingEntry;
  MeasurementUnit _currentUnit = MeasurementUnit.cm;

  // Controllers for input fields
  final TextEditingController _waistController = TextEditingController();
  final TextEditingController _hipsController = TextEditingController();
  final TextEditingController _bustController = TextEditingController();
  final TextEditingController _upperArmsLeftController =
      TextEditingController();
  final TextEditingController _upperArmsRightController =
      TextEditingController();
  final TextEditingController _thighsLeftController = TextEditingController();
  final TextEditingController _thighsRightController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUnit();
    _loadHistory();
    _checkForExistingEntry();
  }

  Future<void> _loadUnit() async {
    final unit = await MeasurementUnits.getUnit();
    setState(() {
      _currentUnit = unit;
    });
  }

  @override
  void dispose() {
    _waistController.dispose();
    _hipsController.dispose();
    _bustController.dispose();
    _upperArmsLeftController.dispose();
    _upperArmsRightController.dispose();
    _thighsLeftController.dispose();
    _thighsRightController.dispose();
    super.dispose();
  }

  Future<void> _checkForExistingEntry() async {
    if (widget.patientId == null) return;

    try {
      // First check if entry exists for selected date
      final entries = await ApiService.getBodyMeasurements(
        widget.patientId!,
        _selectedDate,
        _selectedDate,
      );

      if (entries.isNotEmpty) {
        // Entry exists for this date - load it for editing
        final existingEntry = entries.first;
        setState(() {
          _editingEntry = existingEntry;
          // Convert from cm (stored) to display unit
          _waistController.text = _formatForInput(
            _parseDouble(existingEntry['waist']),
          );
          _hipsController.text = _formatForInput(
            _parseDouble(existingEntry['hips']),
          );
          _bustController.text = _formatForInput(
            _parseDouble(existingEntry['chest']),
          );
          _upperArmsLeftController.text = _formatForInput(
            _parseDouble(existingEntry['upper_arms_left']),
          );
          _upperArmsRightController.text = _formatForInput(
            _parseDouble(existingEntry['upper_arms_right']),
          );
          _thighsLeftController.text = _formatForInput(
            _parseDouble(existingEntry['thighs_left']),
          );
          _thighsRightController.text = _formatForInput(
            _parseDouble(existingEntry['thighs_right']),
          );
        });
      } else {
        // No entry for this date - clear the form
        _clearForm();
      }
    } catch (e) {
      // Silently fail - auto-fill is optional
    }
  }

  Future<void> _loadHistory() async {
    if (widget.patientId == null) return;

    setState(() {
      _isLoadingHistory = true;
    });

    try {
      final startDate = DateTime.now().subtract(const Duration(days: 365));
      final entries = await ApiService.getBodyMeasurements(
        widget.patientId!,
        startDate,
        DateTime.now(),
      );

      if (mounted) {
        setState(() {
          _measurementHistory = entries;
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
    await Future.wait([
      _loadHistory(),
      _checkForExistingEntry(),
    ]);
  }

  Future<void> _saveMeasurements() async {
    if (widget.patientId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please sign in again to log measurements.',
      );
      return;
    }

    // Validate at least one measurement is entered
    if (_waistController.text.trim().isEmpty &&
        _hipsController.text.trim().isEmpty &&
        _bustController.text.trim().isEmpty &&
        _upperArmsLeftController.text.trim().isEmpty &&
        _upperArmsRightController.text.trim().isEmpty &&
        _thighsLeftController.text.trim().isEmpty &&
        _thighsRightController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter at least one measurement.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Check if entry already exists for this date (one-day-only rule)
      final existingEntries = await ApiService.getBodyMeasurements(
        widget.patientId!,
        _selectedDate,
        _selectedDate,
      );

      if (existingEntries.isNotEmpty && _editingEntry == null) {
        // Entry exists but we're not editing - update it instead
        _editingEntry = existingEntries.first;
      }

      if (_editingEntry != null) {
        // Update existing entry
        await ApiService.updateBodyMeasurement(
          patientId: widget.patientId!,
          measurementId: _editingEntry!['id'],
          date: _selectedDate,
          waist: MeasurementUnits.parseInput(
            _waistController.text.trim(),
            _currentUnit,
          ),
          hips: MeasurementUnits.parseInput(
            _hipsController.text.trim(),
            _currentUnit,
          ),
          chest: MeasurementUnits.parseInput(
            _bustController.text.trim(),
            _currentUnit,
          ),
          upperArmsLeft: MeasurementUnits.parseInput(
            _upperArmsLeftController.text.trim(),
            _currentUnit,
          ),
          upperArmsRight: MeasurementUnits.parseInput(
            _upperArmsRightController.text.trim(),
            _currentUnit,
          ),
          thighsLeft: MeasurementUnits.parseInput(
            _thighsLeftController.text.trim(),
            _currentUnit,
          ),
          thighsRight: MeasurementUnits.parseInput(
            _thighsRightController.text.trim(),
            _currentUnit,
          ),
        );
      } else {
        // Create new entry
        await ApiService.addBodyMeasurement(
          patientId: widget.patientId!,
          date: _selectedDate,
          waist: MeasurementUnits.parseInput(
            _waistController.text.trim(),
            _currentUnit,
          ),
          hips: MeasurementUnits.parseInput(
            _hipsController.text.trim(),
            _currentUnit,
          ),
          chest: MeasurementUnits.parseInput(
            _bustController.text.trim(),
            _currentUnit,
          ),
          upperArmsLeft: MeasurementUnits.parseInput(
            _upperArmsLeftController.text.trim(),
            _currentUnit,
          ),
          upperArmsRight: MeasurementUnits.parseInput(
            _upperArmsRightController.text.trim(),
            _currentUnit,
          ),
          thighsLeft: MeasurementUnits.parseInput(
            _thighsLeftController.text.trim(),
            _currentUnit,
          ),
          thighsRight: MeasurementUnits.parseInput(
            _thighsRightController.text.trim(),
            _currentUnit,
          ),
        );
      }

      if (mounted) {
        final wasEditing = _editingEntry != null;
        CustomDialogs.showInfoSnackBar(
          context,
          wasEditing
              ? 'Measurements updated successfully!'
              : 'Measurements saved successfully!',
        );

        if (wasEditing) {
          // Stay in edit mode - reload the updated entry to refresh the form
          await _loadHistory();
          // Reload the entry to get the latest data
          final updatedEntries = await ApiService.getBodyMeasurements(
            widget.patientId!,
            _selectedDate,
            _selectedDate,
          );
          if (updatedEntries.isNotEmpty) {
            final updatedEntry = updatedEntries.first;
            setState(() {
              _editingEntry = updatedEntry;
              // Refresh form with updated values
              _waistController.text = _formatForInput(
                _parseDouble(updatedEntry['waist']),
              );
              _hipsController.text = _formatForInput(
                _parseDouble(updatedEntry['hips']),
              );
              _bustController.text = _formatForInput(
                _parseDouble(updatedEntry['chest']),
              );
              _upperArmsLeftController.text = _formatForInput(
                _parseDouble(updatedEntry['upper_arms_left']),
              );
              _upperArmsRightController.text = _formatForInput(
                _parseDouble(updatedEntry['upper_arms_right']),
              );
              _thighsLeftController.text = _formatForInput(
                _parseDouble(updatedEntry['thighs_left']),
              );
              _thighsRightController.text = _formatForInput(
                _parseDouble(updatedEntry['thighs_right']),
              );
            });
          }
        } else {
          // New entry - clear the form
          _clearForm();
          _loadHistory();
        }
        // Stay on the page - user can continue logging or navigate back manually
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to save measurements: ${e.toString()}',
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
    setState(() {
      _editingEntry = null;
      _waistController.clear();
      _hipsController.clear();
      _bustController.clear();
      _upperArmsLeftController.clear();
      _upperArmsRightController.clear();
      _thighsLeftController.clear();
      _thighsRightController.clear();
    });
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

  String _formatForInput(double? value) {
    if (value == null) return '';
    final displayValue = MeasurementUnits.convertForDisplay(
      value,
      _currentUnit,
    );
    return displayValue?.toStringAsFixed(1) ?? '';
  }

  void _editEntry(Map<String, dynamic> entry) {
    setState(() {
      _editingEntry = entry;
      _selectedDate = DateTime.parse(entry['date']);
      // Convert from cm (stored) to display unit
      _waistController.text = _formatForInput(_parseDouble(entry['waist']));
      _hipsController.text = _formatForInput(_parseDouble(entry['hips']));
      _bustController.text = _formatForInput(_parseDouble(entry['chest']));
      _upperArmsLeftController.text = _formatForInput(
        _parseDouble(entry['upper_arms_left']),
      );
      _upperArmsRightController.text = _formatForInput(
        _parseDouble(entry['upper_arms_right']),
      );
      _thighsLeftController.text = _formatForInput(
        _parseDouble(entry['thighs_left']),
      );
      _thighsRightController.text = _formatForInput(
        _parseDouble(entry['thighs_right']),
      );
    });

    // Scroll to top
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _deleteEntry(Map<String, dynamic> entry) async {
    if (widget.patientId == null) return;

    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete Measurement'),
        content: const Text(
          'Are you sure you want to delete this measurement? This action cannot be undone.',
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

    if (confirmed != true) return;

    try {
      await ApiService.deleteBodyMeasurement(widget.patientId!, entry['id']);

      if (mounted) {
        CustomDialogs.showInfoSnackBar(
          context,
          'Measurement deleted successfully!',
        );
        _loadHistory();
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to delete measurement: ${e.toString()}',
        );
      }
    }
  }

  double? _calculateTrend(Map<String, dynamic> entry, String field) {
    final currentValue = _parseDouble(entry[field]);
    if (currentValue == null) return null;

    // Find previous entry
    final entryDate = DateTime.parse(entry['date']);
    final previousEntry = _measurementHistory.firstWhere((e) {
      final eDate = DateTime.parse(e['date']);
      return eDate.isBefore(entryDate) && e[field] != null;
    }, orElse: () => <String, dynamic>{});

    if (previousEntry.isEmpty) return null;

    final previousValue = _parseDouble(previousEntry[field]);
    if (previousValue == null) return null;

    return currentValue - previousValue;
  }

  @override
  Widget build(BuildContext context) {
    const Color iosBlue = CupertinoColors.activeBlue;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        centerTitle: true,
        title: const Text(
          'Body Measurements',
          style: TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: Color(0xFF1C1C1E),
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshData,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              const SizedBox(height: 16),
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
                      'Cannot log measurements for future dates.',
                    );
                    return;
                  }

                  setState(() {
                    _selectedDate = date;
                  });
                  _checkForExistingEntry();
                },
              ),
              const SizedBox(height: 20),
              // Input Card
              Container(
                padding: const EdgeInsets.all(20),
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
                    const Text(
                      'Enter Measurements',
                      style: TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      thickness: 0.5,
                      color: Colors.black.withValues(alpha: 0.1),
                    ),
                    const SizedBox(height: 20),
                    // Waist
                    _MeasurementInputField(
                      label: 'Waist',
                      controller: _waistController,
                      unit: _currentUnit,
                    ),
                    const SizedBox(height: 20),
                    // Hips
                    _MeasurementInputField(
                      label: 'Hips',
                      controller: _hipsController,
                      unit: _currentUnit,
                    ),
                    const SizedBox(height: 20),
                    // Bust/Chest
                    _MeasurementInputField(
                      label: 'Bust/Chest',
                      controller: _bustController,
                      unit: _currentUnit,
                    ),
                    const SizedBox(height: 20),
                    // Upper Arms (Left & Right)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _MeasurementInputField(
                            label: 'Upper Arms (L)',
                            controller: _upperArmsLeftController,
                            unit: _currentUnit,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _MeasurementInputField(
                            label: 'Upper Arms (R)',
                            controller: _upperArmsRightController,
                            unit: _currentUnit,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    // Thighs (Left & Right)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _MeasurementInputField(
                            label: 'Thighs (L)',
                            controller: _thighsLeftController,
                            unit: _currentUnit,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _MeasurementInputField(
                            label: 'Thighs (R)',
                            controller: _thighsRightController,
                            unit: _currentUnit,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: CupertinoButton(
                        color: iosBlue,
                        borderRadius: BorderRadius.circular(12),
                        padding: EdgeInsets.zero,
                        onPressed: _isLoading ? null : _saveMeasurements,
                        child: _isLoading
                            ? const CupertinoActivityIndicator(
                                color: Colors.white,
                              )
                            : Text(
                                _editingEntry != null
                                    ? 'Update Measurements'
                                    : 'Save Measurements',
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
              const SizedBox(height: 24),
              // History Section
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Measurement History',
                    style: TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                      color: Color(0xFF1C1C1E),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(
                    height: 1,
                    thickness: 0.5,
                    color: Colors.black.withValues(alpha: 0.1),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
              if (_isLoadingHistory)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CupertinoActivityIndicator(),
                  ),
                )
              else if (_measurementHistory.isEmpty)
                Container(
                  padding: const EdgeInsets.all(40),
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
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          CupertinoIcons.square_list,
                          size: 48,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No measurements yet',
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 17,
                            fontWeight: FontWeight.w400,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Start tracking your progress!',
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ..._measurementHistory.map((entry) {
                  return _SwipeableMeasurementCard(
                    entry: entry,
                    unit: _currentUnit,
                    onEdit: () => _editEntry(entry),
                    onDelete: () => _deleteEntry(entry),
                    calculateTrend: _calculateTrend,
                  );
                }),
              const SizedBox(height: 24),
            ],
          ),
        ),
        ),
      ),
    );
  }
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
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
      child: DynamicDateStrip(
        primaryColor: primaryColor,
        initialDate: initialDate,
        wrapInCard: false,
        onDateChanged: (date) {
          // Prevent future dates
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final selectedDay = DateTime(date.year, date.month, date.day);

          if (selectedDay.isAfter(today)) {
            CustomDialogs.showErrorSnackBar(
              context,
              'Cannot log measurements for future dates.',
            );
            return;
          }

          onDateChanged(date);
        },
      ),
    );
  }
}

class _SwipeableMeasurementCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final double? Function(Map<String, dynamic>, String) calculateTrend;
  final MeasurementUnit unit;

  const _SwipeableMeasurementCard({
    required this.entry,
    required this.unit,
    required this.onEdit,
    required this.onDelete,
    required this.calculateTrend,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key('measurement_${entry['id']}'),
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
            title: const Text('Delete Measurement'),
            content: const Text(
              'Are you sure you want to delete this measurement? This action cannot be undone.',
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
        // onDelete is called from confirmDismiss, so we don't need to call it again
      },
      child: GestureDetector(
        onTap: onEdit,
        child: _MeasurementHistoryCard(
          entry: entry,
          unit: unit,
          calculateTrend: calculateTrend,
        ),
      ),
    );
  }
}

class _MeasurementInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final MeasurementUnit unit;

  const _MeasurementInputField({
    required this.label,
    required this.controller,
    required this.unit,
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
          ),
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 17,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.2,
              color: Color(0xFF1C1C1E),
            ),
            decoration: InputDecoration(
              hintText: '0.0 ${MeasurementUnits.getUnitString(unit)}',
              hintStyle: const TextStyle(
                fontFamily: '.SF Pro Text',
                color: Color(0xFF8E8E93),
              ),
              suffixText: MeasurementUnits.getUnitString(unit),
              suffixStyle: const TextStyle(
                fontFamily: '.SF Pro Text',
                color: Color(0xFF8E8E93),
                fontSize: 15,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MeasurementHistoryCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final double? Function(Map<String, dynamic>, String) calculateTrend;
  final MeasurementUnit unit;

  const _MeasurementHistoryCard({
    required this.entry,
    required this.calculateTrend,
    required this.unit,
  });

  String _formatDate(String dateStr) {
    final date = DateTime.parse(dateStr);
    return DateFormat('d MMM yyyy').format(date);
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

  Widget _buildMeasurementRow(String label, double? value, String field) {
    if (value == null) return const SizedBox.shrink();

    final trend = calculateTrend(entry, field);
    final displayValue = MeasurementUnits.convertForDisplay(value, unit);
    final displayTrend = trend != null
        ? MeasurementUnits.convertForDisplay(trend, unit)
        : null;
    final unitString = MeasurementUnits.getUnitString(unit);

    final trendWidget = displayTrend != null && displayTrend != 0
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                displayTrend > 0
                    ? CupertinoIcons.arrow_up
                    : CupertinoIcons.arrow_down,
                size: 12,
                color: displayTrend > 0
                    ? const Color(0xFFFF3B30)
                    : const Color(0xFF34C759),
              ),
              const SizedBox(width: 4),
              Text(
                '${displayTrend > 0 ? '+' : ''}${displayTrend.toStringAsFixed(1)} $unitString',
                style: TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: displayTrend > 0
                      ? const Color(0xFFFF3B30)
                      : const Color(0xFF34C759),
                ),
              ),
            ],
          )
        : const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label:',
            style: const TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: Color(0xFF6E6E73),
            ),
          ),
          Row(
            children: [
              Text(
                '${displayValue?.toStringAsFixed(1) ?? '--'} $unitString',
                style: const TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              if (trendWidget != const SizedBox.shrink()) ...[
                const SizedBox(width: 8),
                trendWidget,
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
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
              const Icon(
                CupertinoIcons.calendar,
                size: 16,
                color: Color(0xFF8E8E93),
              ),
              const SizedBox(width: 8),
              Text(
                _formatDate(entry['date']),
                style: const TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                  color: Color(0xFF1C1C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildMeasurementRow('Waist', _parseDouble(entry['waist']), 'waist'),
          _buildMeasurementRow('Hips', _parseDouble(entry['hips']), 'hips'),
          _buildMeasurementRow('Bust', _parseDouble(entry['chest']), 'chest'),
          _buildMeasurementRow('Upper Arm (L)', _parseDouble(entry['upper_arms_left']), 'upper_arms_left'),
          _buildMeasurementRow('Upper Arm (R)', _parseDouble(entry['upper_arms_right']), 'upper_arms_right'),
          _buildMeasurementRow('Thigh (L)', _parseDouble(entry['thighs_left']), 'thighs_left'),
          _buildMeasurementRow('Thigh (R)', _parseDouble(entry['thighs_right']), 'thighs_right'),
        ],
      ),
    );
  }
}
