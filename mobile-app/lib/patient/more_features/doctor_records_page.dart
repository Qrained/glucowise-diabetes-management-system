import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/patient/more_features/add_doctor_record_page.dart';
import 'package:glucosewise_new/services/doctor_record_service.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';

class DoctorRecordsPage extends StatefulWidget {
  final int patientId;

  const DoctorRecordsPage({super.key, required this.patientId});

  @override
  State<DoctorRecordsPage> createState() => _DoctorRecordsPageState();
}

class _DoctorRecordsPageState extends State<DoctorRecordsPage> {
  static const Color iosBlue = CupertinoColors.activeBlue;

  List<_DoctorRecord> _records = [];
  bool _isLoading = true;
  String? _errorMessage;
  DateTime? _selectedMonth;

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await DoctorRecordService.getDoctorRecords(widget.patientId);
      setState(() {
        _records = data.map((item) => _DoctorRecord.fromJson(item)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshRecords() async {
    await _loadRecords();
  }

  void _showRecordOptions(_DoctorRecord record) {
    final formattedDate = DateFormat('d MMMM, yyyy').format(record.date);
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text('Record from $formattedDate'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(context).pop();
              _editRecord(record);
            },
            child: const Text('Edit Record'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(context).pop();
              _confirmAndDeleteRecord(record);
            },
            child: const Text('Delete Record'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  void _editRecord(_DoctorRecord record) async {
    final result = await Navigator.of(context).push(
      SwipeablePageRoute.create(
        builder: (context) => AddDoctorRecordPage(
          patientId: widget.patientId,
          editRecord: record.toJson(),
        ),
      ),
    );

    if (result == true) {
      _loadRecords();
    }
  }

  Future<bool> _confirmDelete(_DoctorRecord record) async {
    final formattedDate = DateFormat('d MMMM, yyyy').format(record.date);
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete Record'),
        content: Text(
          'Are you sure you want to delete the record from $formattedDate? This action cannot be undone.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _confirmAndDeleteRecord(_DoctorRecord record) async {
    final confirmed = await _confirmDelete(record);
    if (confirmed) {
      await _deleteRecord(record);
    }
  }

  Future<void> _deleteRecord(_DoctorRecord record) async {
    try {
      await DoctorRecordService.deleteDoctorRecord(widget.patientId, record.id);
      if (!mounted) return;
      CustomDialogs.showSuccessSnackBar(context, 'Record deleted');
      _loadRecords();
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(
        context,
        'Failed to delete record: ${e.toString().replaceAll('Exception: ', '')}',
      );
    }
  }

  List<_DoctorRecord> get _filteredRecords {
    if (_selectedMonth == null) return _records;
    return _records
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
                        child: Text('Cancel', style: TextStyle(color: iosBlue)),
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
                        child: Text(
                          'Done',
                          style: TextStyle(
                            color: iosBlue,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 90,
        leading: IOSBackButton(
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Records',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
        actions: [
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
      body: RefreshIndicator(
        onRefresh: _refreshRecords,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isLoading)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(40),
                  child: const Center(child: CircularProgressIndicator()),
                )
              else if (_errorMessage != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(
                            CupertinoIcons.xmark_circle_fill,
                            color: Color(0xFFFF3B30),
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Error',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1C1C1E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _errorMessage!,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: Color(0xFF6E6E73),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          onPressed: _loadRecords,
                          color: iosBlue,
                          borderRadius: BorderRadius.circular(12),
                          child: const Text(
                            'Retry',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_filteredRecords.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFE5E5EA),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    _selectedMonth == null
                        ? 'No records found. Tap + to add a new record.'
                        : 'No records for this month.',
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 15,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ..._filteredRecords.map(
                  (record) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Dismissible(
                      key: Key('record_${record.id}'),
                      direction: DismissDirection.horizontal,
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.endToStart) {
                          // Swipe left = Delete
                          return await _confirmDelete(record);
                        } else {
                          // Swipe right = Edit
                          _editRecord(record);
                          return false; // Don't dismiss, just navigate
                        }
                      },
                      onDismissed: (direction) {
                        if (direction == DismissDirection.endToStart) {
                          _deleteRecord(record);
                        }
                      },
                      // Swipe right background (Edit)
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 20),
                        decoration: BoxDecoration(
                          color: CupertinoColors.activeBlue,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          CupertinoIcons.pencil,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      // Swipe left background (Delete)
                      secondaryBackground: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: CupertinoColors.destructiveRed,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          CupertinoIcons.trash,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      child: GestureDetector(
                        onLongPress: () => _showRecordOptions(record),
                        child: _RecordCard(record: record, accent: iosBlue),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.of(context).push(
            SwipeablePageRoute.create(
              builder: (context) =>
                  AddDoctorRecordPage(patientId: widget.patientId),
            ),
          );

          if (result == true) {
            _loadRecords();
          }
        },
        backgroundColor: iosBlue,
        shape: const CircleBorder(),
        child: const Icon(CupertinoIcons.add, color: Colors.white),
      ),
    );
  }
}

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
    return Container(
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
            InkWell(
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
            InkWell(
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
                border: Border.all(color: const Color(0xFFE8E8ED), width: 0.5),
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
    );
  }

  Widget _buildFileDisplay(BuildContext context) {
    final filePath = widget.record.filePath!;
    final isImage =
        filePath.toLowerCase().endsWith('.jpg') ||
        filePath.toLowerCase().endsWith('.jpeg') ||
        filePath.toLowerCase().endsWith('.png');
    final isPdf = filePath.toLowerCase().endsWith('.pdf');
    final fileName = filePath.split('/').last;
    final isLocalFile =
        !filePath.startsWith('http://') && !filePath.startsWith('https://');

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
        onTap: () => _openFile(filePath),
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
            onTap: () => _showFullScreenImage(context, filePath, isLocalFile),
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
                child: isLocalFile
                    ? Image.file(
                        File(filePath),
                        width: double.infinity,
                        height: 180,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => buildErrorPlaceholder(),
                      )
                    : Image.network(
                        filePath,
                        width: double.infinity,
                        height: 180,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            width: double.infinity,
                            height: 180,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF5F5F7),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Center(
                              child: CupertinoActivityIndicator(),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) => buildErrorPlaceholder(),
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
            onTap: () => _openFile(filePath),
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
        InkWell(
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
                    color: iconColor.withOpacity(0.12),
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

  void _showFullScreenImage(
    BuildContext context,
    String filePath,
    bool isLocalFile,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Stack(
            children: [
              Center(
                child: isLocalFile
                    ? Image.file(File(filePath))
                    : Image.network(filePath),
              ),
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
      // Show loading message
      if (mounted) {
        CustomDialogs.showInfoSnackBar(
          context,
          'Downloading file...',
          duration: const Duration(seconds: 2),
        );
      }

      File fileToOpen;

      // Check if it's a network URL or local file
      if (filePath.startsWith('http://') || filePath.startsWith('https://')) {
        // It's a network URL - always download it first for better compatibility
        final uri = Uri.parse(filePath);

        // Download the file
        final response = await http
            .get(uri)
            .timeout(
              const Duration(seconds: 30),
              onTimeout: () {
                throw Exception('Download timeout');
              },
            );

        if (response.statusCode == 200) {
          // Get temporary directory
          final tempDir = await getTemporaryDirectory();
          final fileName = filePath.split('/').last;

          // Create a unique filename to avoid conflicts
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final localFile = File('${tempDir.path}/${timestamp}_$fileName');

          // Write the file
          await localFile.writeAsBytes(response.bodyBytes);
          fileToOpen = localFile;
        } else {
          throw Exception('Failed to download file: ${response.statusCode}');
        }
      } else {
        // It's a local file
        fileToOpen = File(filePath);
        if (!await fileToOpen.exists()) {
          throw Exception('File not found');
        }
      }

      // Update loading message
      if (mounted) {
        CustomDialogs.showInfoSnackBar(
          context,
          'Opening file...',
          duration: const Duration(seconds: 1),
        );
      }

      // Open the file using open_file package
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
}

//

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
    // Parse value and unit if not provided separately
    String mainValue = value;
    String? displayUnit = unit;

    if (displayUnit == null && value != 'N/A') {
      // Try to extract unit from value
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
          // Icon + Label row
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
          // Main value
          Text(
            mainValue,
            style: const TextStyle(
              fontSize: 24,
              color: Color(0xFF1C1C1E),
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          // Unit (if present)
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
    // Determine result color based on value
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
  // NEW: HbA1c measurements
  final double? hba1cNgsp;
  final int? hba1cIfcc;

  // NEW: Lipid profile
  final double? totalCholesterol;
  final double? hdlCholesterol;
  final double? ldlCholesterol;
  final double? triglycerides;

  // NEW: Kidney function
  final double? creatinine;
  final double? egfr;
  final double? urea;

  // NEW: Liver function
  final double? alt;
  final double? ast;
  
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
    this.glucoseMgDl,
    this.glucoseMmolL,
    // ADD THESE:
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
    // EXISTING:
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
      glucoseMgDl: json['blood_glucose_mg_dl'] as String?,
      glucoseMmolL: json['blood_glucose_mmol_l'] as String?,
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
      // EXISTING:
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

Map<String, dynamic> toJson() {
    return {
      'id': id,
      'visit_date': date.toIso8601String().split('T')[0],
      'blood_glucose_mg_dl': glucoseMgDl,
      'blood_glucose_mmol_l': glucoseMmolL,
      // ADD THESE:
      'hba1c_ngsp': hba1cNgsp,
      'hba1c_ifcc': hba1cIfcc,
      'total_cholesterol': totalCholesterol,
      'hdl_cholesterol': hdlCholesterol,
      'ldl_cholesterol': ldlCholesterol,
      'triglycerides': triglycerides,
      'creatinine': creatinine,
      'egfr': egfr,
      'urea': urea,
      'alt': alt,
      'ast': ast,
      // EXISTING:
      'blood_pressure': bloodPressure,
      'weight': weight,
      'urine_ketone': urineKetone,
      'urine_protein': urineProtein,
      'urine_glucose': urineGlucose,
      'notes': notes,
      'file_path': filePath,
      'medications': medications.map((m) => m.toJson()).toList(),
    };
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

  Map<String, dynamic> toJson() {
    return {
      'medication_name': name,
      'dosage': dosage,
      'frequency': frequency,
      'start_date': startDate,
      'notes': notes,
    };
  }
}
