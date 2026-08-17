import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/doctor_record_service.dart';
import 'package:glucosewise_new/services/medical_records_import_service.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

// ============================================================================
// ADD THIS CODE TO add_doctor_record_page.dart
// ============================================================================

// STEP 1: Add this helper class BEFORE the _AddDoctorRecordPageState class

class ReferenceRangeIndicator extends StatelessWidget {
  final String? value;
  final String testType;
  final String unit;

  const ReferenceRangeIndicator({
    super.key,
    required this.value,
    required this.testType,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) {
      return const SizedBox.shrink();
    }

    final numValue = double.tryParse(value!);
    if (numValue == null) {
      return const SizedBox.shrink();
    }

    final rangeInfo = _getRangeInfo(numValue, testType);

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: rangeInfo.color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: rangeInfo.color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        children: [
          Icon(rangeInfo.icon, size: 16, color: rangeInfo.color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rangeInfo.status,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: rangeInfo.color,
                  ),
                ),
                Text(
                  rangeInfo.range,
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  _RangeInfo _getRangeInfo(double value, String type) {
    switch (type) {
      case 'hba1c_ngsp':
        if (value < 5.7) {
          return _RangeInfo(
            status: 'Normal',
            range: 'Target: < 5.7%',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else if (value < 6.5) {
          return _RangeInfo(
            status: 'Prediabetes',
            range: 'Range: 5.7-6.4%',
            color: Colors.orange,
            icon: Icons.warning,
          );
        } else {
          return _RangeInfo(
            status: 'Diabetes',
            range: 'Value: ≥ 6.5%',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'hba1c_ifcc':
        if (value < 39) {
          return _RangeInfo(
            status: 'Normal',
            range: 'Target: < 39 mmol/mol',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else if (value < 47) {
          return _RangeInfo(
            status: 'Prediabetes',
            range: 'Range: 39-46 mmol/mol',
            color: Colors.orange,
            icon: Icons.warning,
          );
        } else {
          return _RangeInfo(
            status: 'Diabetes',
            range: 'Value: ≥ 47 mmol/mol',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'total_cholesterol':
        if (value < 5.2) {
          return _RangeInfo(
            status: 'Optimal',
            range: 'Target: < 5.2 mmol/L',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else if (value < 6.2) {
          return _RangeInfo(
            status: 'Borderline High',
            range: 'Range: 5.2-6.2 mmol/L',
            color: Colors.orange,
            icon: Icons.warning,
          );
        } else {
          return _RangeInfo(
            status: 'High',
            range: 'Value: ≥ 6.2 mmol/L',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'hdl_cholesterol':
        if (value >= 1.0) {
          // Using men's threshold (1.0), women is 1.3
          return _RangeInfo(
            status: 'Good',
            range: 'Target: ≥ 1.0 mmol/L (M), ≥ 1.3 (F)',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else {
          return _RangeInfo(
            status: 'Low',
            range: 'Below target',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'ldl_cholesterol':
        if (value < 2.6) {
          return _RangeInfo(
            status: 'Optimal',
            range: 'Target: < 2.6 mmol/L',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else if (value < 3.4) {
          return _RangeInfo(
            status: 'Borderline High',
            range: 'Range: 2.6-3.4 mmol/L',
            color: Colors.orange,
            icon: Icons.warning,
          );
        } else {
          return _RangeInfo(
            status: 'High',
            range: 'Value: ≥ 3.4 mmol/L',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'triglycerides':
        if (value < 1.7) {
          return _RangeInfo(
            status: 'Normal',
            range: 'Target: < 1.7 mmol/L',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else if (value < 2.2) {
          return _RangeInfo(
            status: 'Borderline High',
            range: 'Range: 1.7-2.2 mmol/L',
            color: Colors.orange,
            icon: Icons.warning,
          );
        } else {
          return _RangeInfo(
            status: 'High',
            range: 'Value: ≥ 2.2 mmol/L',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'creatinine':
        if (value >= 60 && value <= 110) {
          return _RangeInfo(
            status: 'Normal',
            range: 'Range: 60-110 μmol/L',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else {
          return _RangeInfo(
            status: 'Abnormal',
            range: 'Normal: 60-110 μmol/L',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'egfr':
        if (value >= 90) {
          return _RangeInfo(
            status: 'Normal',
            range: 'Target: ≥ 90 mL/min/1.73m²',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else if (value >= 60) {
          return _RangeInfo(
            status: 'Mild Reduction',
            range: 'Range: 60-89 mL/min/1.73m²',
            color: Colors.orange,
            icon: Icons.warning,
          );
        } else if (value >= 30) {
          return _RangeInfo(
            status: 'Moderate Reduction',
            range: 'Range: 30-59 mL/min/1.73m²',
            color: Colors.deepOrange,
            icon: Icons.warning,
          );
        } else {
          return _RangeInfo(
            status: 'Severe Reduction',
            range: 'Value: < 30 mL/min/1.73m²',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'urea':
        if (value >= 2.5 && value <= 7.1) {
          return _RangeInfo(
            status: 'Normal',
            range: 'Range: 2.5-7.1 mmol/L',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else {
          return _RangeInfo(
            status: 'Abnormal',
            range: 'Normal: 2.5-7.1 mmol/L',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      case 'alt':
      case 'ast':
        if (value < 40) {
          return _RangeInfo(
            status: 'Normal',
            range: 'Target: < 40 U/L',
            color: Colors.green,
            icon: Icons.check_circle,
          );
        } else {
          return _RangeInfo(
            status: 'Elevated',
            range: 'Normal: < 40 U/L',
            color: Colors.red,
            icon: Icons.error,
          );
        }

      default:
        return _RangeInfo(
          status: 'Unknown',
          range: '',
          color: Colors.grey,
          icon: Icons.info,
        );
    }
  }
}

class _RangeInfo {
  final String status;
  final String range;
  final Color color;
  final IconData icon;

  _RangeInfo({
    required this.status,
    required this.range,
    required this.color,
    required this.icon,
  });
}

class AddDoctorRecordPage extends StatefulWidget {
  final int patientId;
  final Map<String, dynamic>? editRecord;

  const AddDoctorRecordPage({
    super.key,
    required this.patientId,
    this.editRecord,
  });

  bool get isEditMode => editRecord != null;

  @override
  State<AddDoctorRecordPage> createState() => _AddDoctorRecordPageState();
}

class _AddDoctorRecordPageState extends State<AddDoctorRecordPage> {
  static const Color iosBlue = CupertinoColors.activeBlue;
  static const Color lightBg = Colors.white;
  static const String _clearSelectionValue = '__CLEAR_SELECTION__';

  // Glucose Controllers
  final TextEditingController _bloodGlucoseMgController = TextEditingController();
  final TextEditingController _bloodGlucoseMmolController = TextEditingController();
  
  // HbA1c Controllers
  final TextEditingController _hba1cNgspController = TextEditingController();
  final TextEditingController _hba1cIfccController = TextEditingController();
  
  // Lipid Profile Controllers
  final TextEditingController _totalCholesterolController = TextEditingController();
  final TextEditingController _hdlCholesterolController = TextEditingController();
  final TextEditingController _ldlCholesterolController = TextEditingController();
  final TextEditingController _triglyceridesController = TextEditingController();
  
  // Kidney Function Controllers
  final TextEditingController _creatinineController = TextEditingController();
  final TextEditingController _egfrController = TextEditingController();
  final TextEditingController _ureaController = TextEditingController();
  
  // Liver Function Controllers
  final TextEditingController _altController = TextEditingController();
  final TextEditingController _astController = TextEditingController();
  
  // Other Controllers
  final TextEditingController _bloodPressureController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String? _urineKetoneValue;
  String? _urineProteinValue;
  String? _urineGlucoseValue;
  final List<_MedicationFormEntry> _medicationEntries = [];

  static const List<String> _ketoneOptions = [
    'Normal',
    'Trace',
    'Moderate',
    'High',
  ];
  static const List<String> _proteinOptions = [
    'Negative',
    'Trace',
    '1+',
    '2+',
    '3+',
    '4+',
  ];
  static const List<String> _glucoseOptions = [
    'Negative',
    'Trace',
    '1+',
    '2+',
    '3+',
    '4+',
  ];
  static const List<String> _frequencyOptions = [
    'Once daily',
    'Twice daily',
    'Three times daily',
    'Every other day',
    'Weekly',
    'As needed',
  ];

  DateTime? _visitDate;
  File? _uploadedFile;
  String? _uploadedFileName;
  bool _isSaving = false;
  
  // Medical extraction state
  bool _isExtracting = false;

  @override
  void initState() {
    super.initState();
    if (widget.isEditMode) {
      _populateEditData();
    } else {
      _medicationEntries.add(_MedicationFormEntry());
    }
// ADD THESE LINES HERE ⬇️⬇️⬇️
    _hba1cNgspController.addListener(() => setState(() {}));
    _hba1cIfccController.addListener(() => setState(() {}));
    _totalCholesterolController.addListener(() => setState(() {}));
    _hdlCholesterolController.addListener(() => setState(() {}));
    _ldlCholesterolController.addListener(() => setState(() {}));
    _triglyceridesController.addListener(() => setState(() {}));
    _creatinineController.addListener(() => setState(() {}));
    _egfrController.addListener(() => setState(() {}));
    _ureaController.addListener(() => setState(() {}));
    _altController.addListener(() => setState(() {}));
    _astController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _bloodGlucoseMgController.dispose();
    _bloodGlucoseMmolController.dispose();
    _hba1cNgspController.dispose();
    _hba1cIfccController.dispose();
    _totalCholesterolController.dispose();
    _hdlCholesterolController.dispose();
    _ldlCholesterolController.dispose();
    _triglyceridesController.dispose();
    _creatinineController.dispose();
    _egfrController.dispose();
    _ureaController.dispose();
    _altController.dispose();
    _astController.dispose();
    _bloodPressureController.dispose();
    _weightController.dispose();
    _notesController.dispose();
    for (final entry in _medicationEntries) {
      entry.dispose();
    }
    super.dispose();
  }

  void _populateEditData() {
    final record = widget.editRecord!;

    // Parse visit date
    final visitDateStr = record['visit_date'] as String?;
    if (visitDateStr != null) {
      _visitDate = DateTime.tryParse(visitDateStr);
    }

    // Populate glucose fields
    _bloodGlucoseMgController.text = record['blood_glucose_mg_dl']?.toString() ?? '';
    _bloodGlucoseMmolController.text = record['blood_glucose_mmol_l']?.toString() ?? '';
    
    // Populate HbA1c fields
    _hba1cNgspController.text = record['hba1c_ngsp']?.toString() ?? '';
    _hba1cIfccController.text = record['hba1c_ifcc']?.toString() ?? '';
    
    // Populate lipid profile
    _totalCholesterolController.text = record['total_cholesterol']?.toString() ?? '';
    _hdlCholesterolController.text = record['hdl_cholesterol']?.toString() ?? '';
    _ldlCholesterolController.text = record['ldl_cholesterol']?.toString() ?? '';
    _triglyceridesController.text = record['triglycerides']?.toString() ?? '';
    
    // Populate kidney function
    _creatinineController.text = record['creatinine']?.toString() ?? '';
    _egfrController.text = record['egfr']?.toString() ?? '';
    _ureaController.text = record['urea']?.toString() ?? '';
    
    // Populate liver function
    _altController.text = record['alt']?.toString() ?? '';
    _astController.text = record['ast']?.toString() ?? '';
    
    // Populate other fields
    _bloodPressureController.text = record['blood_pressure']?.toString() ?? '';
    _weightController.text = record['weight']?.toString() ?? '';
    _notesController.text = record['notes']?.toString() ?? '';

    // Populate urine test values
    _urineKetoneValue = record['urine_ketone'];
    _urineProteinValue = record['urine_protein'];
    _urineGlucoseValue = record['urine_glucose'];

    // Populate medications
    final medications = record['medications'] as List?;
    if (medications != null && medications.isNotEmpty) {
      for (final med in medications) {
        final entry = _MedicationFormEntry();
        entry.nameController.text = med['medication_name'] ?? '';
        entry.dosageController.text = med['dosage'] ?? '';
        entry.frequency = med['frequency'];
        entry.notesController.text = med['notes'] ?? '';
        final startDateStr = med['start_date'] as String?;
        if (startDateStr != null) {
          entry.startDate = DateTime.tryParse(startDateStr);
        }
        _medicationEntries.add(entry);
      }
    }

    // Ensure at least one medication entry
    if (_medicationEntries.isEmpty) {
      _medicationEntries.add(_MedicationFormEntry());
    }
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime now = DateTime.now();
    final initial = _visitDate ?? now;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => _CupertinoPickerSheet(
        initialDate: initial,
        minimumDate: DateTime(now.year - 10),
        maximumDate: now,
        onDateSelected: (date) {
          setState(() {
            _visitDate = date;
          });
        },
      ),
    );
  }

  Future<void> _pickMedicationStartDate(int index) async {
    final DateTime now = DateTime.now();
    final current = _medicationEntries[index].startDate ?? now;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => _CupertinoPickerSheet(
        initialDate: current.isAfter(now) ? now : current,
        minimumDate: DateTime(now.year - 5),
        maximumDate: now.add(const Duration(days: 365)),
        onDateSelected: (date) {
          setState(() {
            _medicationEntries[index].startDate = date;
          });
        },
      ),
    );
  }

  void _addMedicationEntry() {
    setState(() {
      _medicationEntries.add(_MedicationFormEntry());
    });
  }

  void _removeMedicationEntry(int index) {
    if (_medicationEntries.length <= 1) return;
    setState(() {
      final entry = _medicationEntries.removeAt(index);
      entry.dispose();
    });
  }

  List<Map<String, dynamic>> _collectMedications() {
    final List<Map<String, dynamic>> meds = [];
    for (final entry in _medicationEntries) {
      final name = entry.nameController.text.trim();
      final dosage = entry.dosageController.text.trim();
      final notes = entry.notesController.text.trim();
      final frequency = entry.frequency;
      final startDate = entry.startDate;

      final hasData =
          name.isNotEmpty ||
          dosage.isNotEmpty ||
          notes.isNotEmpty ||
          frequency != null ||
          startDate != null;

      if (!hasData) continue;

      meds.add({
        'medication_name': name.isEmpty ? null : name,
        'dosage': dosage.isEmpty ? null : dosage,
        'frequency': frequency,
        'start_date': startDate != null
            ? DateFormat('yyyy-MM-dd').format(startDate)
            : null,
        'notes': notes.isEmpty ? null : notes,
      });
    }
    return meds;
  }

  Map<String, dynamic> _collectBloodTestData() {
    return {
      // Glucose measurements
      'blood_glucose_mg_dl': _bloodGlucoseMgController.text.trim().isEmpty 
          ? null : _bloodGlucoseMgController.text.trim(),
      'blood_glucose_mmol_l': _bloodGlucoseMmolController.text.trim().isEmpty 
          ? null : _bloodGlucoseMmolController.text.trim(),
      
      // HbA1c measurements
      'hba1c_ngsp': _hba1cNgspController.text.trim().isEmpty 
          ? null : _hba1cNgspController.text.trim(),
      'hba1c_ifcc': _hba1cIfccController.text.trim().isEmpty 
          ? null : _hba1cIfccController.text.trim(),
      
      // Lipid profile
      'total_cholesterol': _totalCholesterolController.text.trim().isEmpty 
          ? null : _totalCholesterolController.text.trim(),
      'hdl_cholesterol': _hdlCholesterolController.text.trim().isEmpty 
          ? null : _hdlCholesterolController.text.trim(),
      'ldl_cholesterol': _ldlCholesterolController.text.trim().isEmpty 
          ? null : _ldlCholesterolController.text.trim(),
      'triglycerides': _triglyceridesController.text.trim().isEmpty 
          ? null : _triglyceridesController.text.trim(),
      
      // Kidney function
      'creatinine': _creatinineController.text.trim().isEmpty 
          ? null : _creatinineController.text.trim(),
      'egfr': _egfrController.text.trim().isEmpty 
          ? null : _egfrController.text.trim(),
      'urea': _ureaController.text.trim().isEmpty 
          ? null : _ureaController.text.trim(),
      
      // Liver function
      'alt': _altController.text.trim().isEmpty 
          ? null : _altController.text.trim(),
      'ast': _astController.text.trim().isEmpty 
          ? null : _astController.text.trim(),
      
      // Other measurements
      'blood_pressure': _bloodPressureController.text.trim().isEmpty 
          ? null : _bloodPressureController.text.trim(),
      'weight': _weightController.text.trim().isEmpty 
          ? null : _weightController.text.trim(),
      
      // Urine tests
      'urine_ketone': _urineKetoneValue,
      'urine_protein': _urineProteinValue,
      'urine_glucose': _urineGlucoseValue,
      
      // Notes
      'notes': _notesController.text.trim().isEmpty 
          ? null : _notesController.text.trim(),
    };
  }

  Future<void> _uploadAndExtractBloodTest() async {
    // Show choice: Camera or PDF
    final choice = await showCupertinoDialog<String>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Upload Blood Test'),
        content: const Text(
          'Choose upload method:\n\n'
          '📸 Camera: Take photo of document\n'
          '   • Quick for single page reports\n\n'
          '📄 PDF: Upload PDF file\n'
          '   • Works with digital & scanned PDFs\n'
          '   • Processes all pages automatically\n'
          '   • May take 5-10 seconds for scanned PDFs',
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('📸 Take Photo'),
            onPressed: () => Navigator.pop(context, 'camera'),
          ),
          CupertinoDialogAction(
            child: const Text('📄 Pick PDF'),
            onPressed: () => Navigator.pop(context, 'pdf'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );

    if (choice == null) return;

    setState(() {
      _isExtracting = true;
    });

    try {
      File? file;
      Map<String, dynamic>? extractedData;

      if (choice == 'camera') {
        // Take photo
        final ImagePicker picker = ImagePicker();
        final XFile? photo = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 100,
        );
        
        if (photo != null) {
          file = File(photo.path);
          // Extract from image (OCR)
          extractedData = await MedicalRecordsImportService.extractFromImage(file);
        }
      } else if (choice == 'pdf') {
        // Pick PDF
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        );
        
        if (result != null && result.files.single.path != null) {
          file = File(result.files.single.path!);
          // Extract from PDF
          extractedData = await MedicalRecordsImportService.extractFromPdf(file);
        }
      }

      if (file != null && extractedData != null && mounted) {
        // Show preview dialog
        final confirmed = await _showExtractedDataPreview(extractedData);
        
        if (confirmed == true) {
          setState(() {
            _uploadedFile = file;
            _uploadedFileName = file!.path.split(Platform.pathSeparator).last;
          });
          
          // Auto-fill form fields
          _autoFillFromExtractedData(extractedData);
          
          if (mounted) {
            CustomDialogs.showSuccessSnackBar(
              context,
              'Blood test data extracted successfully!',
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to extract data: ${e.toString()}',
          duration: const Duration(seconds: 3),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExtracting = false;
        });
      }
    }
  }

  void _autoFillFromExtractedData(Map<String, dynamic> data) {
    // HbA1c
    if (data['hba1cNgsp'] != null) {
      _hba1cNgspController.text = data['hba1cNgsp'].toString();
    }
    if (data['hba1cIfcc'] != null) {
      _hba1cIfccController.text = data['hba1cIfcc'].toString();
    }
    
    // Glucose
    if (data['glucose'] != null) {
      if (data['glucoseUnit'] == 'mmol/L') {
        _bloodGlucoseMmolController.text = data['glucose'].toString();
      } else if (data['glucoseUnit'] == 'mg/dL') {
        _bloodGlucoseMgController.text = data['glucose'].toString();
      }
    }
    
    // Lipid Profile
    if (data['totalCholesterol'] != null) {
      _totalCholesterolController.text = data['totalCholesterol'].toString();
    }
    if (data['hdlCholesterol'] != null) {
      _hdlCholesterolController.text = data['hdlCholesterol'].toString();
    }
    if (data['ldlCholesterol'] != null) {
      _ldlCholesterolController.text = data['ldlCholesterol'].toString();
    }
    if (data['triglycerides'] != null) {
      _triglyceridesController.text = data['triglycerides'].toString();
    }
    
    // Kidney Function
    if (data['creatinine'] != null) {
      _creatinineController.text = data['creatinine'].toString();
    }
    if (data['egfr'] != null) {
      _egfrController.text = data['egfr'].toString();
    }
    if (data['urea'] != null) {
      _ureaController.text = data['urea'].toString();
    }
    
    // Liver Function
    if (data['alt'] != null) {
      _altController.text = data['alt'].toString();
    }
    if (data['ast'] != null) {
      _astController.text = data['ast'].toString();
    }
    
    // Blood Pressure
    if (data['bloodPressure'] != null) {
      _bloodPressureController.text = data['bloodPressure'].toString();
    }
    
    // Weight
    if (data['weight'] != null) {
      _weightController.text = data['weight'].toString();
    }
    
    // Urine tests (if extracted)
    if (data['urineKetone'] != null) {
      _urineKetoneValue = data['urineKetone'].toString();
    }
    if (data['urineProtein'] != null) {
      _urineProteinValue = data['urineProtein'].toString();
    }
    if (data['urineGlucose'] != null) {
      _urineGlucoseValue = data['urineGlucose'].toString();
    }
    
    // Test Date
    if (data['testDate'] != null) {
      try {
        final dateStr = data['testDate'].toString();
        DateTime? parsedDate;
        
        // Try DD/MM/YYYY
        if (dateStr.contains('/')) {
          final parts = dateStr.split('/');
          if (parts.length == 3) {
            parsedDate = DateTime(
              int.parse(parts[2]),
              int.parse(parts[1]),
              int.parse(parts[0]),
            );
          }
        } else if (dateStr.contains('-')) {
          parsedDate = DateTime.tryParse(dateStr);
        }
        
        if (parsedDate != null) {
          _visitDate = parsedDate;
        }
      } catch (e) {
        // Ignore date parsing errors
      }
    }
    
    setState(() {});
  }

  Future<bool?> _showExtractedDataPreview(Map<String, dynamic> data) async {
    final statuses = MedicalRecordsImportService.getValueStatus(data);
    
    return await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('📋 Extracted Blood Test Results'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: data['confidence'] == 'high' 
                      ? Colors.green.withOpacity(0.2)
                      : data['confidence'] == 'medium' 
                          ? Colors.orange.withOpacity(0.2)
                          : Colors.red.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Confidence: ${data['confidence']?.toString().toUpperCase() ?? 'UNKNOWN'}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: data['confidence'] == 'high' 
                        ? Colors.green[800]
                        : data['confidence'] == 'medium' 
                            ? Colors.orange[800]
                            : Colors.red[800],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Show extracted values
              if (data['testDate'] != null)
                _buildPreviewRow('Date:', data['testDate'].toString()),
                
              if (data['hba1cNgsp'] != null)
                _buildPreviewRow(
                  'HbA1c:', 
                  '${data['hba1cNgsp']}%',
                  status: statuses['hba1c'],
                ),
                
              if (data['glucose'] != null)
                _buildPreviewRow(
                  'Glucose:', 
                  '${data['glucose']} ${data['glucoseUnit'] ?? 'mmol/L'}',
                  status: statuses['glucose'],
                ),
                
              if (data['totalCholesterol'] != null)
                _buildPreviewRow(
                  'Total Cholesterol:', 
                  '${data['totalCholesterol']} mmol/L',
                  status: statuses['totalCholesterol'],
                ),
                
              if (data['hdlCholesterol'] != null)
                _buildPreviewRow(
                  'HDL:', 
                  '${data['hdlCholesterol']} mmol/L',
                  status: statuses['hdl'],
                ),
                
              if (data['ldlCholesterol'] != null)
                _buildPreviewRow(
                  'LDL:', 
                  '${data['ldlCholesterol']} mmol/L',
                  status: statuses['ldl'],
                ),
                
              if (data['triglycerides'] != null)
                _buildPreviewRow(
                  'Triglycerides:', 
                  '${data['triglycerides']} mmol/L',
                  status: statuses['triglycerides'],
                ),
                
              if (data['creatinine'] != null)
                _buildPreviewRow('Creatinine:', '${data['creatinine']} μmol/L'),
                
              if (data['egfr'] != null)
                _buildPreviewRow('eGFR:', '${data['egfr']} mL/min'),
                
              if (data['bloodPressure'] != null)
                _buildPreviewRow('Blood Pressure:', data['bloodPressure'].toString()),
                
              const SizedBox(height: 12),
              const Text(
                '⚠️ Please review and edit values if needed after import.',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(context, false),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('Confirm & Use'),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewRow(String label, String value, {String? status}) {
    Color? statusColor;
    if (status != null) {
      if (status == 'Normal') {
        statusColor = Colors.green;
      } else if (status.contains('Borderline') || status == 'Prediabetes') {
        statusColor = Colors.orange;
      } else if (status == 'High' || status == 'Diabetes' || status == 'Low') {
        statusColor = Colors.red;
      }
    }
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
          Row(
            children: [
              Text(value, style: const TextStyle(fontSize: 12)),
              if (statusColor != null) ...[
                const SizedBox(width: 6),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _saveRecord() async {
    // Validate required fields
    if (_visitDate == null) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please select a visit date',
        duration: const Duration(seconds: 2),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // Format date as YYYY-MM-DD
      final visitDateStr = DateFormat('yyyy-MM-dd').format(_visitDate!);
      final bloodTestData = _collectBloodTestData();
      final meds = _collectMedications();

      if (widget.isEditMode) {
        // Update existing record
        await DoctorRecordService.updateDoctorRecord(
          patientId: widget.patientId,
          recordId: widget.editRecord!['id'] as int,
          visitDate: visitDateStr,
          bloodGlucoseMgDl: bloodTestData['blood_glucose_mg_dl'],
          bloodGlucoseMmolL: bloodTestData['blood_glucose_mmol_l'],
          hba1cNgsp: bloodTestData['hba1c_ngsp'],
          hba1cIfcc: bloodTestData['hba1c_ifcc'],
          totalCholesterol: bloodTestData['total_cholesterol'],
          hdlCholesterol: bloodTestData['hdl_cholesterol'],
          ldlCholesterol: bloodTestData['ldl_cholesterol'],
          triglycerides: bloodTestData['triglycerides'],
          creatinine: bloodTestData['creatinine'],
          egfr: bloodTestData['egfr'],
          urea: bloodTestData['urea'],
          alt: bloodTestData['alt'],
          ast: bloodTestData['ast'],
          bloodPressure: bloodTestData['blood_pressure'],
          weight: bloodTestData['weight'],
          notes: bloodTestData['notes'],
          urineKetone: bloodTestData['urine_ketone'],
          urineProtein: bloodTestData['urine_protein'],
          urineGlucose: bloodTestData['urine_glucose'],
          medications: meds.isEmpty ? null : meds,
          file: _uploadedFile,
        );
      } else {
        // Create new record
        await DoctorRecordService.createDoctorRecord(
          patientId: widget.patientId,
          visitDate: visitDateStr,
          bloodGlucoseMgDl: bloodTestData['blood_glucose_mg_dl'],
          bloodGlucoseMmolL: bloodTestData['blood_glucose_mmol_l'],
          hba1cNgsp: bloodTestData['hba1c_ngsp'],
          hba1cIfcc: bloodTestData['hba1c_ifcc'],
          totalCholesterol: bloodTestData['total_cholesterol'],
          hdlCholesterol: bloodTestData['hdl_cholesterol'],
          ldlCholesterol: bloodTestData['ldl_cholesterol'],
          triglycerides: bloodTestData['triglycerides'],
          creatinine: bloodTestData['creatinine'],
          egfr: bloodTestData['egfr'],
          urea: bloodTestData['urea'],
          alt: bloodTestData['alt'],
          ast: bloodTestData['ast'],
          bloodPressure: bloodTestData['blood_pressure'],
          weight: bloodTestData['weight'],
          notes: bloodTestData['notes'],
          urineKetone: bloodTestData['urine_ketone'],
          urineProtein: bloodTestData['urine_protein'],
          urineGlucose: bloodTestData['urine_glucose'],
          medications: meds.isEmpty ? null : meds,
          file: _uploadedFile,
        );
      }

      if (mounted) {
        CustomDialogs.showSuccessSnackBar(
          context,
          widget.isEditMode
              ? 'Record updated successfully!'
              : 'Record saved successfully!',
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        CustomDialogs.showErrorSnackBar(
          context,
          'Error saving record: ${e.toString()}',
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: lightBg,
        elevation: 0,
        leading: const IOSBackButton(),
        title: Text(
          widget.isEditMode ? 'Edit Doctor Record' : 'Add Doctor Record',
          style: const TextStyle(
            fontFamily: '.SF Pro Display',
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: Colors.black,
          ),
        ),
        centerTitle: true,
        actions: [
          if (_isSaving)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: CupertinoActivityIndicator(),
              ),
            )
          else
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              onPressed: _saveRecord,
              child: const Text(
                'Save',
                style: TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: iosBlue,
                ),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Visit Date Section
            _buildSection(
              title: 'Visit Information',
              icon: CupertinoIcons.calendar,
              child: Column(
                children: [
                  _buildDatePicker(),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // File Upload Section
            _buildSection(
              title: 'Attach Report',
              icon: CupertinoIcons.doc_fill,
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: _isExtracting ? null : _uploadAndExtractBloodTest,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: _uploadedFile != null
                              ? LinearGradient(
                                  colors: [
                                    const Color(0xFF34C759).withOpacity(0.1),
                                    const Color(0xFF30D158).withOpacity(0.05),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: _uploadedFile != null
                                ? Colors.white
                                : const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _uploadedFile != null
                                  ? const Color(0xFF34C759).withOpacity(0.3)
                                  : const Color(0xFFE5E7EB),
                              width: 2,
                            ),
                            boxShadow: _uploadedFile != null
                                ? [
                                    BoxShadow(
                                      color: const Color(0xFF34C759).withOpacity(0.1),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : [],
                          ),
                          child: CustomPaint(
                            painter: _DashedBorderPainter(
                              color: _uploadedFile != null
                                  ? Colors.transparent
                                  : const Color(0xFFD1D5DB),
                              strokeWidth: 1.5,
                              dashWidth: 5,
                              gap: 3,
                              radius: 14,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                              child: Column(
                                children: [
                                  // Icon with animation effect
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    transitionBuilder: (child, animation) {
                                      return ScaleTransition(
                                        scale: animation,
                                        child: FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: Container(
                                      key: ValueKey(_uploadedFile != null),
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: _uploadedFile != null
                                            ? const Color(0xFF34C759).withOpacity(0.15)
                                            : const Color(0xFF007AFF).withOpacity(0.08),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _uploadedFile != null
                                            ? CupertinoIcons.checkmark_circle_fill
                                            : CupertinoIcons.cloud_upload_fill,
                                        size: 44,
                                        color: _uploadedFile != null
                                            ? const Color(0xFF34C759)
                                            : const Color(0xFF007AFF),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // File name or prompt
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    child: Text(
                                      _isExtracting
                                          ? 'Extracting data from file...'
                                          : _uploadedFile != null
                                              ? _uploadedFileName ?? 'File attached'
                                              : '📋 Upload & Extract Blood Test',
                                      key: ValueKey(_isExtracting ? 'extracting' : _uploadedFile != null),
                                      style: TextStyle(
                                        fontFamily: '.SF Pro Text',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: _uploadedFile != null
                                            ? const Color(0xFF34C759)
                                            : const Color(0xFF1C1C1E),
                                        letterSpacing: -0.3,
                                      ),
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  
                                  if (_uploadedFile == null) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          CupertinoIcons.doc_fill,
                                          size: 14,
                                          color: const Color(0xFF8E8E93),
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'PDF, JPG, PNG • Max 10MB',
                                          style: TextStyle(
                                            fontFamily: '.SF Pro Text',
                                            fontSize: 13,
                                            color: Color(0xFF8E8E93),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else ...[
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF34C759).withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            CupertinoIcons.checkmark_seal_fill,
                                            size: 14,
                                            color: const Color(0xFF34C759),
                                          ),
                                          const SizedBox(width: 6),
                                          const Text(
                                            'Ready to upload',
                                            style: TextStyle(
                                              fontFamily: '.SF Pro Text',
                                              fontSize: 12,
                                              color: Color(0xFF34C759),
                                              fontWeight: FontWeight.w600,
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
                        ),
                      ),
                    ),
                  ),
                  if (_uploadedFile != null) ...[
                    const SizedBox(height: 12),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        setState(() {
                          _uploadedFile = null;
                          _uploadedFileName = null;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF3B30).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFFF3B30).withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 18,
                              color: Color(0xFFFF3B30),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Remove file',
                              style: TextStyle(
                                fontFamily: '.SF Pro Text',
                                fontSize: 15,
                                color: Color(0xFFFF3B30),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Glucose Measurements Section
            _buildSection(
              title: 'Glucose Measurements',
              icon: CupertinoIcons.drop_fill,
              child: Column(
                children: [
                  _buildTextField(
                    label: 'Blood Glucose (mg/dL)',
                    controller: _bloodGlucoseMgController,
                    hint: 'e.g., 120',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'Blood Glucose (mmol/L)',
                    controller: _bloodGlucoseMmolController,
                    hint: 'e.g., 6.7',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // HbA1c Section
            _buildSection(
              title: 'HbA1c (Glycated Hemoglobin)',
              icon: CupertinoIcons.chart_bar_fill,
              child: Column(
                children: [
                  _buildTextField(
                    label: 'HbA1c NGSP (%)',
                    controller: _hba1cNgspController,
                    hint: 'e.g., 5.4',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText:
                        'Normal: <5.7%, Prediabetes: 5.7-6.4%, Diabetes: ≥6.5%',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _hba1cNgspController.text,
                    testType: 'hba1c_ngsp',
                    unit: '%',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'HbA1c IFCC (mmol/mol)',
                    controller: _hba1cIfccController,
                    hint: 'e.g., 36',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    helperText: 'Normal: <39, Prediabetes: 39-46, Diabetes: ≥47',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _hba1cIfccController.text,
                    testType: 'hba1c_ifcc',
                    unit: 'mmol/mol',
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Lipid Profile Section
            _buildSection(
              title: 'Lipid Profile',
              icon: CupertinoIcons.heart_fill,
              child: Column(
                children: [
                  _buildTextField(
                    label: 'Total Cholesterol (mmol/L)',
                    controller: _totalCholesterolController,
                    hint: 'e.g., 5.2',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText:
                        'Normal: <5.2, Borderline: 5.2-6.2, High: >6.2',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _totalCholesterolController.text,
                    testType: 'total_cholesterol',
                    unit: 'mmol/L',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'HDL Cholesterol (mmol/L)',
                    controller: _hdlCholesterolController,
                    hint: 'e.g., 1.3',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Good cholesterol (Higher is better ≥1.0)',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _hdlCholesterolController.text,
                    testType: 'hdl_cholesterol',
                    unit: 'mmol/L',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'LDL Cholesterol (mmol/L)',
                    controller: _ldlCholesterolController,
                    hint: 'e.g., 3.0',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Bad cholesterol (Lower is better) Normal: <2.6, Borderline: 2.6-3.4, High: ≥3.4',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _ldlCholesterolController.text,
                    testType: 'ldl_cholesterol',
                    unit: 'mmol/L',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'Triglycerides (mmol/L)',
                    controller: _triglyceridesController,
                    hint: 'e.g., 1.5',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Normal: <1.7, Borderline: 1.7-2.2, High: ≥2.2',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _triglyceridesController.text,
                    testType: 'triglycerides',
                    unit: 'mmol/L',
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Kidney Function Section
            _buildSection(
              title: 'Kidney Function Tests',
              icon: CupertinoIcons.lab_flask_solid,
              child: Column(
                children: [
                  _buildTextField(
                    label: 'Creatinine (μmol/L)',
                    controller: _creatinineController,
                    hint: 'e.g., 80',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Normal: 60-110 μmol/L',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _creatinineController.text,
                    testType: 'creatinine',
                    unit: 'μmol/L',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'eGFR (mL/min/1.73m²)',
                    controller: _egfrController,
                    hint: 'e.g., 90',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Estimated Glomerular Filtration Rate (Normal: >90, Mild Reduction: 60-89, Moderate: 30-59, Severe: <30)',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _egfrController.text,
                    testType: 'egfr',
                    unit: 'mL/min/1.73m²',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'Urea (mmol/L)',
                    controller: _ureaController,
                    hint: 'e.g., 5.0',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Normal: 2.5-7.1 mmol/L, Abnormal if outside this range',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _ureaController.text,
                    testType: 'urea',
                    unit: 'mmol/L',
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Liver Function Section
            _buildSection(
              title: 'Liver Function Tests',
              icon: CupertinoIcons.square_list_fill,
              child: Column(
                children: [
                  _buildTextField(
                    label: 'ALT (U/L)',
                    controller: _altController,
                    hint: 'e.g., 25',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Alanine Aminotransferase, Normal: <40 U/L, Elevated if ≥40 U/L',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _altController.text,
                    testType: 'alt',
                    unit: 'U/L',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'AST (U/L)',
                    controller: _astController,
                    hint: 'e.g., 30',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    helperText: 'Aspartate Aminotransferase, Normal: <40 U/L, Elevated if ≥40 U/L',
                  ),
                  ReferenceRangeIndicator(
                    // ← ADD THIS
                    value: _astController.text,
                    testType: 'ast',
                    unit: 'U/L',
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Other Measurements Section
            _buildSection(
              title: 'Other Measurements',
              icon: CupertinoIcons.thermometer,
              child: Column(
                children: [
                  _buildTextField(
                    label: 'Blood Pressure',
                    controller: _bloodPressureController,
                    hint: 'e.g., 120/80',
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: 'Weight (kg)',
                    controller: _weightController,
                    hint: 'e.g., 70.5',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Urine Tests Section
            _buildSection(
              title: 'Urine Tests',
              icon: CupertinoIcons.drop,
              child: Column(
                children: [
                  _buildPickerField(
                    label: 'Urine Ketone',
                    value: _urineKetoneValue,
                    options: _ketoneOptions,
                    onChanged: (value) {
                      setState(() {
                        _urineKetoneValue = value == _clearSelectionValue ? null : value;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildPickerField(
                    label: 'Urine Protein',
                    value: _urineProteinValue,
                    options: _proteinOptions,
                    onChanged: (value) {
                      setState(() {
                        _urineProteinValue = value == _clearSelectionValue ? null : value;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildPickerField(
                    label: 'Urine Glucose',
                    value: _urineGlucoseValue,
                    options: _glucoseOptions,
                    onChanged: (value) {
                      setState(() {
                        _urineGlucoseValue = value == _clearSelectionValue ? null : value;
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Medications Section
            _buildSection(
              title: 'Medications',
              icon: CupertinoIcons.capsule_fill,
              child: Column(
                children: [
                  ..._medicationEntries.asMap().entries.map((entry) {
                    final index = entry.key;
                    final medication = entry.value;
                    return _buildMedicationEntry(index, medication);
                  }),
                  const SizedBox(height: 12),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _addMedicationEntry,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: iosBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: iosBlue, width: 1.5),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.add_circled_solid, color: iosBlue),
                          SizedBox(width: 8),
                          Text(
                            'Add Another Medication',
                            style: TextStyle(
                              fontFamily: '.SF Pro Text',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: iosBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Notes Section
            _buildSection(
              title: 'Additional Notes',
              icon: CupertinoIcons.doc_text_fill,
              child: _buildTextField(
                label: 'Notes',
                controller: _notesController,
                hint: 'Add any additional notes here...',
                maxLines: 5,
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      decoration: _inputDecoration,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: iosBlue),
              const SizedBox(width: 8),
              Text(
                title,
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
          child,
        ],
      ),
    );
  }

  Widget _buildDatePicker() {
    final dateLabel = _visitDate != null
        ? DateFormat('EEEE, MMMM d, y').format(_visitDate!)
        : 'Select visit date';

    return GestureDetector(
      onTap: () => _pickDate(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: _cupertinoInnerDecoration,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              dateLabel,
              style: TextStyle(
                fontFamily: '.SF Pro Text',
                fontSize: 17,
                fontWeight: FontWeight.w400,
                color: _visitDate != null
                    ? const Color(0xFF1C1C1E)
                    : const Color(0xFF8E8E93),
              ),
            ),
            const Icon(
              CupertinoIcons.calendar,
              color: iosBlue,
              size: 20,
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
        _buildFieldLabel(label),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: _innerInputDecoration(hint),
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

  Widget _buildPickerField({
    required String label,
    required String? value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () => _showPicker(
            label: label,
            options: options,
            currentValue: value,
            onChanged: onChanged,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: _cupertinoInnerDecoration,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value ?? 'Select $label',
                  style: TextStyle(
                    fontFamily: '.SF Pro Text',
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    color: value != null
                        ? const Color(0xFF1C1C1E)
                        : const Color(0xFF8E8E93),
                  ),
                ),
                const Icon(
                  CupertinoIcons.chevron_down,
                  color: Color(0xFF8E8E93),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label, {double bottomSpacing = 8}) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: '.SF Pro Text',
          fontSize: 15,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.2,
          color: Color(0xFF6E6E73),
        ),
      ),
    );
  }

  void _showPicker({
    required String label,
    required List<String> options,
    required String? currentValue,
    required ValueChanged<String?> onChanged,
  }) {
    int selectedIndex =
        currentValue != null ? options.indexOf(currentValue) : 0;
    if (selectedIndex < 0) selectedIndex = 0;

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
                    onPressed: () {
                      onChanged(_clearSelectionValue);
                      Navigator.of(context).pop();
                    },
                    child: const Text(
                      'Clear',
                      style: TextStyle(
                        color: CupertinoColors.systemRed,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(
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
                scrollController:
                    FixedExtentScrollController(initialItem: selectedIndex),
                itemExtent: 44,
                onSelectedItemChanged: (index) {
                  onChanged(options[index]);
                },
                children: options.map((option) {
                  return Center(
                    child: Text(
                      option,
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

  Widget _buildMedicationEntry(int index, _MedicationFormEntry entry) {
    final dateLabel = entry.startDate != null
        ? DateFormat('MMM d, y').format(entry.startDate!)
        : 'Start date';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Medication ${index + 1}',
                style: const TextStyle(
                  fontFamily: '.SF Pro Text',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              if (_medicationEntries.length > 1)
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => _removeMedicationEntry(index),
                  child: const Icon(
                    CupertinoIcons.trash,
                    color: CupertinoColors.systemRed,
                    size: 20,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _buildMedicationTextField(
            label: 'Medication Name',
            controller: entry.nameController,
            hint: 'e.g., Metformin',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildMedicationTextField(
                  label: 'Dosage',
                  controller: entry.dosageController,
                  hint: 'e.g., 500mg',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('Frequency', bottomSpacing: 6),
                    GestureDetector(
                      onTap: () => _showPicker(
                        label: 'Frequency',
                        options: _frequencyOptions,
                        currentValue: entry.frequency,
                        onChanged: (value) {
                          setState(() {
                            entry.frequency =
                                value == _clearSelectionValue ? null : value;
                          });
                        },
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.frequency ?? 'Select',
                                style: TextStyle(
                                  color: entry.frequency != null
                                      ? Colors.black87
                                      : Colors.grey[600],
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Icon(
                              CupertinoIcons.chevron_down,
                              color: CupertinoColors.activeBlue,
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('Start Date', bottomSpacing: 6),
                    GestureDetector(
                      onTap: () => _pickMedicationStartDate(index),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                dateLabel,
                                style: TextStyle(
                                  color: entry.startDate != null
                                      ? Colors.black87
                                      : Colors.grey[600],
                                ),
                              ),
                            ),
                            const Icon(
                              CupertinoIcons.calendar,
                              color: CupertinoColors.activeBlue,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildMedicationTextField(
            label: 'Notes',
            controller: entry.notesController,
            hint: 'Additional details...',
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  InputDecoration _innerInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: const Color(0xFFF9FAFB),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: iosBlue),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }

  BoxDecoration get _cupertinoInnerDecoration => BoxDecoration(
    color: const Color(0xFFF9FAFB),
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: const Color(0xFFE5E7EB)),
  );

  Widget _buildMedicationTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label, bottomSpacing: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          decoration: _innerInputDecoration(hint),
        ),
      ],
    );
  }

  BoxDecoration get _inputDecoration => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.03),
        blurRadius: 14,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double gap;
  final double radius;

  _DashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.dashWidth,
    required this.gap,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Create a path for rounded rectangle
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          Radius.circular(radius),
        ),
      );

    // Create dash effect using path dash pattern
    final dashPattern = <double>[dashWidth, gap];
    final dashPath = _dashPath(path, dashPattern);

    canvas.drawPath(dashPath, paint);
  }

  Path _dashPath(Path path, List<double> dashPattern) {
    final dashPath = Path();
    final pathMetrics = path.computeMetrics();

    for (final pathMetric in pathMetrics) {
      double distance = 0.0;
      bool draw = true;

      while (distance < pathMetric.length) {
        final length = dashPattern[draw ? 0 : 1];

        if (draw && distance + length < pathMetric.length) {
          dashPath.addPath(
            pathMetric.extractPath(distance, distance + length),
            Offset.zero,
          );
        }

        distance += length;
        draw = !draw;
      }
    }

    return dashPath;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MedicationFormEntry {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController dosageController = TextEditingController();
  final TextEditingController notesController = TextEditingController();
  String? frequency;
  DateTime? startDate;

  void dispose() {
    nameController.dispose();
    dosageController.dispose();
    notesController.dispose();
  }
}

class _CupertinoPickerSheet extends StatefulWidget {
  final DateTime initialDate;
  final DateTime? minimumDate;
  final DateTime? maximumDate;
  final ValueChanged<DateTime> onDateSelected;

  const _CupertinoPickerSheet({
    required this.initialDate,
    required this.onDateSelected,
    this.minimumDate,
    this.maximumDate,
  });

  @override
  State<_CupertinoPickerSheet> createState() => _CupertinoPickerSheetState();
}

class _CupertinoPickerSheetState extends State<_CupertinoPickerSheet> {
  late DateTime _tempDate;

  @override
  void initState() {
    super.initState();
    _tempDate = widget.initialDate;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 320,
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
                    style: TextStyle(color: Color(0xFF8E8E93)),
                  ),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    widget.onDateSelected(_tempDate);
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 0),
          Expanded(
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.date,
              initialDateTime: widget.initialDate,
              minimumDate: widget.minimumDate,
              maximumDate: widget.maximumDate,
              onDateTimeChanged: (date) => _tempDate = date,
            ),
          ),
        ],
      ),
    );
  }
}
