import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/widgets/dynamic_date_strip.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';

class WeightLogPage extends StatefulWidget {
  final int? patientId;

  const WeightLogPage({super.key, this.patientId});

  @override
  State<WeightLogPage> createState() => _WeightLogPageState();
}

class _WeightLogPageState extends State<WeightLogPage> {
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  bool _isLoadingHistory = false;
  List<Map<String, dynamic>> _weightHistory = [];
  Map<String, dynamic>? _editingEntry;

  // Controller for weight input
  final TextEditingController _weightController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _checkForExistingEntry();
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _checkForExistingEntry() async {
    if (widget.patientId == null) return;

    try {
      // First check if entry exists for selected date
      final entries = await ApiService.getWeightEntries(
        widget.patientId!,
        _selectedDate,
        _selectedDate,
      );

      if (entries.isNotEmpty) {
        // Entry exists for this date - load it for editing
        final existingEntry = entries.first;
        setState(() {
          _editingEntry = existingEntry;
          _weightController.text = _formatForInput(
            _parseDouble(existingEntry['weight']),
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
      final entries = await ApiService.getWeightEntries(
        widget.patientId!,
        startDate,
        DateTime.now(),
      );

      if (mounted) {
        // Sort entries by date in descending order (newest first)
        entries.sort((a, b) {
          final aDate = DateTime.parse(a['date']);
          final bDate = DateTime.parse(b['date']);
          return bDate.compareTo(aDate);
        });
        
        setState(() {
          _weightHistory = entries;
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

  Future<void> _saveWeight() async {
    if (widget.patientId == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please sign in again to log weight.',
      );
      return;
    }

    // Validate weight is entered
    if (_weightController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter your weight.');
      return;
    }

    final weightValue = double.tryParse(_weightController.text.trim());
    if (weightValue == null || weightValue <= 0) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a valid weight value.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Check if entry already exists for this date (one-day-only rule)
      final existingEntries = await ApiService.getWeightEntries(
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
        await ApiService.updateWeightEntry(
          patientId: widget.patientId!,
          weightId: _editingEntry!['id'],
          date: _selectedDate,
          weight: weightValue,
        );
      } else {
        // Create new entry
        await ApiService.addWeightEntry(
          patientId: widget.patientId!,
          date: _selectedDate,
          weight: weightValue,
        );
      }

      if (mounted) {
        final wasEditing = _editingEntry != null;
        CustomDialogs.showInfoSnackBar(
          context,
          wasEditing
              ? 'Weight updated successfully!'
              : 'Weight saved successfully!',
        );

        if (wasEditing) {
          // Stay in edit mode - reload the updated entry to refresh the form
          await _loadHistory();
          // Reload the entry to get the latest data
          final updatedEntries = await ApiService.getWeightEntries(
            widget.patientId!,
            _selectedDate,
            _selectedDate,
          );
          if (updatedEntries.isNotEmpty) {
            final updatedEntry = updatedEntries.first;
            setState(() {
              _editingEntry = updatedEntry;
              _weightController.text = _formatForInput(
                _parseDouble(updatedEntry['weight']),
              );
            });
          }
        } else {
          // New entry - reload it to show in edit mode
          await _loadHistory();
          // Reload the entry to get the latest data
          final updatedEntries = await ApiService.getWeightEntries(
            widget.patientId!,
            _selectedDate,
            _selectedDate,
          );
          if (updatedEntries.isNotEmpty) {
            final updatedEntry = updatedEntries.first;
            setState(() {
              _editingEntry = updatedEntry;
              _weightController.text = _formatForInput(
                _parseDouble(updatedEntry['weight']),
              );
            });
          } else {
            // Fallback: clear form if entry not found
            _clearForm();
          }
        }
        // Stay on the page - user can continue logging or navigate back manually
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to save weight: ${e.toString()}',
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
      _weightController.clear();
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
    return value.toStringAsFixed(1);
  }

  void _editEntry(Map<String, dynamic> entry) {
    setState(() {
      _editingEntry = entry;
      _selectedDate = DateTime.parse(entry['date']);
      _weightController.text = _formatForInput(_parseDouble(entry['weight']));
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

    try {
      await ApiService.deleteWeightEntry(widget.patientId!, entry['id']);

      if (mounted) {
        CustomDialogs.showInfoSnackBar(
          context,
          'Weight entry deleted successfully!',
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
          'Failed to delete weight: ${e.toString()}',
        );
      }
    }
  }

  double? _calculateTrend(Map<String, dynamic> entry) {
    if (_weightHistory.isEmpty) return null;

    final entryDate = DateTime.parse(entry['date']);
    final currentValue = _parseDouble(entry['weight']);
    if (currentValue == null) return null;

    // Find previous entry
    final previousEntry = _weightHistory.firstWhere((e) {
      final eDate = DateTime.parse(e['date']);
      return eDate.isBefore(entryDate);
    }, orElse: () => <String, dynamic>{});

    if (previousEntry.isEmpty) return null;

    final previousValue = _parseDouble(previousEntry['weight']);
    if (previousValue == null) return null;

    return currentValue - previousValue;
  }
  Map<String, double>? _calculateBMITrend(Map<String, dynamic> entry) {
    if (_weightHistory.isEmpty) return null;

    final entryDate = DateTime.parse(entry['date']);
    final currentWeight = _parseDouble(entry['weight']);
    final height = _parseDouble(entry['height']);
    
    if (currentWeight == null || height == null || height <= 0) return null;

    // Calculate current BMI
    final heightInMeters = height / 100;
    final currentBMI = currentWeight / (heightInMeters * heightInMeters);

    // Find previous entry
    final previousEntry = _weightHistory.firstWhere((e) {
      final eDate = DateTime.parse(e['date']);
      return eDate.isBefore(entryDate);
    }, orElse: () => <String, dynamic>{});

    if (previousEntry.isEmpty) return null;

    final previousWeight = _parseDouble(previousEntry['weight']);
    final previousHeight = _parseDouble(previousEntry['height']);
    
    if (previousWeight == null || previousHeight == null || previousHeight <= 0) {
      return null;
    }

    // Calculate previous BMI
    final previousHeightInMeters = previousHeight / 100;
    final previousBMI = previousWeight / (previousHeightInMeters * previousHeightInMeters);

    return {
      'current': currentBMI,
      'change': currentBMI - previousBMI,
    };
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
        title: const Text(
          'Log Weight',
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
                  setState(() {
                    _selectedDate = date;
                  });
                  _checkForExistingEntry();
                },
              ),
              const SizedBox(height: 26),

              // Enter Weight Section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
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
                        'Enter Weight',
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
                      _WeightInputField(
                        label: 'Weight',
                        controller: _weightController,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: CupertinoButton(
                          color: iosBlue,
                          borderRadius: BorderRadius.circular(12),
                          padding: EdgeInsets.zero,
                          onPressed: _isLoading ? null : _saveWeight,
                          child: _isLoading
                              ? const CupertinoActivityIndicator(
                                  color: Colors.white,
                                )
                              : Text(
                                  _editingEntry != null
                                      ? 'Update Weight'
                                      : 'Save Weight',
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

              // Weight History Section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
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
                        'Weight History',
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
                      else if (_weightHistory.isEmpty)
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
                                  CupertinoIcons.scope,
                                  size: 48,
                                  color: CupertinoColors.placeholderText
                                      .withValues(alpha: 0.4),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No weight entries yet',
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
                        ..._weightHistory.map((entry) {
                          return _SwipeableWeightCard(
                            entry: entry,
                            onEdit: () => _editEntry(entry),
                            onDelete: () => _deleteEntry(entry),
                            calculateTrend: _calculateTrend,
                            calculateBMITrend: _calculateBMITrend,);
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
              color: Colors.black.withValues(alpha: 0.04),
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

class _WeightInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _WeightInputField({required this.label, required this.controller});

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
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            placeholder: 'Enter weight in kg',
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
        const SizedBox(height: 6),
        Text(
          'kg',
          style: TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: CupertinoColors.placeholderText,
            letterSpacing: -0.1,
          ),
        ),
      ],
    );
  }
}

class _SwipeableWeightCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final double? Function(Map<String, dynamic>) calculateTrend;
  final Map<String, double>? Function(Map<String, dynamic>) calculateBMITrend;
  const _SwipeableWeightCard({
    required this.entry,
    required this.onEdit,
    required this.onDelete,
    required this.calculateTrend,
    required this.calculateBMITrend,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key('weight_${entry['id']}'),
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
            title: const Text('Delete Weight Entry'),
            content: const Text(
              'Are you sure you want to delete this weight entry? This action cannot be undone.',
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
        child: _WeightHistoryCard(entry: entry, calculateTrend: calculateTrend, calculateBMITrend: calculateBMITrend),
      ),
    );
  }
}

class _WeightHistoryCard extends StatelessWidget {
  final Map<String, dynamic> entry;
  final double? Function(Map<String, dynamic>) calculateTrend;
  final Map<String, double>? Function(Map<String, dynamic>) calculateBMITrend;
  const _WeightHistoryCard({required this.entry, required this.calculateTrend, required this.calculateBMITrend});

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

  double? _calculateBMI(double? weight, double? height) {
    if (weight == null || height == null || height <= 0) return null;
    // BMI = weight(kg) / (height(m))^2
    final heightInMeters = height / 100;
    return weight / (heightInMeters * heightInMeters);
  }

  String _getBMICategory(double bmi) {
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25) return 'Normal';
    if (bmi < 30) return 'Overweight';
    return 'Obese';
  }

  Color _getBMIColor(double bmi) {
    if (bmi < 18.5) return const Color(0xFFFF9500);
    if (bmi < 25) return const Color(0xFF34C759);
    if (bmi < 30) return const Color(0xFFFF9500);
    return const Color(0xFFFF3B30);
  }

  @override
  Widget build(BuildContext context) {
    final weight = _parseDouble(entry['weight']);
    final height = _parseDouble(entry['height']);
    final trend = calculateTrend(entry);
    final bmi = _calculateBMI(weight, height);
    final bmiTrend = calculateBMITrend(entry);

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              Row(
                children: [
                  if (trend != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: (trend >= 0
                                ? const Color(0xFFFF3B30)
                                : const Color(0xFF34C759))
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            trend >= 0
                                ? CupertinoIcons.arrow_up
                                : CupertinoIcons.arrow_down,
                            size: 12,
                            color: trend >= 0
                                ? const Color(0xFFFF3B30)
                                : const Color(0xFF34C759),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${trend.abs().toStringAsFixed(1)} kg',
                            style: TextStyle(
                              fontFamily: '.SF Pro Text',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: trend >= 0
                                  ? const Color(0xFFFF3B30)
                                  : const Color(0xFF34C759),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Text(
                    weight != null ? '${weight.toStringAsFixed(1)} kg' : '--',
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: Color(0xFF1C1C1E),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (bmi != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _getBMIColor(bmi).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        CupertinoIcons.chart_bar_alt_fill,
                        size: 16,
                        color: _getBMIColor(bmi),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'BMI: ${bmi.toStringAsFixed(1)}',
                        style: TextStyle(
                          fontFamily: '.SF Pro Text',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _getBMIColor(bmi),
                        ),
                      ),
                      if (bmiTrend != null && bmiTrend['change'] != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (bmiTrend['change']! >= 0
                                    ? const Color(0xFFFF3B30)
                                    : const Color(0xFF34C759))
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                bmiTrend['change']! >= 0
                                    ? CupertinoIcons.arrow_up
                                    : CupertinoIcons.arrow_down,
                                size: 10,
                                color: bmiTrend['change']! >= 0
                                    ? const Color(0xFFFF3B30)
                                    : const Color(0xFF34C759),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                bmiTrend['change']!.abs().toStringAsFixed(1),
                                style: TextStyle(
                                  fontFamily: '.SF Pro Text',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: bmiTrend['change']! >= 0
                                      ? const Color(0xFFFF3B30)
                                      : const Color(0xFF34C759),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                  ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getBMIColor(bmi).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _getBMICategory(bmi),
                      style: TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _getBMIColor(bmi),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
