import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/patient/more_features/body_measurements_log_page.dart';
import 'package:glucosewise_new/patient/more_features/weight_log_page.dart';
import 'package:glucosewise_new/patient/more_features/glucose_log_page.dart';
import 'package:glucosewise_new/utils/measurement_units.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';

class PatientProgressPage extends StatefulWidget {
  final Color primaryGreen;
  final Color textGrey;
  final VoidCallback? onBackToHome;
  final int? patientId;

  const PatientProgressPage({
    super.key,
    required this.primaryGreen,
    required this.textGrey,
    this.onBackToHome,
    this.patientId,
  });

  @override
  State<PatientProgressPage> createState() => _PatientProgressPageState();
}

enum ProgressRange { day, week, month, year, all }

class _PatientProgressPageState extends State<PatientProgressPage> {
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

  // Available filters - Day is useful for glucose (multiple readings per day)
  // but less useful for weight/body measurements (typically one entry per day)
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

  Map<ProgressRange, _ProgressSnapshot> _snapshots = {};
  bool _isLoading = true;
  MeasurementUnit _currentUnit = MeasurementUnit.cm;

  @override
  void initState() {
    super.initState();
    _anchorDate = _normalizedAnchor(DateTime.now(), _selectedRange);
    _initializeSnapshots();
    _loadUnit();
    _loadBodyMeasurements();
    _loadWeightData();
    _loadGlucoseData();
  }

  Future<void> _loadUnit() async {
    final unit = await MeasurementUnits.getUnit();
    setState(() {
      _currentUnit = unit;
    });
  }

  void _initializeSnapshots() {
    // Initialize with default data (weight, glucose, calories) but empty body measurements
    // Body measurements will be loaded from API
    final emptyBodyMeasurements = <String, _MeasurementData>{};

    _snapshots = {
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

  Future<void> _loadBodyMeasurements() async {
    if (widget.patientId == null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    // Don't show loading if we already have data (for refresh scenarios)
    if (_snapshots.isEmpty) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      // Calculate date ranges for each filter based on current anchor date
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

      // Fetch measurements for all ranges in parallel
      final results = await Future.wait([
        ApiService.getBodyMeasurements(widget.patientId!, dayStart, dayEnd),
        ApiService.getBodyMeasurements(widget.patientId!, weekStart, weekEnd),
        ApiService.getBodyMeasurements(widget.patientId!, monthStart, monthEnd),
        ApiService.getBodyMeasurements(widget.patientId!, yearStart, yearEnd),
        ApiService.getBodyMeasurements(widget.patientId!, allStart, allEnd),
      ]);

      final dayMeasurements = results[0];
      final weekMeasurements = results[1];
      final monthMeasurements = results[2];
      final yearMeasurements = results[3];
      final allMeasurements = results[4];

      // Update snapshots with real data
      if (mounted) {
        setState(() {
          _snapshots[ProgressRange.day] = _updateSnapshotWithMeasurements(
            _snapshots[ProgressRange.day]!,
            dayMeasurements,
          );
          _snapshots[ProgressRange.week] = _updateSnapshotWithMeasurements(
            _snapshots[ProgressRange.week]!,
            weekMeasurements,
          );
          _snapshots[ProgressRange.month] = _updateSnapshotWithMeasurements(
            _snapshots[ProgressRange.month]!,
            monthMeasurements,
          );
          _snapshots[ProgressRange.year] = _updateSnapshotWithMeasurements(
            _snapshots[ProgressRange.year]!,
            yearMeasurements,
          );
          _snapshots[ProgressRange.all] = _updateSnapshotWithMeasurements(
            _snapshots[ProgressRange.all]!,
            allMeasurements,
          );
          _isLoading = false;
        });
        // Debug: Print measurement counts
        debugPrint(
          'Body Measurements loaded - Week: ${weekMeasurements.length}, Month: ${monthMeasurements.length}, Year: ${yearMeasurements.length}, All: ${allMeasurements.length}',
        );
        if (weekMeasurements.isNotEmpty) {
          debugPrint('Sample week measurement: ${weekMeasurements.first}');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      debugPrint('Error loading body measurements: $e');
    }
  }

  Future<void> _loadWeightData() async {
    if (widget.patientId == null) {
      return;
    }

    try {
      // Calculate date ranges for each filter based on current anchor date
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

      // Fetch weight entries for all ranges in parallel
      final results = await Future.wait([
        ApiService.getWeightEntries(widget.patientId!, dayStart, dayEnd),
        ApiService.getWeightEntries(widget.patientId!, weekStart, weekEnd),
        ApiService.getWeightEntries(widget.patientId!, monthStart, monthEnd),
        ApiService.getWeightEntries(widget.patientId!, yearStart, yearEnd),
        ApiService.getWeightEntries(widget.patientId!, allStart, allEnd),
      ]);

      final dayWeights = results[0];
      final weekWeights = results[1];
      final monthWeights = results[2];
      final yearWeights = results[3];
      final allWeights = results[4];

      // Update snapshots with real weight data
      if (mounted) {
        setState(() {
          _snapshots[ProgressRange.day] = _updateSnapshotWithWeight(
            _snapshots[ProgressRange.day]!,
            dayWeights,
          );
          _snapshots[ProgressRange.week] = _updateSnapshotWithWeight(
            _snapshots[ProgressRange.week]!,
            weekWeights,
          );
          _snapshots[ProgressRange.month] = _updateSnapshotWithWeight(
            _snapshots[ProgressRange.month]!,
            monthWeights,
          );
          _snapshots[ProgressRange.year] = _updateSnapshotWithWeight(
            _snapshots[ProgressRange.year]!,
            yearWeights,
          );
          _snapshots[ProgressRange.all] = _updateSnapshotWithWeight(
            _snapshots[ProgressRange.all]!,
            allWeights,
          );
        });
      }
    } catch (e) {
      debugPrint('Error loading weight data: $e');
    }
  }

  Future<void> _refreshData() async {
    await Future.wait([
      _loadBodyMeasurements(),
      _loadWeightData(),
      _loadGlucoseData(),
    ]);
  }

  Future<void> _loadGlucoseData() async {
    if (widget.patientId == null) {
      return;
    }

    try {
      // Calculate date ranges for each filter based on current anchor date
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

      // Fetch glucose entries for all ranges in parallel
      final results = await Future.wait([
        ApiService.getGlucoseEntries(widget.patientId!, dayStart, dayEnd),
        ApiService.getGlucoseEntries(widget.patientId!, weekStart, weekEnd),
        ApiService.getGlucoseEntries(widget.patientId!, monthStart, monthEnd),
        ApiService.getGlucoseEntries(widget.patientId!, yearStart, yearEnd),
        ApiService.getGlucoseEntries(widget.patientId!, allStart, allEnd),
      ]);

      final dayGlucose = results[0];
      final weekGlucose = results[1];
      final monthGlucose = results[2];
      final yearGlucose = results[3];
      final allGlucose = results[4];

      // Update snapshots with real glucose data
      if (mounted) {
        setState(() {
          _snapshots[ProgressRange.day] = _updateSnapshotWithGlucose(
            _snapshots[ProgressRange.day]!,
            dayGlucose,
          );
          _snapshots[ProgressRange.week] = _updateSnapshotWithGlucose(
            _snapshots[ProgressRange.week]!,
            weekGlucose,
          );
          _snapshots[ProgressRange.month] = _updateSnapshotWithGlucose(
            _snapshots[ProgressRange.month]!,
            monthGlucose,
          );
          _snapshots[ProgressRange.year] = _updateSnapshotWithGlucose(
            _snapshots[ProgressRange.year]!,
            yearGlucose,
          );
          _snapshots[ProgressRange.all] = _updateSnapshotWithGlucose(
            _snapshots[ProgressRange.all]!,
            allGlucose,
          );
        });
      }
    } catch (e) {
      debugPrint('Error loading glucose data: $e');
    }
  }

  _ProgressSnapshot _updateSnapshotWithGlucose(
    _ProgressSnapshot original,
    List<Map<String, dynamic>> glucoseEntries,
  ) {
    if (glucoseEntries.isEmpty) {
      // Return snapshot with empty glucose data (not original with old data)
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

    // Sort by date ascending
    glucoseEntries.sort((a, b) {
      final dateA = DateTime.parse(a['date_time']);
      final dateB = DateTime.parse(b['date_time']);
      return dateA.compareTo(dateB);
    });

    // Extract glucose trend (list of glucose values)
    final List<double> glucoseTrend = glucoseEntries
        .map((e) => _parseDouble(e['glucose']))
        .where((g) => g != null)
        .cast<double>()
        .toList();

    // Calculate average glucose
    final avgGlucose = glucoseTrend.isNotEmpty
        ? (glucoseTrend.reduce((a, b) => a + b) / glucoseTrend.length).round()
        : 0;

    // Calculate glucose change (latest vs first in range)
    int glucoseChange = 0;
    if (glucoseTrend.length >= 2) {
      glucoseChange = (glucoseTrend.last - glucoseTrend.first).round();
    } else if (glucoseTrend.length == 1) {
      // If only one entry, no change
      glucoseChange = 0;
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

  _ProgressSnapshot _updateSnapshotWithWeight(
    _ProgressSnapshot original,
    List<Map<String, dynamic>> weightEntries,
  ) {
    if (weightEntries.isEmpty) {
      // Return snapshot with empty weight data (not original with old data)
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

    // Sort by date ascending
    weightEntries.sort((a, b) {
      final dateA = DateTime.parse(a['date']);
      final dateB = DateTime.parse(b['date']);
      return dateA.compareTo(dateB);
    });

    // Extract weight trend (list of weights)
    final List<double> weightTrend = weightEntries
        .map((e) => _parseDouble(e['weight']))
        .where((w) => w != null)
        .cast<double>()
        .toList();

    // Get latest weight
    final latestWeight = weightTrend.isNotEmpty ? weightTrend.last : 0.0;

    // Calculate weight change (latest vs first in range)
    double weightChange = 0;
    if (weightTrend.length >= 2) {
      weightChange = weightTrend.last - weightTrend.first;
    } else if (weightTrend.length == 1) {
      // If only one entry, no change
      weightChange = 0;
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

  // Helper to safely parse dynamic values to double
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

  _ProgressSnapshot _updateSnapshotWithMeasurements(
    _ProgressSnapshot original,
    List<Map<String, dynamic>> measurements,
  ) {
    // Convert measurements to the expected format
    final Map<String, _MeasurementData> bodyMeasurements = {};

    if (measurements.isEmpty) {
      // Return snapshot with empty measurements (no demo data)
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
        bodyMeasurements: bodyMeasurements, // Empty map
      );
    }

    // Sort by date ascending
    measurements.sort((a, b) {
      final dateA = DateTime.parse(a['date']);
      final dateB = DateTime.parse(b['date']);
      return dateA.compareTo(dateB);
    });

    // Process each body area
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
            final waistValue = _parseDouble(measurement['waist']);
            if (waistValue != null) {
              trendSingle.add(waistValue);
              latestValue = waistValue;
            }
            break;
          case 'hips':
            final hipsValue = _parseDouble(measurement['hips']);
            if (hipsValue != null) {
              trendSingle.add(hipsValue);
              latestValue = hipsValue;
            }
            break;
          case 'chest':
            final chestValue = _parseDouble(measurement['chest']);
            if (chestValue != null) {
              trendSingle.add(chestValue);
              latestValue = chestValue;
            }
            break;
          case 'upper_arms':
            final leftValue = _parseDouble(measurement['upper_arms_left']);
            if (leftValue != null) {
              trendLeft.add(leftValue);
              latestLeft = leftValue;
            }
            final rightValue = _parseDouble(measurement['upper_arms_right']);
            if (rightValue != null) {
              trendRight.add(rightValue);
              latestRight = rightValue;
            }
            break;
          case 'thighs':
            final leftValue = _parseDouble(measurement['thighs_left']);
            if (leftValue != null) {
              trendLeft.add(leftValue);
              latestLeft = leftValue;
            }
            final rightValue = _parseDouble(measurement['thighs_right']);
            if (rightValue != null) {
              trendRight.add(rightValue);
              latestRight = rightValue;
            }
            break;
        }
      }

      // Calculate delta (change from first to last)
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

      // Create measurement data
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _snapshots.isEmpty) {
      return Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF9FBFD), Color(0xFFF6FEFA), Color(0xFFFDFEFE)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: const Center(child: CupertinoActivityIndicator()),
      );
    }

    final snapshot =
        _snapshots[_selectedRange] ?? _snapshots[ProgressRange.week]!;
    final media = MediaQuery.of(context);
    final filters = _availableFilters;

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
        child: RefreshIndicator(
          onRefresh: _refreshData,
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
              _SegmentedControl(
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
                  _loadBodyMeasurements();
                  _loadWeightData();
                  _loadGlucoseData();
                },
              ),
              const SizedBox(height: 16),
              if (_selectedRange == ProgressRange.day ||
                  _selectedRange == ProgressRange.week)
                _DayWeekNavigator(
                  anchorDate: _anchorDate,
                  primaryColor: widget.primaryGreen,
                  onPrevious: () => _shiftAnchor(-1),
                  onNext: () => _shiftAnchor(1),
                  isDayFilter: _selectedRange == ProgressRange.day,
                  onDaySelected: (selected) {
                    setState(() {
                      _anchorDate = _normalizedAnchor(selected, _selectedRange);
                    });
                    if (_selectedRange == ProgressRange.day) {
                      // Only load glucose for Day filter
                      _loadGlucoseData();
                    } else {
                      // Load all data for Week filter
                      _loadBodyMeasurements();
                      _loadWeightData();
                      _loadGlucoseData();
                    }
                  },
                  onLabelTap: _openCalendar,
                )
              else
                _PeriodNavigator(
                  label: _buildDateLabel(),
                  onPrevious: _selectedRange == ProgressRange.all
                      ? null
                      : () => _shiftAnchor(-1),
                  onNext: _selectedRange == ProgressRange.all
                      ? null
                      : () => _shiftAnchor(1),
                  onLabelTap: _openCalendar,
                ),
              const SizedBox(height: 20),
              // Only show Weight and Body Measurements when NOT in Day filter
              if (_selectedRange != ProgressRange.day) ...[
                _StatCard(
                  title: 'Weight',
                  icon: CupertinoIcons.scope,
                  value: snapshot.weightTrend.isNotEmpty
                      ? '${snapshot.weight.toStringAsFixed(1)} kg'
                      : '-- kg',
                  delta: snapshot.weightChange,
                  deltaLabel: 'This Month',
                  deltaUnit: 'kg',
                  primaryGreen: widget.primaryGreen,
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
                              ),
                            ),
                          )
                        : _SparklineChart(
                            data: snapshot.weightTrend,
                            lineColor: widget.primaryGreen,
                            fillColor: widget.primaryGreen.withValues(alpha: 0.08),
                          ),
                  ),
                  onLogPressed: () => _logAction('weight'),
                ),
                const SizedBox(height: 12),
              ],
              _StatCard(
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
                primaryGreen: widget.primaryGreen,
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
                            ),
                          ),
                        )
                      : _SparklineChart(
                          data: snapshot.glucoseTrend
                              .map((e) => e.toDouble())
                              .toList(),
                          lineColor: widget.primaryGreen,
                          fillColor: widget.primaryGreen.withValues(alpha: 0.08),
                        ),
                ),
                onLogPressed: () => _logAction('glucose'),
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
                        _StatCard(
                          title: 'Body Measurements',
                          icon: CupertinoIcons.square_list,
                          value: _formattedBodyValue(measurement),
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
                          primaryGreen: widget.primaryGreen,
                          child: Column(
                            children: [
                              _SegmentedControl(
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
                                          ),
                                        ),
                                      )
                                    : hasSides
                                    ? _DualSparkline(
                                        leftLine: measurement?.trendLeft,
                                        rightLine: measurement?.trendRight,
                                        leftColor: widget.primaryGreen,
                                        rightColor: const Color(0xFF7C4DFF),
                                      )
                                    : _SparklineChart(
                                        data: chartData!,
                                        lineColor: widget.primaryGreen,
                                        fillColor: widget.primaryGreen
                                            .withValues(alpha: 0.08),
                                      ),
                              ),
                              if (measurement?.hasSides ?? false)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const _LegendDot(
                                        color: Color(0xFF0FD66F),
                                      ),
                                      const SizedBox(width: 6),
                                      const Text('Left'),
                                      const SizedBox(width: 16),
                                      const _LegendDot(
                                        color: Color(0xFF7C4DFF),
                                      ),
                                      const SizedBox(width: 6),
                                      const Text('Right'),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          onLogPressed: () async {
                            // Navigate to body measurements log page
                            if (widget.patientId != null) {
                              await Navigator.of(context).push(
                                SwipeablePageRoute.create(
                                  builder: (context) => BodyMeasurementsLogPage(
                                    patientId: widget.patientId!,
                                  ),
                                ),
                              );
                              // Refresh measurements after returning
                              if (mounted) {
                                _loadBodyMeasurements();
                                _loadWeightData();
                              }
                            } else {
                              _logAction('measurements');
                            }
                          },
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  void _logAction(String type) {
    debugPrint('Log $type tapped');
    if (type == 'weight' && widget.patientId != null) {
      Navigator.of(context)
          .push(
            SwipeablePageRoute.create(
              builder: (context) => WeightLogPage(patientId: widget.patientId),
            ),
          )
          .then((_) {
            // Refresh weight data after returning from weight log page
            if (mounted) {
              _loadWeightData();
            }
          });
    } else if (type == 'glucose' && widget.patientId != null) {
      Navigator.of(context)
          .push(
            SwipeablePageRoute.create(
              builder: (context) => GlucoseLogPage(patientId: widget.patientId),
            ),
          )
          .then((_) {
            // Refresh glucose data after returning from glucose log page
            if (mounted) {
              _loadGlucoseData();
            }
          });
    } else if (type == 'measurements' && widget.patientId != null) {
      Navigator.of(context)
          .push(
            SwipeablePageRoute.create(
              builder: (context) =>
                  BodyMeasurementsLogPage(patientId: widget.patientId),
            ),
          )
          .then((_) {
            // Refresh measurements after returning
            if (mounted) {
              _loadBodyMeasurements();
            }
          });
    }
  }

  Future<void> _openCalendar() async {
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
          _loadBodyMeasurements();
          _loadWeightData();
          _loadGlucoseData();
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
          _loadBodyMeasurements();
          _loadWeightData();
          _loadGlucoseData();
        }
        break;
      case ProgressRange.month:
        final month = await _showMonthPicker(_anchorDate);
        if (month != null) {
          setState(() {
            _anchorDate = _normalizedAnchor(month, ProgressRange.month);
          });
          _loadBodyMeasurements();
          _loadWeightData();
          _loadGlucoseData();
        }
        break;
      case ProgressRange.year:
        final year = await _showYearPicker(_anchorDate);
        if (year != null) {
          setState(() {
            _anchorDate = _normalizedAnchor(year, ProgressRange.year);
          });
          _loadBodyMeasurements();
          _loadWeightData();
          _loadGlucoseData();
        }
        break;
      case ProgressRange.all:
        break;
    }
  }

  void _shiftAnchor(int direction) {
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
      // Only load glucose for Day filter
      _loadGlucoseData();
    } else {
      // Load all data for other filters
      _loadBodyMeasurements();
      _loadWeightData();
      _loadGlucoseData();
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

  String _buildDateLabel() {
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

  String _formattedBodyValue(_MeasurementData? measurement) {
    if (measurement == null) return '--';

    if (measurement.hasSides) {
      // For items with sides, show "L: X in · R: Y in" format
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
      // For single values, show the value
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

  Future<DateTime?> _showMonthPicker(DateTime initial) async {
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
                            ? widget.primaryGreen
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

  Future<DateTime?> _showYearPicker(DateTime initial) async {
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

class _SegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool compact;
  final bool scrollable;

  const _SegmentedControl({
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
          child: InkWell(
            onTap: () => onChanged(index),
            borderRadius: BorderRadius.circular(30),
            child: Center(
              child: Text(
                labels[index],
                style: TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : const Color(0xFF1C1C1E),
                  fontSize: compact ? 13 : 15,
                  letterSpacing: -0.2,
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

class _PeriodNavigator extends StatelessWidget {
  final String label;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onLabelTap;

  const _PeriodNavigator({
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
          _ArrowButton(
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
              ),
            ),
          ),
          const SizedBox(width: 12),
          _ArrowButton(
            icon: CupertinoIcons.chevron_right,
            enabled: onNext != null,
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _ArrowButton({required this.icon, required this.enabled, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(16),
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

class _DateStripArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _DateStripArrowButton({required this.icon, required this.onTap});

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

/// Widget for displaying left/right measurements with unit conversion support.
/// Currently unused but kept for future UI implementations.
/// The `unit` parameter is required to ensure proper cm/inch conversion.
// ignore: unused_element
// Widget kept for potential future use
// ignore: unused_element
class _SideMeasurementChip extends StatelessWidget {
  final String label;
  final MeasurementUnit unit;

  const _SideMeasurementChip({required this.label, required this.unit});

  @override
  Widget build(BuildContext context) {
    final unitString = MeasurementUnits.getUnitString(unit);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF8C94A6),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '-- $unitString',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _DualSparkline extends StatelessWidget {
  final List<double>? leftLine;
  final List<double>? rightLine;
  final Color leftColor;
  final Color rightColor;

  const _DualSparkline({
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
      return _SparklineChart(
        data: [0],
        lineColor: leftColor,
        fillColor: leftColor.withValues(alpha: 0.08),
      );
    }
    final dataLeft = left.isNotEmpty ? left : right;
    final dataRight = right.isNotEmpty ? right : left;
    return CustomPaint(
      painter: _DualSparklinePainter(
        leftLine: dataLeft,
        rightLine: dataRight,
        leftColor: leftColor,
        rightColor: rightColor,
      ),
      child: Container(),
    );
  }
}

class _DualSparklinePainter extends CustomPainter {
  final List<double> leftLine;
  final List<double> rightLine;
  final Color leftColor;
  final Color rightColor;

  _DualSparklinePainter({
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

class _DayWeekNavigator extends StatelessWidget {
  final DateTime anchorDate;
  final Color primaryColor;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<DateTime>? onDaySelected;
  final VoidCallback? onLabelTap;
  final bool isDayFilter;

  const _DayWeekNavigator({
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
              _DateStripArrowButton(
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
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
              _DateStripArrowButton(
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
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.black
                                : const Color(0xFF9BA4B5),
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
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? primaryColor
                                    : Colors.black87,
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

class _StatCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String value;
  final Widget? customValue;
  final double? delta;
  final String deltaLabel;
  final String? deltaUnit;
  final Widget child;
  final Color primaryGreen;
  final VoidCallback onLogPressed;

  const _StatCard({
    required this.title,
    required this.icon,
    required this.value,
    this.customValue,
    required this.delta,
    required this.deltaLabel,
    this.deltaUnit,
    required this.child,
    required this.primaryGreen,
    required this.onLogPressed,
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
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onLogPressed,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF),
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x12000000),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    CupertinoIcons.add,
                    color: Colors.white,
                    size: 20,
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

class _SparklineChart extends StatelessWidget {
  final List<double> data;
  final Color lineColor;
  final Color fillColor;

  const _SparklineChart({
    required this.data,
    required this.lineColor,
    required this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SparklinePainter(
        data: data,
        lineColor: lineColor,
        fillColor: fillColor,
      ),
      child: Container(),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  const _LegendDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> data;
  final Color lineColor;
  final Color fillColor;

  _SparklinePainter({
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
